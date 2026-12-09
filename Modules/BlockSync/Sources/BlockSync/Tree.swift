/// The parent/children shape of a page body, derived from depths. The diff mutates a copy of the old tree to
/// track where blocks are as its operations run; the reference `apply` does the same with content.
struct Tree: Equatable {
    static let root = "\u{0}root"

    let anchorId: String
    private(set) var parent: [String: String] = [:]
    private(set) var children: [String: [String]] = [:]

    /// A block's parent is the nearest earlier block one level shallower. The anchor is the root's first child.
    init(_ blocks: [FlatBlock], anchorId: String) {
        self.anchorId = anchorId
        children[Self.root] = [anchorId]
        parent[anchorId] = Self.root
        var lastAtDepth: [String] = []
        for block in blocks {
            lastAtDepth.removeSubrange(min(block.depth, lastAtDepth.count)...)
            let parentId = lastAtDepth.last ?? Self.root
            parent[block.id] = parentId
            children[parentId, default: []].append(block.id)
            lastAtDepth.append(block.id)
        }
    }

    func children(of id: String) -> [String] {
        children[id] ?? []
    }

    func ancestors(of id: String) -> [String] {
        var result: [String] = []
        var current = parent[id]
        while let id = current, id != Self.root {
            result.append(id)
            current = parent[id]
        }
        return result
    }

    /// True if the block already sits where `placement` would put it, so the move can be skipped.
    func isAlready(_ id: String, at placement: Placement) -> Bool {
        switch placement {
        case let .after(target):
            guard let parentId = parent[target], parent[id] == parentId else { return false }
            let siblings = children(of: parentId)
            guard let index = siblings.firstIndex(of: target) else { return false }
            return siblings.indices.contains(index + 1) && siblings[index + 1] == id
        case let .before(target):
            guard let parentId = parent[target], parent[id] == parentId else { return false }
            let siblings = children(of: parentId)
            guard let index = siblings.firstIndex(of: target) else { return false }
            return index > 0 && siblings[index - 1] == id
        case let .inside(target):
            return children(of: target) == [id]
        }
    }

    /// Puts a block (with its subtree) where the middleware would: next to the target, or as the target's last child.
    mutating func place(_ id: String, _ placement: Placement) {
        detach(id)
        switch placement {
        case let .after(target), let .before(target):
            guard let parentId = parent[target], let index = children[parentId]?.firstIndex(of: target) else { return }
            let insertAt = placement == .after(target) ? index + 1 : index
            children[parentId]?.insert(id, at: insertAt)
            parent[id] = parentId
        case let .inside(target):
            children[target, default: []].append(id)
            parent[id] = target
        }
    }

    /// Removes a block and everything under it.
    mutating func remove(_ id: String) {
        detach(id)
        for child in children(of: id) {
            remove(child)
        }
        children[id] = nil
        parent[id] = nil
    }

    /// Ids in pre-order with depths, skipping the anchor: the flat order of the body.
    func preorder() -> [(id: String, depth: Int)] {
        var result: [(id: String, depth: Int)] = []
        func visit(_ id: String, depth: Int) {
            result.append((id, depth))
            children(of: id).forEach { visit($0, depth: depth + 1) }
        }
        children(of: Self.root).filter { $0 != anchorId }.forEach { visit($0, depth: 0) }
        return result
    }

    private mutating func detach(_ id: String) {
        guard let parentId = parent[id] else { return }
        children[parentId]?.removeAll { $0 == id }
    }
}
