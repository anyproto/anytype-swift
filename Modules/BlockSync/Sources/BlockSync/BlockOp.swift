/// Where a created or moved block goes, in the middleware's terms.
public enum Placement: Hashable, Sendable {
    /// Right after the target, as its sibling (middleware `bottom`).
    case after(String)
    /// Right before the target, as its sibling (middleware `top`).
    case before(String)
    /// As the target's last child (middleware `inner`). Only used when the target has no children.
    case inside(String)
}

/// One middleware request. A list of these is sent strictly in order.
public enum BlockOp: Equatable, Sendable {
    /// Creates the block with this id and its full content.
    case create(FlatBlock, Placement)
    /// Moves the block, with everything under it.
    case move(id: String, Placement)
    case setText(id: String, text: String, marks: [Mark])
    case setStyle(id: String, style: Int)
    case setChecked(id: String, checked: Bool)
    /// Deletes the blocks and everything under them.
    case delete(ids: [String])
}
