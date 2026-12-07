import PhotosUI
import SwiftUI

/// S04 — Ajustes completos de apariencia, pantalla, navegación, periféricos, importación, Keychain e iCloud.
public struct SettingsView: View {
    @Bindable var coordinator: DesktopCoordinator

    @State private var showImportSheet = false
    @State private var showVaultSheet = false
    @State private var selectedWallpaperPhoto: PhotosPickerItem?

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        Form {
            Section("Apariencia y pantalla externa") {
                Picker("Modo de pantalla externa", selection: $coordinator.displayOutputMode) {
                    ForEach(ExternalDisplayOutputMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }

                Picker("Fondo de escritorio", selection: $coordinator.displayProfile.wallpaper) {
                    ForEach(DesktopWallpaper.allCases) { wp in
                        Text(wp.title).tag(wp)
                    }
                }

                PhotosPicker(
                    selection: $selectedWallpaperPhoto,
                    matching: .images
                ) {
                    HStack {
                        Label("Elegir foto de fondo desde Fototeca", systemImage: "photo.fill")
                        Spacer()
                        if coordinator.customWallpaperData != nil {
                            Text("Cargada")
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(DesignTokens.Colors.success)
                        }
                    }
                }

                VStack(alignment: .leading) {
                    HStack {
                        Text("Oscurecer fondo para legibilidad")
                        Spacer()
                        Text("\(Int(coordinator.wallpaperDimming * 100)) %")
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    Slider(value: $coordinator.wallpaperDimming, in: 0...0.75, step: 0.05)
                }

                Picker("Orientación del monitor", selection: $coordinator.displayProfile.orientation) {
                    Text("Horizontal").tag(DisplayOrientation.landscape)
                    Text("Vertical").tag(DisplayOrientation.portrait)
                }

                VStack(alignment: .leading) {
                    HStack {
                        Text("Margen anti-recorte (Overscan)")
                        Spacer()
                        Text("\(Int(coordinator.displayProfile.overscanInset)) pt")
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    Slider(value: $coordinator.displayProfile.overscanInset, in: 0...48, step: 2)
                }

                Picker("Frecuencia objetivo", selection: $coordinator.displayProfile.targetFPS) {
                    Text("30 FPS").tag(30)
                    Text("60 FPS").tag(60)
                    Text("120 FPS").tag(120)
                }

                Toggle("Mostrar barra de estado superior", isOn: $coordinator.displayProfile.statusBarVisible)
                Toggle("Mostrar widgets en escritorio", isOn: $coordinator.displayProfile.showDesktopWidgets)
            }

            Section("Navegador y privacidad") {
                Picker("Buscador predeterminado", selection: $coordinator.peripheralConfig.searchEngine) {
                    ForEach(SearchEngineOption.allCases) { engine in
                        Text(engine.rawValue).tag(engine)
                    }
                }

                TextField("Página de inicio", text: $coordinator.peripheralConfig.homepageURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Toggle("Bloqueador de anuncios y rastreadores", isOn: $coordinator.peripheralConfig.adBlockEnabled)

                Button("Importar marcadores y contraseñas (Safari/Chrome/Edge)") {
                    showImportSheet = true
                }
                Button("Contraseñas guardadas en Keychain (\(coordinator.savedCredentials.count))") {
                    showVaultSheet = true
                }
            }

            Section("Ratón, trackpad, teclado y mando") {
                Picker("Entrada preferida", selection: $coordinator.peripheralConfig.preferredInputMode) {
                    Text("Trackpad iPhone").tag(PreferredInputMode.iphoneTrackpad)
                    Text("Ratón físico").tag(PreferredInputMode.physicalMouse)
                }

                VStack(alignment: .leading) {
                    HStack {
                        Text("Sensibilidad del trackpad")
                        Spacer()
                        Text(String(format: "%.1fx", coordinator.peripheralConfig.trackpadSensitivity))
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    Slider(value: $coordinator.peripheralConfig.trackpadSensitivity, in: 0.5...5.0, step: 0.1)
                }

                VStack(alignment: .leading) {
                    HStack {
                        Text("Tamaño del cursor")
                        Spacer()
                        Text(String(format: "%.2fx", coordinator.peripheralConfig.cursorSize))
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                    Slider(value: $coordinator.peripheralConfig.cursorSize, in: 0.75...2.25, step: 0.25)
                }

                Picker("Estilo del cursor", selection: $coordinator.peripheralConfig.cursorStyle) {
                    ForEach(CursorStyleOption.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }

                Toggle("Desplazamiento natural", isOn: $coordinator.peripheralConfig.naturalScrolling)
                Toggle("Toque para hacer clic", isOn: $coordinator.peripheralConfig.tapToClick)
                Toggle("Trackpad oscuro (ahorro OLED)", isOn: $coordinator.peripheralConfig.oledDarkTrackpad)
                Toggle("Barra IME integrada (Japonés/Chino/Coreano)", isOn: $coordinator.peripheralConfig.imeBarEnabled)
                Toggle("Soporte de mando de juegos (Cloud Gaming)", isOn: $coordinator.peripheralConfig.gameControllerEnabled)
            }

            Section("Sincronización y guía") {
                Toggle("Sincronizar ajustes y marcadores con iCloud", isOn: $coordinator.peripheralConfig.iCloudSyncEnabled)
                Button("Volver a abrir guía inicial y AssistiveTouch") {
                    coordinator.activeSheet = .onboarding
                }
            }

            Section {
                PrimaryCTA("Restablecer valores recomendados", variant: .secondary, size: .md) {
                    coordinator.displayProfile = DisplayProfile()
                    coordinator.peripheralConfig = PeripheralConfig()
                    coordinator.saveSettings()
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 96, for: .scrollContent)
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        .tint(DesignTokens.Colors.accent)
        .onChange(of: coordinator.displayProfile) { coordinator.saveSettings() }
        .onChange(of: coordinator.peripheralConfig) { coordinator.saveSettings() }
        .onChange(of: selectedWallpaperPhoto) {
            guard let item = selectedWallpaperPhoto else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    coordinator.setCustomWallpaper(imageData: data)
                }
            }
        }
        .sheet(isPresented: $showImportSheet) {
            BrowserImportSheet(coordinator: coordinator)
        }
        .sheet(isPresented: $showVaultSheet) {
            CredentialsVaultSheet(coordinator: coordinator)
        }
    }
}

private struct BrowserImportSheet: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var importKind = 0
    @State private var rawContent = ""
    @State private var statusText = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: DesignTokens.Space.md) {
                Picker("Tipo", selection: $importKind) {
                    Text("Marcadores HTML").tag(0)
                    Text("Contraseñas CSV").tag(1)
                }
                .pickerStyle(.segmented)

                Text(importKind == 0
                     ? "Pega el contenido exportado (.html) desde Safari, Chrome, Brave, Firefox o Edge."
                     : "Pega el CSV exportado (url,usuario,contraseña) para guardarlo en Keychain local.")
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)

                TextEditor(text: $rawContent)
                    .scrollContentBackground(.hidden)
                    .padding(DesignTokens.Space.sm)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))

                if !statusText.isEmpty {
                    Text(statusText)
                        .font(DesignTokens.Typography.sm)
                        .foregroundStyle(DesignTokens.Colors.success)
                }

                PrimaryCTA("Importar ahora") {
                    if importKind == 0 {
                        let count = coordinator.importBookmarksHTML(rawContent)
                        statusText = "Se importaron \(count) marcadores."
                    } else {
                        Task {
                            let count = await coordinator.importPasswordsCSV(rawContent)
                            statusText = "Se guardaron \(count) credenciales en Keychain."
                        }
                    }
                }
            }
            .padding(DesignTokens.Space.md)
            .background(DesignTokens.Colors.bg.ignoresSafeArea())
            .navigationTitle("Importación fácil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}

private struct CredentialsVaultSheet: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if coordinator.savedCredentials.isEmpty {
                    ContentUnavailableView(
                        "Sin contraseñas guardadas",
                        systemImage: "key.fill",
                        description: Text("Las credenciales importadas se almacenan cifradas en Keychain del dispositivo.")
                    )
                } else {
                    List(coordinator.savedCredentials) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.host).font(DesignTokens.Typography.baseSemibold)
                            Text(item.username).font(DesignTokens.Typography.xs).foregroundStyle(DesignTokens.Colors.textMuted)
                        }
                    }
                }
            }
            .navigationTitle("Keychain local")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}
