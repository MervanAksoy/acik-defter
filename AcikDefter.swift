import SwiftUI
import PencilKit
import PDFKit
import UniformTypeIdentifiers
import PhotosUI
import ImageIO


enum TextFace: String, Codable, CaseIterable, Identifiable {
    case standard, serif, rounded, mono
    var id: String { rawValue }
    var title: String {
        switch self { case .standard: "Sade"; case .serif: "Klasik"; case .rounded: "Yuvarlak"; case .mono: "Daktilo" }
    }
    func font(_ size: CGFloat, bold: Bool) -> UIFont {
        let weight: UIFont.Weight = bold ? .semibold : .regular
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        switch self {
        case .standard: return base
        case .serif: return UIFont(descriptor: base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor, size: size)
        case .rounded: return UIFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size)
        case .mono: return UIFont.monospacedSystemFont(ofSize: size, weight: weight)
        }
    }
}

enum TextTone: String, Codable, CaseIterable, Identifiable {
    case ink, blue, red, green, purple
    var id: String { rawValue }
    var title: String {
        switch self { case .ink: "Siyah"; case .blue: "Mavi"; case .red: "Kırmızı"; case .green: "Yeşil"; case .purple: "Mor" }
    }
    var uiColor: UIColor {
        switch self {
        case .ink: UIColor(red: 0.10, green: 0.14, blue: 0.19, alpha: 1)
        case .blue: UIColor(red: 0.08, green: 0.30, blue: 0.70, alpha: 1)
        case .red: UIColor(red: 0.74, green: 0.16, blue: 0.20, alpha: 1)
        case .green: UIColor(red: 0.04, green: 0.42, blue: 0.27, alpha: 1)
        case .purple: UIColor(red: 0.38, green: 0.23, blue: 0.64, alpha: 1)
        }
    }
}

struct TypedBlock: Codable, Identifiable, Equatable {
    var id = UUID()
    var text = ""
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat = 19
    var face: TextFace = .standard
    var tone: TextTone = .ink
    var bold = false

    var formatted: NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        return NSAttributedString(string: text, attributes: [
            .font: face.font(size, bold: bold), .foregroundColor: tone.uiColor,
            .paragraphStyle: style
        ])
    }
    func frame(on paper: CGSize) -> CGRect {
        let w = max(1, min(390, paper.width - x - 12))
        let h = formatted.boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude),
                                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height
        return CGRect(x: x, y: y, width: w, height: min(max(0, paper.height - y), max(size + 6, ceil(h) + 4)))
    }
}

func drawTyped(_ blocks: [TypedBlock], paper: CGSize, in context: CGContext) {
    UIGraphicsPushContext(context)
    defer { UIGraphicsPopContext() }
    for block in blocks where !block.text.isEmpty {
        block.formatted.draw(with: block.frame(on: paper), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
    }
}

struct TextSession: Identifiable {
    let page: UUID
    let block: TypedBlock
    let alreadyExists: Bool
    var id: UUID { block.id }
}

struct TextComposer: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var keyboard: Bool
    let original: TextSession
    let save: (TypedBlock?) -> Bool
    @State private var value: TypedBlock
    @State private var confirmingDelete = false

    init(original: TextSession, save: @escaping (TypedBlock?) -> Bool) {
        self.original = original
        self.save = save
        _value = State(initialValue: original.block)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Picker("Yazı tipi", selection: $value.face) {
                        ForEach(TextFace.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Renk", selection: $value.tone) {
                        ForEach(TextTone.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle("Kalın", isOn: $value.bold).toggleStyle(.button)
                    Spacer(minLength: 0)
                    Stepper("\(Int(value.size)) pt", value: $value.size, in: 10...52, step: 1).fixedSize()
                }.font(.subheadline)
                TextEditor(text: $value.text)
                    .font(Font(value.face.font(value.size, bold: value.bold)))
                    .foregroundStyle(Color(uiColor: value.tone.uiColor))
                    .scrollContentBackground(.hidden)
                    .padding(9)
                    .background(.white, in: RoundedRectangle(cornerRadius: 10))
                    .environment(\.colorScheme, .light)
                    .focused($keyboard)
                    .accessibilityLabel("Sayfaya yazılacak metin")
                    .overlay(alignment: .topLeading) {
                        if value.text.isEmpty {
                            Text("Buraya yaz…").foregroundStyle(.secondary).padding(18).allowsHitTesting(false)
                        }
                    }
                if original.alreadyExists {
                    Button("Bu yazıyı sil", role: .destructive) { confirmingDelete = true }
                        .font(.subheadline)
                }
            }.padding(17).background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(original.alreadyExists ? "Yazıyı düzenle" : "Sayfaya yazı ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { if save(value) { dismiss() } }
                        .fontWeight(.semibold)
                        .disabled(value.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .confirmationDialog("Bu yazı silinsin mi?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Yazıyı sil", role: .destructive) { if save(nil) { dismiss() } }
                Button("Vazgeç", role: .cancel) {}
            }
            .task { keyboard = true }
        }
        .presentationDetents([.large])
    }
}

struct Sheet: Codable, Identifiable {
    var id = UUID()
    var pdfIndex: Int? = nil
    var style: Paper = .grid
    var pdfAsset: String? = nil
    var photoAsset: String? = nil
}

enum Paper: String, Codable, CaseIterable {
    case grid, ruled, plain
    var title: String {
        switch self { case .grid: "Kareli"; case .ruled: "Çizgili"; case .plain: "Boş" }
    }
}

struct Notebook: Codable, Identifiable {
    var id = UUID()
    var title: String
    var pages: [Sheet] = [Sheet()]
    var hasPDF = false
    var cover: CoverKind? = nil
    var coverPhoto: String? = nil
}

enum DeskError: LocalizedError {
    case invalidPDF, invalidImage, notebookMissing
    var errorDescription: String? {
        switch self {
        case .invalidPDF: "Bu PDF açılamadı. Dosya boş, hasarlı veya parola korumalı olabilir."
        case .invalidImage: "Bu fotoğraf açılamadı."
        case .notebookMissing: "Defter bulunamadı."
        }
    }
}

@MainActor final class Desk: ObservableObject {
    @Published private(set) var notes: [Notebook] = []
    @Published var error: String?
    @Published private(set) var available = false
    private let files = FileManager.default
    private let root: URL
    private var pdfCache: [URL: PDFDocument] = [:]
    private var indexURL: URL { root.appendingPathComponent("notebooks.json") }

    init(root: URL = URL.applicationSupportDirectory.appendingPathComponent("AcikDefter", isDirectory: true)) {
        self.root = root
        do {
            try files.createDirectory(at: root, withIntermediateDirectories: true)
            if files.fileExists(atPath: indexURL.path) {
                notes = try JSONDecoder().decode([Notebook].self, from: Data(contentsOf: indexURL))
            }
            available = true
        } catch { self.error = "Defterler açılamadı. Var olan kayıtların üzerine yazılmadı. \(error.localizedDescription)" }
    }

    private func folder(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }
    private func drawingURL(_ book: UUID, _ page: UUID) -> URL {
        folder(book).appendingPathComponent(page.uuidString + ".ink")
    }
    private func commit(_ values: [Notebook]) throws {
        try JSONEncoder().encode(values).write(to: indexURL, options: .atomic)
        notes = values
    }

    @discardableResult func create(_ name: String, paper: Paper = .grid,
                                    cover: CoverKind = .geometry, coverData: Data? = nil) -> UUID? {
        guard available else { return nil }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var book = Notebook(title: title.isEmpty ? "Yeni Defter" : title, pages: [Sheet(style: paper)], cover: cover)
        let dir = folder(book.id)
        var created = false
        do {
            try files.createDirectory(at: dir, withIntermediateDirectories: false)
            created = true
            if let coverData {
                guard let image = Self.thumbnailImage(coverData, limit: 900),
                      let jpeg = image.jpegData(compressionQuality: 0.86) else { throw DeskError.invalidImage }
                let filename = "cover-" + UUID().uuidString + ".jpg"
                try jpeg.write(to: dir.appendingPathComponent(filename), options: .atomic)
                book.coverPhoto = filename
            }
            try commit([book] + notes)
            return book.id
        } catch {
            if created { try? files.removeItem(at: dir) }
            self.error = error.localizedDescription
            return nil
        }
    }

    func append(to id: UUID, after: Int, paper: Paper) -> Int? {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return nil }
        var values = notes
        let position = min(max(after + 1, 0), values[i].pages.count)
        values[i].pages.insert(Sheet(style: paper), at: position)
        do { try commit(values); return position }
        catch { self.error = error.localizedDescription; return nil }
    }

    func openPDF(_ source: URL) -> UUID? {
        guard available else { return nil }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        var book = Notebook(title: source.deletingPathExtension().lastPathComponent, hasPDF: true)
        let dir = folder(book.id)
        do {
            try files.createDirectory(at: dir, withIntermediateDirectories: false)
            let local = dir.appendingPathComponent("original.pdf")
            try files.copyItem(at: source, to: local)
            guard let doc = PDFDocument(url: local), !doc.isLocked, doc.pageCount > 0 else {
                throw DeskError.invalidPDF
            }
            book.pages = (0..<doc.pageCount).map { Sheet(pdfIndex: $0, style: .plain) }
            try commit([book] + notes)
            pdfCache[local] = doc
            return book.id
        } catch {
            try? files.removeItem(at: dir)
            self.error = error.localizedDescription
            return nil
        }
    }


    private func insertion(_ id: UUID, after: Int, pages: [Sheet], containsPDF: Bool = false) throws -> Int {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { throw DeskError.notebookMissing }
        var values = notes
        let position = min(max(after + 1, 0), values[i].pages.count)
        values[i].pages.insert(contentsOf: pages, at: position)
        values[i].hasPDF = values[i].hasPDF || containsPDF
        try commit(values)
        return position
    }

    func insertPDF(_ source: URL, book: UUID, after: Int) -> Int? {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let name = UUID().uuidString + ".pdf"
        let target = folder(book).appendingPathComponent(name)
        do {
            try files.copyItem(at: source, to: target)
            guard let doc = PDFDocument(url: target), !doc.isLocked, doc.pageCount > 0 else {
                throw DeskError.invalidPDF
            }
            let pages = (0..<doc.pageCount).map { Sheet(pdfIndex: $0, style: .plain, pdfAsset: name) }
            let index = try insertion(book, after: after, pages: pages, containsPDF: true)
            pdfCache[target] = doc
            return index
        } catch {
            try? files.removeItem(at: target)
            self.error = error.localizedDescription
            return nil
        }
    }

    func insertPhotoURL(_ source: URL, book: UUID, after: Int) -> Int? {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        guard let image = CGImageSourceCreateWithURL(source as CFURL, nil) else {
            error = DeskError.invalidImage.localizedDescription
            return nil
        }
        return insertPhoto(image, book: book, after: after)
    }

    func insertPhotoData(_ data: Data, book: UUID, after: Int) -> Int? {
        guard let image = CGImageSourceCreateWithData(data as CFData, nil) else {
            error = DeskError.invalidImage.localizedDescription
            return nil
        }
        return insertPhoto(image, book: book, after: after)
    }

    private func insertPhoto(_ source: CGImageSource, book: UUID, after: Int) -> Int? {
        let name = UUID().uuidString + ".png"
        let target = folder(book).appendingPathComponent(name)
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                       kCGImageSourceThumbnailMaxPixelSize: 2400,
                                       kCGImageSourceCreateThumbnailWithTransform: true]
        do {
            guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  let data = UIImage(cgImage: thumbnail).pngData() else { throw DeskError.invalidImage }
            try data.write(to: target, options: .atomic)
            return try insertion(book, after: after, pages: [Sheet(style: .plain, photoAsset: name)])
        } catch {
            try? files.removeItem(at: target)
            self.error = error.localizedDescription
            return nil
        }
    }

    func photo(_ book: Notebook, _ page: Sheet) -> UIImage? {
        guard let name = page.photoAsset else { return nil }
        return UIImage(contentsOfFile: folder(book.id).appendingPathComponent(name).path)
    }

    func pdfPage(_ book: Notebook, _ page: Sheet) -> CGPDFPage? {
        guard let i = page.pdfIndex else { return nil }
        let url = folder(book.id).appendingPathComponent(page.pdfAsset ?? "original.pdf")
        if pdfCache[url] == nil { pdfCache[url] = PDFDocument(url: url) }
        return pdfCache[url]?.page(at: i)?.pageRef
    }


    static func thumbnailImage(_ data: Data, limit: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                       kCGImageSourceThumbnailMaxPixelSize: limit,
                                       kCGImageSourceCreateThumbnailWithTransform: true]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    func coverImage(_ book: Notebook) -> UIImage? {
        guard let photo = book.coverPhoto else { return nil }
        return UIImage(contentsOfFile: folder(book.id).appendingPathComponent(photo).path)
    }

    func updateCover(_ id: UUID, title: String, kind: CoverKind, imageData: Data?, removePhoto: Bool) -> Bool {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return false }
        var values = notes
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { values[i].title = name }
        values[i].cover = kind
        if removePhoto { values[i].coverPhoto = nil }
        var candidate: URL?
        do {
            if let imageData {
                let key = "cover-" + UUID().uuidString + ".jpg"
                let target = folder(id).appendingPathComponent(key)
                candidate = target
                guard let image = Self.thumbnailImage(imageData, limit: 900),
                      let jpeg = image.jpegData(compressionQuality: 0.86) else { throw DeskError.invalidImage }
                try jpeg.write(to: target, options: .atomic)
                values[i].coverPhoto = key
            }
            let oldPhoto = notes[i].coverPhoto
            try commit(values)
            if let oldPhoto, oldPhoto != values[i].coverPhoto { try? files.removeItem(at: folder(id).appendingPathComponent(oldPhoto)) }
            return true
        } catch {
            if let candidate { try? files.removeItem(at: candidate) }
            self.error = error.localizedDescription
            return false
        }
    }

    func preview(_ book: Notebook, _ page: Sheet) -> UIImage {
        let source = pdfPage(book, page)
        let image = photo(book, page)
        let logical = paperSize(source, photo: image)
        let scale = min(90 / logical.width, 110 / logical.height)
        let target = CGSize(width: max(1, logical.width * scale), height: max(1, logical.height * scale))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.5
        return UIGraphicsImageRenderer(size: target, format: format).image { result in
            let rect = CGRect(origin: .zero, size: target)
            drawPaper(result.cgContext, rect, style: page.style, pdf: source, photo: image)
            if let blocks = try? typed(book.id, page.id), !blocks.isEmpty {
                result.cgContext.saveGState()
                result.cgContext.scaleBy(x: scale, y: scale)
                drawTyped(blocks, paper: logical, in: result.cgContext)
                result.cgContext.restoreGState()
            }
            if let ink = try? loadInk(book.id, page.id), !ink.strokes.isEmpty {
                let b = ink.bounds.insetBy(dx: -1, dy: -1).intersection(CGRect(origin: .zero, size: logical))
                if !b.isEmpty {
                    ink.image(from: b, scale: max(0.1, scale * 1.5)).draw(in: CGRect(x: b.minX * scale,
                         y: b.minY * scale, width: b.width * scale, height: b.height * scale))
                }
            }
        }
    }


    private func textURL(_ book: UUID, _ page: UUID) -> URL {
        folder(book).appendingPathComponent(page.uuidString + ".text.json")
    }

    func typed(_ book: UUID, _ page: UUID) throws -> [TypedBlock] {
        let path = textURL(book, page)
        guard files.fileExists(atPath: path.path) else { return [] }
        return try JSONDecoder().decode([TypedBlock].self, from: Data(contentsOf: path))
    }

    func updateText(_ block: TypedBlock?, id: UUID, book: UUID, page: UUID) -> Bool {
        do {
            var current = try typed(book, page)
            if let block {
                if let i = current.firstIndex(where: { $0.id == id }) { current[i] = block }
                else { current.append(block) }
            } else { current.removeAll { $0.id == id } }
            try JSONEncoder().encode(current).write(to: textURL(book, page), options: .atomic)
            return true
        } catch {
            self.error = "Yazı kaydedilemedi: \(error.localizedDescription)"
            return false
        }
    }

    func loadInk(_ book: UUID, _ page: UUID) throws -> PKDrawing {
        let path = drawingURL(book, page)
        guard files.fileExists(atPath: path.path) else { return PKDrawing() }
        return try PKDrawing(data: Data(contentsOf: path))
    }

    func saveInk(_ drawing: PKDrawing, book: UUID, page: UUID) {
        do { try drawing.dataRepresentation().write(to: drawingURL(book, page), options: .atomic) }
        catch { self.error = "Not kaydedilemedi: \(error.localizedDescription)" }
    }

    func export(_ book: Notebook) throws -> URL {
        let exportFolder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: exportFolder, withIntermediateDirectories: false)
        let prohibited = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)
        let safeTitle = String(book.title.components(separatedBy: prohibited).joined(separator: "_").prefix(100))
        let destination = exportFolder.appendingPathComponent(safeTitle.isEmpty ? "Defter" : safeTitle).appendingPathExtension("pdf")
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: book.title]
        var renderError: Error?
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842), format: format)
        try renderer.writePDF(to: destination) { output in
            for page in book.pages {
                autoreleasepool {
                    guard renderError == nil else { return }
                    let source = pdfPage(book, page)
                    guard page.pdfIndex == nil || source != nil else { renderError = DeskError.invalidPDF; return }
                    let image = photo(book, page)
                    guard page.photoAsset == nil || image != nil else { renderError = DeskError.invalidImage; return }
                    let bounds = CGRect(origin: .zero, size: paperSize(source, photo: image))
                    output.beginPage(withBounds: bounds, pageInfo: [:])
                    drawPaper(output.cgContext, bounds, style: page.style, pdf: source, photo: image)
                    do {
                        let boxes = try typed(book.id, page.id)
                        drawTyped(boxes, paper: bounds.size, in: output.cgContext)
                        let ink = try loadInk(book.id, page.id)
                        if !ink.strokes.isEmpty {
                            // Render just the ink, keeping the original PDF/text as the page background.
                            let box = ink.bounds.insetBy(dx: -2, dy: -2).intersection(bounds)
                            if !box.isEmpty { ink.image(from: box, scale: 2).draw(in: box) }
                        }
                    } catch { renderError = error }
                }
            }
        }
        if let renderError {
            try? files.removeItem(at: exportFolder)
            throw renderError
        }
        return destination
    }
}

func paperSize(_ page: CGPDFPage?, photo: UIImage? = nil) -> CGSize {
    if let photo, photo.size.width > 0, photo.size.height > 0 {
        let factor = 842 / max(photo.size.width, photo.size.height)
        return CGSize(width: max(1, photo.size.width * factor), height: max(1, photo.size.height * factor))
    }
    guard let page else { return CGSize(width: 595, height: 842) }
    let size = page.getBoxRect(.cropBox).standardized.size
    let rotation = abs(page.rotationAngle) % 180
    let shown = rotation == 90 ? CGSize(width: size.height, height: size.width) : size
    guard shown.width > 0, shown.height > 0, shown.width.isFinite, shown.height.isFinite else {
        return CGSize(width: 595, height: 842)
    }
    let factor = min(1, 1400 / max(shown.width, shown.height))
    return CGSize(width: max(1, shown.width * factor), height: max(1, shown.height * factor))
}

func drawPaper(_ context: CGContext, _ rect: CGRect, style: Paper, pdf: CGPDFPage?, photo: UIImage? = nil) {
    context.saveGState()
    defer { context.restoreGState() }
    context.setFillColor(UIColor.white.cgColor)
    context.fill(rect)
    if let pdf {
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.concatenate(pdf.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: rect.size), rotate: 0, preserveAspectRatio: true))
        context.drawPDFPage(pdf)
    } else if let photo {
        UIGraphicsPushContext(context)
        photo.draw(in: rect)
        UIGraphicsPopContext()
    } else if style != .plain {
        context.setStrokeColor(UIColor(red: 0.84, green: 0.88, blue: 0.93, alpha: 1).cgColor)
        context.setLineWidth(0.55)
        let spacing = style == .grid ? 22.0 : 28.0
        for y in stride(from: 22.0, to: rect.height, by: spacing) {
            context.move(to: CGPoint(x: 0, y: y)); context.addLine(to: CGPoint(x: rect.width, y: y))
        }
        if style == .grid {
            for x in stride(from: 22.0, to: rect.width, by: spacing) {
                context.move(to: CGPoint(x: x, y: 0)); context.addLine(to: CGPoint(x: x, y: rect.height))
            }
        }
        context.strokePath()
    }
}


final class PaperView: UIView {
    var style: Paper = .plain
    var pdf: CGPDFPage?
    var photo: UIImage?
    var textBlocks: [TypedBlock] = []
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        drawPaper(context, bounds, style: style, pdf: pdf, photo: photo)
        drawTyped(textBlocks, paper: bounds.size, in: context)
    }
}

enum PenMode: String, CaseIterable, Identifiable {
    case pen, marker, eraser, dotted, text, laser, line, rectangle, ellipse, arrow, square, circle, triangle, diamond, hexagon, star
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pen: "Kalem"
        case .marker: "Fosforlu"
        case .eraser: "Silgi"
        case .dotted: "Noktalı"
        case .text: "Yazı"
        case .laser: "Lazer"
        case .line: "Çizgi"
        case .rectangle: "Dikdörtgen"
        case .ellipse: "Elips"
        case .arrow: "Ok"
        case .square: "Kare"
        case .circle: "Daire"
        case .triangle: "Üçgen"
        case .diamond: "Baklava"
        case .hexagon: "Altıgen"
        case .star: "Yıldız"
        }
    }
    var icon: String {
        switch self {
        case .pen: "pencil.tip"
        case .marker: "highlighter"
        case .eraser: "eraser"
        case .dotted: "ellipsis"
        case .text: "textformat"
        case .laser: "scope"
        case .line: "line.diagonal"
        case .rectangle: "rectangle"
        case .ellipse: "oval"
        case .arrow: "arrow.up.right"
        case .square: "square"
        case .circle: "circle"
        case .triangle: "triangle"
        case .diamond: "diamond"
        case .hexagon: "hexagon"
        case .star: "star"
        }
    }
    var usesOverlay: Bool {
        switch self { case .pen, .marker, .eraser: false; default: true }
    }
    static let shapes: [Self] = [.line, .rectangle, .square, .ellipse, .circle, .triangle, .diamond, .hexagon, .star, .arrow]
}

@MainActor final class PadControls: ObservableObject {
    weak var editor: ZoomPageView?
    func undo() { editor?.canvas.undoManager?.undo() }
    func redo() { editor?.canvas.undoManager?.redo() }
    func zoom(_ by: CGFloat) { editor?.zoom(by: by) }
    func resetZoom() { editor?.fit() }
    func placeShape(_ tool: PenMode, width: CGFloat, color: UIColor) {
        editor?.placeShape(tool, width: width, color: color)
    }
    func finish() {
        guard let canvas = editor?.canvas else { return }
        (canvas.delegate as? ZoomLayer.Coordinator)?.finish(canvas)
    }
}

final class ShapeOverlay: UIView {
    let preview = CAShapeLayer()
    let laserDot = CAShapeLayer()
    var mode: PenMode = .dotted { didSet { if oldValue != mode { clear() } } }
    var width: CGFloat = 3
    var color: UIColor = .label
    var pencilOnly = false
    var commit: ([PKStroke]) -> Void = { _ in }
    var placeText: (CGPoint) -> Void = { _ in }
    private var active: UITouch?
    private var points: [CGPoint] = []
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = false
        preview.fillColor = nil
        preview.lineCap = .round
        preview.lineJoin = .round
        layer.addSublayer(preview)
        laserDot.fillColor = UIColor.systemRed.cgColor
        laserDot.strokeColor = UIColor.white.cgColor
        laserDot.lineWidth = 1.15
        laserDot.opacity = 0
        layer.addSublayer(laserDot)
    }
    required init?(coder: NSCoder) { nil }


    static func lines(for mode: PenMode, points: [CGPoint]) -> [[CGPoint]] {
        guard var first = points.first, var last = points.last else { return [] }
        if mode == .dotted {
            return evenlySpaced(points, spacing: 10).map { p in [p, CGPoint(x: p.x + 0.18, y: p.y)] }
        }
        let actual = hypot(last.x - first.x, last.y - first.y)
        if actual < 6 {
            let at = first
            if [.line, .arrow].contains(mode) {
                first = CGPoint(x: at.x - 39, y: at.y)
                last = CGPoint(x: at.x + 39, y: at.y)
            } else {
                first = CGPoint(x: at.x - 35, y: at.y - 28)
                last = CGPoint(x: at.x + 35, y: at.y + 28)
            }
        }
        let dx = last.x - first.x, dy = last.y - first.y
        let box = CGRect(x: min(first.x, last.x), y: min(first.y, last.y), width: max(8, abs(dx)), height: max(8, abs(dy)))
        let mid = CGPoint(x: box.midX, y: box.midY)
        let short = min(box.width, box.height)
        func closed(_ p: [CGPoint]) -> [[CGPoint]] {
            guard let start = p.first else { return [] }
            return zip(p, p.dropFirst() + [start]).map { [$0.0, $0.1] }
        }
        func polynomial(count: Int, phase: CGFloat, alternating: Bool = false) -> [[CGPoint]] {
            let points = (0..<count).map { index in
                let t = 2 * CGFloat.pi * CGFloat(index) / CGFloat(count) + phase
                let r: CGFloat = alternating && index % 2 == 1 ? 0.44 : 1
                return CGPoint(x: mid.x + cos(t) * box.width * r / 2, y: mid.y + sin(t) * box.height * r / 2)
            }
            return closed(points)
        }
        func rectangle(_ rect: CGRect) -> [[CGPoint]] {
            closed([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                    CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)])
        }
        switch mode {
        case .line: return [[first, last]]
        case .rectangle: return rectangle(box)
        case .square: return rectangle(CGRect(x: mid.x - short / 2, y: mid.y - short / 2, width: short, height: short))
        case .ellipse, .circle:
            let rx = mode == .circle ? short / 2 : box.width / 2
            let ry = mode == .circle ? short / 2 : box.height / 2
            return [(0...64).map { i in
                let t = CGFloat(i) / 32 * .pi
                return CGPoint(x: mid.x + rx * cos(t), y: mid.y + ry * sin(t))
            }]
        case .triangle:
            return closed([CGPoint(x: mid.x, y: box.minY), CGPoint(x: box.maxX, y: box.maxY), CGPoint(x: box.minX, y: box.maxY)])
        case .diamond: return polynomial(count: 4, phase: -.pi / 2)
        case .hexagon: return polynomial(count: 6, phase: 0)
        case .star: return polynomial(count: 10, phase: -.pi / 2, alternating: true)
        case .arrow:
            let length = hypot(dx, dy), angle = atan2(dy, dx), head = min(21, length * 0.42)
            let left = CGPoint(x: last.x - head * cos(angle - .pi / 6), y: last.y - head * sin(angle - .pi / 6))
            let right = CGPoint(x: last.x - head * cos(angle + .pi / 6), y: last.y - head * sin(angle + .pi / 6))
            return [[first, last], [left, last], [last, right]]
        default: return []
        }
    }

    private static func evenlySpaced(_ points: [CGPoint], spacing: CGFloat) -> [CGPoint] {
        guard let first = points.first else { return [] }
        var result = [first]
        var carry: CGFloat = 0
        for (a, b) in zip(points, points.dropFirst()) {
            let d = hypot(b.x - a.x, b.y - a.y)
            if d <= 0.01 { continue }
            var next = spacing - carry
            while next <= d {
                let t = next / d
                result.append(CGPoint(x: a.x + t * (b.x - a.x), y: a.y + t * (b.y - a.y)))
                next += spacing
            }
            carry = spacing - (next - d)
        }
        return result
    }

    static func ink(_ mode: PenMode, points: [CGPoint], width: CGFloat, color: UIColor) -> [PKStroke] {
        lines(for: mode, points: points).map { segment in
            let values = segment.enumerated().map { i, p in
                PKStrokePoint(location: p, timeOffset: Double(i) * 0.016,
                              size: CGSize(width: width, height: width), opacity: 1,
                              force: 1, azimuth: 0, altitude: .pi / 2)
            }
            return PKStroke(ink: PKInk(.pen, color: color), path: PKStrokePath(controlPoints: values, creationDate: Date()))
        }
    }

    private func renderPreview() {
        let path = CGMutablePath()
        for line in Self.lines(for: mode, points: points) {
            guard let p = line.first else { continue }
            path.move(to: p); path.addLines(between: line)
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        preview.strokeColor = color.cgColor
        preview.lineWidth = width
        preview.path = path
        CATransaction.commit()
    }


    private func renderLaser() {
        guard let last = points.last else { return }
        let tail = Array(points.suffix(9))
        let path = CGMutablePath()
        if let first = tail.first { path.move(to: first); path.addLines(between: tail) }
        let dot = CGPath(ellipseIn: CGRect(x: last.x - 4.5, y: last.y - 4.5, width: 9, height: 9), transform: nil)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        preview.removeAnimation(forKey: "laserFade")
        laserDot.removeAnimation(forKey: "laserFade")
        preview.opacity = 0.8; laserDot.opacity = 1
        preview.strokeColor = UIColor.systemRed.cgColor
        preview.lineWidth = 3.2
        preview.path = path
        laserDot.path = dot
        CATransaction.commit()
    }

    private func fadeLaser() {
        for mark in [preview, laserDot] {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = mark.presentation()?.opacity ?? mark.opacity
            fade.toValue = 0
            fade.duration = 0.55
            CATransaction.begin(); CATransaction.setDisableActions(true)
            mark.opacity = 0
            CATransaction.commit()
            mark.add(fade, forKey: "laserFade")
        }
        active = nil
        points = []
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard active == nil, let touch = touches.first(where: { !pencilOnly || mode == .laser || mode == .text || $0.type == .pencil }) else { return }
        active = touch; points = [touch.location(in: self)]
        if mode == .laser { renderLaser() }
        else if mode != .text { renderPreview() }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let active, touches.contains(active), mode != .text else { return }
        let samples = mode == .dotted || mode == .laser ? (event?.coalescedTouches(for: active) ?? [active]) : [active]
        points.append(contentsOf: samples.map { $0.location(in: self) })
        if mode == .laser {
            if points.count > 16 { points.removeFirst(points.count - 16) }
            renderLaser()
        } else { renderPreview() }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let active, touches.contains(active) else { return }
        let at = active.location(in: self)
        if mode == .text { placeText(at); clear(); return }
        points.append(at)
        if mode == .laser { renderLaser(); fadeLaser(); return }
        commit(Self.ink(mode, points: points, width: width, color: color))
        clear()
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if mode == .laser { fadeLaser() } else { clear() }
    }
    func clear() {
        active = nil; points = []
        preview.removeAnimation(forKey: "laserFade")
        laserDot.removeAnimation(forKey: "laserFade")
        CATransaction.begin(); CATransaction.setDisableActions(true)
        preview.path = nil; laserDot.path = nil; preview.opacity = 1; laserDot.opacity = 0
        CATransaction.commit()
    }


}

final class ZoomPageView: UIView, UIScrollViewDelegate {
    let scroll = UIScrollView()
    let page = UIView()
    let paper = PaperView()
    let canvas = PKCanvasView()
    let overlay = ShapeOverlay()
    private var fittedTo: CGSize = .zero
    var logicalSize: CGSize = CGSize(width: 595, height: 842)

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.delegate = self
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.accessibilityIdentifier = "DefterZoom"
        scroll.panGestureRecognizer.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        scroll.panGestureRecognizer.minimumNumberOfTouches = 2
        scroll.delaysContentTouches = false
        scroll.canCancelContentTouches = true
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.accessibilityLabel = "Yazı alanı"
        paper.isUserInteractionEnabled = false
        addSubview(scroll)
        scroll.addSubview(page)
        page.addSubview(paper)
        page.addSubview(canvas)
        page.addSubview(overlay)
        page.clipsToBounds = true
        page.layer.borderWidth = 0.5
        page.layer.borderColor = UIColor.separator.cgColor
        overlay.commit = { [weak self] strokes in self?.add(strokes) }
    }

    required init?(coder: NSCoder) { nil }
    override func layoutSubviews() {
        super.layoutSubviews()
        scroll.frame = bounds
        guard bounds.size != fittedTo, bounds.width > 30, bounds.height > 28 else { return }
        fittedTo = bounds.size
        scroll.minimumZoomScale = 0.01
        scroll.maximumZoomScale = 8
        scroll.setZoomScale(1, animated: false)
        page.frame = CGRect(origin: .zero, size: logicalSize)
        paper.frame = page.bounds; canvas.frame = page.bounds; overlay.frame = page.bounds
        canvas.contentSize = logicalSize
        scroll.contentSize = logicalSize
        let minimum = min((bounds.width - 30) / logicalSize.width, (bounds.height - 28) / logicalSize.height)
        scroll.minimumZoomScale = minimum
        scroll.maximumZoomScale = max(4, minimum * 4)
        fit()
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { page }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerPage() }
    private func centerPage() {
        let x = max(0, (scroll.bounds.width - scroll.contentSize.width) / 2)
        let y = max(0, (scroll.bounds.height - scroll.contentSize.height) / 2)
        scroll.contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
    }
    func fit() {
        scroll.setZoomScale(scroll.minimumZoomScale, animated: false)
        centerPage()
        scroll.contentOffset = CGPoint(x: -scroll.contentInset.left, y: -scroll.contentInset.top)
    }
    func zoom(by multiplier: CGFloat) {
        let next = min(scroll.maximumZoomScale, max(scroll.minimumZoomScale, scroll.zoomScale * multiplier))
        let center = scroll.convert(CGPoint(x: scroll.bounds.midX, y: scroll.bounds.midY), to: page)
        let target = CGSize(width: scroll.bounds.width / next, height: scroll.bounds.height / next)
        scroll.zoom(to: CGRect(x: center.x - target.width / 2, y: center.y - target.height / 2,
                               width: target.width, height: target.height), animated: true)
    }
    func placeShape(_ tool: PenMode, width: CGFloat, color: UIColor) {
        let c = scroll.convert(CGPoint(x: scroll.bounds.midX, y: scroll.bounds.midY), to: page)
        let at = CGPoint(x: min(max(c.x, 40), max(40, logicalSize.width - 40)),
                         y: min(max(c.y, 35), max(35, logicalSize.height - 35)))
        add(ShapeOverlay.ink(tool, points: [at], width: width, color: color))
    }
    private func add(_ strokes: [PKStroke]) {
        guard !strokes.isEmpty else { return }
        replace(PKDrawing(strokes: canvas.drawing.strokes + strokes), undoable: true)
    }
    private func replace(_ drawing: PKDrawing, undoable: Bool) {
        if undoable {
            let before = canvas.drawing
            canvas.undoManager?.registerUndo(withTarget: self) { $0.replace(before, undoable: true) }
        }
        canvas.drawing = drawing
        (canvas.delegate as? ZoomLayer.Coordinator)?.flush(canvas)
    }
}

struct ZoomLayer: UIViewRepresentable {
    let initial: PKDrawing
    let style: Paper
    let pdf: CGPDFPage?
    let photo: UIImage?
    let mode: PenMode
    let color: UIColor
    let width: CGFloat
    let pencilOnly: Bool
    let controls: PadControls
    let pencilAction: (UIPencilPreferredAction) -> Void
    let textBlocks: [TypedBlock]
    let textTap: (CGPoint) -> Void
    let save: (PKDrawing) -> Void

    @MainActor final class Coordinator: NSObject, PKCanvasViewDelegate, UIPencilInteractionDelegate {
        var save: (PKDrawing) -> Void
        var pencilAction: (UIPencilPreferredAction) -> Void
        private var flushTask: Task<Void, Never>?
        private var dirty = false
        init(_ value: ZoomLayer) { save = value.save; pencilAction = value.pencilAction }
        func flush(_ view: PKCanvasView) {
            flushTask?.cancel()
            dirty = false
            save(view.drawing)
        }
        func finish(_ view: PKCanvasView) { if dirty { flush(view) } }
        func canvasViewDrawingDidChange(_ view: PKCanvasView) {
            dirty = true
            flushTask?.cancel()
            flushTask = Task { [weak self, weak view] in
                try? await Task.sleep(nanoseconds: 420_000_000)
                guard !Task.isCancelled, let self, let view else { return }
                self.finish(view)
            }
        }
        func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) { finish(canvasView) }
        func pencilInteractionDidTap(_ interaction: UIPencilInteraction) { pencilAction(UIPencilInteraction.preferredTapAction) }
        @available(iOS 17.5, *)
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
            pencilAction(UIPencilInteraction.preferredTapAction)
        }
        @available(iOS 17.5, *)
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            if squeeze.phase == .ended { pencilAction(UIPencilInteraction.preferredSqueezeAction) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> ZoomPageView {
        let view = ZoomPageView()
        view.logicalSize = paperSize(pdf, photo: photo)
        view.paper.style = style; view.paper.pdf = pdf; view.paper.photo = photo
        view.canvas.drawing = initial
        view.canvas.delegate = context.coordinator
        let interaction = UIPencilInteraction()
        interaction.delegate = context.coordinator
        view.addInteraction(interaction)
        controls.editor = view
        return view
    }

    func updateUIView(_ view: ZoomPageView, context: Context) {
        context.coordinator.save = save
        context.coordinator.pencilAction = pencilAction
        view.canvas.drawingPolicy = pencilOnly ? .pencilOnly : .anyInput
        view.canvas.drawingGestureRecognizer.isEnabled = !mode.usesOverlay
        view.scroll.panGestureRecognizer.minimumNumberOfTouches = pencilOnly ? 1 : 2
        view.overlay.isHidden = !mode.usesOverlay
        view.overlay.mode = mode; view.overlay.width = width; view.overlay.color = color
        view.overlay.pencilOnly = pencilOnly
        view.overlay.placeText = textTap
        if view.paper.textBlocks != textBlocks {
            view.paper.textBlocks = textBlocks
            view.paper.setNeedsDisplay()
        }
        switch mode {
        case .pen: view.canvas.tool = PKInkingTool(.pen, color: color, width: width)
        case .marker: view.canvas.tool = PKInkingTool(.marker, color: color, width: width * 4)
        case .eraser: view.canvas.tool = PKEraserTool(.bitmap)
        default: break
        }
    }

    static func dismantleUIView(_ uiView: ZoomPageView, coordinator: Coordinator) {
        coordinator.finish(uiView.canvas)
    }
}

@main struct AcikDefterApp: App {
    @StateObject private var desk = Desk()
    var body: some Scene {
        WindowGroup {
            LibraryView().environmentObject(desk)
                .tint(Color(red: 0.10, green: 0.43, blue: 0.40))
#if DEBUG
                .task { if CommandLine.arguments.contains("--verify-notes") { SmokeTest.report() } }
#endif
        }
    }
}


enum CoverKind: String, Codable, CaseIterable, Identifiable {
    case geometry, orbit, waves, terrain
    var id: String { rawValue }
    var name: String {
        switch self { case .geometry: "Geometri"; case .orbit: "Yörünge"; case .waves: "Dalgalar"; case .terrain: "Topoğrafya" }
    }
    var colors: [Color] {
        switch self {
        case .geometry: [Color(red: 0.10, green: 0.34, blue: 0.28), Color(red: 0.04, green: 0.18, blue: 0.16)]
        case .orbit: [Color(red: 0.31, green: 0.29, blue: 0.59), Color(red: 0.13, green: 0.10, blue: 0.31)]
        case .waves: [Color(red: 0.21, green: 0.32, blue: 0.62), Color(red: 0.10, green: 0.19, blue: 0.34)]
        case .terrain: [Color(red: 0.57, green: 0.27, blue: 0.21), Color(red: 0.32, green: 0.13, blue: 0.15)]
        }
    }
}

struct NotebookCover: View {
    let kind: CoverKind
    let image: UIImage?
    let title: String
    let pdf: Bool

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack(alignment: .bottomLeading) {
                Rectangle().fill(LinearGradient(colors: kind.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                if let image {
                    Image(uiImage: image).resizable().scaledToFill().frame(width: w, height: h).clipped()
                    Rectangle().fill(LinearGradient(colors: [.black.opacity(0.03), .black.opacity(0.82)],
                                                     startPoint: .top, endPoint: .bottom))
                } else {
                    art(w: w, h: h)
                }
                VStack(alignment: .leading, spacing: 9) {
                    Text(pdf ? "PDF DEFTERİ" : "NOT DEFTERİ")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .tracking(1.5).foregroundStyle(Color.white.opacity(0.74))
                    Text(title).font(.system(size: min(24, max(13, w * 0.125)), weight: .bold, design: .serif))
                        .lineLimit(2).minimumScaleFactor(0.75).foregroundStyle(.white)
                }.padding(.leading, w * 0.11).padding(.trailing, 11).padding(.bottom, h * 0.10)
                HStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.23)).frame(width: 8)
                    Rectangle().fill(.white.opacity(0.15)).frame(width: 1)
                    Spacer(minLength: 0)
                }
            }.clipped()
        }
        .aspectRatio(0.76, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(.white.opacity(0.2), lineWidth: 0.7) }
        .shadow(color: .black.opacity(0.16), radius: 5, y: 4)
    }

    @ViewBuilder private func art(w: CGFloat, h: CGFloat) -> some View {
        switch kind {
        case .geometry:
            Circle().fill(Color(red: 0.90, green: 0.72, blue: 0.38).opacity(0.85))
                .frame(width: w * 0.56).position(x: w * 0.65, y: h * 0.29)
            RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.54), lineWidth: 1.4)
                .frame(width: w * 0.50, height: w * 0.50).rotationEffect(.degrees(34))
                .position(x: w * 0.45, y: h * 0.33)
        case .orbit:
            ForEach(0..<4) { i in
                Ellipse().stroke(.white.opacity(0.58 - Double(i) * 0.1), lineWidth: 1)
                    .frame(width: w * (0.32 + Double(i) * 0.15), height: h * 0.25)
                    .rotationEffect(.degrees(-31)).position(x: w * 0.55, y: h * 0.32)
            }
            Circle().fill(Color.orange.opacity(0.88)).frame(width: w * 0.18)
                .position(x: w * 0.61, y: h * 0.27)
        case .waves, .terrain:
            Canvas { context, proposed in
                for index in 0..<12 {
                    let i = CGFloat(index)
                    var path = Path()
                    for x in stride(from: CGFloat(0), through: proposed.width + 2, by: 4) {
                        let p = CGPoint(x: x, y: proposed.height * 0.10 + sin(x / 30 + i * 0.21) * (8 + 2 * i) + i * 8)
                        if x == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    context.stroke(path, with: .color(.white.opacity(kind == .waves ? 0.38 : 0.31)), lineWidth: 1)
                }
            }
        }
    }
}

struct CoverEditor: View {
    @EnvironmentObject private var desk: Desk
    @Environment(\.dismiss) private var dismiss
    let book: Notebook?
    var onCreate: (UUID) -> Void = { _ in }
    @State private var picked: CoverKind = .geometry
    @State private var choice: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var existing: UIImage?
    @State private var draft: UIImage?
    @State private var removePhoto = false
    @State private var loading = false
    @State private var title = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    NotebookCover(kind: picked, image: removePhoto ? nil : draft ?? existing,
                                  title: title.isEmpty ? (book?.title ?? "Yeni Defter") : title, pdf: book?.hasPDF ?? false).frame(width: 200)
                    TextField("Defter adı", text: $title).textFieldStyle(.roundedBorder)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 126), spacing: 10)], spacing: 10) {
                        ForEach(CoverKind.allCases) { kind in
                            Button {
                                picked = kind
                                draft = nil; imageData = nil; removePhoto = true
                            } label: {
                                VStack(spacing: 5) {
                                    RoundedRectangle(cornerRadius: 7).fill(LinearGradient(colors: kind.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(height: 32)
                                    Text(kind.name).font(.caption.weight(.medium))
                                }.padding(9).overlay {
                                    RoundedRectangle(cornerRadius: 10).strokeBorder(kind == picked && (removePhoto || (draft ?? existing) == nil)
                                                                                   ? Color.accentColor : Color.secondary.opacity(0.25))
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                    PhotosPicker(selection: $choice, matching: .images) { Label("Fotoğrafı kapak yap", systemImage: "photo") }
                        .buttonStyle(.bordered)
                    if loading { ProgressView() }
                }.frame(maxWidth: 490).padding(25)
            }
            .navigationTitle(book == nil ? "Yeni defter" : "Kapağı düzenle").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(book == nil ? "Oluştur" : "Kaydet") {
                        if let book {
                            if desk.updateCover(book.id, title: title, kind: picked,
                                                imageData: imageData, removePhoto: removePhoto) { dismiss() }
                        } else if let id = desk.create(title, cover: picked, coverData: imageData) {
                            onCreate(id)
                            dismiss()
                        }
                    }.disabled(loading).fontWeight(.semibold)
                }
            }
            .onAppear {
                guard let book else { return }
                picked = book.cover ?? .geometry; title = book.title; existing = desk.coverImage(book)
            }
            .onChange(of: choice) { _, selected in
                guard let selected else { return }
                loading = true
                Task { @MainActor in
                    defer { loading = false; choice = nil }
                    if let data = try? await selected.loadTransferable(type: Data.self),
                       let preview = Desk.thumbnailImage(data, limit: 600) {
                        imageData = data; draft = preview; removePhoto = false
                    } else { desk.error = DeskError.invalidImage.localizedDescription }
                }
            }
        }.presentationDetents([.large])
    }
}

struct LibraryView: View {
    @EnvironmentObject private var desk: Desk
    @State private var route: [UUID] = []
    @State private var importing = false
    @State private var naming = false
    @State private var editing: Notebook?
    @State private var query = ""

    var books: [Notebook] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return q.isEmpty ? desk.notes : desk.notes.filter { $0.title.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        NavigationStack(path: $route) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .center, spacing: 18) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Açık Defter").font(.system(size: 36, weight: .bold, design: .serif))
                                .accessibilityAddTraits(.isHeader)
                            Text("\(desk.notes.count) defter").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Button { importing = true } label: { Label("PDF aç", systemImage: "doc.badge.plus") }
                            .buttonStyle(.bordered)
                        Button { naming = true } label: { Label("Yeni defter", systemImage: "plus") }
                            .buttonStyle(.borderedProminent)
                    }.controlSize(.large).disabled(!desk.available)

                    if !desk.notes.isEmpty {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                            TextField("Defterlerde ara", text: $query).textFieldStyle(.plain)
                            if !query.isEmpty {
                                Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Aramayı temizle")
                            }
                        }.padding(12)
                         .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }

                    if books.isEmpty {
                        ContentUnavailableView(desk.notes.isEmpty ? "İlk defterini aç" : "Defter bulunamadı",
                                               systemImage: desk.notes.isEmpty ? "books.vertical" : "magnifyingglass",
                                               description: Text(desk.notes.isEmpty ? "Boş bir defter oluştur veya bir PDF’den başla." : "Başka bir adla ara."))
                        .padding(.top, 34)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 146, maximum: 224), spacing: 22)], spacing: 22) {
                            ForEach(books) { book in
                                VStack(alignment: .leading, spacing: 6) {
                                    NavigationLink(value: book.id) {
                                        NotebookCover(kind: book.cover ?? .geometry, image: desk.coverImage(book),
                                                      title: book.title, pdf: book.hasPDF)
                                    }.buttonStyle(.plain).accessibilityLabel(book.title)
                                    HStack {
                                        Text("\(book.pages.count) sayfa").font(.caption).foregroundStyle(.secondary)
                                        Spacer()
                                        Button { editing = book } label: {
                                            Image(systemName: "ellipsis").frame(width: 38, height: 36)
                                        }.buttonStyle(.plain).accessibilityLabel("\(book.title) kapağını düzenle")
                                    }
                                }
                            }
                        }
                    }
                }.padding(.horizontal, 28).padding(.vertical, 24).frame(maxWidth: 1050)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                if desk.notes.contains(where: { $0.id == id }) {
                    Editor(bookID: id).toolbar(.visible, for: .navigationBar)
                }
            }
            .sheet(item: $editing) { CoverEditor(book: $0).environmentObject(desk) }
            .sheet(isPresented: $naming) {
                CoverEditor(book: nil) { route.append($0) }.environmentObject(desk)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
                switch result {
                case .success(let url): if let id = desk.openPDF(url) { route.append(id) }
                case .failure(let error): desk.error = error.localizedDescription
                }
            }
        }
        .alert("Açık Defter", isPresented: Binding(get: { desk.error != nil }, set: { if !$0 { desk.error = nil } })) {
            Button("Tamam") { desk.error = nil }
        } message: { Text(desk.error ?? "") }
    }
}

struct PageThumbnail: View {
    @EnvironmentObject private var desk: Desk
    let book: Notebook
    let page: Sheet
    let index: Int
    let selected: Bool
    @State private var image: UIImage?
    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(.white)
                if let image { Image(uiImage: image).resizable().scaledToFit() }
            }
            .frame(width: 71, height: 87)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4).strokeBorder(selected ? Color.accentColor : Color(uiColor: .separator),
                                                                lineWidth: selected ? 2 : 0.6)
            }
            Text("\(index + 1)").font(.caption.monospacedDigit().weight(selected ? .bold : .medium))
                .foregroundStyle(selected ? Color.accentColor : Color.secondary)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(selected ? Color.accentColor.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sayfa \(index + 1)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .task(id: selected) { image = desk.preview(book, page) }
    }
}

struct Editor: View {
    @EnvironmentObject private var desk: Desk
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controls = PadControls()
    let bookID: UUID
    @State private var index = 0
    @State private var mode: PenMode = .pen
    @State private var lastMode: PenMode = .pen
    @State private var beforeEraser: PenMode = .pen
    @State private var tint: Color = Color(red: 0.13, green: 0.20, blue: 0.28)
    @State private var width: CGFloat = 3
    @State private var pencilOnly = false
    @State private var palette = false
    @State private var output: URL?
    @State private var showingShare = false
    @State private var showingFiles = false
    @State private var showingPhotos = false
    @State private var photoSelection: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var showingThumbnails = true
    @State private var currentText: [TypedBlock] = []
    @State private var textPage: UUID?
    @State private var textSession: TextSession?

    var body: some View {
        if let book = desk.notes.first(where: { $0.id == bookID }), book.pages.indices.contains(index) {
            let page = book.pages[index]
            let pdf = desk.pdfPage(book, page)
            let photo = desk.photo(book, page)
            VStack(spacing: 0) {
                toolRow
                Divider()
                HStack(spacing: 0) {
                    if showingThumbnails { pageRail(book); Divider() }
                    PageSurface(book: book.id, page: page, pdf: pdf, photo: photo, mode: mode, color: UIColor(tint),
                                width: width, pencilOnly: pencilOnly, controls: controls, pencilAction: handlePencil,
                                textBlocks: textPage == page.id ? currentText : [],
                                textTap: { startText(page.id, at: $0, size: paperSize(pdf, photo: photo)) })
                        .id(page.id)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                Divider()
                pageBar(book)
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        controls.finish()
                        do { output = try desk.export(book); showingShare = true }
                        catch { desk.error = "PDF hazırlanamadı: \(error.localizedDescription)" }
                    } label: { Label("PDF dışa aktar", systemImage: "square.and.arrow.up") }
                }
            }
            .sheet(isPresented: $showingShare) {
                if let output { ShareSheet(url: output).presentationDetents([.medium, .large]) }
            }
            .sheet(item: $textSession) { session in
                TextComposer(original: session) { updated in
                    let success = desk.updateText(updated, id: session.id, book: bookID, page: session.page)
                    if success && textPage == session.page { readText(session.page) }
                    return success
                }
            }
            .task(id: page.id) { readText(page.id) }
            .photosPicker(isPresented: $showingPhotos, selection: $photoSelection, matching: .images)
            .onChange(of: photoSelection) { _, selected in
                guard let selected else { return }
                let position = index
                isLoadingPhoto = true
                Task { @MainActor in
                    defer { photoSelection = nil; isLoadingPhoto = false }
                    do {
                        guard let data = try await selected.loadTransferable(type: Data.self) else { throw DeskError.invalidImage }
                        controls.finish()
                        if let i = desk.insertPhotoData(data, book: bookID, after: position) { index = i }
                    } catch { desk.error = error.localizedDescription }
                }
            }
            .fileImporter(isPresented: $showingFiles, allowedContentTypes: [.pdf, .image]) { result in
                controls.finish()
                switch result {
                case .success(let url):
                    let pdf = UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true
                    if let i = pdf ? desk.insertPDF(url, book: bookID, after: index)
                        : desk.insertPhotoURL(url, book: bookID, after: index) { index = i }
                case .failure(let error): desk.error = error.localizedDescription
                }
            }
            .onChange(of: scenePhase) { _, phase in if phase != .active { controls.finish() } }
        }
    }

    private func readText(_ page: UUID) {
        do { currentText = try desk.typed(bookID, page); textPage = page }
        catch { currentText = []; textPage = nil; desk.error = "Sayfanın yazısı okunamadı. Mevcut kayıt korunuyor." }
    }

    private func startText(_ page: UUID, at: CGPoint, size: CGSize) {
        controls.finish()
        guard textPage == page else { return }
        if let match = currentText.reversed().first(where: { $0.frame(on: size).insetBy(dx: -4, dy: -4).contains(at) }) {
            textSession = TextSession(page: page, block: match, alreadyExists: true)
        } else {
            let from = CGPoint(x: min(max(7, at.x), max(7, size.width - 100)),
                               y: min(max(5, at.y), max(5, size.height - 70)))
            textSession = TextSession(page: page, block: TypedBlock(x: from.x, y: from.y), alreadyExists: false)
        }
    }

    private func select(_ tool: PenMode) {
        guard tool != mode else { return }
        if tool == .eraser { beforeEraser = mode }
        lastMode = mode
        mode = tool
    }

    private func handlePencil(_ action: UIPencilPreferredAction) {
        if action == .switchEraser { select(mode == .eraser ? beforeEraser : .eraser) }
        else if action == .switchPrevious { select(lastMode) }
        else if action == .showColorPalette || action == .showInkAttributes { palette.toggle() }
        else if #available(iOS 17.5, *), action == .showContextualPalette { palette.toggle() }
    }


    private func pageRail(_ book: Notebook) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 5) {
                Text("Sayfalar").font(.caption.bold())
                Spacer(minLength: 0)
                Text("\(book.pages.count)").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }.padding(.horizontal, 10).padding(.vertical, 11)
            Divider()
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(book.pages.enumerated()), id: \.element.id) { i, page in
                            Button {
                                controls.finish()
                                index = i
                            } label: {
                                PageThumbnail(book: book, page: page, index: i, selected: i == index)
                            }.buttonStyle(.plain)
                             .accessibilityIdentifier("DefterSayfa-\(i + 1)")
                             .id(page.id)
                        }
                    }.padding(6)
                }
                .onAppear { if index > 0 { reader.scrollTo(book.pages[index].id, anchor: .center) } }
                .onChange(of: index) { _, value in
                    if book.pages.indices.contains(value) {
                        withAnimation(.easeInOut(duration: 0.2)) { reader.scrollTo(book.pages[value].id, anchor: .center) }
                    }
                }
            }
        }
        .frame(width: 108)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private func pageBar(_ book: Notebook) -> some View {
        HStack(spacing: 16) {
            Button { showingThumbnails.toggle() } label: {
                Label(showingThumbnails ? "Sayfaları gizle" : "Sayfaları göster", systemImage: "sidebar.left")
                    .labelStyle(.iconOnly)
            }.accessibilityLabel(showingThumbnails ? "Sayfaları gizle" : "Sayfaları göster")
            Text("\(index + 1) / \(book.pages.count)").monospacedDigit().foregroundStyle(.secondary)
            if mode == .laser { Label("Lazer açık", systemImage: "scope").font(.caption).foregroundStyle(.red).lineLimit(1) }
            Spacer()
            Button { controls.zoom(0.8) } label: { Image(systemName: "minus.magnifyingglass") }.accessibilityLabel("Uzaklaştır")
            Button { controls.resetZoom() } label: { Image(systemName: "arrow.down.right.and.arrow.up.left") }.accessibilityLabel("Sayfayı sığdır")
            Button { controls.zoom(1.25) } label: { Image(systemName: "plus.magnifyingglass") }.accessibilityLabel("Yakınlaştır")
            Spacer(minLength: 0)
            if isLoadingPhoto { ProgressView() }
            Menu {
                ForEach(Paper.allCases, id: \.self) { paper in
                    Button(paper.title, systemImage: "plus.rectangle") {
                        controls.finish()
                        if let i = desk.append(to: bookID, after: index, paper: paper) { index = i }
                    }
                }
                Divider()
                Button("Fotoğraflar’dan ekle", systemImage: "photo") { showingPhotos = true }
                Button("Dosyalar’dan PDF veya fotoğraf", systemImage: "folder") { showingFiles = true }
            } label: { Label("Ekle", systemImage: "plus.rectangle") }
        }
        .font(.headline).padding(.horizontal, 18).padding(.vertical, 12).background(.bar)
    }

    private func toolButton(_ tool: PenMode) -> some View {
        Button { select(tool) } label: {
            Image(systemName: tool.icon)
                .font(.title3)
                .frame(width: 40, height: 40)
                .background(mode == tool ? Color.accentColor.opacity(0.17) : .clear,
                            in: RoundedRectangle(cornerRadius: 9))
        }
        .accessibilityLabel(tool.title)
        .accessibilityAddTraits(mode == tool ? .isSelected : [])
    }

    private var toolRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach([PenMode.pen, .marker, .eraser, .dotted, .text, .laser]) { toolButton($0) }
                Divider().frame(height: 25)
                ForEach([PenMode.rectangle, .circle, .triangle]) { toolButton($0) }
                Menu {
                    ForEach(PenMode.shapes) { tool in Button(tool.title, systemImage: tool.icon) { select(tool) } }
                } label: {
                    Label("Şekiller", systemImage: mode.usesOverlay && mode != .dotted ? mode.icon : "square.on.circle")
                        .padding(.horizontal, 8).frame(height: 40)
                        .background(PenMode.shapes.contains(mode) ? Color.accentColor.opacity(0.17) : .clear,
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                Divider().frame(height: 25)
                if PenMode.shapes.contains(mode) {
                    Button { controls.placeShape(mode, width: width, color: UIColor(tint)) } label: {
                        Image(systemName: "plus.circle").font(.title3).frame(width: 38, height: 40)
                    }.accessibilityLabel("Şekli sayfanın ortasına koy")
                }
                Button { palette.toggle() } label: {
                    Circle().fill(tint).frame(width: 23, height: 23)
                        .overlay { Circle().strokeBorder(.secondary.opacity(0.35), lineWidth: 1) }
                        .frame(width: 42, height: 40)
                }.accessibilityLabel("Renk ve kalınlık")
                 .popover(isPresented: $palette, arrowEdge: .top) { colorPanel }
                Divider().frame(height: 25)
                Button { controls.undo() } label: { Image(systemName: "arrow.uturn.backward").frame(width: 36, height: 40) }
                    .accessibilityLabel("Geri al")
                Button { controls.redo() } label: { Image(systemName: "arrow.uturn.forward").frame(width: 36, height: 40) }
                    .accessibilityLabel("Yinele")
                Toggle("Sadece Pencil", isOn: $pencilOnly).fixedSize()
            }.buttonStyle(.plain).padding(.horizontal, 13).padding(.vertical, 5)
        }.scrollIndicators(.hidden).background(.bar)
    }

    private var colorPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Renk ve kalınlık").font(.headline)
            HStack(spacing: 10) {
                preset("Siyah", Color(red: 0.13, green: 0.20, blue: 0.28))
                preset("Mavi", .blue)
                preset("Yeşil", .green)
                preset("Kırmızı", .red)
                preset("Mor", .purple)
                preset("Sarı", .yellow)
            }
            ColorPicker("Özel renk", selection: $tint, supportsOpacity: false)
            HStack {
                Text("Kalınlık")
                Slider(value: $width, in: 1...14, step: 1).accessibilityLabel("Kalem kalınlığı")
                Text("\(Int(width))").monospacedDigit().frame(minWidth: 24)
            }
        }.padding(18).frame(width: 320)
    }

    private func preset(_ name: String, _ color: Color) -> some View {
        Button {
            tint = color
            if mode == .eraser { select(beforeEraser) }
        } label: {
            Circle().fill(color).frame(width: 33, height: 33)
                .overlay { Circle().strokeBorder(tint == color ? Color(uiColor: .label) : .clear, lineWidth: 2) }
        }.buttonStyle(.plain).accessibilityLabel(name)
    }
}

struct PageSurface: View {
    @EnvironmentObject private var desk: Desk
    let book: UUID
    let page: Sheet
    let pdf: CGPDFPage?
    let photo: UIImage?
    let mode: PenMode
    let color: UIColor
    let width: CGFloat
    let pencilOnly: Bool
    let controls: PadControls
    let pencilAction: (UIPencilPreferredAction) -> Void
    let textBlocks: [TypedBlock]
    let textTap: (CGPoint) -> Void
    @State private var initial: PKDrawing?
    @State private var unreadable = false

    var body: some View {
        Group {
            if (page.pdfIndex != nil && pdf == nil) || (page.photoAsset != nil && photo == nil) {
                ContentUnavailableView("Kaynak dosya açılamadı", systemImage: "doc.badge.ellipsis")
            } else if let initial {
                ZoomLayer(initial: initial, style: page.style, pdf: pdf, photo: photo, mode: mode,
                          color: color, width: width, pencilOnly: pencilOnly, controls: controls,
                          pencilAction: pencilAction, textBlocks: textBlocks,
                          textTap: textTap) { desk.saveInk($0, book: book, page: page.id) }
            } else if unreadable {
                Text("Bu sayfanın mürekkebi açılamadı. Kayıt korunuyor.").padding().background(.regularMaterial)
            } else {
                ProgressView()
            }
        }.task {
            do { initial = try desk.loadInk(book, page.id) }
            catch { unreadable = true }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}


#if DEBUG
@MainActor enum SmokeTest {
    enum Failure: Error { case check(String) }
    static func require(_ value: Bool, _ why: String) throws {
        if !value { throw Failure.check(why) }
    }

    static func report() {
        let marker = FileManager.default.temporaryDirectory.appendingPathComponent("acikdefter-verify.txt")
        do {
            try run()
            try "PASS: notebook, 120 new pages, PDF import and original preservation, reopened ink, page order, annotated PDF, inserted photo/PDF, tap/drag shape/dots, thumbnails, cover at creation, editable text/PDF and nonpersistent laser.\n".write(to: marker, atomically: true, encoding: .utf8)
        } catch {
            try? "FAIL: \(error)\n".write(to: marker, atomically: true, encoding: .utf8)
        }
    }

    static func run() throws {
        let fm = FileManager.default
        let test = fm.temporaryDirectory.appendingPathComponent("notes-test-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: test, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: test) }
        let root = test.appendingPathComponent("storage")
        let desk = Desk(root: root)
        guard let empty = desk.create("Kotasız", paper: .ruled) else { throw Failure.check("create") }
        for i in 0..<120 { try require(desk.append(to: empty, after: i, paper: .grid) == i + 1, "page \(i + 1)") }
        try require(desk.notes.first?.pages.count == 121, "121 pages retained")

        let fixture = test.appendingPathComponent("Ders.pdf")
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 600)
        try UIGraphicsPDFRenderer(bounds: bounds).writePDF(to: fixture) { canvas in
            canvas.beginPage()
            ("UEBUNGSBLATT A" as NSString).draw(at: CGPoint(x: 26, y: 28), withAttributes: [.font: UIFont.systemFont(ofSize: 26)])
            canvas.beginPage()
            ("UEBUNGSBLATT B" as NSString).draw(at: CGPoint(x: 26, y: 28), withAttributes: [.font: UIFont.systemFont(ofSize: 26)])
        }
        let original = try Data(contentsOf: fixture)
        guard let id = desk.openPDF(fixture), let imported = desk.notes.first, let page = imported.pages.first else {
            throw Failure.check("PDF import")
        }
        try require(imported.id == id && imported.pages.count == 2, "import page count")

        let points = stride(from: 40, through: 180, by: 20).enumerated().map { i, x in
            PKStrokePoint(location: CGPoint(x: x, y: 160), timeOffset: Double(i) * 0.02,
                          size: CGSize(width: 14, height: 14), opacity: 1, force: 1,
                          azimuth: 0, altitude: .pi / 2)
        }
        let stroke = PKStroke(ink: PKInk(.pen, color: .red), path: PKStrokePath(controlPoints: points, creationDate: Date()))
        let drawing = PKDrawing(strokes: [stroke])
        desk.saveInk(drawing, book: id, page: page.id)
        try require(desk.append(to: id, after: 0, paper: .plain) == 1, "insert sheet")
        let typed = TypedBlock(text: "Klavyeyle not", x: 25, y: 80, size: 23, face: .mono, tone: .blue, bold: true)
        try require(desk.updateText(typed, id: typed.id, book: id, page: page.id), "typed note saved")
        try require(ShapeOverlay.ink(.laser, points: [CGPoint(x: 10, y: 10)], width: 3, color: .red).isEmpty,
                    "laser never generates stored ink")
        let reopened = Desk(root: root)
        let restoredText = try reopened.typed(id, page.id)
        try require(restoredText == [typed], "typed note and font reopen")
        guard let retained = reopened.notes.first(where: { $0.id == id }) else { throw Failure.check("persist index") }
        try require(retained.pages.map(\.pdfIndex) == [0, nil, 1], "reopened page order")
        let loaded = try reopened.loadInk(id, page.id)
        try require(loaded.strokes.count == 1, "reopened drawing")
        let exported = try reopened.export(retained)
        defer { try? fm.removeItem(at: exported.deletingLastPathComponent()) }
        guard let pdf = PDFDocument(url: exported), pdf.pageCount == 3, let first = pdf.page(at: 0) else {
            throw Failure.check("export three pages")
        }
        try require(first.string?.contains("UEBUNGSBLATT A") == true, "source PDF text stays on page 1")
        try require(first.string?.contains("Klavyeyle not") == true, "typed block searchable in exported PDF")
        try require(pdf.page(at: 2)?.string?.contains("UEBUNGSBLATT B") == true, "source PDF text stays on page 3")
        try require(hasRed(in: first.thumbnail(of: CGSize(width: 200, height: 300), for: .cropBox)), "ink visible in exported PDF")
        try require(!hasRed(in: pdf.page(at: 1)?.thumbnail(of: CGSize(width: 200, height: 300), for: .cropBox)), "inserted page remains blank")
        let remainingOriginal = try Data(contentsOf: fixture)
        try require(original == remainingOriginal, "original unchanged")
        let sample = UIGraphicsImageRenderer(size: CGSize(width: 160, height: 80)).image { ctx in
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 160, height: 80))
        }
        let photoData = sample.pngData() ?? Data()
        guard let custom = reopened.create("Kapakla Başla", cover: .waves, coverData: photoData),
              let customBook = reopened.notes.first(where: { $0.id == custom }) else {
            throw Failure.check("create with photo cover")
        }
        try require(customBook.cover == .waves && reopened.coverImage(customBook) != nil, "cover applied during creation")
        try require(reopened.insertPhotoData(photoData, book: id, after: 0) == 1, "insert photo")
        try require(reopened.insertPDF(fixture, book: id, after: 1) == 2, "insert PDF into existing notebook")
        let upgraded = Desk(root: root)
        guard let mixed = upgraded.notes.first(where: { $0.id == id }) else { throw Failure.check("mixed notebook reopened") }
        try require(mixed.pages.count == 6 && mixed.pages[1].photoAsset != nil && mixed.pages[2].pdfAsset != nil, "mixed pages recorded")
        try require(upgraded.photo(mixed, mixed.pages[1]) != nil, "saved photo reloads")
        try require(upgraded.pdfPage(mixed, mixed.pages[2]) != nil && upgraded.pdfPage(mixed, mixed.pages[0]) != nil, "both PDF sources survive")
        let mixExport = try upgraded.export(mixed)
        defer { try? fm.removeItem(at: mixExport.deletingLastPathComponent()) }
        try require(PDFDocument(url: mixExport)?.pageCount == 6, "mixed export page count")

        let corners = [CGPoint(x: 20, y: 20), CGPoint(x: 120, y: 80)]
        try require(ShapeOverlay.ink(.rectangle, points: corners, width: 3, color: .blue).count == 4, "rectangle stroke")
        try require(ShapeOverlay.ink(.ellipse, points: corners, width: 3, color: .blue).count == 1, "ellipse stroke")
        try require(ShapeOverlay.ink(.arrow, points: corners, width: 3, color: .blue).count == 3, "arrow strokes")
        for shape in PenMode.shapes {
            let ink = ShapeOverlay.ink(shape, points: [CGPoint(x: 200, y: 200)], width: 5, color: .red)
            try require(!ink.isEmpty, "tap places \(shape)")
        }
        try require(upgraded.updateCover(id, title: "Test Defteri", kind: .orbit, imageData: photoData, removePhoto: false), "save photo cover")
        let withCover = Desk(root: root)
        guard let covered = withCover.notes.first(where: { $0.id == id }) else { throw Failure.check("reopen photo cover") }
        try require(covered.cover == .orbit && covered.title == "Test Defteri" && withCover.coverImage(covered) != nil, "cover restored")
        try require(withCover.preview(covered, covered.pages[0]).size.width > 0, "thumb renders")
        let dotted = ShapeOverlay.ink(.dotted, points: [CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 10)], width: 3, color: .blue)
        try require(dotted.count == 6, "dotted line has six separated dots")
        let zoom = ZoomPageView(frame: CGRect(x: 0, y: 0, width: 640, height: 700))
        zoom.layoutSubviews()
        let previous = zoom.scroll.zoomScale
        zoom.scroll.setZoomScale(previous * 1.8, animated: false)
        try require(zoom.scroll.zoomScale > previous && zoom.canvas.bounds.size == zoom.logicalSize, "zoom preserves writing coordinates")
        zoom.fit()
        try require(abs(zoom.scroll.zoomScale - previous) < 0.02, "fit restores page scale")

    }

    static func hasRed(in image: UIImage?) -> Bool {
        guard let source = image?.cgImage else { return false }
        let w = 100, h = 150
        var px = [UInt8](repeating: 0, count: w * h * 4)
        return px.withUnsafeMutableBytes { block in
            guard let ctx = CGContext(data: block.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let bytes = block.bindMemory(to: UInt8.self).baseAddress else { return false }
            ctx.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))
            return stride(from: 0, to: w * h * 4, by: 4).contains {
                bytes[$0] > 170 && bytes[$0 + 1] < 115 && bytes[$0 + 2] < 115
            }
        }
    }
}
#endif
