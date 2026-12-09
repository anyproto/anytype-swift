import BlockSync
@preconcurrency import Lexical
import Services
import UIKit

/// How each block looks: fonts and spacing as text attributes, and the markers, quote bars and callout
/// backgrounds drawn beside the text. Markers are drawn rather than typed, so they're never part of the text.
enum BlockAppearance {
    static let markerKey = NSAttributedString.Key("anytypeBlockMarker")
    static let indentSize = 24

    static var titleAttributes: [NSAttributedString.Key: Any] { [
        .font: UIFont.systemFont(ofSize: 28, weight: .bold),
        .foregroundColor: UIColor.label,
    ] }

    static func attributes(kind: FlatBlock.Kind, checked: Bool, blockId: String) -> [NSAttributedString.Key: Any] {
        guard case let .text(raw) = kind, let style = BlockText.Style(raw: raw) else {
            if case let .opaque(tag) = kind {
                return [.font: body, .foregroundColor: UIColor.secondaryLabel, markerKey: Marker.opaque(tag).value(blockId)]
            }
            return [.font: body]
        }
        var attributes: [NSAttributedString.Key: Any] = [.font: font(for: style), .foregroundColor: UIColor.label]
        if let marker = Marker(style: style, checked: checked) {
            attributes[markerKey] = marker.value(blockId)
            attributes[.paddingHead] = marker.padding
        }
        if style.isHeading {
            attributes[.paragraphSpacingBefore] = CGFloat(10)
        }
        return attributes
    }

    /// Draws behind the text (quote bars, callout and code backgrounds) and beside it (bullets, numbers, boxes).
    static func registerDrawing(on editor: Editor, numbers: ListNumbers) throws {
        try editor.registerCustomDrawing(customAttribute: markerKey, layer: .background, granularity: .contiguousParagraphs) {
            _, value, layoutManager, _, characterRange, _, rect, firstLine in
            guard let marker = Marker(value: value) else { return }
            let textStart = textStartX(layoutManager: layoutManager, characterIndex: characterRange.location, firstLine: firstLine)
            switch marker {
            case .quote:
                UIColor.tertiaryLabel.setFill()
                UIBezierPath(roundedRect: CGRect(x: textStart - 14, y: rect.minY + 2, width: 3, height: rect.height - 4), cornerRadius: 1.5).fill()
            case .callout, .code:
                (marker == .code ? UIColor.tertiarySystemFill : UIColor.secondarySystemFill).setFill()
                let box = CGRect(x: textStart - 10, y: rect.minY - 4, width: firstLine.maxX - textStart + 4, height: rect.height + 8)
                UIBezierPath(roundedRect: box, cornerRadius: 8).fill()
            default:
                break
            }
        }
        try editor.registerCustomDrawing(customAttribute: markerKey, layer: .text, granularity: .contiguousParagraphs) {
            _, value, layoutManager, _, characterRange, glyphRange, _, firstLine in
            guard let marker = Marker(value: value) else { return }
            let font = layoutManager.textStorage?.attribute(.font, at: characterRange.location, effectiveRange: nil) as? UIFont ?? body
            let baseline = firstLine.minY + layoutManager.location(forGlyphAt: glyphRange.location).y
            let textStart = textStartX(layoutManager: layoutManager, characterIndex: characterRange.location, firstLine: firstLine)
            if case let .checkbox(checked) = marker {
                drawCheckbox(checked, font: font, baseline: baseline, textStart: textStart, padding: marker.padding)
                return
            }
            guard let symbol = marker.symbol(numbers: numbers, blockId: Marker.blockId(in: value)) else { return }
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: marker.color]
            let size = (symbol as NSString).size(withAttributes: attributes)
            let x = marker.isLabel ? textStart + 24 : textStart - marker.padding + (marker.padding - size.width) / 2 - 2
            (symbol as NSString).draw(at: CGPoint(x: x, y: baseline - font.ascender), withAttributes: attributes)
        }
    }

    private static let body = UIFont.preferredFont(forTextStyle: .body)

    /// Notes' checklist circle: an outline when open, yellow with a white tick when done.
    private static func drawCheckbox(_ checked: Bool, font: UIFont, baseline: CGFloat, textStart: CGFloat, padding: CGFloat) {
        let size = font.pointSize + 3
        let config = UIImage.SymbolConfiguration(pointSize: size, weight: .light)
            .applying(checked ? UIImage.SymbolConfiguration(paletteColors: [.white, UIColor.Control.accent100]) : UIImage.SymbolConfiguration(paletteColors: [.tertiaryLabel]))
        guard let image = UIImage(systemName: checked ? "checkmark.circle.fill" : "circle", withConfiguration: config) else { return }
        let midY = baseline - font.capHeight / 2
        let x = textStart - padding + (padding - image.size.width) / 2 - 3
        image.draw(at: CGPoint(x: x, y: midY - image.size.height / 2))
    }

    private static func font(for style: BlockText.Style) -> UIFont {
        switch style {
        case .title: .systemFont(ofSize: 28, weight: .bold)
        case .header, .toggleHeader: .systemFont(ofSize: 26, weight: .bold)
        case .header2, .toggleHeader2: .systemFont(ofSize: 22, weight: .bold)
        case .header3, .toggleHeader3: .systemFont(ofSize: 19, weight: .semibold)
        case .header4: .systemFont(ofSize: 17, weight: .semibold)
        case .code: .monospacedSystemFont(ofSize: 15, weight: .regular)
        case .description: .preferredFont(forTextStyle: .callout)
        default: body
        }
    }

    // Where the first line's text begins, in drawing coordinates.
    private static func textStartX(layoutManager: NSLayoutManager, characterIndex: Int, firstLine: CGRect) -> CGFloat {
        let style = layoutManager.textStorage?.attribute(.paragraphStyle, at: characterIndex, effectiveRange: nil) as? NSParagraphStyle
        let padding = layoutManager.textContainers.first?.lineFragmentPadding ?? 0
        return firstLine.minX + padding + (style?.firstLineHeadIndent ?? 0)
    }
}

/// What is drawn for a block. Stored on its text as "kind|blockId": the id keeps each block's attribute run
/// separate, so a block with line breaks gets one marker and two neighbouring quotes get two bars.
enum Marker: Equatable {
    case bullet, number, checkbox(Bool), toggle, quote, callout, code, opaque(String)

    init?(style: BlockText.Style, checked: Bool) {
        switch style {
        case .bulleted: self = .bullet
        case .numbered: self = .number
        case .checkbox: self = .checkbox(checked)
        case .toggle, .toggleHeader, .toggleHeader2, .toggleHeader3: self = .toggle
        case .quote: self = .quote
        case .callout: self = .callout
        case .code: self = .code
        default: return nil
        }
    }

    init?(value: Any) {
        guard let value = value as? String, let kind = value.split(separator: "|").first else { return nil }
        switch kind {
        case "bullet": self = .bullet
        case "number": self = .number
        case "checkbox": self = .checkbox(false)
        case "checked": self = .checkbox(true)
        case "toggle": self = .toggle
        case "quote": self = .quote
        case "callout": self = .callout
        case "code": self = .code
        default:
            guard kind.hasPrefix("opaque:") else { return nil }
            self = .opaque(String(kind.dropFirst("opaque:".count)))
        }
    }

    static func blockId(in value: Any) -> String {
        (value as? String)?.split(separator: "|", maxSplits: 1).dropFirst().first.map(String.init) ?? ""
    }

    func value(_ blockId: String) -> String {
        let kind = switch self {
        case .bullet: "bullet"
        case .number: "number"
        case let .checkbox(checked): checked ? "checked" : "checkbox"
        case .toggle: "toggle"
        case .quote: "quote"
        case .callout: "callout"
        case .code: "code"
        case let .opaque(tag): "opaque:\(tag)"
        }
        return "\(kind)|\(blockId)"
    }

    var padding: CGFloat {
        switch self {
        case .checkbox: 30
        case .bullet, .number, .toggle: 26
        case .quote: 16
        case .callout, .code: 12
        case .opaque: 0
        }
    }

    var isLabel: Bool {
        if case .opaque = self { true } else { false }
    }

    var color: UIColor {
        switch self {
        case .opaque: .secondaryLabel
        default: .label
        }
    }

    func symbol(numbers: ListNumbers, blockId: String) -> String? {
        switch self {
        case .bullet: "•"
        case .number: "\(numbers[blockId])."
        case .checkbox: nil
        case .toggle: "▸"
        case let .opaque(tag): tag
        case .quote, .callout, .code: nil
        }
    }
}

/// Numbers for numbered lists, recomputed after every edit. A run of numbered siblings counts up from 1.
final class ListNumbers {
    private var numbers: [String: Int] = [:]

    subscript(blockId: String) -> Int { numbers[blockId] ?? 1 }

    /// Returns true if any number changed, so the caller knows to redraw.
    @discardableResult
    func update(from document: FlatDocument) -> Bool {
        var next: [String: Int] = [:]
        var counters: [Int] = []
        for block in document.blocks {
            counters.removeSubrange(min(block.depth + 1, counters.count)...)
            while counters.count <= block.depth { counters.append(0) }
            if block.textStyle == .numbered {
                counters[block.depth] += 1
                next[block.id] = counters[block.depth]
            } else {
                counters[block.depth] = 0
            }
        }
        defer { numbers = next }
        return next != numbers
    }
}

private extension BlockText.Style {
    var isHeading: Bool {
        switch self {
        case .header, .header2, .header3, .header4, .toggleHeader, .toggleHeader2, .toggleHeader3: true
        default: false
        }
    }
}
