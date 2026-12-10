import BlockSync
@preconcurrency import Lexical
import Services

/// Folding takes a block's section out of the editor's text and keeps it on the block's node, so it is still
/// read, synced, moved and undone with that block. Any edit that would split the two unfolds it first.
/// Everything here must run inside `editor.update`.
enum BlockFolding {
    static func toggle(_ block: BlockNode) throws {
        if block.folded.isEmpty {
            try fold(block)
        } else {
            try unfold(block)
        }
    }

    static func unfold(_ owner: BlockNode, remembering: Bool = true) throws {
        let hidden = owner.getLatest().folded
        guard !hidden.isEmpty else { return }
        if remembering {
            remember(folded: false, LexicalPageMapper.flatBlock(owner))
        }
        try owner.setFolded([])
        var anchor = owner
        for node in try LexicalPageMapper.nodes(hidden) {
            _ = try anchor.insertAfter(nodeToInsert: node)
            anchor = node
        }
    }

    /// Whether a block starts folded: what was last chosen on this device. Toggle blocks start closed, as in
    /// the old editor.
    static func isMarkedFolded(_ block: FlatBlock) -> Bool {
        let toggled = ToggleStorage.shared.isToggled(blockId: block.id)
        return block.textStyle?.isToggle == true ? !toggled : toggled
    }

    /// Undo and redo bring folds back and forth without going through `toggle`.
    static func rememberCurrent() {
        for block in getRoot()?.getChildren().compactMap({ $0 as? BlockNode }) ?? [] {
            remember(folded: !block.folded.isEmpty, LexicalPageMapper.flatBlock(block))
        }
    }

    static func section(of index: Int, in blocks: [FlatBlock]) -> Range<Int> {
        FlatDocument.section(of: index, in: blocks) { $0.textStyle?.headingLevel }
    }

    /// Typing, moving or restyling can leave a block that no longer holds exactly what it hides.
    static func unfoldIfOutgrown(around block: BlockNode) throws {
        for owner in [block.getPreviousSibling() as? BlockNode, block].compactMap({ $0 })
        where owner.isAttached() && !owner.getLatest().folded.isEmpty && !holdsItsSection(owner) {
            try unfold(owner)
        }
    }

    /// Run before a command deletes or replaces text. A selection reaching past a folded block only unfolds it,
    /// so nothing is deleted unseen; returns true to swallow the command then.
    static func reveal() throws -> Bool {
        guard let selection = try getSelection() as? RangeSelection else { return false }
        let selected = try selection.getNodes().compactMap { $0.getTopLevelElement() as? BlockNode }
        if !selection.isCollapsed() {
            // Within one block's own text nothing hidden is touched.
            guard Set(selected.map(\.key)).count > 1 else { return false }
            let folded = selected.filter { !$0.getLatest().folded.isEmpty }
            try folded.forEach { try unfold($0) }
            return !folded.isEmpty
        }
        // Deleting at the start of a block joins it to the one above.
        if let block = EditingRules.blockAtStart(selection) {
            if let previous = block.getPreviousSibling() as? BlockNode { try unfold(previous) }
            try unfold(block)
        }
        return false
    }

    /// For find: shows everything without forgetting what was folded.
    static func unfoldAll() throws {
        while let owner = getRoot()?.getChildren().compactMap({ $0 as? BlockNode }).first(where: { !$0.folded.isEmpty }) {
            try unfold(owner, remembering: false)
        }
    }

    private static func fold(_ owner: BlockNode) throws {
        let page = LexicalPageMapper.read(anchorId: "").blocks
        guard let index = page.firstIndex(where: { $0.id == owner.blockId }) else { return }
        let hidden = Array(page[section(of: index, in: page)])
        guard !hidden.isEmpty else { return }
        let ids = Set(hidden.map(\.id))
        let caretBlock = try (getSelection() as? RangeSelection)?.focus.getNode().getTopLevelElement() as? BlockNode
        if let caretBlock, ids.contains(caretBlock.blockId) {
            _ = try owner.selectEnd()
        }
        while let next = owner.getNextSibling() as? BlockNode, ids.contains(next.blockId) {
            try next.remove()
        }
        try owner.setFolded(hidden)
        remember(folded: true, LexicalPageMapper.flatBlock(owner))
    }

    private static func holdsItsSection(_ owner: BlockNode) -> Bool {
        let hidden = owner.getLatest().folded
        let next = (owner.getNextSibling() as? BlockNode).map(LexicalPageMapper.flatBlock)
        let blocks = [LexicalPageMapper.flatBlock(owner)] + hidden + [next].compactMap { $0 }
        return section(of: 0, in: blocks) == 1..<(1 + hidden.count)
    }

    private static func remember(folded: Bool, _ block: FlatBlock) {
        if isMarkedFolded(block) != folded {
            ToggleStorage.shared.toggle(blockId: block.id)
        }
    }
}

extension BlockText.Style {
    var headingLevel: Int? {
        switch self {
        case .header, .toggleHeader: 1
        case .header2, .toggleHeader2: 2
        case .header3, .toggleHeader3: 3
        case .header4: 4
        default: nil
        }
    }

    var isToggle: Bool {
        switch self {
        case .toggle, .toggleHeader, .toggleHeader2, .toggleHeader3: true
        default: false
        }
    }
}
