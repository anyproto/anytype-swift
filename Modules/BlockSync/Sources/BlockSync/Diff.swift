/// Turns "the page as last sent" and "the page as edited" into the block requests that make one into the other.
///
/// Order: placements (creates and moves) in page order, then content updates, then deletes. Each placed block goes
/// right after its previous sibling, which is already in place by then, so the final order is right by construction.
/// Deletes come last so children that should survive have already moved out of a deleted parent.
public enum Diff {
    public static func ops(from old: FlatDocument, to new: FlatDocument) -> [BlockOp] {
        let oldTree = Tree(old.blocks, anchorId: old.anchorId)
        let newTree = Tree(new.blocks, anchorId: new.anchorId)
        let oldBlocks = Dictionary(old.blocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var simulated = oldTree
        let placements = placementOps(new: new, newTree: newTree, oldTree: oldTree, oldBlocks: oldBlocks, simulated: &simulated)
        return placements
            + updateOps(old: old, new: new, oldBlocks: oldBlocks)
            + deleteOps(old: old, new: new, simulated: simulated)
    }

    private static func placementOps(
        new: FlatDocument, newTree: Tree, oldTree: Tree, oldBlocks: [String: FlatBlock], simulated: inout Tree
    ) -> [BlockOp] {
        var ops: [BlockOp] = []
        var stableByParent: [String: Set<String>] = [:]

        for block in new.blocks {
            guard let parentId = newTree.parent[block.id] else { continue }
            let stable = stableByParent[parentId] ?? stableChildren(of: parentId, newTree: newTree, oldTree: oldTree)
            stableByParent[parentId] = stable
            if stable.contains(block.id) { continue }

            let placement = placement(of: block.id, parentId: parentId, newTree: newTree, simulated: simulated)
            if oldBlocks[block.id] == nil {
                ops.append(.create(block, placement))
            } else if !simulated.isAlready(block.id, at: placement) {
                ops.append(.move(id: block.id, placement))
            }
            simulated.place(block.id, placement)
        }
        return ops
    }

    /// The children that keep their parent and stay put: the longest run of them still in their old relative order.
    private static func stableChildren(of parentId: String, newTree: Tree, oldTree: Tree) -> Set<String> {
        let oldIndex = Dictionary(oldTree.children(of: parentId).enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let kept = newTree.children(of: parentId).compactMap { id in oldIndex[id].map { (id: id, oldIndex: $0) } }
        return Set(longestIncreasingRun(kept.map(\.oldIndex)).map { kept[$0].id })
    }

    /// After the previous sibling; for a first child, after the page header at the top level, before the parent's
    /// current first child, or inside an empty parent.
    private static func placement(of id: String, parentId: String, newTree: Tree, simulated: Tree) -> Placement {
        let siblings = newTree.children(of: parentId)
        if let index = siblings.firstIndex(of: id), index > 0 {
            return .after(siblings[index - 1])
        }
        if parentId == Tree.root {
            return .after(newTree.anchorId)
        }
        if let first = simulated.children(of: parentId).first(where: { $0 != id }) {
            return .before(first)
        }
        return .inside(parentId)
    }

    private static func updateOps(old: FlatDocument, new: FlatDocument, oldBlocks: [String: FlatBlock]) -> [BlockOp] {
        var ops: [BlockOp] = []
        if let title = new.title, let oldTitle = old.title, title.id == oldTitle.id,
           title.text != oldTitle.text || title.marks != oldTitle.marks {
            ops.append(.setText(id: title.id, text: title.text, marks: title.marks))
        }
        for block in new.blocks {
            guard let before = oldBlocks[block.id], case let .text(style) = block.kind, case let .text(oldStyle) = before.kind else {
                continue
            }
            if block.text != before.text || block.marks != before.marks {
                ops.append(.setText(id: block.id, text: block.text, marks: block.marks))
            }
            if style != oldStyle {
                ops.append(.setStyle(id: block.id, style: style))
            }
            if block.checked != before.checked {
                ops.append(.setChecked(id: block.id, checked: block.checked))
            }
        }
        return ops
    }

    /// Only the topmost of the removed blocks: deleting a block already deletes what is still under it.
    private static func deleteOps(old: FlatDocument, new: FlatDocument, simulated: Tree) -> [BlockOp] {
        let kept = Set(new.blocks.map(\.id))
        let removed = old.blocks.map(\.id).filter { !kept.contains($0) }
        let removedSet = Set(removed)
        let topmost = removed.filter { id in !simulated.ancestors(of: id).contains(where: removedSet.contains) }
        return topmost.isEmpty ? [] : [.delete(ids: topmost)]
    }

    /// Indices of one longest strictly increasing subsequence, in O(n log n).
    static func longestIncreasingRun(_ values: [Int]) -> [Int] {
        var tails: [Int] = []          // index of the smallest tail value for each run length
        var previous = Array(repeating: -1, count: values.count)
        for (index, value) in values.enumerated() {
            var low = 0, high = tails.count
            while low < high {
                let mid = (low + high) / 2
                if values[tails[mid]] < value { low = mid + 1 } else { high = mid }
            }
            if low > 0 { previous[index] = tails[low - 1] }
            if low == tails.count { tails.append(index) } else { tails[low] = index }
        }
        var result: [Int] = []
        var current = tails.last ?? -1
        while current >= 0 {
            result.append(current)
            current = previous[current]
        }
        return result.reversed()
    }
}
