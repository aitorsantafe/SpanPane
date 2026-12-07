import Foundation
import UIKit
import WebKit

/// Registro `@MainActor` de instancias `WKWebView` activas por `tabID`.
/// Soporta reparenting sin recarga (`S07`), AdBlock (`WKContentRuleList`) y descargas (`WKDownloadDelegate`).
@MainActor
public final class WebViewPool {
    public static let shared = WebViewPool()

    private var webViews: [UUID: WKWebView] = [:]
    private var delegates: [UUID: TabWebDelegate] = [:]
    private var loadedURLs: [UUID: URL] = [:]
    private var adBlockEnabled = true
    private var blockedDomains: [String] = []

    private let desktopUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    private init() {}

    public func setAdBlockEnabled(_ enabled: Bool, blockedDomains: [String] = []) {
        adBlockEnabled = enabled
        self.blockedDomains = blockedDomains
        for webView in webViews.values {
            let controller = webView.configuration.userContentController
            Task {
                await AdBlockRuleService.shared.apply(
                    enabled: enabled,
                    blockedDomains: blockedDomains,
                    to: controller
                )
            }
        }
    }

    public func webView(
        for tab: BrowserTab,
        coordinator: DesktopCoordinator
    ) -> WKWebView {
        if let existing = webViews[tab.id] {
            if loadedURLs[tab.id] != tab.url {
                loadedURLs[tab.id] = tab.url
                existing.load(URLRequest(url: tab.url))
            }
            return existing
        }

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.preferredContentMode = .desktop

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = tab.isDesktopMode ? desktopUserAgent : nil
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = true
        webView.backgroundColor = .white

        let delegate = TabWebDelegate(tabID: tab.id, coordinator: coordinator)
        webView.navigationDelegate = delegate
        webView.uiDelegate = delegate

        webViews[tab.id] = webView
        delegates[tab.id] = delegate
        loadedURLs[tab.id] = tab.url

        let enabled = coordinator.peripheralConfig.adBlockEnabled
        let domains = coordinator.peripheralConfig.blockedDomains
        adBlockEnabled = enabled
        blockedDomains = domains
        Task {
            await AdBlockRuleService.shared.apply(
                enabled: enabled,
                blockedDomains: domains,
                to: webView.configuration.userContentController
            )
        }

        webView.load(URLRequest(url: tab.url))
        return webView
    }

    public func releaseWebView(for tabID: UUID) {
        webViews[tabID]?.stopLoading()
        webViews[tabID]?.removeFromSuperview()
        webViews.removeValue(forKey: tabID)
        delegates.removeValue(forKey: tabID)
        loadedURLs.removeValue(forKey: tabID)
    }

    public func goBack(tabID: UUID) {
        webViews[tabID]?.goBack()
    }

    public func goForward(tabID: UUID) {
        webViews[tabID]?.goForward()
    }

    public func reload(tabID: UUID) {
        webViews[tabID]?.reload()
    }

    public func setZoom(tabID: UUID, scale: Double) {
        webViews[tabID]?.pageZoom = scale
    }

    public func setDesktopUserAgent(tabID: UUID, desktop: Bool) {
        guard let wv = webViews[tabID] else { return }
        wv.customUserAgent = desktop ? desktopUserAgent : nil
        wv.reload()
    }

    public func setReadingMode(tabID: UUID, enabled: Bool) {
        guard let wv = webViews[tabID] else { return }
        let js = enabled
            ? "document.body.style.maxWidth='720px';document.body.style.margin='0 auto';document.body.style.fontSize='1.15em';document.body.style.lineHeight='1.65';"
            : "document.body.style.maxWidth='';document.body.style.margin='';document.body.style.fontSize='';document.body.style.lineHeight='';"
        wv.evaluateJavaScript(js, completionHandler: nil)
    }

    public func findInPage(tabID: UUID, query: String) {
        guard let wv = webViews[tabID], !query.isEmpty else { return }
        let escaped = query.replacingOccurrences(of: "'", with: "\\'")
        wv.evaluateJavaScript("window.find('\(escaped)');", completionHandler: nil)
    }

    public func clearAllSiteData() async {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await store.removeData(ofTypes: types, modifiedSince: .distantPast)
    }

    public func injectClick(tabID: UUID, localPoint: CGPoint, button: PointerButton) {
        guard let webView = webViews[tabID] else { return }
        let btnCode = button == .right ? 2 : 0
        let js = """
        (function() {
          const el = document.elementFromPoint(\(localPoint.x), \(localPoint.y));
          if (!el) return;
          const target = el.closest('a, button, input, select, textarea, [role="button"], [onclick]') || el;
          if (typeof target.focus === 'function') target.focus();
          ['pointerdown','mousedown','pointerup','mouseup','click'].forEach(type => {
            el.dispatchEvent(new MouseEvent(type, {
              bubbles: true, cancelable: true, view: window,
              clientX: \(localPoint.x), clientY: \(localPoint.y), button: \(btnCode)
            }));
          });
          if (target !== el && typeof target.click === 'function' && \(btnCode) === 0 && target.tagName !== 'INPUT' && target.tagName !== 'TEXTAREA') {
            target.click();
          }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    public func injectScroll(tabID: UUID, localPoint: CGPoint, delta: CGVector) {
        guard let webView = webViews[tabID] else { return }
        let js = """
        (function() {
          let el = document.elementFromPoint(\(localPoint.x), \(localPoint.y));
          while (el && el !== document.body && el !== document.documentElement) {
            const style = window.getComputedStyle(el);
            const canScrollY = /(auto|scroll)/.test(style.overflowY) && el.scrollHeight > el.clientHeight;
            if (canScrollY) {
              el.scrollBy(\(-delta.dx), \(-delta.dy));
              return;
            }
            el = el.parentElement;
          }
          window.scrollBy(\(-delta.dx), \(-delta.dy));
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    public func injectText(tabID: UUID, text: String) {
        guard let webView = webViews[tabID] else { return }
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: "\\n")
        let js = """
        (function() {
          const el = document.activeElement;
          if (!el) return;
          if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') {
            const start = el.selectionStart || el.value.length;
            const end = el.selectionEnd || el.value.length;
            el.value = el.value.slice(0, start) + '\(escaped)' + el.value.slice(end);
            el.selectionStart = el.selectionEnd = start + '\(escaped)'.length;
            el.dispatchEvent(new Event('input', { bubbles: true }));
          } else if (el.isContentEditable) {
            document.execCommand('insertText', false, '\(escaped)');
          }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }
}

@MainActor
private final class TabWebDelegate: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    private let tabID: UUID
    private weak var coordinator: DesktopCoordinator?
    private var activeDownloads: [ObjectIdentifier: DownloadItem] = [:]

    init(tabID: UUID, coordinator: DesktopCoordinator) {
        self.tabID = tabID
        self.coordinator = coordinator
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        syncMetadata(webView, isLoading: true, progress: 0.25)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        syncMetadata(webView, isLoading: false, progress: 1.0)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        syncMetadata(webView, isLoading: false, progress: 0.0)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    // MARK: - WKDownloadDelegate

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String
    ) async -> URL? {
        let safeName = suggestedFilename
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "..", with: "_")
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let downloadsDir = docs?.appendingPathComponent("Downloads", isDirectory: true)
        if let downloadsDir {
            try? FileManager.default.createDirectory(at: downloadsDir, withIntermediateDirectories: true)
        }
        let destination = downloadsDir?.appendingPathComponent(safeName)
        let sourceURL = response.url ?? URL(string: "about:blank")!

        let item = DownloadItem(
            tabID: tabID,
            filename: safeName,
            sourceURL: sourceURL,
            localRelativePath: "Downloads/\(safeName)",
            sizeBytes: max(0, response.expectedContentLength),
            status: .downloading,
            progress: 0.1
        )
        activeDownloads[ObjectIdentifier(download)] = item
        coordinator?.upsertDownload(item)
        return destination
    }

    func downloadDidFinish(_ download: WKDownload) {
        let key = ObjectIdentifier(download)
        if var item = activeDownloads.removeValue(forKey: key) {
            item.status = .completed
            item.progress = 1.0
            coordinator?.upsertDownload(item)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        let key = ObjectIdentifier(download)
        if var item = activeDownloads.removeValue(forKey: key) {
            item.status = .failed
            coordinator?.upsertDownload(item)
        }
    }

    private func syncMetadata(_ webView: WKWebView, isLoading: Bool, progress: Double) {
        coordinator?.updateTabMetadata(
            tabID: tabID,
            title: webView.title,
            url: webView.url,
            canGoBack: webView.canGoBack,
            canGoForward: webView.canGoForward,
            isLoading: isLoading,
            progress: progress
        )
    }
}
