import Foundation
import WebKit

/// Compila y gestiona reglas nativas `WKContentRuleList` globales y por dominio.
/// Nota: WebKit Content Blocker no soporta disyunciones `|` en `url-filter`; cada patrón va en su propia regla.
@MainActor
public final class AdBlockRuleService {
    public static let shared = AdBlockRuleService()

    private let ruleListIdentifier = "com.externaldesk.adblock.rules.v2"
    private let perSiteRuleIdentifier = "com.externaldesk.adblock.persite.v2"
    private var compiledRuleList: WKContentRuleList?

    private init() {}

    public func compileIfNeeded() async -> WKContentRuleList? {
        if let compiledRuleList {
            return compiledRuleList
        }
        if let existing = try? await WKContentRuleListStore.default().contentRuleList(forIdentifier: ruleListIdentifier) {
            compiledRuleList = existing
            return existing
        }
        if let compiled = try? await WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: ruleListIdentifier,
            encodedContentRuleList: Self.cleanRoomRulesJSON
        ) {
            compiledRuleList = compiled
            return compiled
        }
        return nil
    }

    public func apply(
        enabled: Bool,
        blockedDomains: [String] = [],
        to userContentController: WKUserContentController
    ) async {
        userContentController.removeAllContentRuleLists()
        if enabled, let ruleList = await compileIfNeeded() {
            userContentController.add(ruleList)
        }
        if !blockedDomains.isEmpty,
           let perSiteJSON = Self.buildDomainBlockJSON(domains: blockedDomains),
           let perSiteList = try? await WKContentRuleListStore.default().compileContentRuleList(
               forIdentifier: perSiteRuleIdentifier,
               encodedContentRuleList: perSiteJSON
           ) {
            userContentController.add(perSiteList)
        }
    }

    private static func buildDomainBlockJSON(domains: [String]) -> String? {
        let escaped = domains.map { "*\($0)" }
        guard let domainsData = try? JSONSerialization.data(withJSONObject: escaped),
              let domainsString = String(data: domainsData, encoding: .utf8) else {
            return nil
        }
        return """
        [
          {
            "trigger": { "url-filter": ".*", "if-domain": \(domainsString) },
            "action": { "type": "block" }
          }
        ]
        """
    }

    private static let cleanRoomRulesJSON = """
    [
      {
        "trigger": { "url-filter": ".*", "if-domain": ["*doubleclick.net", "*googlesyndication.com", "*googleadservices.com", "*adservice.google.com"] },
        "action": { "type": "block" }
      },
      {
        "trigger": { "url-filter": ".*", "if-domain": ["*facebook.net", "*scorecardresearch.com", "*taboola.com", "*outbrain.com"] },
        "action": { "type": "block" }
      },
      {
        "trigger": { "url-filter": "/ads/", "resource-type": ["script", "image"] },
        "action": { "type": "block" }
      },
      {
        "trigger": { "url-filter": "/adserver/", "resource-type": ["script", "image"] },
        "action": { "type": "block" }
      },
      {
        "trigger": { "url-filter": "tracking\\\\.js", "resource-type": ["script"] },
        "action": { "type": "block" }
      },
      {
        "trigger": { "url-filter": "analytics\\\\.js", "resource-type": ["script"] },
        "action": { "type": "block" }
      }
    ]
    """
}
