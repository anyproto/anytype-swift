import Services

/// What the slash card offers. Anytype has more block types than Notes, so they're picked from one filterable list
/// instead of more toolbar buttons.
enum SlashCommand: CaseIterable, Identifiable {
    case text, title, heading, subheading
    case checkbox, bulleted, numbered
    case quote, callout, code, divider, linkToObject, newPage, photo, file
    case indent, outdent, moveUp, moveDown, delete

    enum Section: String, CaseIterable {
        case style = "Style", lists = "Lists", blocks = "Blocks", actions = "Actions"
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .text: "Text"
        case .title: "Title"
        case .heading: "Heading"
        case .subheading: "Subheading"
        case .checkbox: "Checklist"
        case .bulleted: "Bulleted list"
        case .numbered: "Numbered list"
        case .quote: "Quote"
        case .callout: "Callout"
        case .code: "Code"
        case .divider: "Divider"
        case .linkToObject: "Link to object"
        case .newPage: "New page"
        case .photo: "Photo or video"
        case .file: "File"
        case .indent: "Indent"
        case .outdent: "Outdent"
        case .moveUp: "Move up"
        case .moveDown: "Move down"
        case .delete: "Delete block"
        }
    }

    var symbol: String {
        switch self {
        case .text: "textformat"
        case .title: "textformat.size.larger"
        case .heading: "textformat.size"
        case .subheading: "textformat.size.smaller"
        case .checkbox: "checklist"
        case .bulleted: "list.bullet"
        case .numbered: "list.number"
        case .quote: "text.quote"
        case .callout: "text.bubble"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .divider: "minus"
        case .linkToObject: "link"
        case .newPage: "doc.badge.plus"
        case .photo: "photo"
        case .file: "doc"
        case .indent: "increase.indent"
        case .outdent: "decrease.indent"
        case .moveUp: "arrow.up.to.line"
        case .moveDown: "arrow.down.to.line"
        case .delete: "trash"
        }
    }

    var section: Section {
        switch self {
        case .text, .title, .heading, .subheading: .style
        case .checkbox, .bulleted, .numbered: .lists
        case .quote, .callout, .code, .divider, .linkToObject, .newPage, .photo, .file: .blocks
        case .indent, .outdent, .moveUp, .moveDown, .delete: .actions
        }
    }

    /// The block style this command turns the block into, if it's a style command.
    var style: BlockText.Style? {
        switch self {
        case .text: .text
        case .title: .header
        case .heading: .header2
        case .subheading: .header3
        case .checkbox: .checkbox
        case .bulleted: .bulleted
        case .numbered: .numbered
        case .quote: .quote
        case .callout: .callout
        case .code: .code
        case .divider, .linkToObject, .newPage, .photo, .file, .indent, .outdent, .moveUp, .moveDown, .delete: nil
        }
    }

    /// Other words people type for it, so `/h1`, `/todo` or `/remove` find the right command.
    private var aliases: [String] {
        switch self {
        case .text: ["paragraph", "body"]
        case .title: ["h1", "header"]
        case .heading: ["h2"]
        case .subheading: ["h3"]
        case .checkbox: ["todo", "checkbox", "task"]
        case .bulleted: ["ul", "bullet"]
        case .numbered: ["ol", "number"]
        case .quote: ["blockquote"]
        case .callout: ["note", "tip"]
        case .code: ["monospace", "snippet"]
        case .divider: ["hr", "line", "separator"]
        case .linkToObject: ["linkto", "embed"]
        case .newPage: ["page", "subpage"]
        case .photo: ["image", "picture", "video"]
        case .file: ["attachment", "pdf"]
        case .indent: ["tab", "nest"]
        case .outdent: ["unindent", "unnest"]
        case .moveUp, .moveDown: ["reorder"]
        case .delete: ["remove"]
        }
    }

    /// Commands whose title or an alias contains the query; titles that start with it come first.
    static func matching(_ query: String) -> [SlashCommand] {
        let query = query.lowercased()
        guard !query.isEmpty else { return allCases }
        let matches = allCases.filter { command in
            ([command.title] + command.aliases).contains { $0.lowercased().contains(query) }
        }
        return matches.filter { $0.title.lowercased().hasPrefix(query) } + matches.filter { !$0.title.lowercased().hasPrefix(query) }
    }
}
