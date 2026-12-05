import AppKit
import CopypastaCore
import ImageIO
import UniformTypeIdentifiers

/// Reads the general pasteboard into a `CapturedClip`.
enum PasteboardReader {
    struct Result {
        var types: Set<String>
        var clip: CapturedClip?
        var isFileReference: Bool
    }

    /// Types never worth storing: promises and metadata that can't be replayed.
    private static let ignoredTypes: Set<String> = [
        "com.apple.pasteboard.promised-file-url",
        "com.apple.pasteboard.promised-suggested-file-name",
        "com.apple.NSFilePromiseItemMetaData",
        "com.apple.pasteboard.promised-file-content-type",
        "NSFilePromiseProviderPasteboardType",
    ]

    static func read(_ pasteboard: NSPasteboard, frontmostBundleID: String?) -> Result {
        let items = pasteboard.pasteboardItems ?? []
        let types = Set(items.flatMap { $0.types.map(\.rawValue) })
        // Our own writes and empty clipboards: don't read any data.
        if types.contains(AppIdentity.ownPasteboardMarker) || types.isEmpty {
            return Result(types: types, clip: nil, isFileReference: false)
        }

        var representations: [Representation] = []
        for (index, item) in items.enumerated() {
            for type in item.types where !ignoredTypes.contains(type.rawValue) {
                if let data = item.data(forType: type) {
                    representations.append(Representation(itemIndex: index, type: type.rawValue, data: data))
                }
            }
        }

        let plainText = pasteboard.string(forType: .string)
        let kind = ClipClassifier.kind(types: types, plainText: plainText)
        let source =
            pasteboard.string(forType: NSPasteboard.PasteboardType(PasteboardTypes.source))
            .flatMap { $0.isEmpty ? nil : $0 } ?? frontmostBundleID

        let described = describe(
            kind: kind,
            pasteboard: pasteboard,
            plainText: plainText,
            representations: representations
        )
        var dedupe = described.dedupe
        if dedupe.isEmpty, let first = representations.first?.data { dedupe = first }
        let clip = CapturedClip(
            kind: kind,
            representations: representations,
            previewText: String(described.preview.prefix(5000)),
            thumbnail: described.thumbnail,
            dedupeContent: dedupe,
            sourceBundleID: source,
            isSensitive: false
        )
        return Result(types: types, clip: clip, isFileReference: kind == .file)
    }

    private struct Description {
        var preview: String
        var thumbnail: Data?
        var dedupe: Data
    }

    /// Card text, thumbnail and de-duplication content for each kind.
    private static func describe(
        kind: ClipKind,
        pasteboard: NSPasteboard,
        plainText: String?,
        representations: [Representation]
    ) -> Description {
        var result = Description(preview: plainText ?? "", thumbnail: nil, dedupe: Data((plainText ?? "").utf8))
        switch kind {
        case .file:
            let urls =
                (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])
                ?? []
            result.preview = urls.map(\.path).joined(separator: "\n")
            result.dedupe = Data(result.preview.utf8)
        case .image:
            if let imageData = primaryImageData(representations) {
                let info = imageInfo(imageData)
                result = Description(preview: info.size, thumbnail: info.thumbnail, dedupe: imageData)
            }
        case .color:
            if let text = plainText, let hex = ClipClassifier.hexColor(in: text) {
                result.preview = hex
            } else if let color = NSColor(from: pasteboard), let hex = hexString(color) {
                result.preview = hex
                result.dedupe = Data(hex.utf8)
            }
        case .richText:
            if plainText == nil, let rtf = representations.first(where: { $0.type == PasteboardTypes.rtf })?.data,
                let attributed = NSAttributedString(rtf: rtf, documentAttributes: nil)
            {
                result.preview = attributed.string
                result.dedupe = Data(result.preview.utf8)
            }
        case .text, .link:
            break
        }
        return result
    }

    private static func primaryImageData(_ representations: [Representation]) -> Data? {
        for type in ["public.png", "public.tiff", "public.jpeg", "public.heic", "com.compuserve.gif"] {
            if let rep = representations.first(where: { $0.type == type }) { return rep.data }
        }
        return nil
    }

    /// Pixel size text and a PNG thumbnail (longest side 440 px), made once at capture.
    private static func imageInfo(_ data: Data) -> (size: String, thumbnail: Data?) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return ("", nil) }
        var size = ""
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = props[kCGImagePropertyPixelWidth] as? Int,
            let height = props[kCGImagePropertyPixelHeight] as? Int
        {
            size = "\(width)×\(height)"
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 440,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return (size, nil)
        }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        else {
            return (size, nil)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return (size, nil) }
        return (size, output as Data)
    }

    private static func hexString(_ color: NSColor) -> String? {
        guard let rgb = color.usingColorSpace(.sRGB) else { return nil }
        let red = Int((rgb.redComponent * 255).rounded())
        let green = Int((rgb.greenComponent * 255).rounded())
        let blue = Int((rgb.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", red, green, blue)
    }
}
