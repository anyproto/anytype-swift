/// A model of what the middleware does with each op. The tests check `apply(diff(a, b), to: a) == b` against it.
extension FlatDocument {
    func applying(_ ops: [BlockOp]) -> FlatDocument {
        var tree = Tree(blocks, anchorId: anchorId)
        var content = Dictionary(blocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var title = self.title

        for op in ops {
            switch op {
            case let .create(block, placement):
                content[block.id] = block
                tree.place(block.id, placement)
            case let .move(id, placement):
                tree.place(id, placement)
            case let .setText(id, text, marks):
                if title?.id == id {
                    title?.text = text
                    title?.marks = marks
                } else {
                    content[id]?.text = text
                    content[id]?.marks = marks
                }
            case let .setStyle(id, style):
                content[id]?.kind = .text(style: style)
            case let .setChecked(id, checked):
                content[id]?.checked = checked
            case let .delete(ids):
                ids.forEach { tree.remove($0) }
            }
        }

        let body = tree.preorder().compactMap { entry -> FlatBlock? in
            guard var block = content[entry.id] else { return nil }
            block.depth = entry.depth
            return block
        }
        return FlatDocument(anchorId: anchorId, title: title, blocks: body)
    }
}
