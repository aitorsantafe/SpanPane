import SwiftUI

/// S08 — Escritorio externo con múltiples escritorios virtuales, widgets, rotación/escala, Dock, Cajón de Apps y Smart Search.
public struct ExternalDesktopView: View {
    @Bindable var coordinator: DesktopCoordinator
    private let isInteractiveCanvas: Bool

    public init(coordinator: DesktopCoordinator, isInteractiveCanvas: Bool = true) {
        self.coordinator = coordinator
        self.isInteractiveCanvas = isInteractiveCanvas
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                wallpaperLayer

                if coordinator.displayProfile.showDesktopWidgets {
                    DesktopWidgetsOverlay(coordinator: coordinator)
                        .zIndex(1)
                }

                // Ventanas flotantes del escritorio activo ordenadas por Z-index
                ForEach(coordinator.visibleDesktopWindows) { window in
                    DesktopWindowFrameView(
                        window: window,
                        isActive: coordinator.activeWindowID == window.id,
                        hitRegistry: coordinator.hitRegistry,
                        onFocus: { coordinator.focusWindow(window.id) },
                        onMoveOrResize: { coordinator.updateWindowFrame(window.id, newFrame: $0) },
                        onClose: { coordinator.closeWindow(window.id) },
                        onMinimize: { coordinator.minimizeWindow(window.id) },
                        onMaximize: { coordinator.toggleMaximizeWindow(window.id) }
                    ) {
                        windowBody(for: window)
                    }
                    .zIndex(Double(window.zIndex))
                }

                // Barra superior: escritorios virtuales + Modo Cine + barra de estado
                if !coordinator.isCinemaMode {
                    VStack {
                        HStack {
                            VirtualDesktopStrip(coordinator: coordinator)
                            Spacer()
                            Button {
                                coordinator.toggleCinemaMode()
                            } label: {
                                Label("Cine", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(DesignTokens.Typography.xs)
                                    .foregroundStyle(DesignTokens.Colors.text)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(DesignTokens.Colors.surfaceElevated.opacity(0.88))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .desktopClickTarget(id: "desktop-cinema-on", zIndex: 9100, registry: coordinator.hitRegistry) {
                                coordinator.toggleCinemaMode()
                            }

                            if coordinator.displayProfile.statusBarVisible {
                                DesktopStatusBarView(coordinator: coordinator)
                            }
                        }
                        .padding(.top, 6)
                        .padding(.horizontal, DesignTokens.Space.sm)
                        Spacer()
                    }
                    .zIndex(9000)

                    // Dock inferior flotante
                    VStack {
                        Spacer()
                        DesktopDockBarView(coordinator: coordinator)
                            .padding(.bottom, DesignTokens.Space.sm)
                    }
                    .zIndex(9500)
                } else {
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                coordinator.toggleCinemaMode()
                            } label: {
                                Label("Salir de Modo Cine", systemImage: "arrow.down.right.and.arrow.up.left")
                                    .font(DesignTokens.Typography.xs)
                                    .foregroundStyle(DesignTokens.Colors.textMuted)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(DesignTokens.Colors.bg.opacity(0.55))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .desktopClickTarget(id: "desktop-cinema-off", zIndex: 9600, registry: coordinator.hitRegistry) {
                                coordinator.toggleCinemaMode()
                            }
                        }
                        .padding(8)
                        Spacer()
                    }
                    .zIndex(9500)
                }

                // Smart Search (⌥Space)
                if coordinator.isSmartSearchVisible {
                    SmartSearchOverlayView(coordinator: coordinator)
                        .zIndex(9800)
                }

                // Cursor virtual aislado (120Hz sin re-renderizar ventanas ni WKWebView)
                DesktopCursorOverlayView(
                    cursorState: coordinator.cursorState,
                    style: cursorStyle(from: coordinator.peripheralConfig.cursorStyle),
                    scale: coordinator.peripheralConfig.cursorSize
                )
                .zIndex(9999)
            }
            .coordinateSpace(name: "DesktopCanvas")
            .environment(\.isInteractiveDesktopCanvas, isInteractiveCanvas)
            .padding(coordinator.displayProfile.overscanInset)
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }

    @ViewBuilder
    private func windowBody(for window: DesktopWindow) -> some View {
        switch window.kind {
        case .browser, .webApp:
            DesktopBrowserWindowView(coordinator: coordinator, window: window)
        case .files:
            FilesWindowView(coordinator: coordinator)
        case .pdfViewer:
            PDFViewerWindowView(fileURL: window.fileURL)
        case .officeViewer:
            OfficeViewerWindowView(fileURL: window.fileURL)
        case .notes:
            NotesWindowView(coordinator: coordinator)
        case .calculator:
            CalculatorWindowView()
        case .calendar:
            CalendarRemindersWindowView(coordinator: coordinator)
        case .photos:
            PhotoLibraryWindowView()
        case .mediaPlayer:
            MediaPlayerWindowView(fileURL: window.fileURL)
        case .desktopSettings:
            SettingsView(coordinator: coordinator)
        case .appDrawer:
            AppDrawerView(coordinator: coordinator)
        case .utility:
            CalculatorWindowView()
        }
    }

    @ViewBuilder
    private var wallpaperLayer: some View {
        ZStack {
            switch coordinator.displayProfile.wallpaper {
            case .slateHorizon:
                LinearGradient(
                    colors: [DesignTokens.Colors.bg, DesignTokens.Colors.surfaceElevated],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .obsidianMesh:
                LinearGradient(
                    colors: [DesignTokens.Colors.bg, DesignTokens.Colors.surface, Color(red: 0.14, green: 0.12, blue: 0.20)],
                    startPoint: .top,
                    endPoint: .bottomTrailing
                )
            case .arcticDusk:
                LinearGradient(
                    colors: [DesignTokens.Colors.surfaceElevated, DesignTokens.Colors.bg],
                    startPoint: .bottomLeading,
                    endPoint: .topTrailing
                )
            case .copperNight:
                LinearGradient(
                    colors: [Color(red: 0.05, green: 0.06, blue: 0.09), Color(red: 0.25, green: 0.14, blue: 0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .emeraldAurora:
                LinearGradient(
                    colors: [Color(red: 0.04, green: 0.08, blue: 0.10), Color(red: 0.06, green: 0.22, blue: 0.18)],
                    startPoint: .bottomLeading,
                    endPoint: .topTrailing
                )
            case .oledBlack:
                Color.black
            case .customPhoto:
                if let data = coordinator.customWallpaperData, let uiImage = UIImage(data: data) {
                    GeometryReader { geo in
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                } else {
                    LinearGradient(
                        colors: [DesignTokens.Colors.bg, DesignTokens.Colors.surfaceElevated],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }

            if coordinator.wallpaperDimming > 0 {
                Color.black.opacity(coordinator.wallpaperDimming)
            }
        }
        .ignoresSafeArea()
    }

    private func cursorStyle(from option: CursorStyleOption) -> VirtualCursorStyle {
        switch option {
        case .classicArrow: .classicArrow
        case .minimalDot: .minimalDot
        case .highContrast: .highContrast
        }
    }
}

// MARK: - Virtual Desktops Strip

private struct VirtualDesktopStrip: View {
    @Bindable var coordinator: DesktopCoordinator

    var body: some View {
        HStack(spacing: 6) {
            ForEach(coordinator.desktops) { desktop in
                let selected = coordinator.activeDesktopID == desktop.id
                Button {
                    coordinator.switchDesktop(desktop.id)
                } label: {
                    Text(desktop.name)
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(selected ? DesignTokens.Colors.onAccent : DesignTokens.Colors.textMuted)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(selected ? DesignTokens.Colors.accent : DesignTokens.Colors.surface.opacity(0.85))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .desktopClickTarget(
                    id: "desktop-pill-\(desktop.id.uuidString)",
                    zIndex: 490,
                    registry: coordinator.hitRegistry
                ) {
                    coordinator.switchDesktop(desktop.id)
                }
            }

            Button {
                coordinator.addDesktop()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .frame(width: 26, height: 26)
                    .background(DesignTokens.Colors.surface.opacity(0.85))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Añadir escritorio")
            .desktopClickTarget(
                id: "desktop-add-btn",
                zIndex: 490,
                registry: coordinator.hitRegistry
            ) {
                coordinator.addDesktop()
            }
        }
    }
}

// MARK: - Desktop Widgets Overlay

private struct DesktopWidgetsOverlay: View {
    @Bindable var coordinator: DesktopCoordinator

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Date.now, format: .dateTime.hour().minute())
                        .font(DesignTokens.Typography.xl)
                        .foregroundStyle(DesignTokens.Colors.text)
                    Text(Date.now, format: .dateTime.weekday(.wide).day().month())
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
                .padding(DesignTokens.Space.sm)
                .frame(width: 200, alignment: .leading)
                .background(DesignTokens.Colors.surface.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))

                VStack(alignment: .leading, spacing: 4) {
                    Label("Recordatorios", systemImage: "checklist")
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.accent)
                    if coordinator.reminders.isEmpty {
                        Text("Abre Calendario para sincronizar")
                            .font(DesignTokens.Typography.xs)
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    } else {
                        ForEach(coordinator.reminders.prefix(3)) { item in
                            Text("• \(item.title)")
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(DesignTokens.Colors.text)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(DesignTokens.Space.sm)
                .frame(width: 200, alignment: .leading)
                .background(DesignTokens.Colors.surface.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))

                Spacer()
            }
            .padding(.top, 46)
            .padding(.leading, DesignTokens.Space.md)
            Spacer()
        }
        .allowsHitTesting(false)
    }
}

// MARK: - DesktopStatusBarView

private struct DesktopStatusBarView: View {
    let coordinator: DesktopCoordinator

    var body: some View {
        HStack(spacing: 10) {
            if coordinator.peripheralConfig.micEnabled {
                Image(systemName: "mic.fill")
                    .foregroundStyle(DesignTokens.Colors.success)
            }
            if coordinator.peripheralConfig.cameraEnabled {
                Image(systemName: "video.fill")
                    .foregroundStyle(DesignTokens.Colors.success)
            }
            if coordinator.isGameControllerConnected {
                Image(systemName: "gamecontroller.fill")
                    .foregroundStyle(DesignTokens.Colors.accent)
            }
            if coordinator.peripheralConfig.adBlockEnabled {
                Image(systemName: "shield.fill")
                    .foregroundStyle(DesignTokens.Colors.accent)
            }
            Text(Date.now, format: .dateTime.weekday(.abbreviated).day().hour().minute())
                .monospacedDigit()
        }
        .font(DesignTokens.Typography.xs)
        .foregroundStyle(DesignTokens.Colors.text)
        .padding(.horizontal, DesignTokens.Space.sm)
        .frame(height: DesignTokens.Layout.statusBarHeight)
        .background(DesignTokens.Colors.surface.opacity(0.82))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(DesignTokens.Colors.border, lineWidth: 1))
    }
}

// MARK: - DesktopDockBarView

private struct DesktopDockBarView: View {
    @Bindable var coordinator: DesktopCoordinator

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DesignTokens.Space.xs) {
                dockButton(title: "Aplicaciones", symbol: "square.grid.2x2.fill", isActive: false) {
                    coordinator.openBuiltInApp(.appDrawer)
                }

                dockButton(title: "Búsqueda (⌥Space)", symbol: "magnifyingglass", isActive: coordinator.isSmartSearchVisible) {
                    coordinator.toggleSmartSearch()
                }

                dockButton(
                    title: "Navegador",
                    symbol: "safari.fill",
                    isActive: coordinator.windows.contains { $0.desktopID == coordinator.activeDesktopID && $0.kind == .browser }
                ) {
                    if let minimized = coordinator.windows.first(where: { $0.desktopID == coordinator.activeDesktopID && $0.kind == .browser && $0.isMinimized }) {
                        coordinator.focusWindow(minimized.id)
                    } else {
                        coordinator.openBrowserWindow()
                    }
                }

                dockButton(title: "Archivos", symbol: "folder.fill", isActive: isKindOpen(.files)) {
                    coordinator.openBuiltInApp(.files)
                }
                dockButton(title: "Notas", symbol: "note.text", isActive: isKindOpen(.notes)) {
                    coordinator.openBuiltInApp(.notes)
                }
                dockButton(title: "Calculadora", symbol: "plus.slash.minus", isActive: isKindOpen(.calculator)) {
                    coordinator.openBuiltInApp(.calculator)
                }
                dockButton(title: "Calendario", symbol: "calendar", isActive: isKindOpen(.calendar)) {
                    coordinator.openBuiltInApp(.calendar)
                }
                dockButton(title: "Fototeca", symbol: "photo.on.rectangle.angled", isActive: isKindOpen(.photos)) {
                    coordinator.openBuiltInApp(.photos)
                }
                dockButton(title: "Abrir Ajustes de escritorio", symbol: "gearshape.fill", isActive: isKindOpen(.desktopSettings)) {
                    coordinator.openBuiltInApp(.desktopSettings)
                }

                Divider()
                    .frame(height: 28)
                    .overlay(DesignTokens.Colors.border)

                ForEach(coordinator.bookmarks.filter(\.pinnedToDock)) { bookmark in
                    dockButton(title: bookmark.title, symbol: bookmark.symbolName, isActive: false) {
                        coordinator.openBrowserWindow(initialURL: bookmark.url, title: bookmark.title)
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Space.sm)
        }
        .frame(height: DesignTokens.Layout.dockHeight)
        .background(DesignTokens.Colors.surfaceElevated.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.xl))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.xl)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.42), radius: 20, y: 10)
    }

    private func isKindOpen(_ kind: WindowKind) -> Bool {
        coordinator.windows.contains { $0.desktopID == coordinator.activeDesktopID && $0.kind == kind && !$0.isMinimized }
    }

    private func dockButton(title: String, symbol: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.text)
                    .frame(width: 40, height: 40)
                    .background(DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(DesignTokens.Colors.border, lineWidth: 1)
                    )
                Circle()
                    .fill(isActive ? DesignTokens.Colors.accent : .clear)
                    .frame(width: 4, height: 4)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .desktopClickTarget(id: "dock-\(title)", zIndex: 9550, registry: coordinator.hitRegistry, action: action)
    }
}

private struct DesktopCursorOverlayView: View {
    let cursorState: CursorState
    let style: VirtualCursorStyle
    let scale: Double

    @State private var rippleScale: CGFloat = 0.4
    @State private var rippleOpacity: Double = 0

    var body: some View {
        if cursorState.isVisible {
            ZStack {
                Circle()
                    .stroke(DesignTokens.Colors.accent, lineWidth: 2.5)
                    .frame(width: 28 * scale, height: 28 * scale)
                    .scaleEffect(rippleScale)
                    .opacity(rippleOpacity)

                VirtualCursorView(style: style, scale: scale)
            }
            .position(cursorState.position)
            .allowsHitTesting(false)
            .onChange(of: cursorState.clickPulseID) { _, pulse in
                guard pulse != nil else { return }
                rippleScale = 0.4
                rippleOpacity = 0.95
                withAnimation(.easeOut(duration: 0.28)) {
                    rippleScale = 1.65
                    rippleOpacity = 0
                }
            }
        }
    }
}
