@testable import BlockSync

enum Style {
    static let text = 0
    static let header = 1
    static let checkbox = 7
    static let bulleted = 8
}

func block(_ id: String, _ text: String = "", depth: Int = 0, style: Int = Style.text, marks: [Mark] = [], checked: Bool = false) -> FlatBlock {
    FlatBlock(id: id, depth: depth, kind: .text(style: style), text: text, marks: marks, checked: checked)
}

func page(_ blocks: [FlatBlock], title: String = "Title") -> FlatDocument {
    FlatDocument(anchorId: "header", title: block("title", title), blocks: blocks)
}

/// Deterministic, so a failing random case can be replayed from its seed.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
