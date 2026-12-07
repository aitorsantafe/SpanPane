import AVKit
import PDFKit
import PhotosUI
import QuickLook
import SwiftUI
import UIKit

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

// MARK: - App Drawer ("Cajón de Apps")

public struct AppDrawerView: View {
    @Bindable var coordinator: DesktopCoordinator
    @State private var filterText = ""
    @State private var newWebAppTitle = ""
    @State private var newWebAppURL = ""
    @State private var showInstallForm = false

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        VStack(spacing: DesignTokens.Space.sm) {
            HStack {
                TextField("Filtrar aplicaciones...", text: $filterText)
                    .font(DesignTokens.Typography.sm)
                    .padding(8)
                    .background(DesignTokens.Colors.bg)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))

                PrimaryCTA("Instalar web", systemImage: "plus", size: .sm, fullWidth: false) {
                    showInstallForm.toggle()
                }
            }

            if showInstallForm {
                HStack(spacing: DesignTokens.Space.xs) {
                    TextField("Nombre", text: $newWebAppTitle)
                        .padding(6)
                        .background(DesignTokens.Colors.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    TextField("https://...", text: $newWebAppURL)
                        .textInputAutocapitalization(.never)
                        .padding(6)
                        .background(DesignTokens.Colors.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    PrimaryCTA("Añadir", size: .sm, fullWidth: false) {
                        if let url = coordinator.normalizeInputToURL(newWebAppURL) {
                            coordinator.addSiteToDock(title: newWebAppTitle.isEmpty ? "Web App" : newWebAppTitle, url: url)
                            newWebAppTitle = ""
                            newWebAppURL = ""
                            showInstallForm = false
                        }
                    }
                }
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 14)], spacing: 14) {
                    ForEach(filteredBuiltInApps, id: \.title) { item in
                        appTile(title: item.title, symbol: item.symbol) {
                            if item.kind == .browser {
                                coordinator.openBrowserWindow()
                            } else {
                                coordinator.openBuiltInApp(item.kind, title: item.title)
                            }
                        }
                    }

                    ForEach(filteredWebApps) { webApp in
                        appTile(title: webApp.title, symbol: webApp.symbolName) {
                            coordinator.openBrowserWindow(initialURL: webApp.url, title: webApp.title)
                        }
                    }
                }
                .padding(.vertical, DesignTokens.Space.xs)
            }
        }
        .padding(DesignTokens.Space.md)
        .background(DesignTokens.Colors.bg)
    }

    private func appTile(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.accent)
                    .frame(width: 56, height: 56)
                    .background(DesignTokens.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                Text(title)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    private var filteredBuiltInApps: [(title: String, symbol: String, kind: WindowKind)] {
        let items: [(String, String, WindowKind)] = [
            ("Navegador", "safari.fill", .browser),
            ("Archivos", "folder.fill", .files),
            ("Visor PDF", "doc.richtext.fill", .pdfViewer),
            ("Visor Office", "tablecells.fill", .officeViewer),
            ("Notas", "note.text", .notes),
            ("Calculadora", "plus.slash.minus", .calculator),
            ("Calendario", "calendar", .calendar),
            ("Fototeca", "photo.on.rectangle.angled", .photos),
            ("Multimedia", "play.circle.fill", .mediaPlayer)
        ]
        guard !filterText.isEmpty else { return items }
        return items.filter { $0.0.localizedCaseInsensitiveContains(filterText) }
    }

    private var filteredWebApps: [Bookmark] {
        guard !filterText.isEmpty else { return coordinator.bookmarks }
        return coordinator.bookmarks.filter { $0.title.localizedCaseInsensitiveContains(filterText) }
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
    let fileURL: URL?

    public init(fileURL: URL?) {
        self.fileURL = fileURL
    }

    public var body: some View {
        if let fileURL, FileManager.default.fileExists(atPath: fileURL.path) {
            QuickLookRepresentable(url: fileURL)
        } else {
            ContentUnavailableView(
                "Visor de Office sin conexión",
                systemImage: "tablecells",
                description: Text("Abre archivos Word (.docx), Excel (.xlsx) o PowerPoint (.pptx) desde Archivos.")
            )
            .background(DesignTokens.Colors.bg)
        }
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

public struct PhotoLibraryWindowView: View {
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var loadedImages: [UIImage] = []
    @State private var activeImage: UIImage?

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Fototeca")
                    .font(DesignTokens.Typography.baseSemibold)
                    .foregroundStyle(DesignTokens.Colors.text)
                Spacer()
                PhotosPicker("Elegir fotos del iPhone", selection: $selectedItems, maxSelectionCount: 12, matching: .images)
                    .font(DesignTokens.Typography.xs)
            }
            .padding(DesignTokens.Space.sm)
            .background(DesignTokens.Colors.surfaceElevated)

            if let activeImage {
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: activeImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Button("Volver") { self.activeImage = nil }
                        .padding(12)
                }
                .background(Color.black)
            } else if loadedImages.isEmpty {
                ContentUnavailableView("Selecciona fotos para verlas a pantalla completa", systemImage: "photo.on.rectangle.angled")
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                        ForEach(Array(loadedImages.enumerated()), id: \.offset) { _, image in
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 110)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .onTapGesture { activeImage = image }
                        }
                    }
                    .padding(DesignTokens.Space.md)
                }
            }
        }
        .background(DesignTokens.Colors.bg)
        .onChange(of: selectedItems) {
            Task {
                var imgs: [UIImage] = []
                for item in selectedItems {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        imgs.append(img)
                    }
                }
                loadedImages = imgs
            }
        }
    }
}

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
