import AppKit
import AVFoundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers
import Vision
import CoreImage

/// Les conversions de Cyril (Files.swift, copie du 23/12/2026), sans rien changer à leur fonctionnement.
/// Converting files dropped on the notch. Everything here runs locally with macOS's
/// own frameworks and tools (ImageIO, AVFoundation, PDFKit, afconvert, textutil, ditto), without the model.
enum FileKind { case image, video, audio, pdf, document, text, archive, other

    init(_ url: URL) {
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue, url.pathExtension != "rtfd" { self = .other; return }
        guard let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { self = .other; return }
        if type.conforms(to: .pdf) { self = .pdf }
        else if type.conforms(to: .image) { self = .image }
        else if type.conforms(to: .movie) || type.conforms(to: .video) { self = .video }
        else if type.conforms(to: .audio) { self = .audio }
        else if type.conforms(to: .zip) { self = .archive }
        else if type.conforms(to: .rtf) || type.conforms(to: .rtfd) || type.conforms(to: .html) || type.conforms(to: .webArchive)
                    || ["doc", "docx", "odt", "wordml"].contains(url.pathExtension.lowercased()) { self = .document }
        else if type.conforms(to: .text) || type.conforms(to: .sourceCode) || type.conforms(to: .json) || type.conforms(to: .xml) { self = .text }
        else { self = .other }
    }

    var label: String {
        switch self {
        case .image: return "image"
        case .video: return "vidéo"
        case .audio: return "audio"
        case .pdf: return "PDF"
        case .document: return "document"
        case .text: return "texte"
        case .archive: return "archive"
        case .other: return "fichier"
        }
    }
}

struct FileFormat: Hashable, Identifiable {
    let id: String          // also the extension written
    let label: String
    var kind: Kind = .convert
    enum Kind: Hashable { case convert, firstFrame, audioTrack, pages, zip, unzip, shrink, ocr, cutout, clean }

    static let png = FileFormat(id: "png", label: "PNG"), jpeg = FileFormat(id: "jpg", label: "JPEG"),
               heic = FileFormat(id: "heic", label: "HEIC"), avif = FileFormat(id: "avif", label: "AVIF"),
               tiff = FileFormat(id: "tiff", label: "TIFF"), gif = FileFormat(id: "gif", label: "GIF"),
               bmp = FileFormat(id: "bmp", label: "BMP"), pdf = FileFormat(id: "pdf", label: "PDF"),
               mp4 = FileFormat(id: "mp4", label: "MP4"), mov = FileFormat(id: "mov", label: "MOV"),
               m4v = FileFormat(id: "m4v", label: "M4V"), hevc = FileFormat(id: "hevc", label: "HEVC"),
               m4a = FileFormat(id: "m4a", label: "M4A"), wav = FileFormat(id: "wav", label: "WAV"),
               aiff = FileFormat(id: "aiff", label: "AIFF"), flac = FileFormat(id: "flac", label: "FLAC"),
               txt = FileFormat(id: "txt", label: "Texte"), rtf = FileFormat(id: "rtf", label: "RTF"),
               docx = FileFormat(id: "docx", label: "Word"), odt = FileFormat(id: "odt", label: "ODT"),
               html = FileFormat(id: "html", label: "HTML"),
               frame = FileFormat(id: "png", label: "Image", kind: .firstFrame),
               sound = FileFormat(id: "m4a", label: "Son seul", kind: .audioTrack),
               pagesPNG = FileFormat(id: "png", label: "Pages PNG", kind: .pages),
               pagesJPEG = FileFormat(id: "jpg", label: "Pages JPEG", kind: .pages),
               zip = FileFormat(id: "zip", label: "ZIP", kind: .zip),
               unzip = FileFormat(id: "", label: "Extraire", kind: .unzip),
               shrink = FileFormat(id: "", label: "Réduire", kind: .shrink),
               ocr = FileFormat(id: "txt", label: "Lire le texte", kind: .ocr),
               cutout = FileFormat(id: "png", label: "Détourer", kind: .cutout),
               clean = FileFormat(id: "", label: "Sans infos", kind: .clean)

    var symbol: String {
        switch kind {
        case .firstFrame: return "photo"
        case .audioTrack: return "waveform"
        case .pages: return "doc.richtext"
        case .zip: return "doc.zipper"
        case .unzip: return "archivebox"
        case .shrink: return "arrow.down.right.and.arrow.up.left"
        case .ocr: return "text.viewfinder"
        case .cutout: return "person.crop.rectangle"
        case .clean: return "location.slash"
        case .convert:
            switch id {
            case "png", "jpg", "heic", "avif", "tiff", "gif", "bmp": return "photo"
            case "mp4", "mov", "m4v", "hevc": return "film"
            case "m4a", "wav", "aiff", "flac": return "waveform"
            case "pdf": return "doc.richtext"
            default: return "doc.text"
            }
        }
    }
}

enum FileTools {
    /// The conversions offered for a set of files: those every file accepts.
    static func targets(for urls: [URL]) -> [FileFormat] {
        guard let first = urls.first else { return [] }
        var common = targets(for: first)
        for url in urls.dropFirst() { let next = Set(targets(for: url)); common = common.filter { next.contains($0) } }
        return common
    }

    static func targets(for url: URL) -> [FileFormat] {
        let ext = url.pathExtension.lowercased()
        func except(_ list: [FileFormat]) -> [FileFormat] {
            list.filter { $0.kind != .convert || ($0.id != ext && !(ext == "jpeg" && $0.id == "jpg") && !(ext == "tif" && $0.id == "tiff") && !(ext == "aif" && $0.id == "aiff")) }
        }
        switch FileKind(url) {
        case .image: return except([.shrink, .cutout, .ocr, .png, .jpeg, .heic, .pdf, .avif] + (ext == "gif" ? [] : [.clean]) + [.tiff, .gif, .bmp, .zip])
        case .video: return except([.shrink, .mp4, .mov, .hevc, .m4v, .sound, .frame, .zip])
        case .audio: return except([.m4a, .wav, .aiff, .flac, .zip])
        case .pdf: return [.txt, .ocr, .pagesPNG, .pagesJPEG, .zip]
        case .document: return except([.pdf, .docx, .txt, .rtf, .odt, .html, .zip])
        case .text: return except([.pdf, .rtf, .docx, .html, .zip])
        case .archive: return [.unzip]
        case .other: return [.zip]
        }
    }

    /// A free name next to the original, or in the fallback folder if that one cannot be written.
    static func destination(for source: URL, ext: String, suffix: String = "") -> URL {
        var folder = source.deletingLastPathComponent()
        if !FileManager.default.isWritableFile(atPath: folder.path) { folder = Storage.folder }
        let base = source.deletingPathExtension().lastPathComponent + suffix
        return Storage.free(folder.appendingPathComponent(base + (ext.isEmpty ? "" : "." + ext)))
    }

    /// Converts into a temporary file, then moves it next to the original (or into the fallback folder).
    static func convert(_ source: URL, to format: FileFormat, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("aeronotch-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let ext = format.id == "hevc" ? "mov" : format.kind == .shrink ? shrinkExtension(source) : format.kind == .clean ? cleanExtension(source) : format.id
        let suffixes: [FileFormat.Kind: String] = [.firstFrame: " (image)", .audioTrack: " (son)", .shrink: " (réduit)", .ocr: " (texte)", .cutout: " (détouré)", .clean: " (sans infos)"]
        let suffix = suffixes[format.kind] ?? (format.id == "hevc" ? " (HEVC)" : "")
        var temporary = scratch.appendingPathComponent(source.deletingPathExtension().lastPathComponent + suffix)
        if format.kind != .pages && format.kind != .unzip { temporary.appendPathExtension(ext) }
        let output = temporary
        switch format.kind {
        case .convert:
            switch FileKind(source) {
            case .image: try convertImage(source, to: format, at: temporary)
            case .video: try await exportVideo(source, preset: format.id == "hevc" ? AVAssetExportPresetHEVCHighestQuality : AVAssetExportPresetHighestQuality,
                                                type: ["mp4": .mp4, "m4v": .m4v][format.id] ?? .mov, to: temporary, progress: progress)
            case .audio: try await run("/usr/bin/afconvert", audioArguments(format.id) + [source.path, temporary.path])
            case .pdf where format.id == "txt":
                guard let text = PDFDocument(url: source)?.string, !text.isEmpty else { throw MacProblem("Ce PDF ne contient pas de texte (c’est peut-être un scan).") }
                try text.write(to: temporary, atomically: true, encoding: .utf8)
            case .document, .text:
                if format.id == "pdf" { try await MainActor.run { try printPDF(source, to: output) } }
                else { try await run("/usr/bin/textutil", ["-convert", format.id, "-output", temporary.path, source.path]) }
            default: throw MacProblem("Conversion impossible pour ce type de fichier.")
            }
        case .firstFrame:
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: source))
            generator.appliesPreferredTrackTransform = true
            let duration = try await AVURLAsset(url: source).load(.duration)
            let (image, _) = try await generator.image(at: CMTime(seconds: min(1, duration.seconds / 2), preferredTimescale: 600))
            try write(image, type: .png, to: temporary)
        case .audioTrack:
            guard try await !AVURLAsset(url: source).loadTracks(withMediaType: .audio).isEmpty else { throw MacProblem("Cette vidéo n’a pas de son.") }
            try await exportVideo(source, preset: AVAssetExportPresetAppleM4A, type: .m4a, to: temporary, progress: progress)
        case .pages:
            try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
            try renderPages(source, type: format.id == "png" ? .png : .jpeg, into: temporary, progress: progress)
        case .zip:
            // A folder keeps its own name inside the archive; a single file goes at the root.
            var isFolder: ObjCBool = false
            FileManager.default.fileExists(atPath: source.path, isDirectory: &isFolder)
            try await run("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc"] + (isFolder.boolValue ? ["--keepParent"] : []) + [source.path, temporary.path])
        case .unzip:
            try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
            try await run("/usr/bin/ditto", ["-x", "-k", source.path, temporary.path])
        case .shrink:
            if FileKind(source) == .video { try await shrinkVideo(source, to: temporary, progress: progress) }
            else { try shrinkImage(source, to: temporary) }
        case .ocr:
            let text = try await Task.detached { try recognizeText(source, progress: progress) }.value
            try text.write(to: temporary, atomically: true, encoding: .utf8)
            await MainActor.run { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
        case .cutout:
            try await Task.detached { try cutOut(source, to: output) }.value
        case .clean:
            try cleanImage(source, to: temporary)
        }
        guard FileManager.default.fileExists(atPath: temporary.path) else { throw MacProblem("La conversion n’a produit aucun fichier.") }
        let pathExtension = temporary.pathExtension
        let final = format.kind == .pages ? destination(for: source, ext: "", suffix: " (pages)")
                  : format.kind == .unzip ? destination(for: source, ext: "", suffix: "")
                  : destination(for: source, ext: pathExtension, suffix: suffix)
        do { try FileManager.default.moveItem(at: temporary, to: final) }
        catch {
            // The original's folder refused (macOS privacy): keep the result in the fallback folder.
            let fallback = Storage.free(Storage.folder.appendingPathComponent(final.lastPathComponent))
            try FileManager.default.moveItem(at: temporary, to: fallback)
            progress(1)
            return fallback
        }
        progress(1)
        return final
    }

    // MARK: Images

    private static func convertImage(_ source: URL, to format: FileFormat, at destination: URL) throws {
        guard let input = CGImageSourceCreateWithURL(source as CFURL, nil) else { throw MacProblem("Image illisible.") }
        let properties = CGImageSourceCopyPropertiesAtIndex(input, 0, nil) as? [CFString: Any] ?? [:]
        let largest = max(properties[kCGImagePropertyPixelWidth] as? Int ?? 0, properties[kCGImagePropertyPixelHeight] as? Int ?? 0)
        // Applies the orientation recorded by cameras.
        guard let image = CGImageSourceCreateThumbnailAtIndex(input, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                                                        kCGImageSourceThumbnailMaxPixelSize: max(largest, 1)] as CFDictionary)
        else { throw MacProblem("Image illisible.") }
        if format.id == "pdf" {
            let document = PDFDocument()
            guard let page = PDFPage(image: NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))) else { throw MacProblem("PDF impossible.") }
            document.insert(page, at: 0)
            guard document.write(to: destination) else { throw MacProblem("Écriture du PDF impossible.") }
            return
        }
        let types: [String: UTType] = ["png": .png, "jpg": .jpeg, "heic": .heic, "avif": UTType("public.avif") ?? .heic, "tiff": .tiff, "gif": .gif, "bmp": .bmp]
        guard let type = types[format.id] else { throw MacProblem("Format inconnu.") }
        // JPEG and BMP have no transparency: put transparent areas on white instead of black.
        let opaque = ["jpg", "bmp"].contains(format.id) && ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
        try write(opaque ? flatten(image) : image, type: type, to: destination)
    }

    private static func flatten(_ image: CGImage) -> CGImage {
        guard let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage() ?? image
    }

    private static func write(_ image: CGImage, type: UTType, to url: URL) throws {
        guard let output = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { throw MacProblem("Format non pris en charge par ce Mac.") }
        CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(output) else { throw MacProblem("Écriture de l’image impossible.") }
    }

    // MARK: Video and audio

    private static func exportVideo(_ source: URL, preset: String, type: AVFileType, to destination: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { throw MacProblem("Cette vidéo ne peut pas être convertie dans ce format.") }
        guard session.supportedFileTypes.contains(type) else { throw MacProblem("Format de sortie non pris en charge pour cette vidéo.") }
        session.outputURL = destination
        session.outputFileType = type
        session.shouldOptimizeForNetworkUse = true
        let box = SessionBox(session)
        let watcher = Task {
            while !Task.isCancelled {
                progress(Double(box.session.progress))
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
        defer { watcher.cancel() }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                box.session.exportAsynchronously { done.resume() }
            }
        } onCancel: { box.session.cancelExport() }
        if session.status != .completed {
            throw MacProblem("La conversion vidéo a échoué" + (session.error.map { " : " + $0.localizedDescription } ?? "."))
        }
    }

    private final class SessionBox: @unchecked Sendable {
        let session: AVAssetExportSession
        init(_ session: AVAssetExportSession) { self.session = session }
    }

    private static func audioArguments(_ id: String) -> [String] {
        switch id {
        case "m4a": return ["-f", "m4af", "-d", "aac", "-b", "256000"]
        case "wav": return ["-f", "WAVE", "-d", "LEI16"]
        case "aiff": return ["-f", "AIFF", "-d", "BEI16"]
        case "flac": return ["-f", "flac", "-d", "flac"]
        default: return []
        }
    }

    // MARK: Documents

    private static func renderPages(_ source: URL, type: UTType, into folder: URL, progress: (Double) -> Void) throws {
        guard let document = PDFDocument(url: source), document.pageCount > 0 else { throw MacProblem("PDF illisible.") }
        let count = min(document.pageCount, 200)
        for index in 0..<count {
            guard let page = document.page(at: index) else { continue }
            let box = page.bounds(for: .mediaBox)
            let scale = 2.0
            guard let context = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { continue }
            context.setFillColor(.white)
            context.fill(CGRect(x: 0, y: 0, width: box.width * scale, height: box.height * scale))
            context.scaleBy(x: scale, y: scale)
            page.draw(with: .mediaBox, to: context)
            guard let image = context.makeImage() else { continue }
            try write(image, type: type, to: folder.appendingPathComponent(String(format: "page %03d", index + 1)).appendingPathExtension(type == .png ? "png" : "jpg"))
            progress(Double(index + 1) / Double(count))
        }
    }

    /// Lays the document out on A4 pages and prints it to a PDF file, without a dialog.
    @MainActor private static func printPDF(_ source: URL, to destination: URL) throws {
        let text: NSAttributedString
        if FileKind(source) == .text {
            let plain = try String(contentsOf: source, encoding: .utf8)
            text = NSAttributedString(string: plain, attributes: [.font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)])
        } else {
            text = try NSAttributedString(url: source, options: [:], documentAttributes: nil)
        }
        let info = NSPrintInfo()
        info.paperSize = NSSize(width: 595, height: 842)
        info.topMargin = 50; info.bottomMargin = 50; info.leftMargin = 50; info.rightMargin = 50
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = destination
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 495, height: 742))
        view.textStorage?.setAttributedString(text)
        view.sizeToFit()
        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        guard operation.run() else { throw MacProblem("La création du PDF a échoué.") }
    }

    private static func run(_ tool: String, _ arguments: [String]) async throws {
        let failure = await Task.detached { () -> String? in
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: tool)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = pipe
            do { try process.run() } catch { return error.localizedDescription }
            let errors = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? nil : String(decoding: errors, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
        if let failure { throw MacProblem("La conversion a échoué" + (failure.isEmpty ? "." : " : " + String(failure.prefix(200)))) }
    }
}

/// Le dossier de secours : quand macOS refuse d'écrire à côté de l'original.
enum Storage {
    static let folder: URL = {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("fr.alexismarx.aeronotch/Fichiers", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()
    static func free(_ wanted: URL) -> URL {
        var candidate = wanted, number = 2
        let base = wanted.deletingPathExtension().lastPathComponent, ext = wanted.pathExtension
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = wanted.deletingLastPathComponent().appendingPathComponent("\(base) \(number)")
            if !ext.isEmpty { candidate.appendPathExtension(ext) }
            number += 1
        }
        return candidate
    }
}

struct MacProblem: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

// MARK: - Shrink, text recognition, cut-out, metadata

extension FileTools {
    static func shrinkExtension(_ source: URL) -> String {
        if FileKind(source) == .video { return "mp4" }
        return hasAlpha(source) && usesTransparency(source) ? "png" : "jpg"
    }

    /// Most PNGs carry an alpha channel without a single transparent pixel (screenshots).
    private static func usesTransparency(_ source: URL) -> Bool {
        guard let image = try? upright(source, size: 256),
              let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { return true }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = data.bindMemory(to: UInt8.self, capacity: image.width * image.height * 4)
        for index in stride(from: 3, to: image.width * image.height * 4, by: 4) where pixels[index] < 250 { return true }
        return false
    }

    static func cleanExtension(_ source: URL) -> String {
        let ext = source.pathExtension.lowercased()
        return ["jpg", "jpeg", "png", "heic", "tiff", "tif", "gif", "bmp"].contains(ext) ? (ext == "jpeg" ? "jpg" : ext == "tif" ? "tiff" : ext) : "jpg"
    }

    private static func hasAlpha(_ source: URL) -> Bool {
        guard let input = CGImageSourceCreateWithURL(source as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(input, 0, nil) as? [CFString: Any] else { return false }
        return properties[kCGImagePropertyHasAlpha] as? Bool ?? false
    }

    /// Upright image at most `size` pixels on its longest side, without metadata.
    private static func upright(_ source: URL, size: Int? = nil) throws -> CGImage {
        guard let input = CGImageSourceCreateWithURL(source as CFURL, nil) else { throw MacProblem("Image illisible.") }
        let properties = CGImageSourceCopyPropertiesAtIndex(input, 0, nil) as? [CFString: Any] ?? [:]
        let largest = max(properties[kCGImagePropertyPixelWidth] as? Int ?? 0, properties[kCGImagePropertyPixelHeight] as? Int ?? 0, 1)
        guard let image = CGImageSourceCreateThumbnailAtIndex(input, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                                                        kCGImageSourceThumbnailMaxPixelSize: min(size ?? largest, largest)] as CFDictionary)
        else { throw MacProblem("Image illisible.") }
        return image
    }

    private static func encode(_ image: CGImage, type: UTType, quality: Double, to url: URL) throws {
        guard let output = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { throw MacProblem("Format non pris en charge par ce Mac.") }
        CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(output) else { throw MacProblem("Écriture de l’image impossible.") }
    }

    /// 1920 px at most, JPEG at 75 % (PNG kept for transparent images): fine for a mail or Discord.
    static func shrinkImage(_ source: URL, to destination: URL) throws {
        let image = try upright(source, size: 1920)
        let png = destination.pathExtension == "png"
        try encode(png ? image : flatten(image), type: png ? .png : .jpeg, quality: 0.75, to: destination)
        let before = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let after = (try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if before > 0, after >= before {
            throw MacProblem("Cette image est déjà légère : impossible de la réduire davantage sans l’abîmer.")
        }
    }

    /// 720p H.264 (540p if the video is already that small).
    static func shrinkVideo(_ source: URL, to destination: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        let asset = AVURLAsset(url: source)
        var height = 1080.0
        if let track = try await asset.loadTracks(withMediaType: .video).first {
            let (size, transform) = try await track.load(.naturalSize, .preferredTransform)
            let shown = size.applying(transform)
            height = min(abs(shown.width), abs(shown.height))
        }
        try await exportVideo(source, preset: height > 720 ? AVAssetExportPreset1280x720 : AVAssetExportPreset960x540, type: .mp4, to: destination, progress: progress)
    }

    static func cleanImage(_ source: URL, to destination: URL) throws {
        let types: [String: UTType] = ["png": .png, "jpg": .jpeg, "heic": .heic, "tiff": .tiff, "gif": .gif, "bmp": .bmp]
        try encode(try upright(source), type: types[destination.pathExtension] ?? .jpeg, quality: 0.92, to: destination)
    }

    /// Text of an image, or of every page of a PDF (scans included), with macOS's text recognition.
    static func recognizeText(_ source: URL, progress: @Sendable (Double) -> Void = { _ in }) throws -> String {
        func read(_ image: CGImage) throws -> String {
            let request = VNRecognizeTextRequest()
            request.recognitionLanguages = ["fr-FR", "en-US"]
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            try VNImageRequestHandler(cgImage: image).perform([request])
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }
        var pages: [String] = []
        if FileKind(source) == .pdf {
            guard let document = PDFDocument(url: source), document.pageCount > 0 else { throw MacProblem("PDF illisible.") }
            let count = min(document.pageCount, 50)
            for index in 0..<count {
                guard let page = document.page(at: index), let image = render(page) else { continue }
                pages.append(try read(image))
                progress(Double(index + 1) / Double(count))
            }
        } else {
            pages.append(try read(try upright(source, size: 4096)))
        }
        let text = pages.enumerated().map { pages.count > 1 ? "— Page \($0.offset + 1) —\n\($0.element)" : $0.element }.joined(separator: "\n\n")
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw MacProblem("Je ne vois aucun texte dans ce fichier.") }
        return text
    }

    private static func render(_ page: PDFPage) -> CGImage? {
        let box = page.bounds(for: .mediaBox)
        let scale = 2.5
        guard let context = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 0, width: box.width * scale, height: box.height * scale))
        context.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: context)
        return context.makeImage()
    }

    /// Keeps the main subject (people, animals, objects) on a transparent background.
    static func cutOut(_ source: URL, to destination: URL) throws {
        let image = try upright(source, size: 4096)
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        guard let result = request.results?.first, !result.allInstances.isEmpty else { throw MacProblem("Je ne distingue pas de sujet à détourer sur cette image.") }
        let buffer = try result.generateMaskedImage(ofInstances: result.allInstances, from: handler, croppedToInstancesExtent: false)
        let picture = CIImage(cvPixelBuffer: buffer)
        let context = CIContext()
        guard let output = context.createCGImage(picture, from: picture.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)) else { throw MacProblem("Détourage impossible.") }
        try encode(output, type: .png, quality: 1, to: destination)
    }
}
