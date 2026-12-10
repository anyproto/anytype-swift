import UIKit

/// Selecting whole blocks. A long press in a block's margin or past the end of its line, or anywhere on it while
/// reading, highlights the block. Taps then add or remove blocks, and carrying on without lifting the finger
/// drags the highlighted blocks somewhere else.
@MainActor
final class BlockSelection: NSObject, UIGestureRecognizerDelegate {
    /// The picked blocks, in the order they were picked. Blocks nested under one come with it, so they're never
    /// picked on their own while it is.
    private(set) var ids: [String] = []
    var isActive: Bool { !ids.isEmpty }
    /// The picked blocks and the blocks nested under them.
    var highlightedIds: Set<String> { carried(Set(ids)) }

    var canSelect: () -> Bool = { false }
    var onChange: () -> Void = {}
    /// The blocks were dropped just above `beforeId`, or at the end of the page when it's nil.
    var onMove: (_ ids: Set<String>, _ beforeId: String?) -> Void = { _, _ in }
    /// The blocks that travel with the selected ones: those nested under them.
    var carried: (_ ids: Set<String>) -> Set<String> = { $0 }

    private let textView: UITextView
    private let highlights = CALayer()
    private var pressStart: CGPoint?
    private var drag: Drag?
    private let slotFeedback = UISelectionFeedbackGenerator()

    init(textView: UITextView) {
        self.textView = textView
        super.init()
        let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed))
        press.minimumPressDuration = 0.35
        press.delegate = self
        textView.addGestureRecognizer(press)
        textView.layer.insertSublayer(highlights, at: 0)
    }

    /// A tap while selecting: adds or removes the block under it, with the blocks nested under it. A tap on a
    /// nested block removes the block it came with. A tap beside every block ends the selection.
    func tap(at point: CGPoint) {
        guard let block = block(at: point) else { return clear() }
        if let owner = ids.first(where: { carried([$0]).contains(block.id) }) {
            ids.removeAll { $0 == owner }
        } else {
            pick(block.id)
        }
        changed()
    }

    func clear() {
        guard isActive else { return }
        ids = []
        changed()
    }

    /// The page changed: blocks that are gone drop out, and the highlights follow the text.
    func refresh() {
        guard isActive else { return }
        let present = Set(blockRanges().map(\.id))
        let kept = ids.filter(present.contains)
        if kept.count != ids.count {
            ids = kept
            onChange()
        }
        redraw()
    }

    // MARK: Gesture

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let point = touch.location(in: textView)
        guard canSelect(), let block = block(at: point) else { return false }
        // While typing, a press on the text itself is the text's own: it selects words.
        return isActive || !textView.isFirstResponder || isBeside(point, block)
    }

    /// The text view's own presses wait for this one, which gives up straight away outside its places.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        guard other !== textView.panGestureRecognizer, !(other is UITapGestureRecognizer), let view = other.view else { return false }
        return view.isDescendant(of: textView)
    }

    @objc private func pressed(_ press: UILongPressGestureRecognizer) {
        let point = press.location(in: textView)
        switch press.state {
        case .began: begin(at: point)
        case .changed: move(to: point)
        case .ended: drop()
        default: endDrag()
        }
    }

    private func begin(at point: CGPoint) {
        guard let block = block(at: point) else { return }
        if !highlightedIds.contains(block.id) {
            pick(block.id)
        }
        pressStart = point
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        changed()
    }

    /// Picking a block takes in the blocks nested under it, so any of them picked before fold into it.
    private func pick(_ id: String) {
        let nested = carried([id])
        ids.removeAll(where: nested.contains)
        ids.append(id)
    }

    // MARK: Drag

    private struct Drag {
        let lifted: UIView
        let indicator: UIView
        /// The finger's height on the lifted blocks.
        let grab: CGFloat
        /// Where blocks can be dropped: above each block that isn't moving, and after the last.
        let slots: [Slot]
        /// The slot the blocks were lifted from, when they sit together; dropping there changes nothing.
        let home: Slot?
        var slot: Slot?
        /// The finger's height on screen, kept for scrolling while it rests near an edge.
        var screenY: CGFloat
        let scroller: CADisplayLink

        func isHome(_ slot: Slot) -> Bool {
            home.map { $0.beforeId == slot.beforeId } ?? false
        }
    }

    private struct Slot {
        let beforeId: String?
        let y: CGFloat
    }

    private func move(to point: CGPoint) {
        if drag == nil {
            guard let start = pressStart, abs(point.y - start.y) > 8 else { return }
            startDrag(at: point)
        }
        guard var drag else { return }
        drag.screenY = point.y - textView.contentOffset.y
        drag.lifted.frame.origin.y = point.y - drag.grab
        let slot = drag.slots.min { abs($0.y - point.y) < abs($1.y - point.y) }
        if let slot, slot.y != drag.slot?.y {
            if drag.slot != nil { slotFeedback.selectionChanged() }
            drag.indicator.frame.origin.y = slot.y - 1
            // Back where they came from: the lifted blocks say enough.
            drag.indicator.isHidden = drag.isHome(slot)
        }
        drag.slot = slot
        self.drag = drag
    }

    private func startDrag(at point: CGPoint) {
        let ranges = blockRanges()
        let selected = highlightedIds
        let frames = ranges.filter { selected.contains($0.id) }.map { frame(of: $0.range) }
        guard let first = frames.first else { return }
        let lifted = liftedView(frames)
        lifted.frame.origin = CGPoint(x: first.minX, y: first.minY)
        textView.addSubview(lifted)
        let indicator = UIView(frame: CGRect(x: first.minX, y: 0, width: first.width, height: 2))
        indicator.backgroundColor = .Control.accent100
        indicator.layer.cornerRadius = 1
        textView.addSubview(indicator)
        let scroller = CADisplayLink(target: self, selector: #selector(scrollNearEdges))
        scroller.add(to: .main, forMode: .common)
        slotFeedback.selectionChanged()
        slotFeedback.prepare()
        drag = Drag(
            lifted: lifted, indicator: indicator, grab: point.y - first.minY, slots: slots(ranges, moving: selected),
            home: home(ranges, moving: selected), slot: nil, screenY: point.y - textView.contentOffset.y, scroller: scroller
        )
    }

    /// The moving blocks stacked on a card that follows the finger.
    private func liftedView(_ frames: [CGRect]) -> UIView {
        let card = UIView()
        card.backgroundColor = .systemBackground
        card.layer.cornerRadius = 10
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.18
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)
        var y: CGFloat = 0
        for frame in frames where y < 320 {
            guard let snapshot = textView.resizableSnapshotView(from: frame, afterScreenUpdates: false, withCapInsets: .zero) else { continue }
            snapshot.frame.origin = CGPoint(x: 0, y: y)
            card.addSubview(snapshot)
            y += frame.height
        }
        card.frame.size = CGSize(width: frames[0].width, height: min(y, 320))
        card.clipsToBounds = false
        card.alpha = 0.95
        return card
    }

    private func slots(_ ranges: [(id: String, range: NSRange)], moving: Set<String>) -> [Slot] {
        var slots = ranges.filter { !moving.contains($0.id) }.map { Slot(beforeId: $0.id, y: frame(of: $0.range).minY) }
        if let last = ranges.last {
            slots.append(Slot(beforeId: nil, y: frame(of: last.range).maxY))
        }
        return slots
    }

    private func home(_ ranges: [(id: String, range: NSRange)], moving: Set<String>) -> Slot? {
        guard let first = ranges.firstIndex(where: { moving.contains($0.id) }) else { return nil }
        let rest = ranges[first...].drop { moving.contains($0.id) }
        guard !rest.contains(where: { moving.contains($0.id) }) else { return nil }
        return Slot(beforeId: rest.first?.id, y: 0)
    }

    @objc private func scrollNearEdges() {
        guard let drag else { return }
        let edge: CGFloat = 90
        let visible = textView.bounds.height
        let step: CGFloat = drag.screenY < edge ? -8 : drag.screenY > visible - edge ? 8 : 0
        guard step != 0 else { return }
        let top = -textView.adjustedContentInset.top
        let bottom = max(top, textView.contentSize.height - visible + textView.adjustedContentInset.bottom)
        let offset = min(max(textView.contentOffset.y + step, top), bottom)
        guard offset != textView.contentOffset.y else { return }
        textView.contentOffset.y = offset
        move(to: CGPoint(x: 0, y: drag.screenY + offset))
    }

    private func drop() {
        if let drag, let slot = drag.slot, !drag.isHome(slot) {
            onMove(Set(ids), slot.beforeId)
        }
        endDrag()
    }

    private func endDrag() {
        pressStart = nil
        guard let drag else { return }
        drag.scroller.invalidate()
        drag.lifted.removeFromSuperview()
        drag.indicator.removeFromSuperview()
        self.drag = nil
    }

    // MARK: Geometry

    private struct Block {
        let id: String
        let frame: CGRect
    }

    private func changed() {
        redraw()
        onChange()
    }

    /// One tinted band per run of highlighted blocks, behind the text.
    private func redraw() {
        highlights.sublayers?.forEach { $0.removeFromSuperlayer() }
        let selected = highlightedIds
        var bands: [CGRect] = []
        for block in blockRanges() where selected.contains(block.id) {
            let frame = frame(of: block.range)
            if let last = bands.last, frame.minY <= last.maxY + 1 {
                bands[bands.count - 1] = last.union(frame)
            } else {
                bands.append(frame)
            }
        }
        for band in bands {
            let layer = CALayer()
            layer.frame = band
            layer.backgroundColor = UIColor.Control.accent100.withAlphaComponent(0.14).cgColor
            layer.cornerRadius = 10
            highlights.addSublayer(layer)
        }
    }

    private func block(at point: CGPoint) -> Block? {
        let storage = textView.textStorage
        guard storage.length > 0 else { return nil }
        let inset = textView.textContainerInset
        let inContainer = CGPoint(x: point.x - inset.left, y: point.y - inset.top)
        let index = textView.layoutManager.characterIndex(for: inContainer, in: textView.textContainer, fractionOfDistanceBetweenInsertionPoints: nil)
        // Past a line's end the nearest character can be the line break, which belongs to no block.
        for candidate in [index, index - 1] where candidate >= 0 && candidate < storage.length {
            var range = NSRange()
            guard let id = storage.attribute(BlockAppearance.blockKey, at: candidate, longestEffectiveRange: &range, in: NSRange(location: 0, length: storage.length)) as? String else { continue }
            let frame = frame(of: range)
            return frame.minY <= point.y && point.y < frame.maxY ? Block(id: id, frame: frame) : nil
        }
        return nil
    }

    /// Left of the text, or right of where the line under the finger ends.
    private func isBeside(_ point: CGPoint, _ block: Block) -> Bool {
        let inset = textView.textContainerInset
        guard point.x >= inset.left else { return true }
        let layoutManager = textView.layoutManager
        let inContainer = CGPoint(x: point.x - inset.left, y: point.y - inset.top)
        let glyph = layoutManager.glyphIndex(for: inContainer, in: textView.textContainer)
        let line = layoutManager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
        return inContainer.x > line.maxX + 16
    }

    /// Every block's text, in page order.
    private func blockRanges() -> [(id: String, range: NSRange)] {
        let storage = textView.textStorage
        var ranges: [(id: String, range: NSRange)] = []
        storage.enumerateAttribute(BlockAppearance.blockKey, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard let id = value as? String else { return }
            if let last = ranges.last, last.id == id {
                ranges[ranges.count - 1].range = NSUnionRange(last.range, range)
            } else {
                ranges.append((id, range))
            }
        }
        return ranges
    }

    /// The block's lines across the whole text width, in the text view's content.
    private func frame(of range: NSRange) -> CGRect {
        let layoutManager = textView.layoutManager
        let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        var lines = CGRect.null
        layoutManager.enumerateLineFragments(forGlyphRange: glyphs) { fragment, _, _, _, _ in
            lines = lines.union(fragment)
        }
        let inset = textView.textContainerInset
        return CGRect(x: inset.left - 8, y: lines.minY + inset.top, width: textView.textContainer.size.width + 16, height: lines.height)
    }
}
