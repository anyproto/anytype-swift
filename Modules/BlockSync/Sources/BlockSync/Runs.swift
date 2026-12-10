/// A stretch of text with one set of marks. Lexical holds a block's text as runs (text nodes); the middleware holds
/// it as text plus mark ranges. Converting through runs also gives marks one canonical form.
public struct Run: Equatable, Sendable {
    public var text: String
    public var marks: Set<MarkKey>

    public init(text: String, marks: Set<MarkKey> = []) {
        self.text = text
        self.marks = marks
    }
}

public enum Runs {
    /// Splits text at every mark boundary. Neighbouring runs always differ in marks.
    ///
    /// A line break carries only the marks shared by the text on both sides of it. Lexical holds line breaks as
    /// separate nodes without marks, so this is the one rule that reads back the same from both sides.
    public static func make(text: String, marks: [Mark]) -> [Run] {
        let units = Array(text.utf16)
        let marks = marks.compactMap { clamped($0, in: units) }
        let breaks = units.indices.filter { units[$0] == newline }
        let cuts = Set([0, units.count] + breaks.flatMap { [$0, $0 + 1] } + marks.flatMap { [$0.range.lowerBound, $0.range.upperBound] }).sorted()

        var pieces = zip(cuts, cuts.dropFirst()).filter { $0 < $1 }.map { start, end in
            Run(
                text: String(decoding: units[start..<end], as: UTF16.self),
                marks: Set(marks.filter { $0.range.lowerBound <= start && $0.range.upperBound >= end }.map(\.key))
            )
        }
        for index in pieces.indices where pieces[index].text == "\n" {
            let before = pieces[..<index].last { $0.text != "\n" }?.marks ?? []
            let after = pieces[(index + 1)...].first { $0.text != "\n" }?.marks ?? []
            pieces[index].marks = before.intersection(after)
        }

        var runs: [Run] = []
        for piece in pieces {
            if let last = runs.last, last.marks == piece.marks {
                runs[runs.count - 1].text += piece.text
            } else {
                runs.append(piece)
            }
        }
        return runs
    }

    private static let newline = UInt16(UInt8(ascii: "\n"))

    /// Joins runs back into text and mark ranges. Touching ranges with the same key become one mark.
    public static func join(_ runs: [Run]) -> (text: String, marks: [Mark]) {
        var text = ""
        var offset = 0
        var open: [MarkKey: Int] = [:]
        var marks: [Mark] = []

        for run in runs where !run.text.isEmpty {
            for (key, start) in open where !run.marks.contains(key) {
                marks.append(Mark(key: key, range: start..<offset))
                open[key] = nil
            }
            for key in run.marks where open[key] == nil {
                open[key] = offset
            }
            text += run.text
            offset += run.text.utf16.count
        }
        for (key, start) in open {
            marks.append(Mark(key: key, range: start..<offset))
        }
        return (text, marks.sorted(by: canonicalOrder))
    }

    /// The canonical form of a block's marks: clamped to the text, empty marks dropped, touching ones joined, sorted.
    public static func normalized(_ marks: [Mark], in text: String) -> [Mark] {
        guard !marks.isEmpty else { return [] }
        return join(make(text: text, marks: marks)).marks
    }

    /// The marks with every mark of `types` cut out of `range`, and `key` applied over it instead, if given.
    public static func setting(_ key: MarkKey?, replacing types: Set<Int>, in range: Range<Int>, of marks: [Mark], text: String) -> [Mark] {
        let kept = marks.flatMap { mark -> [Mark] in
            guard types.contains(mark.key.type), mark.range.overlaps(range) else { return [mark] }
            let before = mark.range.lowerBound..<max(mark.range.lowerBound, range.lowerBound)
            let after = min(mark.range.upperBound, range.upperBound)..<mark.range.upperBound
            return [before, after].filter { !$0.isEmpty }.map { Mark(key: mark.key, range: $0) }
        }
        let added = key.map { [Mark(key: $0, range: range)] } ?? []
        return normalized(kept + added, in: text)
    }

    // Clamps to the text and moves any boundary that would split a surrogate pair to the end of the pair.
    private static func clamped(_ mark: Mark, in units: [UInt16]) -> Mark? {
        func snap(_ offset: Int) -> Int {
            let offset = min(max(offset, 0), units.count)
            guard offset > 0, offset < units.count,
                  UTF16.isLeadSurrogate(units[offset - 1]), UTF16.isTrailSurrogate(units[offset]) else { return offset }
            return offset + 1
        }
        let lower = snap(mark.range.lowerBound)
        let upper = snap(mark.range.upperBound)
        guard lower < upper else { return nil }
        return Mark(key: mark.key, range: lower..<upper)
    }

    private static func canonicalOrder(_ lhs: Mark, _ rhs: Mark) -> Bool {
        (lhs.range.lowerBound, lhs.range.upperBound) != (rhs.range.lowerBound, rhs.range.upperBound)
            ? (lhs.range.lowerBound, lhs.range.upperBound) < (rhs.range.lowerBound, rhs.range.upperBound)
            : lhs.key < rhs.key
    }
}
