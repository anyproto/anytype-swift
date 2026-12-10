@preconcurrency import Lexical
import UIKit

/// The fold buttons in the right margin, on every block that has something to fold: away from bullets and boxes,
/// and there while reading, not only once the caret is in the block.
@MainActor
final class FoldChevrons {
    private struct Chevron {
        let blockId: String
        let folded: Bool
    }

    private let textView: UITextView
    private let editor: Editor
    private var buttons: [String: UIButton] = [:]

    init(textView: UITextView, editor: Editor) {
        self.textView = textView
        self.editor = editor
    }

    func update() {
        let wanted = wanted()
        let lines = firstLineMids(Set(wanted.map(\.blockId)))
        // Blocks hidden inside a fold have no line, and no chevron.
        let chevrons = wanted.filter { lines[$0.blockId] != nil }
        let ids = Set(chevrons.map(\.blockId))
        for (id, button) in buttons where !ids.contains(id) {
            button.removeFromSuperview()
            buttons[id] = nil
        }
        for chevron in chevrons {
            guard let y = lines[chevron.blockId] else { continue }
            place(chevron, atY: y)
        }
    }

    private func wanted() -> [Chevron] {
        (try? editor.getEditorState().read {
            let page = LexicalPageMapper.read(anchorId: "").blocks
            let folded = Set((getRoot()?.getChildren() ?? []).compactMap { child in
                (child as? BlockNode).flatMap { $0.folded.isEmpty ? nil : $0.blockId }
            })
            return page.indices.compactMap { index -> Chevron? in
                let id = page[index].id
                if folded.contains(id) { return Chevron(blockId: id, folded: true) }
                return BlockFolding.section(of: index, in: page).isEmpty ? nil : Chevron(blockId: id, folded: false)
            }
        }) ?? []
    }

    /// For each block, the vertical middle of its first line.
    private func firstLineMids(_ ids: Set<String>) -> [String: CGFloat] {
        let storage = textView.textStorage, layoutManager = textView.layoutManager
        var mids: [String: CGFloat] = [:]
        storage.enumerateAttribute(BlockAppearance.blockKey, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard let id = value as? String, ids.contains(id), mids[id] == nil else { return }
            let glyph = layoutManager.glyphIndexForCharacter(at: range.location)
            let used = layoutManager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
            mids[id] = textView.textContainerInset.top + used.midY
        }
        return mids
    }

    private func place(_ chevron: Chevron, atY y: CGFloat) {
        let button = buttons[chevron.blockId] ?? makeButton(chevron.blockId)
        let symbol = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        button.setImage(UIImage(systemName: chevron.folded ? "chevron.right" : "chevron.down", withConfiguration: symbol), for: .normal)
        button.accessibilityLabel = chevron.folded ? "Unfold" : "Fold"
        button.tintColor = chevron.folded ? .Control.accent100 : .tertiaryLabel
        // The glyph sits in the 20 pt margin; the touch target reaches a little over the text's end.
        let width: CGFloat = 32
        button.frame = CGRect(x: textView.bounds.width - width, y: y - 22, width: width, height: 44)
    }

    private func makeButton(_ blockId: String) -> UIButton {
        let button = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in self?.toggle(blockId) })
        textView.addSubview(button)
        buttons[blockId] = button
        return button
    }

    private func toggle(_ blockId: String) {
        try? editor.update {
            let blocks = getRoot()?.getChildren().compactMap { $0 as? BlockNode }
            guard let block = blocks?.first(where: { $0.blockId == blockId }) else { return }
            try BlockFolding.toggle(block)
        }
    }
}
