import BlockSync
import ProtobufMessages
import Services

extension FlatDocument {
    /// The page as stored: the header's title, then the body in pre-order.
    ///
    /// Row, column and div layout blocks are transparent: their children sit at the layout's own level. Anything
    /// that isn't text is an opaque leaf whose children are left out, so editing can never reach inside a table.
    /// Returns nil for a page without a header, which the editor then shows read-only.
    static func make(rootId: String, container: any InfoContainerProtocol) -> FlatDocument? {
        guard let root = container.get(id: rootId),
              let header = root.childrenIds.first.flatMap({ container.get(id: $0) }),
              case let .layout(layout) = header.content, layout.style == .header else { return nil }

        let title = header.childrenIds
            .compactMap { container.get(id: $0) }
            .first { $0.textStyle == .title }
            .map { FlatBlock(info: $0, depth: 0) }

        var blocks: [FlatBlock] = []
        func visit(_ id: String, depth: Int) {
            guard let info = container.get(id: id) else { return }
            switch info.content {
            case let .layout(layout) where layout.style != .header:
                info.childrenIds.forEach { visit($0, depth: depth) }
            case .text:
                blocks.append(FlatBlock(info: info, depth: depth))
                info.childrenIds.forEach { visit($0, depth: depth + 1) }
            default:
                blocks.append(FlatBlock(info: info, depth: depth))
            }
        }
        root.childrenIds.dropFirst().forEach { visit($0, depth: 0) }
        return FlatDocument(anchorId: header.id, title: title, blocks: blocks)
    }
}

extension FlatBlock {
    init(info: BlockInformation, depth: Int) {
        if case let .text(text) = info.content {
            self.init(
                id: info.id,
                depth: depth,
                kind: .text(style: text.contentType.raw),
                text: text.text,
                marks: text.marks.marks.map(Mark.init),
                checked: text.checked
            )
        } else {
            self.init(id: info.id, depth: depth, kind: .opaque(tag: info.content.lexicalTag))
        }
    }

    var textStyle: BlockText.Style? {
        guard case let .text(raw) = kind else { return nil }
        return BlockText.Style(raw: raw)
    }

    /// The block as the middleware creates it. Nil for a non-text block that can't be recreated from what's here.
    var information: BlockInformation? {
        if case let .opaque(tag) = kind {
            return BlockContent(lexicalTag: tag).map { .empty(id: id, content: $0) }
        }
        let style = textStyle ?? .text
        let content = BlockText(
            text: text, marks: marks.middleware, color: nil, contentType: style,
            checked: checked, iconEmoji: "", iconImage: ""
        )
        return .empty(id: id, content: .text(content))
    }
}

extension BlockText.Style {
    init?(raw: Int) {
        guard let model = Anytype_Model_Block.Content.Text.Style(rawValue: raw) else { return nil }
        self.init(model)
    }

    var raw: Int { asMiddleware.rawValue }
}

extension Mark {
    init(_ mark: Anytype_Model_Block.Content.Text.Mark) {
        let from = Int(mark.range.from)
        self.init(type: mark.type.rawValue, param: mark.param, range: from..<max(from, Int(mark.range.to)))
    }
}

extension Array where Element == Mark {
    var middleware: Anytype_Model_Block.Content.Text.Marks {
        .with {
            $0.marks = map { mark in
                .with {
                    $0.type = .init(rawValue: mark.key.type) ?? .UNRECOGNIZED(mark.key.type)
                    $0.param = mark.key.param
                    $0.range = .with {
                        $0.from = Int32(mark.range.lowerBound)
                        $0.to = Int32(mark.range.upperBound)
                    }
                }
            }
        }
    }
}

private extension BlockInformation {
    var textStyle: BlockText.Style? {
        guard case let .text(text) = content else { return nil }
        return text.contentType
    }
}

extension BlockContent {
    /// What the editor keeps of a non-text block. Dividers, links and uploaded files carry enough to create them again.
    var lexicalTag: String {
        switch self {
        case let .file(file) where file.state == .done: "file:\(file.contentType.rawValue):\(file.metadata.targetObjectId)"
        case .file: "file"
        case let .divider(divider): divider.style == .dots ? "divider:dots" : "divider"
        case .bookmark: "bookmark"
        case let .link(link): "link:\(link.targetBlockID)"
        case .featuredRelations: "properties"
        case .relation: "property"
        case .dataView: "set"
        case .tableOfContents: "table of contents"
        case .table, .tableColumn, .tableRow: "table"
        case .embed: "embed"
        default: "block"
        }
    }

    init?(lexicalTag: String) {
        let parts = lexicalTag.split(separator: ":").map(String.init)
        switch (parts.first, parts.count) {
        case ("divider", 1): self = .divider(BlockDivider(style: .line))
        case ("divider", 2): self = .divider(BlockDivider(style: .dots))
        case ("link", 2): self = .link(.empty(targetBlockID: parts[1]))
        case ("file", 3):
            guard let type = FileContentType(rawValue: parts[1]) else { return nil }
            self = .file(BlockFile(metadata: FileMetadata(targetObjectId: parts[2]), contentType: type, state: .done))
        default: return nil
        }
    }
}
