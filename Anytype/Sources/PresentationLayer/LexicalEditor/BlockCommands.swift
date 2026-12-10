import Foundation
import BlockSync
import Lexical
import Services

/// What the toolbar and taps do to the page. Each is one editor update, so it undoes and syncs as one step.
enum BlockCommands {

    /// Moves the selected blocks, and the blocks nested under them, one level in or out.
    /// A block can only go in under a text block directly above it, so the tree stays valid.
    static func indent(_ delta: Int, in editor: Editor) {
        try? editor.update {
            let selected = Set(selectedBlocks().map(\.key))
            let all = (getRoot()?.getChildren() ?? []).compactMap { $0 as? BlockNode }
            var moved: Set<NodeKey> = []
            for (index, block) in all.enumerated() where selected.contains(block.key) && !moved.contains(block.key) {
                guard canShift(block, by: delta, above: index > 0 ? all[index - 1] : nil) else { continue }
                let depth = block.getIndent()
                let nested = all[(index + 1)...].prefix { $0.getIndent() > depth }
                for node in [block] + nested {
                    _ = try node.setIndent(node.getIndent() + delta)
                    // The hidden blocks move in or out with their owner.
                    if !node.folded.isEmpty {
                        try node.setFolded(node.folded.map { var hidden = $0; hidden.depth += delta; return hidden })
                    }
                    moved.insert(node.key)
                }
            }
        }
    }

    /// Moves the caret's block, with the blocks nested under it, past its neighbour at the same level.
    /// At the first or last child of a parent it stays put.
    static func move(_ direction: Int, in editor: Editor) {
        try? editor.update {
            guard let block = selectedBlocks().first else { return }
            let all = (getRoot()?.getChildren() ?? []).compactMap { $0 as? BlockNode }
            guard let index = all.firstIndex(where: { $0.key == block.key }) else { return }
            let depth = block.getIndent()
            let unit = nestedRun(all, at: index)
            let caret = LexicalPageMapper.caret()
            if direction < 0 {
                guard let previous = all[..<index].last(where: { $0.getIndent() <= depth }), previous.getIndent() == depth else { return }
                for node in unit { _ = try previous.insertBefore(nodeToInsert: node) }
            } else {
                let next = index + unit.count
                guard next < all.count, all[next].getIndent() == depth, var anchor = nestedRun(all, at: next).last else { return }
                for node in unit {
                    _ = try anchor.insertAfter(nodeToInsert: node)
                    anchor = node
                }
            }
            if let caret { try LexicalPageMapper.restore(caret) }
        }
    }

    static func setStyle(_ style: BlockText.Style, in editor: Editor) {
        try? editor.update {
            for block in selectedBlocks() where !block.kind.isOpaque {
                try block.setKind(.text(style: style.raw))
            }
        }
    }

    /// Deletes the caret's block; the caret goes to the end of the block above, or the title for the first one.
    /// Blocks nested under it move up a level, as when it's backspaced away.
    static func deleteBlock(in editor: Editor) {
        try? editor.update {
            guard let block = selectedBlocks().first else { return }
            try BlockFolding.unfold(block)
            let previous = block.getPreviousSibling() as? ElementNode
            try block.remove()
            _ = try previous?.selectEnd()
        }
    }

    /// The title has no formatting, so it's left alone.
    static func toggleFormat(_ format: TextFormatType, in editor: Editor) {
        try? editor.update {
            guard let selection = try getSelection() as? RangeSelection,
                  try selection.anchor.getNode().getTopLevelElement() is BlockNode else { return }
            editor.dispatchCommand(type: .formatText, payload: format)
        }
    }

    static func toggleChecked(blockId: String, in editor: Editor) {
        try? editor.update {
            guard let block = getRoot()?.getChildren().first(where: { ($0 as? BlockNode)?.blockId == blockId }) as? BlockNode else { return }
            try block.setChecked(!block.checked)
        }
    }

    /// Puts a non-text block at the caret: in place of an empty block, otherwise below it. The caret goes to the
    /// text block under it, adding one if needed. Must run inside `editor.update`.
    static func insertCard(_ content: BlockContent) throws {
        guard let selection = try getSelection() as? RangeSelection,
              let current = try selection.anchor.getNode().getTopLevelElement() else { return }
        let tag = content.lexicalTag
        let card = BlockNode(blockId: BlockIdGenerator.mint(), kind: .opaque(tag: tag))
        try card.append([BlockCardNode(blockId: card.blockId, tag: tag)])
        _ = try current.insertAfter(nodeToInsert: card)
        _ = try card.setIndent(current.getIndent())
        if let block = current as? BlockNode, !block.kind.isOpaque, block.isEmpty(), block.folded.isEmpty {
            try block.remove()
        }
        if let next = card.getNextSibling() as? BlockNode, !next.kind.isOpaque, next.isEmpty() {
            _ = try next.selectStart()
            return
        }
        let next = BlockNode(blockId: BlockIdGenerator.mint(), kind: BlockNode.textKind)
        _ = try card.insertAfter(nodeToInsert: next)
        _ = try next.setIndent(card.getIndent())
        _ = try next.selectStart()
    }

    // MARK: Selected blocks

    /// Moves the blocks, each with the blocks nested under it, to just above `target`, or to the end of the page.
    /// They land at the target's depth, keeping their own nesting.
    static func moveBlocks(_ ids: Set<String>, before targetId: String?, in editor: Editor) {
        try? editor.update {
            let all = topLevelBlocks()
            let moving = units(of: ids, in: all)
            let movingKeys = Set(moving.joined().map(\.key))
            let target = targetId.flatMap { id in all.first { $0.blockId == id } }
            guard !moving.isEmpty, !(target.map { movingKeys.contains($0.key) } ?? false) else { return }
            let depth = target?.getIndent() ?? 0
            for unit in moving {
                let shift = depth - (unit.first?.getIndent() ?? depth)
                for node in unit {
                    try shiftDepth(of: node, by: shift)
                    if let target {
                        _ = try target.insertBefore(nodeToInsert: node)
                    } else {
                        try getRoot()?.append([node])
                    }
                }
            }
        }
    }

    /// Deletes the blocks and everything nested or folded under them.
    static func deleteBlocks(_ ids: Set<String>, in editor: Editor) {
        try? editor.update {
            for node in units(of: ids, in: topLevelBlocks()).joined() {
                try node.remove()
            }
        }
    }

    /// Puts a copy of the blocks, with what's nested and folded under them, below the last of them. The copies are
    /// decoded like a paste, so the editing rules give them new ids.
    static func duplicateBlocks(_ ids: Set<String>, in editor: Editor) {
        try? editor.update {
            let nodes = Array(units(of: ids, in: topLevelBlocks()).joined())
            guard var anchor = nodes.last as Node? else { return }
            let data = try JSONEncoder().encode(nodes as [Node])
            for copy in try JSONDecoder().decode(SerializedNodeArray.self, from: data).nodeArray {
                _ = try anchor.insertAfter(nodeToInsert: copy)
                anchor = copy
            }
        }
    }

    /// The blocks as Lexical's own copy writes them, so pasting them here works like any copy and paste.
    static func encodeBlocks(_ ids: Set<String>, in editor: Editor) -> (nodes: Data, text: String)? {
        try? editor.getEditorState().read {
            let nodes = Array(units(of: ids, in: topLevelBlocks()).joined())
            guard !nodes.isEmpty else { return nil }
            return (try JSONEncoder().encode(nodes as [Node]), nodes.map { $0.getTextContent() }.joined(separator: "\n"))
        }
    }

    /// What the middleware needs to move the blocks elsewhere. Nested blocks are its children, so they go with
    /// them; a heading's folded section is its siblings, so those are named too.
    static func movableIds(_ ids: Set<String>, in editor: Editor) -> [String] {
        (try? editor.getEditorState().read {
            units(of: ids, in: topLevelBlocks()).compactMap(\.first).flatMap { head in
                [head.blockId] + head.folded.filter { $0.depth == head.getIndent() }.map(\.id)
            }
        }) ?? []
    }

    /// The blocks a move of `ids` carries: each one and the blocks nested under it.
    static func carriedIds(_ ids: Set<String>, in editor: Editor) -> Set<String> {
        Set((try? editor.getEditorState().read {
            units(of: ids, in: topLevelBlocks()).joined().map(\.blockId)
        }) ?? [])
    }

    static func setStyle(_ style: BlockText.Style, of ids: Set<String>, in editor: Editor) {
        try? editor.update {
            for block in topLevelBlocks() where ids.contains(block.blockId) && !block.kind.isOpaque {
                try block.setKind(.text(style: style.raw))
            }
        }
    }

    /// Bold and the like on the blocks' whole text: on for all of them unless every one has it already.
    static func toggleFormat(_ type: TextFormatType, of ids: Set<String>, in editor: Editor) {
        try? editor.update {
            let texts = topLevelBlocks()
                .filter { ids.contains($0.blockId) && !$0.kind.isOpaque }
                .flatMap { $0.getChildren().compactMap { $0 as? TextNode } }
            let on = !texts.allSatisfy { $0.getFormat().isTypeSet(type: type) }
            for text in texts where text.getFormat().isTypeSet(type: type) != on {
                _ = try text.setFormat(format: toggleTextFormatType(format: text.getFormat(), type: type, alignWithFormat: nil))
            }
        }
    }

    /// Runs `apply` with each text block's whole text selected, as one undo step.
    static func forEachWholeBlock(_ ids: Set<String>, in editor: Editor, _ apply: (RangeSelection) throws -> Void) {
        try? editor.update {
            for block in topLevelBlocks() where ids.contains(block.blockId) && !block.kind.isOpaque {
                _ = try block.selectStart()
                try LexicalPageMapper.select(block, 0, block, (block.getTextContent() as NSString).length)
                guard let selection = try getSelection() as? RangeSelection else { continue }
                try apply(selection)
            }
        }
    }

    /// Each selected block with the blocks nested under it, in page order. A block nested under another selected
    /// one is already part of that one's unit.
    private static func units(of ids: Set<String>, in all: [BlockNode]) -> [ArraySlice<BlockNode>] {
        var units: [ArraySlice<BlockNode>] = []
        var index = 0
        while index < all.count {
            guard ids.contains(all[index].blockId) else {
                index += 1
                continue
            }
            let unit = nestedRun(all, at: index)
            units.append(unit)
            index += unit.count
        }
        return units
    }

    private static func shiftDepth(of node: BlockNode, by shift: Int) throws {
        guard shift != 0 else { return }
        _ = try node.setIndent(node.getIndent() + shift)
        if !node.folded.isEmpty {
            try node.setFolded(node.folded.map { var hidden = $0; hidden.depth += shift; return hidden })
        }
    }

    private static func topLevelBlocks() -> [BlockNode] {
        (getRoot()?.getChildren() ?? []).compactMap { $0 as? BlockNode }
    }

    /// The block at `index` and the blocks nested under it.
    private static func nestedRun(_ all: [BlockNode], at index: Int) -> ArraySlice<BlockNode> {
        let depth = all[index].getIndent()
        return all[index...].prefix { $0.key == all[index].key || $0.getIndent() > depth }
    }

    private static func canShift(_ block: BlockNode, by delta: Int, above previous: BlockNode?) -> Bool {
        if delta < 0 { return block.getIndent() > 0 }
        guard let previous, !previous.kind.isOpaque else { return false }
        return block.getIndent() <= previous.getIndent()
    }

    private static func selectedBlocks() -> [BlockNode] {
        guard let selection = try? getSelection() as? RangeSelection, let nodes = try? selection.getNodes() else { return [] }
        var seen: Set<NodeKey> = []
        return nodes.compactMap { $0.getTopLevelElement() as? BlockNode }.filter { seen.insert($0.key).inserted }
    }
}
