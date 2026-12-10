import Testing
@testable import BlockSync

struct RunsTests {
    private let bold = MarkKey(type: 2)
    private let link = MarkKey(type: 5, param: "https://any.org")

    @Test func splitsAtEveryMarkBoundary() {
        let runs = Runs.make(text: "hello world", marks: [Mark(key: bold, range: 0..<5), Mark(key: link, range: 3..<8)])
        #expect(runs == [
            Run(text: "hel", marks: [bold]),
            Run(text: "lo", marks: [bold, link]),
            Run(text: " wo", marks: [link]),
            Run(text: "rld"),
        ])
    }

    @Test func roundTripKeepsOverlappingMarks() {
        let marks = [Mark(key: bold, range: 0..<5), Mark(key: link, range: 3..<8)]
        let joined = Runs.join(Runs.make(text: "hello world", marks: marks))
        #expect(joined.text == "hello world")
        #expect(joined.marks == marks)
    }

    @Test func touchingMarksWithTheSameKeyBecomeOne() {
        let marks = [Mark(key: bold, range: 0..<3), Mark(key: bold, range: 3..<6)]
        #expect(Runs.normalized(marks, in: "abcdefgh") == [Mark(key: bold, range: 0..<6)])
    }

    @Test func settingAMarkCutsTheOldOneOutOfTheRange() {
        let red = MarkKey(type: 6, param: "red"), blue = MarkKey(type: 6, param: "blue")
        let marks = [Mark(key: red, range: 0..<10), Mark(key: bold, range: 0..<4)]
        let set = Runs.setting(blue, replacing: [6], in: 3..<6, of: marks, text: "abcdefghij")
        #expect(set == [
            Mark(key: bold, range: 0..<4), Mark(key: red, range: 0..<3),
            Mark(key: blue, range: 3..<6), Mark(key: red, range: 6..<10),
        ].sorted { ($0.range.lowerBound, $0.range.upperBound) < ($1.range.lowerBound, $1.range.upperBound) })
        #expect(Runs.setting(nil, replacing: [6], in: 0..<10, of: marks, text: "abcdefghij") == [Mark(key: bold, range: 0..<4)])
    }

    @Test func dropsEmptyAndClampsOutOfRangeMarks() {
        let marks = [Mark(key: bold, range: 2..<2), Mark(key: link, range: 4..<99)]
        #expect(Runs.normalized(marks, in: "abcdef") == [Mark(key: link, range: 4..<6)])
    }

    @Test func neverSplitsASurrogatePair() {
        // "a😀b": the emoji is two UTF-16 units (1..<3). A mark ending inside it is extended to its end.
        let runs = Runs.make(text: "a😀b", marks: [Mark(key: bold, range: 0..<2)])
        #expect(runs == [Run(text: "a😀", marks: [bold]), Run(text: "b")])
    }

    @Test func emptyRunsAreIgnoredWhenJoining() {
        let joined = Runs.join([Run(text: "ab", marks: [bold]), Run(text: "", marks: [link]), Run(text: "cd", marks: [bold])])
        #expect(joined.text == "abcd")
        #expect(joined.marks == [Mark(key: bold, range: 0..<4)])
    }

    @Test func lineBreakKeepsOnlyMarksSharedByBothSides() {
        // Bold over "ab\ncd" stays one mark; bold that stops at the break no longer covers it.
        #expect(Runs.normalized([Mark(key: bold, range: 0..<5)], in: "ab\ncd") == [Mark(key: bold, range: 0..<5)])
        #expect(Runs.normalized([Mark(key: bold, range: 0..<3)], in: "ab\ncd") == [Mark(key: bold, range: 0..<2)])
        #expect(Runs.normalized([Mark(key: bold, range: 0..<6)], in: "ab\n\ncd") == [Mark(key: bold, range: 0..<6)])
        #expect(Runs.normalized([Mark(key: bold, range: 0..<3)], in: "ab\n") == [Mark(key: bold, range: 0..<2)])
    }

    @Test func styleStringIsCanonicalAndRoundTrips() {
        let keys: Set<MarkKey> = [link, MarkKey(type: 9, param: "a;b%c"), bold]
        let encoded = MarkKey.encode(keys)
        #expect(encoded == MarkKey.encode(Set(keys.reversed())))
        #expect(MarkKey.decode(encoded) == keys)
        #expect(MarkKey.decode("") == [])
    }
}
