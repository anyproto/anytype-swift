#if DEBUG
import BlockSync
import Foundation
import Services
import UIKit

// Perf testing only: `defaults write io.anytype.app.dev LexicalScrollBenchmark -bool YES` scrolls the page to the
// bottom and back at a steady speed, then logs frame count, frames over 25 ms, and the worst frame.
@MainActor
final class ScrollBenchmark: NSObject {
    private let speed: CGFloat = 2500
    private weak var scrollView: UIScrollView?
    private var link: CADisplayLink?
    private var direction: CGFloat = 1
    private var last: CFTimeInterval = 0
    private var frames = 0
    private var hitches = 0
    private var worstMs = 0

    func startIfEnabled(_ scrollView: UIScrollView) {
        guard UserDefaults.standard.bool(forKey: "LexicalScrollBenchmark"), link == nil else { return }
        self.scrollView = scrollView
        let link = CADisplayLink(target: self, selector: #selector(tick))
        self.link = link
        // Starts after the page has settled, so opening doesn't count as scroll hitches.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { link.add(to: .main, forMode: .common) }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        defer { last = link.timestamp }
        guard last > 0, let scrollView else { return }
        let dt = link.timestamp - last
        record(Int(dt * 1000))
        let maxY = scrollView.contentSize.height - scrollView.bounds.height
        let y = min(max(scrollView.contentOffset.y + direction * speed * dt, 0), maxY)
        scrollView.contentOffset.y = y
        if direction > 0, y >= maxY { report("down"); direction = -1 }
        else if direction < 0, y <= 0 { report("up"); stop() }
    }

    private func record(_ ms: Int) {
        frames += 1
        worstMs = max(worstMs, ms)
        if ms > 25 { hitches += 1 }
    }

    private func report(_ pass: String) {
        let height = Int(scrollView?.contentSize.height ?? 0)
        lexicalLog.notice("scroll \(pass, privacy: .public) \(height, privacy: .public) pt: frames \(self.frames, privacy: .public), over 25 ms \(self.hitches, privacy: .public), worst \(self.worstMs, privacy: .public) ms")
        frames = 0; hitches = 0; worstMs = 0
    }
}

// Perf testing only: `defaults write io.anytype.app.dev LexicalSyntheticBlocks -int <n>` appends n generated blocks
// to every page. The editor is read-only while this is on, so the made-up blocks are never sent.
enum SyntheticBlocks {
    static var count: Int { UserDefaults.standard.integer(forKey: "LexicalSyntheticBlocks") }

    static func appended(to document: FlatDocument) -> FlatDocument {
        var document = document
        document.blocks += (0..<count).map(block)
        document.normalizeDepths()
        return document
    }

    private static let words = "the quick editor renders every block as one paragraph while sync keeps middleware and lexical aligned across devices".split(separator: " ")

    private static func block(_ i: Int) -> FlatBlock {
        let style: BlockText.Style = i % 25 == 0 ? .header2 : (i % 7 < 2 ? .bulleted : .text)
        let length = [4, 12, 25, 60][i % 4]
        let text = (0..<length).map { words[($0 * 7 + i) % words.count] }.joined(separator: " ")
        return FlatBlock(id: "synthetic-\(i)", depth: i % 7 == 1 ? 1 : 0, kind: .text(style: style.raw), text: text)
    }
}
#endif
