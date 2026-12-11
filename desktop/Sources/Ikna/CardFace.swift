import Foundation

/// A card side in display order. Media labels and unsupported-content notices are not study text.
struct CardFace: Equatable, Sendable {
    enum Part: Equatable, Sendable {
        case text(String)
        case media(CardMediaResource, label: String?)
        case unsupported(String)
    }

    // Capture a filename only for a complete sound marker; suppress incomplete markers as well.
    static let inlineMarkers = try! NSRegularExpression(pattern: #"(?i:\[sound:)(?:([^\]\r\n]*)\]|[^\]\r\n]*)|\{\{[^{}]*\}\}"#)

    let parts: [Part]

    init(parts: [Part]) {
        self.parts = parts.compactMap { part in
            guard case .text(let text) = part else { return part }
            let readable = Self.removingMarkers(from: text)
            return Self.hasVisibleText(readable) ? .text(readable) : nil
        }
    }

    init(text: String) { self.init(parts: [.text(text)]) }

    var text: String {
        parts.compactMap { part -> String? in
            guard case .text(let text) = part else { return nil }
            return text
        }.joined(separator: "\n")
    }

    var media: [CardMediaResource] {
        var seen: Set<CardMediaResource> = []
        return parts.compactMap { part in
            guard case .media(let resource, _) = part, seen.insert(resource).inserted else { return nil }
            return resource
        }
    }

    func isReadable(available: Set<CardMediaResource>) -> Bool {
        parts.contains { part in
            switch part {
            case .text(let text): return Self.hasVisibleText(text)
            case .media(let resource, _): return available.contains(resource)
            case .unsupported: return false
            }
        }
    }

    static func removingMarkers(from text: String) -> String {
        inlineMarkers.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
    }

    static func hasVisibleText(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            let properties = scalar.properties
            guard !properties.isWhitespace, !properties.isDefaultIgnorableCodePoint,
                  scalar != "\u{FFFC}", scalar != "\u{2800}" else { return false }
            switch properties.generalCategory {
            case .control, .format, .unassigned, .nonspacingMark, .enclosingMark, .spacingMark: return false
            default: return true
            }
        }
    }
}
