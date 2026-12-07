import EventKit
import Foundation
import Security

// MARK: - EventKit Calendar & Reminders Integration

@MainActor
public final class EventKitService {
    private let store = EKEventStore()

    public init() {}

    public func requestCalendarAndReminders() async -> (events: [CalendarEventSummary], reminders: [ReminderItemSummary]) {
        let calGranted = (try? await store.requestFullAccessToEvents()) ?? false
        let remGranted = (try? await store.requestFullAccessToReminders()) ?? false

        var events: [CalendarEventSummary] = []
        if calGranted {
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 14, to: start) ?? start
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
            events = store.events(matching: predicate).prefix(30).map { ev in
                CalendarEventSummary(
                    id: ev.eventIdentifier ?? UUID().uuidString,
                    title: ev.title ?? "Evento sin título",
                    startDate: ev.startDate,
                    endDate: ev.endDate,
                    calendarTitle: ev.calendar.title
                )
            }
        }

        var reminders: [ReminderItemSummary] = []
        if remGranted {
            reminders = await fetchReminders()
        }

        return (events, reminders)
    }

    private func fetchReminders() async -> [ReminderItemSummary] {
        await withCheckedContinuation { continuation in
            let predicate = store.predicateForReminders(in: nil)
            store.fetchReminders(matching: predicate) { ekReminders in
                let items = (ekReminders ?? []).prefix(30).map { rem in
                    ReminderItemSummary(
                        id: rem.calendarItemIdentifier,
                        title: rem.title ?? "Recordatorio",
                        dueDate: rem.dueDateComponents?.date,
                        isCompleted: rem.isCompleted
                    )
                }
                continuation.resume(returning: items)
            }
        }
    }
}

// MARK: - Secure Enclave / Keychain Vault & Importer

public actor KeychainVaultService {
    private let serviceName = "com.externaldesk.browser.vault"
    private let accountName = "saved_credentials_json"

    public init() {}

    public func loadCredentials() -> [SavedCredential] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountName,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let decoded = try? JSONDecoder().decode([SavedCredential].self, from: data) else {
            return []
        }
        return decoded
    }

    public func saveCredentials(_ credentials: [SavedCredential]) {
        guard let data = try? JSONEncoder().encode(credentials) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountName
        ]
        SecItemDelete(query as CFDictionary)

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }
}

public enum BrowserImporterService {
    /// Importa marcadores desde HTML estándar de Safari, Chrome, Brave, Firefox o Edge.
    public static func parseNetscapeBookmarksHTML(_ html: String) -> [Bookmark] {
        let pattern = #"<A[^>]+HREF=\"([^\"]+)\"[^>]*>([^<]+)</A>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }
        let range = NSRange(html.startIndex..., in: html)
        return regex.matches(in: html, range: range).enumerated().compactMap { idx, match in
            guard let urlRange = Range(match.range(at: 1), in: html),
                  let titleRange = Range(match.range(at: 2), in: html),
                  let url = URL(string: String(html[urlRange])) else { return nil }
            let title = String(html[titleRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            return Bookmark(
                title: title.isEmpty ? (url.host ?? "Marcador") : title,
                url: url,
                symbolName: "bookmark.fill",
                showInBookmarksBar: true,
                pinnedToDock: false,
                sortOrder: 100 + idx
            )
        }
    }

    /// Importa contraseñas desde CSV estándar (`name,url,username,password` o `url,username,password`).
    public static func parsePasswordsCSV(_ csv: String) -> [SavedCredential] {
        let lines = csv.components(separatedBy: .newlines).dropFirst()
        return lines.compactMap { line in
            let cols = line.split(separator: ",", omittingEmptySubsequences: false).map {
                $0.trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
            }
            guard cols.count >= 3 else { return nil }
            let urlCol = cols.count >= 4 ? cols[1] : cols[0]
            let userCol = cols.count >= 4 ? cols[2] : cols[1]
            let passCol = cols.count >= 4 ? cols[3] : cols[2]
            guard !urlCol.isEmpty, !passCol.isEmpty else { return nil }
            let host = URL(string: urlCol)?.host ?? urlCol
            return SavedCredential(host: host, username: userCol, password: passCol)
        }
    }
}

// MARK: - iCloud Key-Value Sync

@MainActor
public final class ICloudSyncService {
    private let bookmarksKey = "icloud_bookmarks_v1"
    private let configKey = "icloud_peripheral_config_v1"

    public init() {}

    private var isICloudAvailable: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }

    public func push(bookmarks: [Bookmark], config: PeripheralConfig) {
        guard config.iCloudSyncEnabled, isICloudAvailable else { return }
        let store = NSUbiquitousKeyValueStore.default
        if let bData = try? JSONEncoder().encode(bookmarks) {
            store.set(bData, forKey: bookmarksKey)
        }
        if let cData = try? JSONEncoder().encode(config) {
            store.set(cData, forKey: configKey)
        }
        store.synchronize()
    }

    public func pullIfAvailable() -> (bookmarks: [Bookmark]?, config: PeripheralConfig?) {
        guard isICloudAvailable else { return (nil, nil) }
        let store = NSUbiquitousKeyValueStore.default
        store.synchronize()
        let bData = store.data(forKey: bookmarksKey)
        let cData = store.data(forKey: configKey)
        let bookmarks = bData.flatMap { try? JSONDecoder().decode([Bookmark].self, from: $0) }
        let config = cData.flatMap { try? JSONDecoder().decode(PeripheralConfig.self, from: $0) }
        return (bookmarks, config)
    }
}

// MARK: - Smart Calculator & Unit Conversions

public enum SmartEvaluator {
    public static func evaluate(_ rawQuery: String) -> (result: String, category: SmartSearchCategory)? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }

        // Conversión rápida de unidades comunes (ej. "100 usd a eur", "5 km a m", "30 c a f")
        let parts = trimmed.split(separator: " ").map(String.init)
        if parts.count == 4, (parts[2] == "a" || parts[2] == "to" || parts[2] == "en"),
           let value = Double(parts[0]) {
            if let converted = convert(value: value, from: parts[1], to: parts[3]) {
                return (converted, .conversions)
            }
        }

        // Expresión matemática segura (solo dígitos, operadores básicos, puntos y paréntesis)
        let allowed = CharacterSet(charactersIn: "0123456789+-*/(). ")
        if trimmed.rangeOfCharacter(from: allowed.inverted) == nil,
           trimmed.contains(where: { "+-*/".contains($0) }) {
            let expr = NSExpression(format: trimmed)
            if let number = expr.expressionValue(with: nil, context: nil) as? NSNumber {
                return (String(format: "%g", number.doubleValue), .calculator)
            }
        }
        return nil
    }

    private static func convert(value: Double, from: String, to: String) -> String? {
        switch (from, to) {
        case ("km", "m"): return "\(String(format: "%g", value * 1000)) m"
        case ("m", "km"): return "\(String(format: "%g", value / 1000)) km"
        case ("km", "mi"): return "\(String(format: "%.2f", value * 0.621371)) mi"
        case ("mi", "km"): return "\(String(format: "%.2f", value * 1.60934)) km"
        case ("c", "f"): return "\(String(format: "%.1f", value * 9 / 5 + 32)) °F"
        case ("f", "c"): return "\(String(format: "%.1f", (value - 32) * 5 / 9)) °C"
        case ("kg", "lb"): return "\(String(format: "%.2f", value * 2.20462)) lb"
        case ("lb", "kg"): return "\(String(format: "%.2f", value / 2.20462)) kg"
        case ("gb", "mb"): return "\(String(format: "%g", value * 1024)) MB"
        case ("mb", "gb"): return "\(String(format: "%.2f", value / 1024)) GB"
        default: return nil
        }
    }
}
