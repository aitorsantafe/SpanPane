import SwiftUI
import UIKit
import WebKit

/// S09 — Ventana flotante de navegador web multi-pestaña en resolución de escritorio.
public struct DesktopBrowserWindowView: View {
    @Bindable var coordinator: DesktopCoordinator
    let window: DesktopWindow

    @State private var addressInput = ""
    @State private var showDownloadsPopover = false
    @State private var showBookmarksBar = true
    @State private var showFindBar = false
    @State private var findQuery = ""

    private var windowTabs: [BrowserTab] {
        coordinator.tabs(for: window.id)
    }

    private var activeTab: BrowserTab? {
        windowTabs.first { $0.id == window.activeTabID } ?? windowTabs.first
    }

    public init(coordinator: DesktopCoordinator, window: DesktopWindow) {
        self.coordinator = coordinator
        self.window = window
    }

    public var body: some View {
        VStack(spacing: 0) {
            tabStrip
            addressToolbar
            if showFindBar {
                findInPageBar
            }
            if showBookmarksBar, !coordinator.bookmarks.isEmpty {
                bookmarksBar
            }
            contentArea
        }
        .onAppear {
            syncAddressField()
        }
        .onChange(of: activeTab?.url) {
            syncAddressField()
        }
        .onChange(of: activeTab?.id) {
            syncAddressField()
        }
    }

    // MARK: - BrowserTabStrip

    private var tabStrip: some View {
        HStack(spacing: DesignTokens.Space.xxs) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DesignTokens.Space.xxs) {
                    ForEach(windowTabs) { tab in
                        let isSelected = tab.id == activeTab?.id
                        HStack(spacing: 6) {
                            if tab.isLoading {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(DesignTokens.Colors.accent)
                            } else {
                                Image(systemName: "globe")
                                    .font(.system(size: 11))
                                    .foregroundStyle(isSelected ? DesignTokens.Colors.accent : DesignTokens.Colors.textMuted)
                            }

                            Text(tab.title)
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(isSelected ? DesignTokens.Colors.text : DesignTokens.Colors.textMuted)
                                .lineLimit(1)
                                .frame(maxWidth: 160, alignment: .leading)

                            Button {
                                coordinator.closeTab(tab.id, in: window.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(DesignTokens.Colors.textMuted)
                                    .frame(width: 18, height: 18)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Cerrar pestaña \(tab.title)")
                            .desktopClickTarget(
                                id: "browser-tab-close-\(tab.id.uuidString)",
                                zIndex: Double(window.zIndex) * 10 + 6,
                                registry: coordinator.hitRegistry
                            ) {
                                coordinator.focusWindow(window.id)
                                coordinator.closeTab(tab.id, in: window.id)
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(isSelected ? DesignTokens.Colors.surface : DesignTokens.Colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                        .onTapGesture {
                            coordinator.selectTab(tab.id, in: window.id)
                        }
                        .desktopClickTarget(
                            id: "browser-tab-\(tab.id.uuidString)",
                            zIndex: Double(window.zIndex) * 10 + 4,
                            registry: coordinator.hitRegistry
                        ) {
                            coordinator.focusWindow(window.id)
                            coordinator.selectTab(tab.id, in: window.id)
                        }
                    }
                }
            }

            Button {
                coordinator.openTab(in: window.id)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .frame(width: 28, height: 28)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nueva pestaña")
            .desktopClickTarget(
                id: "browser-new-tab-\(window.id.uuidString)",
                zIndex: Double(window.zIndex) * 10 + 5,
                registry: coordinator.hitRegistry
            ) {
                coordinator.focusWindow(window.id)
                coordinator.openTab(in: window.id)
            }
        }
        .padding(.horizontal, DesignTokens.Space.xs)
        .frame(height: DesignTokens.Layout.windowTabStripHeight)
        .background(DesignTokens.Colors.surfaceElevated)
    }

    // MARK: - AddressToolbar

    private var addressToolbar: some View {
        VStack(spacing: 0) {
            HStack(spacing: DesignTokens.Space.xs) {
                toolbarIcon("chevron.left", disabled: !(activeTab?.canGoBack ?? false), label: "Atrás") {
                    if let tabID = activeTab?.id { WebViewPool.shared.goBack(tabID: tabID) }
                }
                toolbarIcon("chevron.right", disabled: !(activeTab?.canGoForward ?? false), label: "Adelante") {
                    if let tabID = activeTab?.id { WebViewPool.shared.goForward(tabID: tabID) }
                }
                toolbarIcon("arrow.clockwise", disabled: activeTab == nil, label: "Recargar") {
                    if let tabID = activeTab?.id { WebViewPool.shared.reload(tabID: tabID) }
                }
                toolbarIcon("house", disabled: activeTab == nil, label: "Página de inicio del navegador") {
                    if let tabID = activeTab?.id {
                        coordinator.navigateTab(tabID, rawInput: "https://duckduckgo.com")
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: (activeTab?.url.scheme == "https") ? "lock.fill" : "globe")
                        .font(.system(size: 11))
                        .foregroundStyle(
                            (activeTab?.url.scheme == "https") ? DesignTokens.Colors.success : DesignTokens.Colors.textMuted
                        )

                    TextField("Introduce dirección web o búsqueda", text: $addressInput)
                        .font(DesignTokens.Typography.sm)
                        .foregroundStyle(DesignTokens.Colors.text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit {
                            if let tabID = activeTab?.id {
                                coordinator.navigateTab(tabID, rawInput: addressInput)
                            }
                        }
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(DesignTokens.Colors.bg)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.pill))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.pill)
                        .stroke(DesignTokens.Colors.borderInput, lineWidth: 1)
                )

                if let activeTab {
                    toolbarIcon(
                        coordinator.isBookmarked(activeTab.url) ? "star.fill" : "star",
                        disabled: false,
                        label: "Guardar marcador"
                    ) {
                        coordinator.toggleBookmark(for: activeTab)
                    }
                }

                toolbarIcon("arrow.down.circle", disabled: false, label: "Descargas") {
                    showDownloadsPopover.toggle()
                }
                .popover(isPresented: $showDownloadsPopover) {
                    DownloadsPopoverView(coordinator: coordinator)
                }

                Menu {
                    if let tab = activeTab {
                        Section("Zoom (\(Int(tab.zoomScale * 100))%)") {
                            Button("Acercar (+)") { coordinator.setTabZoom(tabID: tab.id, scale: tab.zoomScale + 0.15) }
                            Button("Restablecer (100%)") { coordinator.setTabZoom(tabID: tab.id, scale: 1.0) }
                            Button("Alejar (-)") { coordinator.setTabZoom(tabID: tab.id, scale: tab.zoomScale - 0.15) }
                        }
                        Button("Buscar en la página") { showFindBar.toggle() }
                        Button(tab.isReadingMode ? "Salir del modo lectura" : "Modo lectura") {
                            coordinator.toggleReadingMode(tabID: tab.id)
                        }
                        Button(tab.isDesktopMode ? "Cargar versión móvil del sitio" : "Cargar versión escritorio") {
                            coordinator.toggleDesktopUserAgent(tabID: tab.id)
                        }
                        Button("Fijar este sitio en el Dock") {
                            coordinator.addSiteToDock(title: tab.title, url: tab.url)
                        }
                        if let host = tab.url.host {
                            let isBlocked = coordinator.peripheralConfig.blockedDomains.contains(host)
                            Button(isBlocked ? "Permitir anuncios en \(host)" : "Bloquear dominio \(host)") {
                                coordinator.toggleBlockAdsForHost(host)
                            }
                        }
                    }
                    Divider()
                    Button(showBookmarksBar ? "Ocultar barra de marcadores" : "Mostrar barra de marcadores") {
                        showBookmarksBar.toggle()
                    }
                    Button("Cambiar temporalmente a vista móvil (S07)") {
                        coordinator.openMobileFallbackForActiveTab()
                    }
                    Button("Limpiar datos y cookies del sitio", role: .destructive) {
                        Task { await WebViewPool.shared.clearAllSiteData() }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.text)
                        .frame(width: 28, height: 28)
                }
                .accessibilityLabel("Opciones del navegador")
            }
            .padding(.horizontal, DesignTokens.Space.xs)
            .frame(height: DesignTokens.Layout.windowToolbarHeight)
            .background(DesignTokens.Colors.surface)

            if let tab = activeTab, tab.isLoading {
                GeometryReader { geo in
                    Rectangle()
                        .fill(DesignTokens.Colors.accent)
                        .frame(width: geo.size.width * max(0.1, tab.progress), height: 2)
                }
                .frame(height: 2)
            }
        }
    }

    // MARK: - BookmarksBar

    private var bookmarksBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DesignTokens.Space.xs) {
                ForEach(coordinator.bookmarks.filter(\.showInBookmarksBar)) { item in
                    Button {
                        if let tabID = activeTab?.id {
                            coordinator.navigateTab(tabID, rawInput: item.url.absoluteString)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: item.symbolName)
                                .font(.system(size: 11))
                            Text(item.title)
                                .font(DesignTokens.Typography.xs)
                        }
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(DesignTokens.Colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                    }
                    .buttonStyle(.plain)
                    .desktopClickTarget(
                        id: "browser-bm-\(window.id.uuidString)-\(item.id.uuidString)",
                        zIndex: Double(window.zIndex) * 10 + 5,
                        registry: coordinator.hitRegistry
                    ) {
                        coordinator.focusWindow(window.id)
                        if let tabID = activeTab?.id {
                            coordinator.navigateTab(tabID, rawInput: item.url.absoluteString)
                        }
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Space.xs)
        }
        .frame(height: 28)
        .background(DesignTokens.Colors.surface)
    }

    // MARK: - Web Content Area

    @ViewBuilder
    private var contentArea: some View {
        if let tab = activeTab {
            if coordinator.mobileFallbackTabID == tab.id {
                VStack(spacing: DesignTokens.Space.sm) {
                    Image(systemName: "iphone")
                        .font(.system(size: 32))
                        .foregroundStyle(DesignTokens.Colors.accent)
                    Text("Esta pestaña está activa temporalmente en la pantalla del teléfono.")
                        .font(DesignTokens.Typography.sm)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                    PrimaryCTA("Recuperar en escritorio", size: .sm, fullWidth: false) {
                        coordinator.returnFromMobileFallback()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DesignTokens.Colors.bg)
            } else {
                ReparentableWebView(
                    tab: tab,
                    windowFrame: window.frame,
                    topChromeOffset: DesignTokens.Layout.windowTitlebarHeight
                        + DesignTokens.Layout.windowTabStripHeight
                        + DesignTokens.Layout.windowToolbarHeight
                        + (showBookmarksBar ? 28 : 0)
                        + (showFindBar ? 32 : 0),
                    coordinator: coordinator
                )
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear {
                                coordinator.webContentFrames[tab.windowID] = proxy.frame(in: .named("DesktopCanvas"))
                            }
                            .onChange(of: proxy.frame(in: .named("DesktopCanvas"))) { _, newFrame in
                                coordinator.webContentFrames[tab.windowID] = newFrame
                            }
                    }
                )
            }
        } else {
            ContentUnavailableView("Sin pestañas abiertas", systemImage: "globe")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DesignTokens.Colors.bg)
        }
    }

    private func toolbarIcon(_ symbol: String, disabled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(disabled ? DesignTokens.Colors.borderInput : DesignTokens.Colors.text)
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
        .desktopClickTarget(
            id: "browser-btn-\(window.id.uuidString)-\(label)",
            zIndex: Double(window.zIndex) * 10 + 5,
            registry: coordinator.hitRegistry
        ) {
            if !disabled {
                coordinator.focusWindow(window.id)
                action()
            }
        }
    }

    private var findInPageBar: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DesignTokens.Colors.textMuted)
            TextField("Buscar texto en esta página...", text: $findQuery)
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.text)
                .onSubmit {
                    if let tabID = activeTab?.id {
                        WebViewPool.shared.findInPage(tabID: tabID, query: findQuery)
                    }
                }
            Button("Buscar") {
                if let tabID = activeTab?.id {
                    WebViewPool.shared.findInPage(tabID: tabID, query: findQuery)
                }
            }
            .font(DesignTokens.Typography.xs)
            Button("Cerrar") { showFindBar = false }
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.textMuted)
        }
        .padding(.horizontal, DesignTokens.Space.sm)
        .frame(height: 32)
        .background(DesignTokens.Colors.surfaceElevated)
    }

    private func syncAddressField() {
        addressInput = activeTab?.url.absoluteString ?? ""
    }
}

// MARK: - DownloadsPopoverView

private struct DownloadsPopoverView: View {
    @Bindable var coordinator: DesktopCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
            HStack {
                Text("Descargas")
                    .font(DesignTokens.Typography.baseSemibold)
                    .foregroundStyle(DesignTokens.Colors.text)
                Spacer()
                if !coordinator.downloads.isEmpty {
                    Button("Limpiar") {
                        coordinator.clearDownloads()
                    }
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.danger)
                }
            }

            if coordinator.downloads.isEmpty {
                Text("No hay descargas recientes.")
                    .font(DesignTokens.Typography.sm)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                    .padding(.vertical, DesignTokens.Space.md)
            } else {
                ForEach(coordinator.downloads) { item in
                    HStack {
                        Image(systemName: item.filename.lowercased().hasSuffix(".zip") ? "doc.zipper" : "doc.fill")
                            .foregroundStyle(DesignTokens.Colors.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.filename)
                                .font(DesignTokens.Typography.smMedium)
                                .foregroundStyle(DesignTokens.Colors.text)
                                .lineLimit(1)
                            Text(ByteCountFormatter.string(fromByteCount: item.sizeBytes, countStyle: .file))
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(DesignTokens.Colors.textMuted)
                        }
                        Spacer()
                        Button("Abrir") {
                            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                            let target = docs.appendingPathComponent(item.localRelativePath)
                            let ext = target.pathExtension.lowercased()
                            if ext == "pdf" {
                                coordinator.openBuiltInApp(.pdfViewer, title: item.filename, fileURL: target)
                            } else if ["docx", "xlsx", "pptx"].contains(ext) {
                                coordinator.openBuiltInApp(.officeViewer, title: item.filename, fileURL: target)
                            } else {
                                coordinator.openBuiltInApp(.files, title: "Archivos")
                            }
                        }
                        .font(DesignTokens.Typography.xs)
                    }
                    .padding(8)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                }
                Button("Abrir carpeta de descargas") {
                    coordinator.openBuiltInApp(.files, title: "Archivos")
                }
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.accent)
            }
        }
        .padding(DesignTokens.Space.md)
        .frame(width: 300)
        .background(DesignTokens.Colors.surfaceElevated)
    }
}

// MARK: - Reparentable WKWebView Bridge

public struct ReparentableWebView: UIViewRepresentable {
    let tab: BrowserTab
    let windowFrame: CGRect
    let topChromeOffset: CGFloat
    let coordinator: DesktopCoordinator

    public init(tab: BrowserTab, windowFrame: CGRect, topChromeOffset: CGFloat = 134, coordinator: DesktopCoordinator) {
        self.tab = tab
        self.windowFrame = windowFrame
        self.topChromeOffset = topChromeOffset
        self.coordinator = coordinator
    }

    public func makeUIView(context: Context) -> UIView {
        let host = UIView()
        host.clipsToBounds = true
        attachWebView(into: host)
        return host
    }

    public func updateUIView(_ uiView: UIView, context: Context) {
        attachWebView(into: uiView)

        let webFrame = coordinator.webContentFrames[tab.windowID] ?? CGRect(
            x: windowFrame.minX,
            y: windowFrame.minY + topChromeOffset,
            width: max(1, windowFrame.width),
            height: max(1, windowFrame.height - topChromeOffset)
        )

        if let click = coordinator.pendingClickToken,
           click.id != context.coordinator.lastHandledClickID,
           coordinator.activeWindowID == tab.windowID {
            context.coordinator.lastHandledClickID = click.id
            let local = CGPoint(
                x: click.point.x - webFrame.minX,
                y: click.point.y - webFrame.minY
            )
            if local.x >= 0, local.y >= 0, local.x <= webFrame.width, local.y <= webFrame.height {
                WebViewPool.shared.injectClick(tabID: tab.id, localPoint: local, button: click.button)
            }
        }

        if let scroll = coordinator.pendingScrollToken,
           scroll.id != context.coordinator.lastHandledScrollID,
           coordinator.activeWindowID == tab.windowID {
            context.coordinator.lastHandledScrollID = scroll.id
            let local = CGPoint(
                x: max(0, scroll.point.x - webFrame.minX),
                y: max(0, scroll.point.y - webFrame.minY)
            )
            WebViewPool.shared.injectScroll(tabID: tab.id, localPoint: local, delta: scroll.delta)
        }

        if let textEvent = coordinator.pendingTextInputToken,
           textEvent.id != context.coordinator.lastHandledTextID,
           coordinator.activeWindowID == tab.windowID {
            context.coordinator.lastHandledTextID = textEvent.id
            WebViewPool.shared.injectText(tabID: tab.id, text: textEvent.text)
        }
    }

    public func makeCoordinator() -> BridgeState {
        BridgeState()
    }

    private func attachWebView(into container: UIView) {
        let webView = WebViewPool.shared.webView(for: tab, coordinator: coordinator)
        if webView.superview !== container {
            webView.removeFromSuperview()
            webView.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(webView)
            NSLayoutConstraint.activate([
                webView.topAnchor.constraint(equalTo: container.topAnchor),
                webView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: container.trailingAnchor)
            ])
        }
    }

    public final class BridgeState {
        var lastHandledClickID: UUID?
        var lastHandledScrollID: UUID?
        var lastHandledTextID: UUID?
    }
}
