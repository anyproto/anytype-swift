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
        try root.append(nodes(document.blocks))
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
                blocks.append(flatBlock(node))
                blocks += node.folded
            }
        }
        return FlatDocument(anchorId: anchorId, title: title, blocks: blocks)
    }

    static func flatBlock(_ node: BlockNode) -> FlatBlock {
        let content = node.kind.isOpaque ? (text: "", marks: []) : Runs.join(runs(in: node))
        return FlatBlock(
            id: node.blockId, depth: node.getIndent(), kind: node.kind,
            text: content.text, marks: content.marks, checked: node.checked
        )
    }

    /// Nodes for a run of blocks, folding the sections this device has folded.
    static func nodes(_ blocks: [FlatBlock]) throws -> [BlockNode] {
        var nodes: [BlockNode] = []
        var index = 0
        while index < blocks.count {
            let node = try blockNode(blocks[index])
            let hidden = BlockFolding.isMarkedFolded(blocks[index]) ? BlockFolding.section(of: index, in: blocks) : 0..<0
            if !hidden.isEmpty {
                try node.setFolded(Array(blocks[hidden]))
            }
            nodes.append(node)
            index = hidden.isEmpty ? index + 1 : hidden.upperBound
        }
        return nodes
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

    /// A point's UTF-16 offset in its block's text.
    static func offset(of point: Point, in block: ElementNode) throws -> Int {
        if point.type == .element, try point.getNode().key == block.key {
            return block.getChildren().prefix(point.offset).reduce(0) { $0 + size(of: $1) }
        }
        return try point.getNode().getPreviousSiblings().reduce(point.offset) { $0 + size(of: $1) }
    }

    static func select(_ first: ElementNode, _ from: Int, _ last: ElementNode, _ to: Int) throws {
        guard let selection = try getSelection() as? RangeSelection else { return }
        selection.anchor = point(first, at: from)
        selection.focus = point(last, at: to)
        selection.dirty = true
    }

    private static func point(_ block: ElementNode, at offset: Int) -> Point {
        var remaining = offset
        for child in block.getChildren() {
            if let text = child as? TextNode, remaining <= size(of: child) {
                return Point(key: text.key, offset: remaining, type: .text)
            }
            remaining -= size(of: child)
        }
        return Point(key: block.key, offset: block.getChildrenSize(), type: .element)
    }

    // MARK: Content

    static func content(of element: ElementNode) -> (text: String, marks: [Mark]) {
        Runs.join(runs(in: element))
    }

    static func setContent(of block: BlockNode, text: String, marks: [Mark]) throws {
        let old = block.getChildren()
        for node in try textNodes(text: text, marks: marks) { try block.append([node]) }
        try old.forEach { try $0.remove() }
    }

    // MARK: Nodes

    private static func blockNode(_ block: FlatBlock) throws -> BlockNode {
        let node = BlockNode(blockId: block.id, kind: block.kind, checked: block.checked)
        switch block.kind {
        case .text:
            try node.append(try textNodes(text: block.text, marks: block.marks))
        case let .opaque(tag):
            try node.append([BlockCardNode(blockId: block.id, tag: tag)])
        }
        _ = try node.setIndent(block.depth)
        return node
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
                // A mention is one unit: it can't be edited inside, only deleted whole.
                if run.marks.contains(where: { $0.type == LexicalMarks.mention }) { _ = try node.setMode(mode: .token) }
                nodes.append(node)
            }
        }
        return nodes
    }

    private static func runs(in element: ElementNode) -> [Run] {
        element.getChildren().compactMap { child in
            if let text = child as? TextNode {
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
