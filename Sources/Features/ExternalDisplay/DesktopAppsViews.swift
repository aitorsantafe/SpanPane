import AVKit
import PDFKit
import QuickLook
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - S10 Smart Search Overlay (⌥Space)

public struct SmartSearchOverlayView: View {
    @Bindable var coordinator: DesktopCoordinator
    @State private var query = ""
    @State private var selectedCategory: SmartSearchCategory = .all
    @FocusState private var searchFocused: Bool

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { coordinator.isSmartSearchVisible = false }

            VStack(spacing: 0) {
                HStack(spacing: DesignTokens.Space.sm) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                    TextField("Buscar apps, archivos, cálculos o web...", text: $query)
                        .font(DesignTokens.Typography.base)
                        .foregroundStyle(DesignTokens.Colors.text)
                        .focused($searchFocused)
                        .onSubmit { triggerTopAction() }
                    Button("⌥Space") { coordinator.isSmartSearchVisible = false }
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
                .padding(DesignTokens.Space.md)
                .background(DesignTokens.Colors.surfaceElevated)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DesignTokens.Space.xs) {
                        ForEach(SmartSearchCategory.allCases) { category in
                            let selected = selectedCategory == category
                            Button(category.rawValue) {
                                selectedCategory = category
                            }
                            .font(DesignTokens.Typography.xs)
                            .foregroundStyle(selected ? DesignTokens.Colors.onAccent : DesignTokens.Colors.textMuted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(selected ? DesignTokens.Colors.accent : DesignTokens.Colors.surface)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, DesignTokens.Space.md)
                    .padding(.vertical, DesignTokens.Space.xs)
                }
                .background(DesignTokens.Colors.surface)

                Divider().overlay(DesignTokens.Colors.border)

                ScrollView {
                    VStack(alignment: .leading, spacing: DesignTokens.Space.xs) {
                        if let eval = SmartEvaluator.evaluate(query),
                           selectedCategory == .all || selectedCategory == eval.category {
                            resultRow(
                                icon: eval.category == .calculator ? "equal.circle.fill" : "arrow.left.arrow.right.circle.fill",
                                title: eval.result,
                                subtitle: eval.category == .calculator ? "Resultado de calculadora" : "Conversión instantánea"
                            ) {
                                UIPasteboard.general.string = eval.result
                                coordinator.isSmartSearchVisible = false
                            }
                        }

                        if !query.isEmpty, selectedCategory == .all || selectedCategory == .web {
                            resultRow(
                                icon: "globe",
                                title: "Buscar \"\(query)\" en \(coordinator.peripheralConfig.searchEngine.rawValue)",
                                subtitle: "Abrir en nueva ventana del navegador"
                            ) {
                                if let url = coordinator.normalizeInputToURL(query) {
                                    coordinator.openBrowserWindow(initialURL: url, title: query)
                                }
                                coordinator.isSmartSearchVisible = false
                            }
                        }

                        if selectedCategory == .all || selectedCategory == .apps {
                            ForEach(matchingApps, id: \.title) { app in
                                resultRow(icon: app.symbol, title: app.title, subtitle: "Aplicación integrada") {
                                    coordinator.openBuiltInApp(app.kind, title: app.title)
                                    coordinator.isSmartSearchVisible = false
                                }
                            }
                        }

                        if selectedCategory == .all || selectedCategory == .files {
                            ForEach(matchingDownloads) { item in
                                resultRow(icon: "doc.fill", title: item.filename, subtitle: item.localRelativePath) {
                                    coordinator.openBuiltInApp(.files, title: "Archivos")
                                    coordinator.isSmartSearchVisible = false
                                }
                            }
                        }

                        if selectedCategory == .all || selectedCategory == .events {
                            ForEach(matchingEvents) { event in
                                resultRow(
                                    icon: "calendar",
                                    title: event.title,
                                    subtitle: event.startDate.formatted(date: .abbreviated, time: .shortened)
                                ) {
                                    coordinator.openBuiltInApp(.calendar)
                                    coordinator.isSmartSearchVisible = false
                                }
                            }
                        }
                    }
                    .padding(DesignTokens.Space.sm)
                }
                .frame(maxHeight: 340)
                .background(DesignTokens.Colors.surface)
            }
            .frame(maxWidth: 560)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                    .stroke(DesignTokens.Colors.borderInput, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
            .padding(DesignTokens.Space.lg)
        }
        .onAppear { searchFocused = true }
    }

    private func resultRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Space.sm) {
                Image(systemName: icon)
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DesignTokens.Typography.smMedium)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Text(subtitle)
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
                Spacer()
            }
            .padding(.horizontal, DesignTokens.Space.sm)
            .padding(.vertical, DesignTokens.Space.xs)
            .background(DesignTokens.Colors.surfaceElevated.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        }
        .buttonStyle(.plain)
    }

    private var matchingApps: [(title: String, symbol: String, kind: WindowKind)] {
        let all: [(String, String, WindowKind)] = [
            ("Navegador Escritorio", "safari.fill", .browser),
            ("Archivos", "folder.fill", .files),
            ("Notas", "note.text", .notes),
            ("Calculadora", "plus.slash.minus", .calculator),
            ("Calendario y Recordatorios", "calendar", .calendar),
            ("Fototeca", "photo.on.rectangle.angled", .photos),
            ("Reproductor Multimedia", "play.circle.fill", .mediaPlayer),
            ("Cajón de Apps", "square.grid.2x2.fill", .appDrawer)
        ]
        guard !query.isEmpty else { return all }
        return all.filter { $0.0.localizedCaseInsensitiveContains(query) }
    }

    private var matchingDownloads: [DownloadItem] {
        guard !query.isEmpty else { return Array(coordinator.downloads.prefix(5)) }
        return coordinator.downloads.filter { $0.filename.localizedCaseInsensitiveContains(query) }
    }

    private var matchingEvents: [CalendarEventSummary] {
        guard !query.isEmpty else { return Array(coordinator.calendarEvents.prefix(4)) }
        return coordinator.calendarEvents.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private func triggerTopAction() {
        if let url = coordinator.normalizeInputToURL(query) {
            coordinator.openBrowserWindow(initialURL: url, title: query)
            coordinator.isSmartSearchVisible = false
        }
    }
}

// MARK: - App Drawer ("Cajón de Apps & Instalador")

private enum AppDrawerTab: String, CaseIterable, Identifiable {
    case installed = "Mis Apps"
    case catalog = "Instalar Suites"
    case nativeSchemes = "Apps iPhone"

    var id: String { rawValue }
}

private struct WebSuitePreset: Identifiable {
    let id = UUID()
    let title: String
    let category: String
    let defaultURL: String
    let symbol: String
    let subtitle: String
}

public struct AppDrawerView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.openURL) private var systemOpenURL

    @State private var activeTab: AppDrawerTab = .installed
    @State private var filterText = ""
    @State private var newAppTitle = ""
    @State private var newAppURL = ""
    @State private var newAppSymbol = "app.badge.fill"
    @State private var pinNewToDock = true
    @State private var selectedPreset: WebSuitePreset?
    @State private var presetURLInput = ""
    @State private var installBanner: String?

    private let symbolOptions = [
        "app.badge.fill", "play.tv.fill", "film.stack.fill", "doc.text.fill",
        "tablecells.fill", "paintbrush.pointed.fill", "gamecontroller.fill", "globe"
    ]

    private let curatedCatalog: [WebSuitePreset] = [
        WebSuitePreset(
            title: "Jellyfin",
            category: "Multimedia",
            defaultURL: "http://jellyfin.local:8096",
            symbol: "play.tv.fill",
            subtitle: "Cine, series y música desde tu servidor"
        ),
        WebSuitePreset(
            title: "Plex",
            category: "Multimedia",
            defaultURL: "https://app.plex.tv",
            symbol: "play.rectangle.on.rectangle.fill",
            subtitle: "Suite multimedia Plex Web a pantalla completa"
        ),
        WebSuitePreset(
            title: "Emby",
            category: "Multimedia",
            defaultURL: "http://emby.local:8096",
            symbol: "film.stack.fill",
            subtitle: "Cliente web Emby para tu biblioteca"
        ),
        WebSuitePreset(
            title: "GenOffice Web",
            category: "Ofimática",
            defaultURL: "https://office.com",
            symbol: "tablecells.fill",
            subtitle: "Documentos, hojas y presentaciones (URL propia)"
        ),
        WebSuitePreset(
            title: "Artcraft Suite",
            category: "Ofimática y Diseño",
            defaultURL: "https://www.photopea.com",
            symbol: "paintbrush.pointed.fill",
            subtitle: "Suite creativa y edición web (configurable)"
        ),
        WebSuitePreset(
            title: "Google Docs",
            category: "Ofimática",
            defaultURL: "https://docs.google.com",
            symbol: "doc.text.fill",
            subtitle: "Documentos, hojas de cálculo y Drive"
        ),
        WebSuitePreset(
            title: "YouTube",
            category: "Multimedia",
            defaultURL: "https://www.youtube.com",
            symbol: "play.rectangle.fill",
            subtitle: "Con bloqueador de anuncios WebKit"
        ),
        WebSuitePreset(
            title: "Twitch",
            category: "Multimedia",
            defaultURL: "https://www.twitch.tv",
            symbol: "sparkles.tv.fill",
            subtitle: "Directos en modo escritorio"
        ),
        WebSuitePreset(
            title: "Xbox Cloud",
            category: "Juego en la nube",
            defaultURL: "https://www.xbox.com/play",
            symbol: "gamecontroller.fill",
            subtitle: "Compatible con mando Bluetooth"
        )
    ]

    private let nativeLaunchPresets: [(title: String, scheme: String, symbol: String, note: String)] = [
        ("Jellyfin (App iOS)", "jellyfin://", "play.tv.fill", "Abre la app nativa de Jellyfin en pantalla completa"),
        ("Plex (App iOS)", "plex://", "play.rectangle.on.rectangle.fill", "Abre Plex nativo instalado en el iPhone"),
        ("Infuse", "infuse://", "film.fill", "Reproductor nativo Infuse"),
        ("YouTube (App iOS)", "youtube://", "play.rectangle.fill", "Abre la app oficial de YouTube"),
        ("Netflix", "nflx://", "tv.fill", "Abre Netflix en pantalla completa"),
        ("GenOffice / Archivos", "shareddocuments://", "folder.fill", "Selector nativo de documentos en iPhone")
    ]

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        VStack(spacing: DesignTokens.Space.sm) {
            HStack(spacing: DesignTokens.Space.sm) {
                HStack(spacing: 4) {
                    ForEach(AppDrawerTab.allCases) { tab in
                        let selected = activeTab == tab
                        Button {
                            activeTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(selected ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(selected ? DesignTokens.Colors.accent : DesignTokens.Colors.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                        .desktopClickTarget(
                            id: "appdrawer-tab-\(tab.rawValue)",
                            zIndex: appDrawerZIndex + 6,
                            registry: coordinator.hitRegistry
                        ) {
                            activeTab = tab
                        }
                    }
                }

                TextField("Filtrar...", text: $filterText)
                    .font(DesignTokens.Typography.sm)
                    .padding(7)
                    .background(DesignTokens.Colors.bg)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            }

            if let installBanner {
                Text(installBanner)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity)
                    .background(DesignTokens.Colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            switch activeTab {
            case .installed:
                installedAppsGrid
            case .catalog:
                installerCatalogView
            case .nativeSchemes:
                nativeIPhoneAppsView
            }
        }
        .padding(DesignTokens.Space.md)
        .background(DesignTokens.Colors.bg)
    }

    private var installedAppsGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 14)], spacing: 14) {
                ForEach(filteredBuiltInApps, id: \.title) { item in
                    appTile(title: item.title, symbol: item.symbol, badge: nil) {
                        if item.kind == .browser {
                            coordinator.openBrowserWindow()
                        } else {
                            coordinator.openBuiltInApp(item.kind, title: item.title)
                        }
                    }
                }

                ForEach(filteredWebApps) { webApp in
                    appTile(
                        title: webApp.title,
                        symbol: webApp.symbolName,
                        badge: webApp.pinnedToDock ? "Dock" : nil
                    ) {
                        launchURLOrScheme(webApp.url, title: webApp.title)
                    }
                    .contextMenu {
                        Button(webApp.pinnedToDock ? "Quitar del Dock" : "Fijar en el Dock") {
                            coordinator.togglePinToDock(bookmarkID: webApp.id)
                        }
                        Button("Desinstalar app", role: .destructive) {
                            coordinator.removeBookmark(id: webApp.id)
                        }
                    }
                }
            }
            .padding(.vertical, DesignTokens.Space.xs)
        }
    }

    private var installerCatalogView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Space.md) {
                VStack(alignment: .leading, spacing: DesignTokens.Space.xs) {
                    Text("Instalar cualquier Web App o servidor propio")
                        .font(DesignTokens.Typography.smMedium)
                        .foregroundStyle(DesignTokens.Colors.text)

                    HStack(spacing: DesignTokens.Space.xs) {
                        TextField("Nombre (ej. Mi Jellyfin, GenOffice)", text: $newAppTitle)
                            .padding(7)
                            .background(DesignTokens.Colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        TextField("URL o IP (ej. 192.168.1.50:8096)", text: $newAppURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(7)
                            .background(DesignTokens.Colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        Picker("Icono", selection: $newAppSymbol) {
                            ForEach(symbolOptions, id: \.self) { sym in
                                Image(systemName: sym).tag(sym)
                            }
                        }
                        .frame(width: 64)
                    }

                    HStack {
                        Toggle("Fijar en el Dock", isOn: $pinNewToDock)
                            .font(DesignTokens.Typography.xs)
                        Spacer()
                        PrimaryCTA("Instalar app", systemImage: "plus.app.fill", size: .sm, fullWidth: false) {
                            if let url = coordinator.normalizeAppURLOrScheme(newAppURL) {
                                let finalTitle = newAppTitle.isEmpty ? (url.host ?? "Web App") : newAppTitle
                                coordinator.addSiteToDock(title: finalTitle, url: url, symbolName: newAppSymbol, pinToDock: pinNewToDock)
                                showFeedback("Instalada '\(finalTitle)' en Mis Apps")
                                newAppTitle = ""
                                newAppURL = ""
                            }
                        }
                    }
                }
                .padding(DesignTokens.Space.sm)
                .background(DesignTokens.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))

                if let selectedPreset {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Configurar dirección de \(selectedPreset.title)")
                            .font(DesignTokens.Typography.smMedium)
                        HStack {
                            TextField("URL del servidor o web", text: $presetURLInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(7)
                                .background(DesignTokens.Colors.bg)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            PrimaryCTA("Confirmar", size: .sm, fullWidth: false) {
                                if let url = coordinator.normalizeAppURLOrScheme(presetURLInput) {
                                    coordinator.addSiteToDock(title: selectedPreset.title, url: url, symbolName: selectedPreset.symbol, pinToDock: true)
                                    showFeedback("\(selectedPreset.title) instalada y fijada en el Dock")
                                    self.selectedPreset = nil
                                }
                            }
                            Button("Cancelar") { self.selectedPreset = nil }
                                .font(DesignTokens.Typography.xs)
                        }
                    }
                    .padding(DesignTokens.Space.sm)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                }

                Text("Suites Multimedia y Ofimática listas en 1 toque")
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.textMuted)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                    ForEach(filteredPresets) { preset in
                        HStack(spacing: DesignTokens.Space.sm) {
                            Image(systemName: preset.symbol)
                                .font(.system(size: 22))
                                .foregroundStyle(DesignTokens.Colors.accent)
                                .frame(width: 40, height: 40)
                                .background(DesignTokens.Colors.bg)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.title)
                                    .font(DesignTokens.Typography.smMedium)
                                    .foregroundStyle(DesignTokens.Colors.text)
                                Text(preset.subtitle)
                                    .font(DesignTokens.Typography.xs)
                                    .foregroundStyle(DesignTokens.Colors.textMuted)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button("Instalar") {
                                selectedPreset = preset
                                presetURLInput = preset.defaultURL
                            }
                            .font(DesignTokens.Typography.xs)
                            .foregroundStyle(DesignTokens.Colors.onAccent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(DesignTokens.Colors.accent)
                            .clipShape(Capsule())
                            .desktopClickTarget(
                                id: "appdrawer-preset-\(preset.id)",
                                zIndex: appDrawerZIndex + 5,
                                registry: coordinator.hitRegistry
                            ) {
                                selectedPreset = preset
                                presetURLInput = preset.defaultURL
                            }
                        }
                        .padding(10)
                        .background(DesignTokens.Colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                    }
                }
            }
        }
    }

    private var nativeIPhoneAppsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
                Text("Lanzador de apps instaladas en tu iPhone (Pantalla completa)")
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)

                Text("Por seguridad del sandbox de iOS ninguna app puede incrustar otra app nativa dentro de una ventana flotante. Desde aquí puedes abrir directamente tus apps instaladas en el iPhone a pantalla completa o usar su versión web (Jellyfin, Plex, Office) dentro del escritorio de SpanPane.")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                    ForEach(nativeLaunchPresets, id: \.title) { item in
                        Button {
                            if let url = URL(string: item.scheme) {
                                systemOpenURL(url)
                            }
                        } label: {
                            HStack(spacing: DesignTokens.Space.sm) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 20))
                                    .foregroundStyle(DesignTokens.Colors.accent)
                                    .frame(width: 36, height: 36)
                                    .background(DesignTokens.Colors.bg)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(DesignTokens.Typography.smMedium)
                                        .foregroundStyle(DesignTokens.Colors.text)
                                    Text(item.note)
                                        .font(DesignTokens.Typography.xs)
                                        .foregroundStyle(DesignTokens.Colors.textMuted)
                                        .lineLimit(2)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .background(DesignTokens.Colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                        }
                        .buttonStyle(.plain)
                        .desktopClickTarget(
                            id: "appdrawer-native-\(item.title)",
                            zIndex: appDrawerZIndex + 5,
                            registry: coordinator.hitRegistry
                        ) {
                            if let url = URL(string: item.scheme) {
                                systemOpenURL(url)
                            }
                        }
                    }
                }
            }
        }
    }

    private var appDrawerZIndex: Double {
        Double(coordinator.windows.first(where: { $0.kind == .appDrawer && !$0.isMinimized })?.zIndex ?? 50) * 10
    }

    private func appTile(title: String, symbol: String, badge: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: symbol)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.accent)
                        .frame(width: 56, height: 56)
                        .background(DesignTokens.Colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    if let badge {
                        Text(badge)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onAccent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(DesignTokens.Colors.accent)
                            .clipShape(Capsule())
                            .offset(x: 6, y: -4)
                    }
                }
                Text(title)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .desktopClickTarget(
            id: "appdrawer-tile-\(title)",
            zIndex: appDrawerZIndex + 5,
            registry: coordinator.hitRegistry,
            action: action
        )
    }

    private func launchURLOrScheme(_ url: URL, title: String) {
        if let scheme = url.scheme?.lowercased(), scheme != "http" && scheme != "https" {
            systemOpenURL(url)
        } else {
            coordinator.openBrowserWindow(initialURL: url, title: title)
        }
    }

    private func showFeedback(_ text: String) {
        installBanner = text
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if installBanner == text {
                installBanner = nil
            }
        }
    }

    private var filteredBuiltInApps: [(title: String, symbol: String, kind: WindowKind)] {
        let items: [(String, String, WindowKind)] = [
            ("Navegador", "safari.fill", .browser),
            ("Archivos", "folder.fill", .files),
            ("Visor PDF", "doc.richtext.fill", .pdfViewer),
            ("Suite Office", "tablecells.fill", .officeViewer),
            ("Notas", "note.text", .notes),
            ("Calculadora", "plus.slash.minus", .calculator),
            ("Calendario", "calendar", .calendar),
            ("Fototeca y Editor", "photo.on.rectangle.angled", .photos),
            ("Multimedia", "play.circle.fill", .mediaPlayer)
        ]
        guard !filterText.isEmpty else { return items }
        return items.filter { $0.0.localizedCaseInsensitiveContains(filterText) }
    }

    private var filteredWebApps: [Bookmark] {
        guard !filterText.isEmpty else { return coordinator.bookmarks }
        return coordinator.bookmarks.filter { $0.title.localizedCaseInsensitiveContains(filterText) }
    }

    private var filteredPresets: [WebSuitePreset] {
        guard !filterText.isEmpty else { return curatedCatalog }
        return curatedCatalog.filter {
            $0.title.localizedCaseInsensitiveContains(filterText) || $0.category.localizedCaseInsensitiveContains(filterText)
        }
    }
}

// MARK: - S11 Files Explorer, PDFKit Viewer & QuickLook Office Viewer

public struct FilesWindowView: View {
    @Bindable var coordinator: DesktopCoordinator
    @State private var selectedSection: FileSidebarSection = .downloads
    @State private var entries: [URL] = []
    @State private var isGridView = true
    @State private var newFolderName = ""
    @State private var showNewFolder = false

    enum FileSidebarSection: String, CaseIterable, Identifiable {
        case appFiles = "Archivos App"
        case downloads = "Descargas"
        case images = "Imágenes"
        case desktop = "Escritorio"

        var id: String { rawValue }

        var folderName: String {
            switch self {
            case .appFiles: ""
            case .downloads: "Downloads"
            case .images: "Images"
            case .desktop: "Desktop"
            }
        }
    }

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("UBICACIONES")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                    .padding(.bottom, 4)

                ForEach(FileSidebarSection.allCases) { section in
                    Button {
                        selectedSection = section
                        refreshEntries()
                    } label: {
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(DesignTokens.Colors.accent)
                            Text(section.rawValue)
                                .font(DesignTokens.Typography.sm)
                                .foregroundStyle(DesignTokens.Colors.text)
                            Spacer()
                        }
                        .padding(8)
                        .background(selectedSection == section ? DesignTokens.Colors.surfaceElevated : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(DesignTokens.Space.sm)
            .frame(width: 170)
            .background(DesignTokens.Colors.surface)

            Divider().overlay(DesignTokens.Colors.border)

            VStack(spacing: 0) {
                HStack {
                    Text(selectedSection.rawValue)
                        .font(DesignTokens.Typography.baseSemibold)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Spacer()
                    Button { showNewFolder.toggle() } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    Button { isGridView.toggle() } label: {
                        Image(systemName: isGridView ? "list.bullet" : "square.grid.2x2")
                    }
                    Button { refreshEntries() } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .foregroundStyle(DesignTokens.Colors.text)
                .padding(DesignTokens.Space.sm)
                .background(DesignTokens.Colors.surfaceElevated)

                if showNewFolder {
                    HStack {
                        TextField("Nombre de carpeta", text: $newFolderName)
                            .padding(6)
                            .background(DesignTokens.Colors.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        PrimaryCTA("Crear", size: .sm, fullWidth: false) {
                            createFolder()
                        }
                    }
                    .padding(DesignTokens.Space.sm)
                }

                if entries.isEmpty {
                    ContentUnavailableView("Carpeta vacía", systemImage: "folder")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: isGridView ? 110 : 320), spacing: 12)], spacing: 12) {
                            ForEach(entries, id: \.path) { url in
                                Button {
                                    openFile(url)
                                } label: {
                                    fileCell(for: url)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(DesignTokens.Space.md)
                    }
                }
            }
            .background(DesignTokens.Colors.bg)
        }
        .onAppear { refreshEntries() }
    }

    private func fileCell(for url: URL) -> some View {
        let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        let icon: String
        if isDir {
            icon = "folder.fill"
        } else {
            switch url.pathExtension.lowercased() {
            case "pdf": icon = "doc.richtext.fill"
            case "docx", "xlsx", "pptx": icon = "tablecells.fill"
            case "mp4", "mov": icon = "film.fill"
            case "png", "jpg", "jpeg": icon = "photo.fill"
            default: icon = "doc.fill"
            }
        }
        return VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(isDir ? DesignTokens.Colors.accent : DesignTokens.Colors.text)
            Text(url.lastPathComponent)
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.text)
                .lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    private var currentDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        if selectedSection.folderName.isEmpty { return docs }
        let dir = docs.appendingPathComponent(selectedSection.folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func refreshEntries() {
        let items = (try? FileManager.default.contentsOfDirectory(at: currentDirectory, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        entries = items.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func createFolder() {
        let trimmed = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let target = currentDirectory.appendingPathComponent(trimmed, isDirectory: true)
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        newFolderName = ""
        showNewFolder = false
        refreshEntries()
    }

    private func openFile(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        if ext == "pdf" {
            coordinator.openBuiltInApp(.pdfViewer, title: url.lastPathComponent, fileURL: url)
        } else if ["docx", "xlsx", "pptx", "csv", "txt"].contains(ext) {
            coordinator.openBuiltInApp(.officeViewer, title: url.lastPathComponent, fileURL: url)
        } else if ["mp4", "mov", "mp3", "m4a", "png", "jpg", "jpeg"].contains(ext) {
            coordinator.openBuiltInApp(.mediaPlayer, title: url.lastPathComponent, fileURL: url)
        }
    }
}

public struct PDFViewerWindowView: View {
    let fileURL: URL?
    @State private var annotationNote = ""
    @State private var showNoteBar = false

    public init(fileURL: URL?) {
        self.fileURL = fileURL
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(fileURL?.lastPathComponent ?? "Documento PDF")
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)
                Spacer()
                Button { showNoteBar.toggle() } label: {
                    Label("Anotar", systemImage: "pencil.tip.crop.circle")
                        .font(DesignTokens.Typography.xs)
                }
            }
            .padding(DesignTokens.Space.sm)
            .background(DesignTokens.Colors.surfaceElevated)

            if showNoteBar {
                HStack {
                    TextField("Texto de anotación rápida...", text: $annotationNote)
                        .padding(6)
                        .background(DesignTokens.Colors.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    Button("Añadir a pág. 1") {
                        addQuickAnnotation()
                    }
                    .font(DesignTokens.Typography.xs)
                }
                .padding(DesignTokens.Space.sm)
                .background(DesignTokens.Colors.surface)
            }

            if let fileURL, FileManager.default.fileExists(atPath: fileURL.path) {
                PDFKitRepresentable(url: fileURL)
            } else {
                ContentUnavailableView(
                    "Selecciona un PDF desde Archivos",
                    systemImage: "doc.richtext",
                    description: Text("Soporta zoom, desplazamiento y anotaciones locales con PDFKit.")
                )
            }
        }
        .background(DesignTokens.Colors.bg)
    }

    private func addQuickAnnotation() {
        guard let fileURL,
              !annotationNote.isEmpty,
              let doc = PDFDocument(url: fileURL),
              let page = doc.page(at: 0) else { return }
        let note = PDFAnnotation(bounds: CGRect(x: 40, y: 680, width: 220, height: 48), forType: .freeText, withProperties: nil)
        note.contents = annotationNote
        note.color = .systemYellow.withAlphaComponent(0.35)
        page.addAnnotation(note)
        doc.write(to: fileURL)
        annotationNote = ""
    }
}

private struct PDFKitRepresentable: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }
}

public struct OfficeViewerWindowView: View {
    @State private var activeURL: URL?
    @State private var showFileImporter = false
    @State private var editableText = ""
    @State private var isEditingPlainDocument = false
    @State private var statusMessage: String?

    public init(fileURL: URL?) {
        _activeURL = State(initialValue: fileURL)
    }

    private var isEditableTextFormat: Bool {
        guard let ext = activeURL?.pathExtension.lowercased() else { return false }
        return ["txt", "md", "csv", "json", "rtf"].contains(ext)
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DesignTokens.Space.xs) {
                Text(activeURL?.lastPathComponent ?? "Suite Office (GenOffice / Artcraft / QuickLook)")
                    .font(DesignTokens.Typography.smMedium)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .lineLimit(1)
                Spacer()
                Button {
                    createBlankDocument(ext: "txt")
                } label: {
                    Label("Nuevo doc", systemImage: "doc.badge.plus")
                        .font(DesignTokens.Typography.xs)
                }
                Button {
                    createBlankDocument(ext: "csv")
                } label: {
                    Label("Nueva tabla", systemImage: "tablecells.badge.ellipsis")
                        .font(DesignTokens.Typography.xs)
                }
                Button {
                    showFileImporter = true
                } label: {
                    Label("Abrir desde Archivos", systemImage: "folder.badge.plus")
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.accent)
                }
            }
            .foregroundStyle(DesignTokens.Colors.text)
            .padding(DesignTokens.Space.sm)
            .background(DesignTokens.Colors.surfaceElevated)

            if let statusMessage {
                Text(statusMessage)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity)
                    .background(DesignTokens.Colors.accent)
            }

            if let url = activeURL, FileManager.default.fileExists(atPath: url.path) {
                if isEditableTextFormat && isEditingPlainDocument {
                    VStack(spacing: 0) {
                        HStack {
                            Text("Editor rápido (\(url.pathExtension.uppercased()))")
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(DesignTokens.Colors.textMuted)
                            Spacer()
                            Button("Vista previa QuickLook") {
                                isEditingPlainDocument = false
                            }
                            .font(DesignTokens.Typography.xs)
                            PrimaryCTA("Guardar cambios", size: .sm, fullWidth: false) {
                                saveEditableText()
                            }
                        }
                        .padding(DesignTokens.Space.sm)
                        .background(DesignTokens.Colors.surface)

                        TextEditor(text: $editableText)
                            .scrollContentBackground(.hidden)
                            .font(DesignTokens.Typography.monoSm)
                            .foregroundStyle(DesignTokens.Colors.text)
                            .padding(DesignTokens.Space.sm)
                            .background(DesignTokens.Colors.bg)
                    }
                } else {
                    ZStack(alignment: .bottomTrailing) {
                        QuickLookRepresentable(url: url)
                        if isEditableTextFormat {
                            PrimaryCTA("Editar documento", systemImage: "pencil", size: .sm, fullWidth: false) {
                                loadEditableText(from: url)
                                isEditingPlainDocument = true
                            }
                            .padding(DesignTokens.Space.md)
                        }
                    }
                }
            } else {
                ContentUnavailableView(
                    "Suite Office y Documentos",
                    systemImage: "tablecells",
                    description: Text("Abre documentos de Word, Excel, PowerPoint, OpenDocument, GenOffice o Artcraft desde Archivos de iOS, o crea un documento/hoja CSV nuevo aquí.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DesignTokens.Colors.bg)
            }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let picked = urls.first {
                importOfficeFile(picked)
            }
        }
    }

    private func importOfficeFile(_ picked: URL) {
        let accessed = picked.startAccessingSecurityScopedResource()
        defer {
            if accessed { picked.stopAccessingSecurityScopedResource() }
        }
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Office", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let target = dir.appendingPathComponent(picked.lastPathComponent)
        try? FileManager.default.removeItem(at: target)
        do {
            try FileManager.default.copyItem(at: picked, to: target)
            activeURL = target
            if isEditableTextFormat {
                loadEditableText(from: target)
            }
            statusMessage = "Abierto: \(picked.lastPathComponent)"
        } catch {
            statusMessage = "No se pudo importar: \(error.localizedDescription)"
        }
    }

    private func createBlankDocument(ext: String) {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Office", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "Documento_\(Int(Date().timeIntervalSince1970)).\(ext)"
        let target = dir.appendingPathComponent(name)
        let initial = ext == "csv"
            ? "Columna A,Columna B,Total\nElemento 1,10,10\nElemento 2,20,30\n"
            : "# Nuevo documento SpanPane\n\nEscribe aquí tus notas o borrador.\n"
        try? initial.data(using: .utf8)?.write(to: target, options: .atomic)
        activeURL = target
        editableText = initial
        isEditingPlainDocument = true
        statusMessage = "Creado \(name) en Archivos > Office"
    }

    private func loadEditableText(from url: URL) {
        editableText = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    private func saveEditableText() {
        guard let url = activeURL else { return }
        try? editableText.data(using: .utf8)?.write(to: url, options: .atomic)
        statusMessage = "Guardado en \(url.lastPathComponent)"
    }
}

private struct QuickLookRepresentable: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {
        context.coordinator.url = url
        uiViewController.reloadData()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}

// MARK: - S12 Notes, Calculator, Calendar, Photos & Media Player

public struct NotesWindowView: View {
    @Bindable var coordinator: DesktopCoordinator
    @State private var selectedNoteID: UUID?

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    private var selectedNoteIndex: Int? {
        guard let id = selectedNoteID ?? coordinator.notes.first?.id else { return nil }
        return coordinator.notes.firstIndex(where: { $0.id == id })
    }

    public var body: some View {
        HStack(spacing: 0) {
            VStack {
                HStack {
                    Text("Notas")
                        .font(DesignTokens.Typography.baseSemibold)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Spacer()
                    Button {
                        coordinator.addNote()
                        selectedNoteID = coordinator.notes.first?.id
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .foregroundStyle(DesignTokens.Colors.accent)
                    }
                }
                .padding(DesignTokens.Space.sm)

                List(coordinator.notes, selection: $selectedNoteID) { note in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.title.isEmpty ? "Sin título" : note.title)
                            .font(DesignTokens.Typography.smMedium)
                            .foregroundStyle(DesignTokens.Colors.text)
                        Text(note.updatedAt, style: .time)
                            .font(DesignTokens.Typography.xs)
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    .listRowBackground(DesignTokens.Colors.surface)
                    .tag(note.id)
                }
                .listStyle(.plain)
            }
            .frame(width: 200)
            .background(DesignTokens.Colors.surface)

            Divider().overlay(DesignTokens.Colors.border)

            if let idx = selectedNoteIndex {
                let note = coordinator.notes[idx]
                VStack(spacing: DesignTokens.Space.xs) {
                    TextField("Título", text: Binding(
                        get: { note.title },
                        set: { var copy = note; copy.title = $0; coordinator.updateNote(copy) }
                    ))
                    .font(DesignTokens.Typography.lg)
                    .foregroundStyle(DesignTokens.Colors.text)

                    TextEditor(text: Binding(
                        get: { note.body },
                        set: { var copy = note; copy.body = $0; coordinator.updateNote(copy) }
                    ))
                    .scrollContentBackground(.hidden)
                    .font(DesignTokens.Typography.base)
                    .foregroundStyle(DesignTokens.Colors.text)
                }
                .padding(DesignTokens.Space.md)
                .background(DesignTokens.Colors.bg)
            } else {
                ContentUnavailableView("Crea una nota", systemImage: "note.text")
            }
        }
    }
}

public struct CalculatorWindowView: View {
    @State private var display = "0"
    @State private var storedValue: Double?
    @State private var pendingOperator: String?
    @State private var resetNext = false

    private let rows: [[String]] = [
        ["AC", "±", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "−"],
        ["1", "2", "3", "+"],
        ["0", ".", "="]
    ]

    public init() {}

    public var body: some View {
        VStack(spacing: DesignTokens.Space.xs) {
            HStack {
                Spacer()
                Text(display)
                    .font(.system(size: 38, weight: .light, design: .rounded))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.horizontal, DesignTokens.Space.md)
            .padding(.vertical, DesignTokens.Space.sm)

            ForEach(rows, id: \.self) { row in
                HStack(spacing: DesignTokens.Space.xs) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            press(key)
                        } label: {
                            Text(key)
                                .font(DesignTokens.Typography.lg)
                                .foregroundStyle(foreground(for: key))
                                .frame(maxWidth: key == "0" ? .infinity : .infinity, maxHeight: .infinity)
                                .background(background(for: key))
                                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(DesignTokens.Space.sm)
        .background(DesignTokens.Colors.bg)
    }

    private func press(_ key: String) {
        switch key {
        case "AC":
            display = "0"; storedValue = nil; pendingOperator = nil; resetNext = false
        case "±":
            if let v = Double(display) { display = format(-v) }
        case "%":
            if let v = Double(display) { display = format(v / 100) }
        case "+", "−", "×", "÷":
            computePending()
            storedValue = Double(display)
            pendingOperator = key
            resetNext = true
        case "=":
            computePending()
            pendingOperator = nil
            resetNext = true
        case ".":
            if resetNext { display = "0."; resetNext = false }
            else if !display.contains(".") { display += "." }
        default:
            if resetNext || display == "0" { display = key; resetNext = false }
            else { display += key }
        }
    }

    private func computePending() {
        guard let lhs = storedValue, let rhs = Double(display), let op = pendingOperator else { return }
        let res: Double
        switch op {
        case "+": res = lhs + rhs
        case "−": res = lhs - rhs
        case "×": res = lhs * rhs
        case "÷": res = rhs == 0 ? 0 : lhs / rhs
        default: res = rhs
        }
        display = format(res)
        storedValue = res
    }

    private func format(_ val: Double) -> String {
        val.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", val) : String(format: "%g", val)
    }

    private func background(for key: String) -> Color {
        if ["÷", "×", "−", "+", "="].contains(key) { return DesignTokens.Colors.accent }
        if ["AC", "±", "%"].contains(key) { return DesignTokens.Colors.surfaceElevated }
        return DesignTokens.Colors.surface
    }

    private func foreground(for key: String) -> Color {
        ["÷", "×", "−", "+", "="].contains(key) ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text
    }
}

public struct CalendarRemindersWindowView: View {
    @Bindable var coordinator: DesktopCoordinator

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
                HStack {
                    Text("Próximos eventos")
                        .font(DesignTokens.Typography.baseSemibold)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Spacer()
                    Button("Sincronizar") {
                        Task { await coordinator.refreshCalendarAndReminders() }
                    }
                    .font(DesignTokens.Typography.xs)
                }

                if coordinator.calendarEvents.isEmpty {
                    Text("Pulsa Sincronizar para leer tu calendario de iOS.")
                        .font(DesignTokens.Typography.sm)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                } else {
                    List(coordinator.calendarEvents) { ev in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ev.title).font(DesignTokens.Typography.smMedium)
                            Text(ev.startDate.formatted(date: .abbreviated, time: .shortened))
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(DesignTokens.Colors.textMuted)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .padding(DesignTokens.Space.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().overlay(DesignTokens.Colors.border)

            VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
                Text("Recordatorios")
                    .font(DesignTokens.Typography.baseSemibold)
                    .foregroundStyle(DesignTokens.Colors.text)

                if coordinator.reminders.isEmpty {
                    Text("Sin recordatorios cargados.")
                        .font(DesignTokens.Typography.sm)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                } else {
                    List(coordinator.reminders) { rem in
                        HStack {
                            Image(systemName: rem.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(rem.isCompleted ? DesignTokens.Colors.success : DesignTokens.Colors.textMuted)
                            Text(rem.title).font(DesignTokens.Typography.sm)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .padding(DesignTokens.Space.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(DesignTokens.Colors.bg)
        .task {
            if coordinator.calendarEvents.isEmpty && coordinator.reminders.isEmpty {
                await coordinator.refreshCalendarAndReminders()
            }
        }
    }
}

// Fototeca y Suite de Edición ahora implementadas en PhotoEditorWindowView.swift

public struct MediaPlayerWindowView: View {
    let fileURL: URL?

    public init(fileURL: URL?) {
        self.fileURL = fileURL
    }

    public var body: some View {
        if let fileURL {
            if ["png", "jpg", "jpeg"].contains(fileURL.pathExtension.lowercased()),
               let img = UIImage(contentsOfFile: fileURL.path) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)
            } else {
                VideoPlayer(player: AVPlayer(url: fileURL))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            ContentUnavailableView("Reproductor Multimedia", systemImage: "play.circle", description: Text("Abre un vídeo, audio o imagen desde Archivos."))
                .background(DesignTokens.Colors.bg)
        }
    }
}
