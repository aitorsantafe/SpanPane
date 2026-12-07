import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI
import UIKit

/// Suite completa de visualización, presentación y edición fotográfica (CoreImage) para la pantalla externa.
public struct PhotoLibraryWindowView: View {
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var loadedImages: [UIImage] = []
    @State private var selectedIndex: Int?
    @State private var showEditor = false
    @State private var isSlideshowActive = false
    @State private var isComparingOriginal = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var statusBanner: String?

    @State private var recipe = PhotoEditRecipe()
    @State private var renderedPreview: UIImage?

    private let slideshowTimer = Timer.publish(every: 3.5, on: .main, in: .common).autoconnect()

    public init() {}

    private var activeOriginalImage: UIImage? {
        guard let idx = selectedIndex, loadedImages.indices.contains(idx) else { return nil }
        return loadedImages[idx]
    }

    private var displayedImage: UIImage? {
        if isComparingOriginal { return activeOriginalImage }
        return renderedPreview ?? activeOriginalImage
    }

    public var body: some View {
        VStack(spacing: 0) {
            toolbar

            if let statusBanner {
                Text(statusBanner)
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity)
                    .background(DesignTokens.Colors.accent)
            }

            if let image = displayedImage {
                HStack(spacing: 0) {
                    viewerStage(image: image)

                    if showEditor {
                        Divider().overlay(DesignTokens.Colors.border)
                        editorInspector
                            .frame(width: 270)
                            .background(DesignTokens.Colors.surface)
                    }
                }

                if loadedImages.count > 1 {
                    filmstripBar
                }
            } else if loadedImages.isEmpty {
                emptyState
            } else {
                galleryGrid
            }
        }
        .background(DesignTokens.Colors.bg)
        .onChange(of: selectedItems) {
            loadFromPicker()
        }
        .onChange(of: selectedIndex) {
            recipe = PhotoEditRecipe()
            zoomScale = 1.0
            rerenderEditedImage()
        }
        .onChange(of: recipe) {
            rerenderEditedImage()
        }
        .onReceive(slideshowTimer) { _ in
            guard isSlideshowActive, loadedImages.count > 1 else { return }
            let current = selectedIndex ?? 0
            selectedIndex = (current + 1) % loadedImages.count
        }
        .onAppear {
            loadLocalImagesFolderIfNeeded()
        }
    }

    private var toolbar: some View {
        HStack(spacing: DesignTokens.Space.xs) {
            Text("Fototeca y Editor")
                .font(DesignTokens.Typography.baseSemibold)
                .foregroundStyle(DesignTokens.Colors.text)

            Spacer()

            if activeOriginalImage != nil {
                Button {
                    selectedIndex = nil
                    isSlideshowActive = false
                } label: {
                    Label("Galería", systemImage: "square.grid.2x2")
                        .font(DesignTokens.Typography.xs)
                }

                Button {
                    isSlideshowActive.toggle()
                } label: {
                    Label(isSlideshowActive ? "Pausar" : "Presentación", systemImage: isSlideshowActive ? "pause.fill" : "play.fill")
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(isSlideshowActive ? DesignTokens.Colors.accent : DesignTokens.Colors.text)
                }

                Button {
                    zoomScale = zoomScale >= 2.0 ? 1.0 : zoomScale + 0.5
                } label: {
                    Text("\(Int(zoomScale * 100)) %")
                        .font(DesignTokens.Typography.xs)
                }

                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        showEditor.toggle()
                    }
                } label: {
                    Label("Editar", systemImage: "slider.horizontal.3")
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(showEditor ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(showEditor ? DesignTokens.Colors.accent : DesignTokens.Colors.surface)
                        .clipShape(Capsule())
                }
            }

            PhotosPicker("Añadir fotos", selection: $selectedItems, maxSelectionCount: 24, matching: .images)
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.accent)
        }
        .foregroundStyle(DesignTokens.Colors.text)
        .padding(DesignTokens.Space.sm)
        .background(DesignTokens.Colors.surfaceElevated)
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "Visor y Editor de Fototeca",
            systemImage: "photo.on.rectangle.angled",
            description: Text("Pulsa 'Añadir fotos' para proyectar tu fototeca a pantalla completa o editar brillo, contraste, color, filtros y recorte.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var galleryGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                ForEach(Array(loadedImages.enumerated()), id: \.offset) { idx, image in
                    Button {
                        selectedIndex = idx
                    } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 120)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(DesignTokens.Colors.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DesignTokens.Space.md)
        }
    }

    private func viewerStage(image: UIImage) -> some View {
        ZStack {
            Color.black

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(zoomScale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

            if loadedImages.count > 1 {
                HStack {
                    Button {
                        let current = selectedIndex ?? 0
                        selectedIndex = (current - 1 + loadedImages.count) % loadedImages.count
                    } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    Spacer()
                    Button {
                        let current = selectedIndex ?? 0
                        selectedIndex = (current + 1) % loadedImages.count
                    } label: {
                        Image(systemName: "chevron.right.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .padding(.horizontal, DesignTokens.Space.md)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filmstripBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(loadedImages.enumerated()), id: \.offset) { idx, img in
                    Button {
                        selectedIndex = idx
                    } label: {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 42)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(selectedIndex == idx ? DesignTokens.Colors.accent : .clear, lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DesignTokens.Space.sm)
            .padding(.vertical, 6)
        }
        .background(DesignTokens.Colors.surface)
    }

    private var editorInspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Space.sm) {
                HStack {
                    Text("Filtros")
                        .font(DesignTokens.Typography.smMedium)
                    Spacer()
                    Button("Original") {
                        isComparingOriginal.toggle()
                    }
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(isComparingOriginal ? DesignTokens.Colors.accent : DesignTokens.Colors.textMuted)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(PhotoPresetFilter.allCases) { preset in
                        Button(preset.title) {
                            recipe.preset = preset
                        }
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(recipe.preset == preset ? DesignTokens.Colors.onAccent : DesignTokens.Colors.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(recipe.preset == preset ? DesignTokens.Colors.accent : DesignTokens.Colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                Divider().overlay(DesignTokens.Colors.border)

                Text("Ajustes finos")
                    .font(DesignTokens.Typography.smMedium)

                adjustmentSlider("Brillo", value: $recipe.brightness, range: -0.4...0.4)
                adjustmentSlider("Contraste", value: $recipe.contrast, range: 0.6...1.8)
                adjustmentSlider("Saturación", value: $recipe.saturation, range: 0.0...2.0)
                adjustmentSlider("Exposición", value: $recipe.exposure, range: -1.5...1.5)
                adjustmentSlider("Calidez", value: $recipe.warmth, range: -1500...1500)
                adjustmentSlider("Viñeta", value: $recipe.vignette, range: 0.0...1.8)

                Divider().overlay(DesignTokens.Colors.border)

                Text("Transformar y Recorte")
                    .font(DesignTokens.Typography.smMedium)

                HStack(spacing: 6) {
                    Button { recipe.quarterTurns = (recipe.quarterTurns + 3) % 4 } label: {
                        Image(systemName: "rotate.left")
                    }
                    Button { recipe.quarterTurns = (recipe.quarterTurns + 1) % 4 } label: {
                        Image(systemName: "rotate.right")
                    }
                    Button { recipe.flipHorizontal.toggle() } label: {
                        Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                    }
                    Spacer()
                    Picker("Recorte", selection: $recipe.cropAspect) {
                        ForEach(PhotoCropAspect.allCases) { aspect in
                            Text(aspect.title).tag(aspect)
                        }
                    }
                    .labelsHidden()
                }
                .font(.system(size: 14))
                .foregroundStyle(DesignTokens.Colors.text)

                Divider().overlay(DesignTokens.Colors.border)

                HStack(spacing: 8) {
                    PrimaryCTA("Restablecer", variant: .secondary, size: .sm) {
                        recipe = PhotoEditRecipe()
                    }
                    PrimaryCTA("Guardar", size: .sm) {
                        saveEditedPhoto()
                    }
                }

                Button("Guardar también en Carrete iOS") {
                    saveToSystemPhotos()
                }
                .font(DesignTokens.Typography.xs)
                .foregroundStyle(DesignTokens.Colors.accent)
            }
            .foregroundStyle(DesignTokens.Colors.text)
            .padding(DesignTokens.Space.sm)
        }
    }

    private func adjustmentSlider(_ label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label).font(DesignTokens.Typography.xs)
                Spacer()
                Text(String(format: "%.2f", value.wrappedValue))
                    .font(DesignTokens.Typography.xs)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            }
            Slider(value: value, in: range)
                .tint(DesignTokens.Colors.accent)
        }
    }

    private func rerenderEditedImage() {
        guard let original = activeOriginalImage else {
            renderedPreview = nil
            return
        }
        renderedPreview = PhotoCoreImageProcessor.apply(recipe: recipe, to: original)
    }

    private func saveEditedPhoto() {
        guard let edited = renderedPreview ?? activeOriginalImage,
              let data = edited.jpegData(compressionQuality: 0.92) else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        let name = "SpanPane_Edit_\(Int(Date().timeIntervalSince1970)).jpg"
        let target = docs.appendingPathComponent(name)
        try? data.write(to: target, options: .atomic)
        if let idx = selectedIndex, loadedImages.indices.contains(idx) {
            loadedImages[idx] = edited
            recipe = PhotoEditRecipe()
        }
        showTransientBanner("Guardada en Archivos > Imágenes (\(name))")
    }

    private func saveToSystemPhotos() {
        guard let edited = renderedPreview ?? activeOriginalImage else { return }
        UIImageWriteToSavedPhotosAlbum(edited, nil, nil, nil)
        showTransientBanner("Copia enviada al Carrete del iPhone")
    }

    private func showTransientBanner(_ text: String) {
        statusBanner = text
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if statusBanner == text {
                statusBanner = nil
            }
        }
    }

    private func loadFromPicker() {
        Task {
            var imgs: [UIImage] = []
            for item in selectedItems {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    imgs.append(img)
                }
            }
            if !imgs.isEmpty {
                loadedImages.append(contentsOf: imgs)
                if selectedIndex == nil {
                    selectedIndex = 0
                }
            }
        }
    }

    private func loadLocalImagesFolderIfNeeded() {
        guard loadedImages.isEmpty else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Images", isDirectory: true)
        let items = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: nil)) ?? []
        let local = items
            .filter { ["jpg", "jpeg", "png", "heic"].contains($0.pathExtension.lowercased()) }
            .compactMap { UIImage(contentsOfFile: $0.path) }
        if !local.isEmpty {
            loadedImages = local
        }
    }
}

// MARK: - CoreImage Non-Destructive Recipe & Processor

private enum PhotoPresetFilter: String, CaseIterable, Identifiable, Equatable {
    case original, vivid, mono, noir, warm, process
    var id: String { rawValue }
    var title: String {
        switch self {
        case .original: "Original"
        case .vivid: "Vívido"
        case .mono: "B/N"
        case .noir: "Noir"
        case .warm: "Cálido"
        case .process: "Película"
        }
    }
}

private enum PhotoCropAspect: String, CaseIterable, Identifiable, Equatable {
    case original, widescreen, classic, square
    var id: String { rawValue }
    var title: String {
        switch self {
        case .original: "Libre"
        case .widescreen: "16:9"
        case .classic: "4:3"
        case .square: "1:1"
        }
    }
    var ratio: CGFloat? {
        switch self {
        case .original: nil
        case .widescreen: 16.0 / 9.0
        case .classic: 4.0 / 3.0
        case .square: 1.0
        }
    }
}

private struct PhotoEditRecipe: Equatable {
    var preset: PhotoPresetFilter = .original
    var brightness: Double = 0.0
    var contrast: Double = 1.0
    var saturation: Double = 1.0
    var exposure: Double = 0.0
    var warmth: Double = 0.0
    var vignette: Double = 0.0
    var quarterTurns: Int = 0
    var flipHorizontal = false
    var cropAspect: PhotoCropAspect = .original
}

@MainActor
private enum PhotoCoreImageProcessor {
    private static let context = CIContext()

    static func apply(recipe: PhotoEditRecipe, to image: UIImage) -> UIImage {
        guard var ciImage = CIImage(image: image) else { return image }

        // Orientation transforms
        if recipe.flipHorizontal {
            ciImage = ciImage.transformed(by: CGAffineTransform(scaleX: -1, y: 1))
                .transformed(by: CGAffineTransform(translationX: ciImage.extent.width, y: 0))
        }
        for _ in 0..<(recipe.quarterTurns % 4) {
            ciImage = ciImage.oriented(.right)
        }

        // Aspect ratio crop
        if let ratio = recipe.cropAspect.ratio {
            let ext = ciImage.extent
            let currentRatio = ext.width / max(1, ext.height)
            var cropRect = ext
            if currentRatio > ratio {
                let targetW = ext.height * ratio
                cropRect = CGRect(x: ext.midX - targetW / 2, y: ext.minY, width: targetW, height: ext.height)
            } else {
                let targetH = ext.width / ratio
                cropRect = CGRect(x: ext.minX, y: ext.midY - targetH / 2, width: ext.width, height: targetH)
            }
            ciImage = ciImage.cropped(to: cropRect)
        }

        // Preset filter
        switch recipe.preset {
        case .original:
            break
        case .vivid:
            let vib = CIFilter.vibrance()
            vib.inputImage = ciImage
            vib.amount = 0.65
            ciImage = vib.outputImage ?? ciImage
        case .mono:
            let f = CIFilter.photoEffectMono()
            f.inputImage = ciImage
            ciImage = f.outputImage ?? ciImage
        case .noir:
            let f = CIFilter.photoEffectNoir()
            f.inputImage = ciImage
            ciImage = f.outputImage ?? ciImage
        case .warm:
            let f = CIFilter.photoEffectTransfer()
            f.inputImage = ciImage
            ciImage = f.outputImage ?? ciImage
        case .process:
            let f = CIFilter.photoEffectProcess()
            f.inputImage = ciImage
            ciImage = f.outputImage ?? ciImage
        }

        // Exposure
        if abs(recipe.exposure) > 0.01 {
            let exp = CIFilter.exposureAdjust()
            exp.inputImage = ciImage
            exp.ev = Float(recipe.exposure)
            ciImage = exp.outputImage ?? ciImage
        }

        // Brightness, Contrast, Saturation
        let color = CIFilter.colorControls()
        color.inputImage = ciImage
        color.brightness = Float(recipe.brightness)
        color.contrast = Float(recipe.contrast)
        color.saturation = Float(recipe.saturation)
        ciImage = color.outputImage ?? ciImage

        // Temperature shift
        if abs(recipe.warmth) > 10 {
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = ciImage
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: CGFloat(6500 - recipe.warmth), y: 0)
            ciImage = temp.outputImage ?? ciImage
        }

        // Vignette
        if recipe.vignette > 0.02 {
            let vig = CIFilter.vignette()
            vig.inputImage = ciImage
            vig.intensity = Float(recipe.vignette)
            vig.radius = 1.8
            ciImage = vig.outputImage ?? ciImage
        }

        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            return image
        }
        return UIImage(cgImage: cgImage)
    }
}
