import Testing
@testable import BlockSync

/// Random pages, random edits: sending the diff must always rebuild exactly the edited page.
struct RandomEditTests {
    @Test(arguments: 0..<3000)
    func applyingTheDiffRebuildsTheEditedPage(seed: Int) {
        var rng = SplitMix64(seed: UInt64(seed))
        var ids = IdSource()
        let old = randomPage(&rng, &ids)
        var new = old
        for _ in 0..<Int.random(in: 1...6, using: &rng) {
            edit(&new, &rng, &ids)
        }

        let ops = Diff.ops(from: old, to: new)
        #expect(old.applying(ops) == new, "seed \(seed)")
        #expect(Diff.ops(from: new, to: new).isEmpty)
    }

    private struct IdSource {
        private var next = 0
        mutating func make() -> String {
            next += 1
            return "b\(next)"
        }
    }

    private func randomPage(_ rng: inout SplitMix64, _ ids: inout IdSource) -> FlatDocument {
        let count = Int.random(in: 0...12, using: &rng)
        let blocks = (0..<count).map { _ in
            block(ids.make(), randomText(&rng), depth: Int.random(in: 0...3, using: &rng), style: randomStyle(&rng))
        }
        return page(blocks)
    }

    private func edit(_ doc: inout FlatDocument, _ rng: inout SplitMix64, _ ids: inout IdSource) {
        let count = doc.blocks.count
        let index = count > 0 ? Int.random(in: 0..<count, using: &rng) : 0
        switch Int.random(in: 0...9, using: &rng) {
        case 0 where count > 0: // type
            doc.blocks[index].text += randomText(&rng)
        case 1 where count > 0: // Enter: the original keeps the head, a new block gets the tail
            let text = doc.blocks[index].text
            let cut = text.index(text.startIndex, offsetBy: Int.random(in: 0...text.count, using: &rng))
            doc.blocks[index].text = String(text[..<cut])
            doc.blocks.insert(block(ids.make(), String(text[cut...]), depth: doc.blocks[index].depth), at: index + 1)
        case 2 where index > 0: // backspace at the start: merge into the block above
            let merged = doc.blocks.remove(at: index)
            doc.blocks[index - 1].text += merged.text
        case 3 where count > 0: // delete a selection of blocks
            let end = min(count, index + Int.random(in: 1...3, using: &rng))
            doc.blocks.removeSubrange(index..<end)
        case 4 where count > 0: // indent
            doc.blocks[index].depth += 1
        case 5 where count > 0: // outdent
            doc.blocks[index].depth -= 1
        case 6 where count > 0: // drag a block elsewhere
            let moved = doc.blocks.remove(at: index)
            doc.blocks.insert(moved, at: Int.random(in: 0...doc.blocks.count, using: &rng))
        case 7 where count > 0: // restyle
            doc.blocks[index].kind = .text(style: randomStyle(&rng))
        case 8 where count > 0: // tick
            doc.blocks[index].checked.toggle()
        default: // paste a new block
            let depth = Int.random(in: 0...2, using: &rng)
            doc.blocks.insert(block(ids.make(), randomText(&rng), depth: depth), at: count > 0 ? index : 0)
        }
        doc.normalizeDepths()
    }

    private func randomText(_ rng: inout SplitMix64) -> String {
        String((0..<Int.random(in: 0...4, using: &rng)).map { _ in "ab😀 ".randomElement(using: &rng)! })
    }

    private func randomStyle(_ rng: inout SplitMix64) -> Int {
        [Style.text, Style.header, Style.checkbox, Style.bulleted].randomElement(using: &rng)!
    }
}
