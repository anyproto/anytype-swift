import Testing
@testable import BlockSync

struct DiffTests {
    @Test func unchangedPageSendsNothing() {
        let doc = page([block("a", "one"), block("b", "two", depth: 1)])
        #expect(Diff.ops(from: doc, to: doc).isEmpty)
    }

    @Test func typingSendsOnlyText() {
        let old = page([block("a", "hel"), block("b", "two")])
        let new = page([block("a", "hello"), block("b", "two")])
        #expect(Diff.ops(from: old, to: new) == [.setText(id: "a", text: "hello", marks: [])])
    }

    @Test func titleEditsGoOutAsText() {
        let old = page([block("a")], title: "Draft")
        let new = page([block("a")], title: "Drafts")
        #expect(Diff.ops(from: old, to: new) == [.setText(id: "title", text: "Drafts", marks: [])])
    }

    @Test func enterInTheMiddleSplitsWithoutSplitRequest() {
        let old = page([block("a", "helloworld"), block("b", "next")])
        let tail = block("n", "world")
        let new = page([block("a", "hello"), tail, block("b", "next")])
        #expect(Diff.ops(from: old, to: new) == [
            .create(tail, .after("a")),
            .setText(id: "a", text: "hello", marks: []),
        ])
    }

    @Test func enterAtTheStartCreatesTheEmptyBlockBefore() {
        let old = page([block("a", "hello")])
        let empty = block("n")
        let new = page([empty, block("a", "hello")])
        #expect(Diff.ops(from: old, to: new) == [.create(empty, .after("header"))])
    }

    @Test func enterOnTheFirstChildPlacesBeforeTheCurrentFirstChild() {
        let old = page([block("p", "parent"), block("c", "child", depth: 1)])
        let empty = block("n", depth: 1)
        let new = page([block("p", "parent"), empty, block("c", "child", depth: 1)])
        #expect(Diff.ops(from: old, to: new) == [.create(empty, .before("c"))])
    }

    @Test func firstChildOfAChildlessParentGoesInside() {
        let old = page([block("p", "parent")])
        let child = block("n", "new", depth: 1)
        let new = page([block("p", "parent"), child])
        #expect(Diff.ops(from: old, to: new) == [.create(child, .inside("p"))])
    }

    @Test func backspaceMergeMovesChildrenBeforeDeleting() {
        let old = page([
            block("a", "first"),
            block("b", "second"),
            block("c", "child", depth: 1),
        ])
        let new = page([
            block("a", "firstsecond"),
            block("c", "child", depth: 1),
        ])
        #expect(Diff.ops(from: old, to: new) == [
            .move(id: "c", .inside("a")),
            .setText(id: "a", text: "firstsecond", marks: []),
            .delete(ids: ["b"]),
        ])
    }

    @Test func indentIsOneMove() {
        let old = page([block("a"), block("b"), block("c")])
        let new = page([block("a"), block("b", depth: 1), block("c")])
        #expect(Diff.ops(from: old, to: new) == [.move(id: "b", .inside("a"))])
    }

    @Test func outdentIsOneMove() {
        let old = page([block("a"), block("b", depth: 1), block("c")])
        let new = page([block("a"), block("b"), block("c")])
        #expect(Diff.ops(from: old, to: new) == [.move(id: "b", .after("a"))])
    }

    @Test func movingOneBlockToTheEndIsOneMove() {
        let old = page([block("a"), block("b"), block("c"), block("d")])
        let new = page([block("b"), block("c"), block("d"), block("a")])
        #expect(Diff.ops(from: old, to: new) == [.move(id: "a", .after("d"))])
    }

    @Test func deletingAParentAndItsChildrenSendsOnlyTheParent() {
        let old = page([block("a"), block("b"), block("c", depth: 1), block("d")])
        let new = page([block("a"), block("d")])
        #expect(Diff.ops(from: old, to: new) == [.delete(ids: ["b"])])
    }

    @Test func styleAndCheckboxChangesAreSeparateRequests() {
        let old = page([block("a", "task", style: Style.text)])
        let new = page([block("a", "task", style: Style.checkbox, checked: true)])
        #expect(Diff.ops(from: old, to: new) == [
            .setStyle(id: "a", style: Style.checkbox),
            .setChecked(id: "a", checked: true),
        ])
    }

    @Test func pastingSeveralParagraphsCreatesThemInOrder() {
        let old = page([block("a", "start"), block("z", "end")])
        let p1 = block("p1", "one"), p2 = block("p2", "two"), p3 = block("p3", "three")
        let new = page([block("a", "start"), p1, p2, p3, block("z", "end")])
        #expect(Diff.ops(from: old, to: new) == [
            .create(p1, .after("a")),
            .create(p2, .after("p1")),
            .create(p3, .after("p2")),
        ])
    }

    @Test func equivalentMarksDoNotCountAsAChange() {
        let bold = MarkKey(type: 2)
        let old = page([block("a", "abcdef", marks: [Mark(key: bold, range: 0..<3), Mark(key: bold, range: 3..<6)])])
        let new = page([block("a", "abcdef", marks: [Mark(key: bold, range: 0..<6)])])
        #expect(Diff.ops(from: old, to: new).isEmpty)
    }

    @Test func nothingNestsUnderAnOpaqueBlock() {
        let doc = page([FlatBlock(id: "f", kind: .opaque(tag: "file")), block("a", depth: 1)])
        #expect(doc.blocks[1].depth == 0)
    }

    @Test func typingKeepsTheShapeButEnterDoesNot() {
        let old = page([block("a", "hel")])
        #expect(page([block("a", "hello")]).hasSameShape(as: old))
        #expect(!page([block("a", "hel"), block("n")]).hasSameShape(as: old))
        #expect(!page([block("a", "hel", style: Style.bulleted)]).hasSameShape(as: old))
    }

    @Test func longestIncreasingRun() {
        #expect(Diff.longestIncreasingRun([]) == [])
        #expect(Diff.longestIncreasingRun([3, 0, 1, 2]) == [1, 2, 3])
        #expect(Diff.longestIncreasingRun([0, 1, 2]) == [0, 1, 2])
    }
}
