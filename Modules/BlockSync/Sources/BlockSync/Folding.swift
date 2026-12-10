extension FlatDocument {
    /// The blocks that folding the block at `index` hides. A heading hides what follows it up to a heading of the
    /// same or higher level; any other block hides the blocks nested under it. `level` is nil for non-headings.
    public static func section(of index: Int, in blocks: [FlatBlock], level: (FlatBlock) -> Int?) -> Range<Int> {
        let owner = blocks[index]
        let ownerLevel = level(owner)
        let end = blocks[(index + 1)...].firstIndex { block in
            if block.depth != owner.depth { return block.depth < owner.depth }
            guard let ownerLevel else { return true }
            return level(block).map { $0 <= ownerLevel } ?? false
        }
        return (index + 1)..<(end ?? blocks.count)
    }
}
