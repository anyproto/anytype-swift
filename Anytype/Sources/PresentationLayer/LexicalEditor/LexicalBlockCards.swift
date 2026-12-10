import Combine
@preconcurrency import Lexical
import Services
import SwiftUI
import UIKit

/// A non-text block's view inside the text: a divider, an image, or a card. The view reads the block from the
/// document, so it stays current without re-rendering the page; a block just created is drawn from its tag.
final class BlockCardNode: DecoratorNode {
    static let nodeType = NodeType(rawValue: "anytypeCard")

    private(set) var blockId: String
    private(set) var tag = ""

    init(blockId: String, tag: String, key: NodeKey? = nil) {
        self.blockId = blockId
        self.tag = tag
        super.init(key)
    }

    required init(_ key: NodeKey?) {
        blockId = ""
        super.init(key)
    }

    required init(from decoder: any Decoder) throws {
        blockId = ""
        tag = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(String.self, forKey: .tag) ?? ""
        try super.init(from: decoder)
    }

    override func encode(to encoder: any Encoder) throws {
        try super.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tag, forKey: .tag)
    }

    func setBlockId(_ id: String) throws { try getWritable().blockId = id }

    private enum CodingKeys: String, CodingKey {
        case tag = "anytypeTag"
    }

    override class func getType() -> NodeType { nodeType }

    override func clone() -> Self {
        Self(blockId: blockId, tag: tag, key: key)
    }

    override func createView() -> UIView {
        let editor = getActiveEditor(), blockId = blockId, tag = tag
        // Lexical creates decorator views on the main thread.
        return MainActor.assumeIsolated {
            guard let editor, let cards = BlockCards.of(editor) else { return UIView() }
            return CardHostView(BlockCardView(cards: cards, blockId: blockId, tag: tag))
        }
    }

    override func decorate(view: UIView) {}

    override func sizeForDecoratorView(textViewWidth: CGFloat, attributes: [NSAttributedString.Key: Any]) -> CGSize {
        let indent = (attributes[.paragraphStyle] as? NSParagraphStyle)?.headIndent ?? 0
        let height = getActiveEditor().flatMap(BlockCards.of)?.height(blockId, tag: tag) ?? BlockCards.rowHeight
        return CGSize(width: max(textViewWidth - indent - 10, 0), height: height)
    }
}

/// Hosts a card without safe areas: cards scroll under the bars and the keyboard, and insetting them there squeezes them.
private final class CardHostView: UIView {
    private let host: UIHostingController<BlockCardView>

    init(_ card: BlockCardView) {
        host = UIHostingController(rootView: card)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        super.init(frame: .zero)
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(host.view)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// What one editor's cards read from and act on.
@MainActor
final class BlockCards {
    nonisolated static let rowHeight: CGFloat = 56
    private static let editors = NSMapTable<Editor, BlockCards>.weakToStrongObjects()

    let document: any BaseDocumentProtocol
    let open: (BlockContent) -> Void

    init(document: any BaseDocumentProtocol, open: @escaping (BlockContent) -> Void) {
        self.document = document
        self.open = open
    }

    func register(for editor: Editor) {
        Self.editors.setObject(self, forKey: editor)
    }

    nonisolated static func of(_ editor: Editor) -> BlockCards? {
        MainActor.assumeIsolated { editors.object(forKey: editor) }
    }

    func content(_ blockId: String, tag: String) -> BlockContent? {
        document.infoContainer.get(id: blockId)?.content ?? BlockContent(lexicalTag: tag)
    }

    nonisolated func height(_ blockId: String, tag: String) -> CGFloat {
        MainActor.assumeIsolated {
            switch content(blockId, tag: tag) {
            case .divider: 24
            case let .file(file) where file.contentType == .image: 220
            case .bookmark: 88
            default: Self.rowHeight
            }
        }
    }
}

private struct BlockCardView: View {
    let cards: BlockCards
    let blockId: String
    let tag: String
    /// Bumped on every document change: a linked object's name can arrive without the block itself changing.
    @State private var revision = 0

    var body: some View {
        let _ = revision
        Button { if let current { cards.open(current) } } label: {
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .onReceive(cards.document.syncPublisher.receive(on: DispatchQueue.main)) { _ in
            revision += 1
        }
    }

    private var current: BlockContent? {
        cards.content(blockId, tag: tag)
    }

    @ViewBuilder
    private var content: some View {
        switch current {
        case let .divider(divider):
            DividerCard(style: divider.style)
        case let .file(file) where file.contentType == .image && file.state == .done:
            CachedAsyncImage(url: file.contentUrl) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Color.Shape.transparentSecondary.clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        case let .file(file):
            objectCard(file.metadata.targetObjectId, fallback: "File")
        case let .link(link):
            objectCard(link.targetBlockID, fallback: "Link to object")
        case let .bookmark(bookmark):
            CardFrame {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bookmark.title.isEmpty ? "Bookmark" : bookmark.title).font(.headline).lineLimit(1)
                    Text(bookmark.theDescription).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    Text(bookmark.source?.absoluteString ?? "").font(.footnote).foregroundStyle(.tertiary).lineLimit(1)
                }
            }
        case .dataView:
            label("Set or collection", systemImage: "square.grid.2x2")
        case .table:
            label("Table", systemImage: "tablecells")
        default:
            label("Block", systemImage: "square.dashed")
        }
    }

    private func objectCard(_ targetId: String, fallback: String) -> some View {
        let details = cards.document.detailsStorage.get(id: targetId)
        return CardFrame {
            HStack(spacing: 10) {
                if let details {
                    IconView(icon: details.objectIconImage).frame(width: 24, height: 24)
                }
                Text(details?.objectName ?? fallback).lineLimit(1)
            }
        }
    }

    private func label(_ title: String, systemImage: String) -> some View {
        CardFrame { Label(title, systemImage: systemImage).foregroundStyle(.secondary) }
    }
}

private struct CardFrame<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).stroke(Color.Shape.primary))
            .padding(.vertical, 4)
            .contentShape(Rectangle())
    }
}

private struct DividerCard: View {
    let style: BlockDivider.Style

    var body: some View {
        if style == .dots {
            Text("• • •").foregroundStyle(.secondary).frame(maxWidth: .infinity)
        } else {
            Color.Shape.primary.frame(height: 1)
        }
    }
}
