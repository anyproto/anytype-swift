import BlockSync
@preconcurrency import Lexical
import Services
import UIKit

/// Converts between the flat page and Lexical nodes. Must run inside `editor.update` (render, restore) or
/// `editorState.read` (read, caret).
enum LexicalPageMapper {
    /// Replaces the whole editor content with the page.
    static func render(_ document: FlatDocument) throws {
        guard let root = getRoot() else { return }
        try root.getChildren().forEach { try $0.remove() }
        if let title = document.title {
            let node = TitleNode(blockId: title.id)
            try node.append(try textNodes(text: title.text, marks: title.marks))
            try root.append([node])
        }
        try root.append(document.blocks.map(blockNode))
    }

    /// The page as the editor holds it now.
    static func read(anchorId: String) -> FlatDocument {
        var title: FlatBlock?
        var blocks: [FlatBlock] = []
        for child in getRoot()?.getChildren() ?? [] {
            if let node = child as? TitleNode {
                let content = Runs.join(runs(in: node))
                title = FlatBlock(id: node.blockId, kind: .text(style: BlockText.Style.title.raw), text: content.text, marks: content.marks)
            } else if let node = child as? BlockNode {
                let content = node.kind.isOpaque ? (text: "", marks: []) : Runs.join(runs(in: node))
                blocks.append(FlatBlock(
                    id: node.blockId, depth: node.getIndent(), kind: node.kind,
                    text: content.text, marks: content.marks, checked: node.checked
                ))
            }
        }
        return FlatDocument(anchorId: anchorId, title: title, blocks: blocks)
    }

    // MARK: Caret

    /// Where the caret is, by block id and UTF-16 offset in the block's text, so it survives a re-render.
    struct Caret {
        let blockId: String
        let offset: Int
    }

    static func caret() -> Caret? {
        guard let selection = try? getSelection() as? RangeSelection,
              let node = try? selection.focus.getNode(),
              let block = node.getTopLevelElement() else { return nil }
        let blockId = (block as? BlockNode)?.blockId ?? (block as? TitleNode)?.blockId ?? ""
        let focus = selection.focus
        var offset = 0
        if focus.type == .text {
            offset = node.getPreviousSiblings().reduce(focus.offset) { $0 + size(of: $1) }
        } else {
            offset = block.getChildren().prefix(focus.offset).reduce(0) { $0 + size(of: $1) }
        }
        return Caret(blockId: blockId, offset: offset)
    }

    static func restore(_ caret: Caret) throws {
        guard let block = getRoot()?.getChildren().first(where: { blockId(of: $0) == caret.blockId }) as? ElementNode else { return }
        var remaining = caret.offset
        for child in block.getChildren() {
            let length = size(of: child)
            if let text = child as? TextNode, remaining <= length {
                _ = try text.select(anchorOffset: remaining, focusOffset: remaining)
                return
            }
            remaining -= length
        }
        _ = try block.selectEnd()
    }

    // MARK: Nodes

    private static func blockNode(_ block: FlatBlock) throws -> BlockNode {
        let node = BlockNode(blockId: block.id, kind: block.kind, checked: block.checked)
        switch block.kind {
        case .text:
            try node.append(try textNodes(text: block.text, marks: block.marks))
        case .opaque:
            try node.append([try placeholder()])
        }
        _ = try node.setIndent(block.depth)
        return node
    }

    /// A non-text block shows as one token character with its label drawn beside it. A one-character token
    /// can't be typed into, so text can't overwrite the block.
    static func placeholder() throws -> TextNode {
        let token = TextNode(text: "▢")
        _ = try token.setMode(mode: .token)
        return token
    }

    private static func textNodes(text: String, marks: [Mark]) throws -> [Node] {
        var nodes: [Node] = []
        for run in Runs.make(text: text, marks: marks) {
            for (index, line) in run.text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                if index > 0 { nodes.append(LineBreakNode()) }
                guard !line.isEmpty else { continue }
                let node = TextNode(text: String(line))
                _ = try node.setFormat(format: MarkFormat.format(for: run.marks))
                try node.setStyle(MarkKey.encode(MarkFormat.hidden(run.marks)))
                nodes.append(node)
            }
        }
        return nodes
    }

    private static func runs(in element: ElementNode) -> [Run] {
        element.getChildren().compactMap { child in
            if let text = child as? TextNode, !text.isToken() {
                return Run(text: text.getTextPart(), marks: MarkFormat.keys(format: text.getFormat(), style: text.getStyle()))
            }
            return child is LineBreakNode ? Run(text: "\n") : nil
        }
    }

    private static func size(of node: Node) -> Int {
        node.getTextContentSize()
    }

    private static func blockId(of node: Node) -> String? {
        (node as? BlockNode)?.blockId ?? (node as? TitleNode)?.blockId
    }
}

/// Which middleware marks map to Lexical's own text format; the rest ride along in the text node's style string.
enum MarkFormat {
    // Middleware mark types (Anytype_Model_Block.Content.Text.Mark.TypeEnum).
    private static let strikethrough = 0, keyboard = 1, italic = 2, bold = 3, underscored = 4

    static func format(for keys: Set<MarkKey>) -> TextFormat {
        var format = TextFormat()
        let types = Set(keys.map(\.type))
        format.bold = types.contains(bold)
        format.italic = types.contains(italic)
        format.strikethrough = types.contains(strikethrough)
        format.underline = types.contains(underscored)
        format.code = types.contains(keyboard)
        return format
    }

    static func hidden(_ keys: Set<MarkKey>) -> Set<MarkKey> {
        keys.filter { ![strikethrough, keyboard, italic, bold, underscored].contains($0.type) }
    }

    static func keys(format: TextFormat, style: String) -> Set<MarkKey> {
        var keys = MarkKey.decode(style)
        if format.bold { keys.insert(MarkKey(type: bold)) }
        if format.italic { keys.insert(MarkKey(type: italic)) }
        if format.strikethrough { keys.insert(MarkKey(type: strikethrough)) }
        if format.underline { keys.insert(MarkKey(type: underscored)) }
        if format.code { keys.insert(MarkKey(type: keyboard)) }
        return keys
    }
}
