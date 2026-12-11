import Foundation
import libxml2

/// Extract visible card content from HTML without running scripts, applying stylesheets, or loading resources.
enum AnkiCardText {
    private static let hiddenTags: Set<String> = [
        "head", "link", "meta", "noscript", "rp", "script", "style", "template", "title"
    ]
    private static let unsupportedTags: Set<String> = ["applet", "canvas", "embed", "iframe", "object", "svg", "video"]
    private static let blocks: Set<String> = [
        "address", "article", "aside", "blockquote", "br", "dd", "div", "dl", "dt", "fieldset",
        "figcaption", "figure", "footer", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr",
        "li", "main", "nav", "ol", "p", "pre", "section", "table", "tr", "ul"
    ]
    private static let literalLessThan = try! NSRegularExpression(pattern: "<(?![A-Za-z!?]|/[A-Za-z])")
    private static let cssComments = try! NSRegularExpression(pattern: #"/\*.*?\*/"#, options: .dotMatchesLineSeparators)

    static func plain(_ html: String) -> String { face(html).text }

    static func face(_ html: String) -> CardFace {
        // The HTML parser can mistake a bare '<' (e.g. '2 < 3') for markup.
        let source = literalLessThan.stringByReplacingMatches(in: html, range: NSRange(html.startIndex..., in: html),
                                                              withTemplate: "&lt;")
        guard !source.isEmpty, let size = Int32(exactly: source.utf8.count) else { return CardFace(parts: []) }
        let options = HTML_PARSE_RECOVER.rawValue | HTML_PARSE_NONET.rawValue |
            HTML_PARSE_NOERROR.rawValue | HTML_PARSE_NOWARNING.rawValue | HTML_PARSE_NODEFDTD.rawValue
        let document = source.withCString { bytes in
            htmlReadMemory(bytes, size, nil, "UTF-8", Int32(options))
        }
        guard let document else { return CardFace(parts: []) }
        defer { xmlFreeDoc(document) }

        var builder = Builder()
        func visit(_ first: xmlNodePtr?) {
            var cursor = first
            while let node = cursor {
                let value = node.pointee
                cursor = value.next
                switch value.type {
                case XML_ELEMENT_NODE:
                    guard let name = value.name.map({ String(cString: $0) }),
                          !hiddenTags.contains(name), !isHidden(node) else { continue }
                    if blocks.contains(name) { builder.separate("\n") }
                    switch name {
                    case "img":
                        let source = attribute("src", on: node)
                        let resource = source.flatMap { CardMediaResource(source: $0, kind: .image) }
                        let alt = imageLabel(attribute("alt", on: node), excluding: [source, resource?.filename])
                        builder.append(part: mediaPart(resource, label: alt, kind: "image"))
                    case "audio":
                        builder.append(part: mediaPart(audioResource(node), label: nil, kind: "audio"))
                    case _ where unsupportedTags.contains(name):
                        builder.append(part: .unsupported("Unsupported embedded media."))
                    default:
                        visit(value.children)
                    }
                    if blocks.contains(name) { builder.separate("\n") }
                    else if name == "td" || name == "th" { builder.separate(" ") }
                case XML_TEXT_NODE, XML_CDATA_SECTION_NODE:
                    if let content = value.content { builder.append(text: String(cString: content)) }
                default:
                    break
                }
            }
        }
        visit(xmlDocGetRootElement(document))
        return builder.finish()
    }

    private static func attribute(_ name: String, on node: xmlNodePtr) -> String? {
        guard let value = xmlGetProp(node, name) else { return nil }
        defer { xmlFree(value) }
        return String(cString: value)
    }

    private static func isHidden(_ node: xmlNodePtr) -> Bool {
        if xmlHasProp(node, "hidden") != nil { return true }
        guard let style = attribute("style", on: node) else { return false }
        let cleaned = cssComments.stringByReplacingMatches(in: style, range: NSRange(style.startIndex..., in: style),
                                                           withTemplate: "")
        var declarations: [String: (value: String, important: Bool)] = [:]
        for declaration in cleaned.lowercased().split(separator: ";") {
            let pair = declaration.split(separator: ":", maxSplits: 1)
            guard pair.count == 2 else { continue }
            let property = pair[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let components = pair[1].split(separator: "!", maxSplits: 1)
            guard let value = components.first?.trimmingCharacters(in: .whitespacesAndNewlines) else { continue }
            let important = components.count == 2 && components[1].trimmingCharacters(in: .whitespacesAndNewlines) == "important"
            if important || declarations[property]?.important != true { declarations[property] = (value, important) }
        }
        return declarations["display"]?.value == "none" || declarations["visibility"]?.value == "hidden" ||
            declarations["visibility"]?.value == "collapse" || declarations["opacity"].flatMap { Double($0.value) } == 0
    }

    private static func audioResource(_ audio: xmlNodePtr) -> CardMediaResource? {
        if let src = attribute("src", on: audio), let resource = CardMediaResource(source: src, kind: .audio) {
            return resource
        }
        // A source list provides alternatives for one recording. Older HTML parsers can nest these void tags.
        func firstSource(_ first: xmlNodePtr?) -> CardMediaResource? {
            var cursor = first
            while let node = cursor {
                cursor = node.pointee.next
                guard node.pointee.type == XML_ELEMENT_NODE, let name = node.pointee.name,
                      String(cString: name) == "source" else { continue }
                if let src = attribute("src", on: node), let resource = CardMediaResource(source: src, kind: .audio) {
                    return resource
                }
                if let resource = firstSource(node.pointee.children) { return resource }
            }
            return nil
        }
        return firstSource(audio.pointee.children)
    }

    private static func imageLabel(_ alt: String?, excluding sources: [String?]) -> String? {
        guard let alt else { return nil }
        let label = CardFace.removingMarkers(from: alt).trimmingCharacters(in: .whitespacesAndNewlines)
        guard CardFace.hasVisibleText(label), !sources.contains(label) else { return nil }
        return label
    }

    private static func mediaPart(_ resource: CardMediaResource?, label: String?, kind: String) -> CardFace.Part {
        if let resource { return .media(resource, label: label) }
        return .unsupported("Unsupported \(kind)" + (label.map { ": \($0)" } ?? "."))
    }

    private struct Builder {
        private var parts: [CardFace.Part] = []
        private var buffer = ""
        private var pending: Character?

        mutating func separate(_ separator: Character) {
            if !buffer.isEmpty, pending != "\n" { pending = separator }
        }

        mutating func append(text: String) {
            for character in text {
                if character.isWhitespace { separate(" ") }
                else {
                    if let separator = pending { buffer.append(separator); pending = nil }
                    buffer.append(character)
                }
            }
        }

        mutating func append(part: CardFace.Part) {
            flushText()
            parts.append(part)
        }

        mutating func finish() -> CardFace {
            flushText()
            return CardFace(parts: parts)
        }

        private mutating func flushText() {
            guard !buffer.isEmpty else { return }
            var start = buffer.startIndex
            var text = ""
            for marker in CardFace.inlineMarkers.matches(in: buffer, range: NSRange(buffer.startIndex..., in: buffer)) {
                guard let range = Range(marker.range, in: buffer) else { continue }
                text += buffer[start..<range.lowerBound]
                start = range.upperBound
                // Unexpanded template expressions contribute neither study text nor media.
                guard let srcRange = Range(marker.range(at: 1), in: buffer) else { continue }
                appendReadableText(text)
                text = ""
                let resource = CardMediaResource(source: String(buffer[srcRange]), kind: .audio)
                parts.append(mediaPart(resource, label: nil, kind: "audio"))
            }
            text += buffer[start...]
            appendReadableText(text)
            buffer = ""
            pending = nil
        }

        private mutating func appendReadableText(_ text: String) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if CardFace.hasVisibleText(trimmed) { parts.append(.text(trimmed)) }
        }
    }
}
