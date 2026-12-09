/// Folds a remote change into the editor without losing edits that haven't been sent yet.
///
/// - base: the page as we last sent it (the shadow).
/// - theirs: the page as stored now, after someone else's change.
/// - mine: the page in the editor, possibly with unsent edits.
///
/// Content: a block keeps my version if I changed it since base, otherwise it takes theirs. That matches the
/// middleware's last-writer-wins, since my version is about to be sent.
///
/// Structure: if I haven't changed it since base, theirs is taken whole. Structural edits are sent at once, so that
/// is almost always the case. Otherwise mine is kept, with their deletions removed and their new blocks inserted.
public enum Merge {
    public static func merge(base: FlatDocument, theirs: FlatDocument, mine: FlatDocument) -> FlatDocument {
        let baseBlocks = index(base.blocks)
        let theirBlocks = index(theirs.blocks)
        let myBlocks = index(mine.blocks)

        let order = mine.structure == base.structure
            ? theirs.structure
            : mergedStructure(base: base, theirs: theirs, mine: mine, baseBlocks: baseBlocks, theirBlocks: theirBlocks)

        let blocks = order.compactMap { pair -> FlatBlock? in
            let mineBlock = myBlocks[pair.id]
            let theirBlock = theirBlocks[pair.id]
            let baseBlock = baseBlocks[pair.id]
            guard var block = pick(base: baseBlock, theirs: theirBlock, mine: mineBlock) else { return nil }
            block.depth = pair.depth
            return block
        }
        let title = pick(base: base.title, theirs: theirs.title, mine: mine.title)
        return FlatDocument(anchorId: theirs.anchorId, title: title, blocks: blocks)
    }

    private static func pick(base: FlatBlock?, theirs: FlatBlock?, mine: FlatBlock?) -> FlatBlock? {
        guard let mine else { return theirs }
        guard let theirs else { return mine }
        if let base, mine.hasSameContent(as: base) { return theirs }
        return mine
    }

    private static func mergedStructure(
        base: FlatDocument, theirs: FlatDocument, mine: FlatDocument,
        baseBlocks: [String: FlatBlock], theirBlocks: [String: FlatBlock]
    ) -> [FlatDocument.Pair] {
        var order = mine.structure.filter { pair in
            baseBlocks[pair.id] == nil || theirBlocks[pair.id] != nil
        }
        let present = Set(order.map(\.id))
        var previous: String?
        for pair in theirs.structure {
            defer { previous = pair.id }
            guard baseBlocks[pair.id] == nil, !present.contains(pair.id) else { continue }
            let insertAt = previous.flatMap { id in order.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0
            order.insert(pair, at: insertAt)
        }
        return order
    }

    private static func index(_ blocks: [FlatBlock]) -> [String: FlatBlock] {
        Dictionary(blocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
