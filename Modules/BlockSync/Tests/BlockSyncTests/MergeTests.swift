import Testing
@testable import BlockSync

struct MergeTests {
    private let base = page([block("a", "one"), block("b", "two"), block("c", "three")])

    @Test func ourOwnEchoChangesNothing() {
        var mine = base
        mine.blocks[0].text = "one!"
        #expect(Merge.merge(base: base, theirs: base, mine: mine) == mine)
    }

    @Test func remoteTextLandsOnBlocksIHaveNotTouched() {
        var theirs = base
        theirs.blocks[1].text = "two (remote)"
        #expect(Merge.merge(base: base, theirs: theirs, mine: base) == theirs)
    }

    @Test func myUnsentTextWinsOverRemoteText() {
        var theirs = base
        theirs.blocks[1].text = "two (remote)"
        var mine = base
        mine.blocks[1].text = "two (mine)"
        #expect(Merge.merge(base: base, theirs: theirs, mine: mine).blocks[1].text == "two (mine)")
    }

    @Test func remoteStructureIsTakenWhenMineIsUnchanged() {
        let theirs = page([block("c", "three"), block("x", "new"), block("a", "one", depth: 1)])
        var mine = base
        mine.blocks[0].text = "one (mine)"
        let merged = Merge.merge(base: base, theirs: theirs, mine: mine)
        #expect(merged.blocks.map(\.id) == ["c", "x", "a"])
        #expect(merged.blocks[2].text == "one (mine)")
        #expect(merged.blocks[2].depth == 1)
    }

    @Test func whenBothChangedStructureTheirDeletesAndInsertsAreFoldedIntoMine() {
        let theirs = page([block("a", "one"), block("x", "remote"), block("c", "three")]) // b deleted, x added
        let mine = page([block("a", "one"), block("b", "two"), block("m", "mine"), block("c", "three")]) // m added
        let merged = Merge.merge(base: base, theirs: theirs, mine: mine)
        #expect(merged.blocks.map(\.id) == ["a", "x", "m", "c"])
    }

    @Test func remoteTitleEditLandsUnlessIEditedIt() {
        let theirs = page(base.blocks, title: "Remote")
        #expect(Merge.merge(base: base, theirs: theirs, mine: base).title?.text == "Remote")
        let mine = page(base.blocks, title: "Mine")
        #expect(Merge.merge(base: base, theirs: theirs, mine: mine).title?.text == "Mine")
    }
}
