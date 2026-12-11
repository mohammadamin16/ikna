import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

struct CardMediaResource: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case image, audio }

    static let pathPrefix = "/study/media/"
    private static let origin = "https://ankiuser.net"
    private static let unreserved = CharacterSet(charactersIn:
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    let kind: Kind
    let filename: String
    let url: URL

    init?(source: String, kind: Kind) {
        guard source.utf8.count <= Self.pathPrefix.utf8.count + 3 * 255 else { return nil }
        let basename: Substring
        if source.hasPrefix(Self.pathPrefix) {
            basename = source.dropFirst(Self.pathPrefix.count)
        } else if source.hasPrefix(Self.pathPrefix.dropFirst()) {
            basename = source.dropFirst(Self.pathPrefix.count - 1)
        } else {
            basename = source[...]
        }

        // Decode only the basename, exactly once. Reject delimiters even when escaped,
        // and reject remaining percent signs to rule out nested escapes.
        let forbidden = CharacterSet(charactersIn: "/\\:?#%;")
        guard let filename = String(basename).removingPercentEncoding,
              !filename.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "."))).isEmpty,
              filename.utf8.count <= 255,
              filename.unicodeScalars.allSatisfy({ scalar in
                  switch scalar.properties.generalCategory {
                  case .control, .lineSeparator, .paragraphSeparator: return false
                  default: return !forbidden.contains(scalar)
                  }
              }),
              let component = filename.addingPercentEncoding(withAllowedCharacters: Self.unreserved),
              let url = URL(string: Self.origin + Self.pathPrefix + component) else { return nil }
        self.kind = kind
        self.filename = filename
        self.url = url
    }
}

enum LoadedCardMedia: Sendable {
    case image(CGImage)
    case audio(Data)

    enum Failure: LocalizedError, Equatable {
        case unavailable, tooLarge, invalidContent

        var errorDescription: String? {
            switch self {
            case .unavailable: return "Could not load this card’s media."
            case .tooLarge: return "This card’s media exceeds the supported size."
            case .invalidContent: return "This card’s media is invalid or unsupported."
            }
        }
    }

    static func decode(_ data: Data, as kind: CardMediaResource.Kind) throws -> Self {
        try Task.checkCancellation()
        let media: Self
        switch kind {
        case .image: media = .image(try thumbnail(from: data))
        case .audio:
            guard let type = audioType(data),
                  let player = try? AVAudioPlayer(data: data, fileTypeHint: type.rawValue),
                  player.duration.isFinite, player.duration > 0 else { throw Failure.invalidContent }
            media = .audio(data)
        }
        try Task.checkCancellation()
        return media
    }

    private static let rasterTypes: Set<String> = [
        "public.jpeg", "public.png", "com.compuserve.gif", "public.tiff", "com.microsoft.bmp",
        "org.webmproject.webp", "public.heic", "public.heif"
    ]

    private static func thumbnail(from data: Data) throws -> CGImage {
        let noCache = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, noCache),
              let type = CGImageSourceGetType(source), rasterTypes.contains(type as String),
              CGImageSourceGetStatus(source) == .statusComplete,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, noCache) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { throw Failure.invalidContent }
        guard (1...8_192).contains(width), (1...8_192).contains(height),
              width * height <= 24_000_000 else { throw Failure.tooLarge }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceShouldCacheImmediately: true,
                       kCGImageSourceThumbnailMaxPixelSize: 1_600] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else { throw Failure.invalidContent }
        return image
    }

    // Pass only recognized in-memory audio formats to the player, never a URL or a playlist.
    private static func audioType(_ data: Data) -> AVFileType? {
        let magic = Array(data.prefix(12))
        guard magic.count == 12 else { return nil }
        let marker = String(decoding: magic[0..<4], as: UTF8.self)
        let subtype = String(decoding: magic[8..<12], as: UTF8.self)
        switch (marker, subtype) {
        case ("RIFF", "WAVE"): return .wav
        case ("FORM", "AIFF"): return .aiff
        case ("FORM", "AIFC"): return .aifc
        case ("caff", _): return .caf
        default: break
        }
        if magic.starts(with: [0x49, 0x44, 0x33]) { return .mp3 } // ID3
        if magic[0] == 0xff {
            // AAC with ADTS framing, not an ISO media container that can hold references.
            if magic[1] & 0xf6 == 0xf0 { return AVFileType(rawValue: "public.aac-audio") }
            if magic[1] & 0xe0 == 0xe0, magic[1] & 0x06 != 0 { return .mp3 }
        }
        return nil
    }
}
