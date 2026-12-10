import Testing
@testable import BlockSync

private func level(_ block: FlatBlock) -> Int? {
    block.kind == .text(style: Style.header) ? 1 : block.kind == .text(style: 2) ? 2 : nil
}

private func section(of index: Int, _ blocks: [FlatBlock]) -> Range<Int> {
    FlatDocument.section(of: index, in: blocks, level: level)
}

@Test func headingHidesUpToNextHeadingOfSameOrHigherLevel() {
    let blocks = [
        block("a", style: Style.header), block("b"), block("c", style: 2), block("d"), block("e", style: Style.header),
    ]
    #expect(section(of: 0, blocks) == 1..<4)
    #expect(section(of: 2, blocks) == 3..<4)
    #expect(section(of: 4, blocks) == 5..<5)
}

@Test func otherBlocksHideOnlyWhatIsNestedUnderThem() {
    let blocks = [block("a"), block("b", depth: 1), block("c", depth: 2), block("d")]
    #expect(section(of: 0, blocks) == 1..<3)
    #expect(section(of: 3, blocks) == 4..<4)
}

@Test func nestedHeadingStopsWhereItsParentDoes() {
    let blocks = [block("a"), block("b", depth: 1, style: Style.header), block("c", depth: 1), block("d")]
    #expect(section(of: 1, blocks) == 2..<3)
}
