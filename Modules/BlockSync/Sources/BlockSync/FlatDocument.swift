/// One block of a page, flattened: its place in the tree is just its depth in a pre-order list.
public struct FlatBlock: Equatable, Sendable, Codable {
    public enum Kind: Hashable, Sendable, Codable {
        /// A text block. `style` is the middleware's raw text style.
        case text(style: Int)
        /// Anything else (file, divider, bookmark...). The editor never changes its content or nests under it.
        case opaque(tag: String)

        public var isOpaque: Bool {
            if case .opaque = self { true } else { false }
        }
    }

    public let id: String
    public var depth: Int
    public var kind: Kind
    public var text: String
    public var marks: [Mark]
    public var checked: Bool

    /// Marks are stored in canonical form, so comparing two blocks never trips over equivalent mark lists.
    public init(id: String, depth: Int = 0, kind: Kind, text: String = "", marks: [Mark] = [], checked: Bool = false) {
        self.id = id
        self.depth = depth
        self.kind = kind
        self.text = text
        self.marks = Runs.normalized(marks, in: text)
        self.checked = checked
    }

    /// Everything the diff compares, apart from position.
    public func hasSameContent(as other: FlatBlock) -> Bool {
        kind == other.kind && text == other.text && marks == other.marks && checked == other.checked
    }
}

/// A page body in pre-order. The title is kept apart: it lives in the page header and only its text changes.
public struct FlatDocument: Equatable, Sendable {
    /// The existing root child the first body block sits after (the page header).
    public var anchorId: String
    public var title: FlatBlock?
    public var blocks: [FlatBlock]

    public init(anchorId: String, title: FlatBlock? = nil, blocks: [FlatBlock]) {
        self.anchorId = anchorId
        self.title = title
        self.blocks = blocks
        normalizeDepths()
    }

    /// Depth may grow by at most one per block and the first block is at depth 0. Deeper jumps are clamped,
    /// which is also what happens when a parent is deleted or outdented: its children move up to stay valid.
    /// Opaque blocks are leaves: nothing may be nested under them, so a text block can never end up inside a
    /// table or a file block.
    public mutating func normalizeDepths() {
        var maxDepth = 0
        for index in blocks.indices {
            blocks[index].depth = min(max(blocks[index].depth, 0), maxDepth)
            maxDepth = blocks[index].kind.isOpaque ? blocks[index].depth : blocks[index].depth + 1
        }
    }

    /// Same blocks in the same places with the same style and checkbox: only text or marks differ. The editor
    /// waits for a pause in typing before sending such a change and sends anything else at once.
    public func hasSameShape(as other: FlatDocument) -> Bool {
        blocks.count == other.blocks.count && zip(blocks, other.blocks).allSatisfy { mine, theirs in
            mine.id == theirs.id && mine.depth == theirs.depth && mine.kind == theirs.kind && mine.checked == theirs.checked
        }
    }

    /// The ids and depths in order: what "the structure is unchanged" compares.
    var structure: [Pair] {
        blocks.map { Pair(id: $0.id, depth: $0.depth) }
    }

    struct Pair: Equatable {
        let id: String
        let depth: Int
    }
}
