import Services
import SwiftUI

/// The top bar, copied from Notes: back on the left; a sync status and "…" pill on the right that never moves.
/// While typing, undo/redo is added to its left and Done to its right.
struct LexicalTopBar: View {
    let chrome: LexicalEditorChrome
    let objectId: String
    let spaceId: String
    let settingsOutput: (any ObjectSettingsCoordinatorOutput)?
    let back: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            GlassIconButton(symbol: "chevron.left", label: "Back", action: back)
            Spacer()
            if showsEditingButtons {
                HStack(spacing: 0) {
                    BarIcon(symbol: "arrow.uturn.backward", label: "Undo") { chrome.run(.undo) }.disabled(!chrome.canUndo)
                    BarIcon(symbol: "arrow.uturn.forward", label: "Redo") { chrome.run(.redo) }.disabled(!chrome.canRedo)
                }
                .padding(.horizontal, 6)
                .glassEffectInteractiveIOS26(in: Capsule())
            }
            pill
            if showsEditingButtons {
                GlassIconButton(symbol: "checkmark", label: "Done", prominent: true) { chrome.run(.endEditing) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    /// Typing, or acting on highlighted blocks.
    private var showsEditingButtons: Bool { chrome.isEditing || chrome.selectedBlockCount > 0 }

    private var pill: some View {
        HStack(spacing: 0) {
            if let status = chrome.syncStatus, !status.isHidden {
                Button { chrome.run(.showSyncStatus) } label: {
                    SyncDot(status: status).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Sync status")
            }
            ObjectSettingsMenuContainer(objectId: objectId, spaceId: spaceId, output: settingsOutput) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
            } additionalMenuItems: {
                Button { chrome.run(.showFind(true)) } label: {
                    Label("Find in Page", systemImage: "magnifyingglass")
                }
            }
        }
        .padding(.horizontal, 6)
        .glassEffectInteractiveIOS26(in: Capsule())
    }
}

/// The bottom bar, copied from Notes. While typing it's a full-width ribbon above the keyboard; otherwise a
/// "/" and "@" capsule in the corner, with a new-page circle opposite, sized like Notes. The slash and mention cards and the find bar take its place while
/// open, and it hides while the Format card is open.
struct LexicalBottomBar: View {
    let chrome: LexicalEditorChrome

    var body: some View {
        Group {
            if chrome.selectedBlockCount > 0 {
                blockActions
            } else if chrome.isFormatPanelShown {
                EmptyView()
            } else if chrome.find.isShown {
                LexicalFindBar(chrome: chrome)
            } else if let query = chrome.slashQuery {
                LexicalSlashCard(chrome: chrome, query: query)
            } else if let query = chrome.mentionQuery {
                LexicalMentionCard(chrome: chrome, query: query)
            } else if chrome.isEditing {
                ribbon
            } else {
                HStack {
                    HStack(spacing: 0) {
                        SlashIcon(large: true) { chrome.run(.startSlash) }
                        BarIcon(symbol: "at", label: "Mention", large: true) { chrome.run(.startMention) }
                    }
                    .padding(.horizontal, 8)
                    .glassEffectInteractiveIOS26(in: Capsule())
                    Spacer()
                    BarIcon(symbol: "square.and.pencil", label: "New page", large: true) { chrome.run(.newPage) }
                        .glassEffectInteractiveIOS26(in: Circle())
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    /// While blocks are highlighted: their bar, or the list or panel it opened.
    @ViewBuilder
    private var blockActions: some View {
        if chrome.isPickingBlockStyle {
            LexicalBlockStyleCard(chrome: chrome)
        } else if chrome.isFormatPanelShown {
            LexicalFormatPanel(chrome: chrome, showsLink: false)
        } else {
            HStack(spacing: 0) {
                SlashIcon { chrome.run(.showBlockStyles(true)) }
                BarIcon(symbol: "textformat", label: "Format") { chrome.run(.showFormatPanel(true)) }
                BarIcon(symbol: "doc.on.doc", label: "Copy") { chrome.run(.copyBlocks) }
                BarIcon(symbol: "plus.square.on.square", label: "Duplicate") { chrome.run(.duplicateBlocks) }
                BarIcon(symbol: "arrowshape.turn.up.right", label: "Move to") { chrome.run(.moveBlocksToPage) }
                BarIcon(symbol: "trash", label: "Delete", tint: .red) { chrome.run(.deleteBlocks) }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .glassEffectInteractiveIOS26(in: Capsule())
        }
    }

    private var ribbon: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                SlashIcon { chrome.run(.startSlash) }
                BarIcon(symbol: "textformat", label: "Format") { chrome.run(.showFormatPanel(true)) }
                ListMenu(chrome: chrome)
                BarIcon(symbol: "at", label: "Mention") { chrome.run(.startMention) }
                AttachMenu(chrome: chrome)
                BarIcon(symbol: "decrease.indent", label: "Outdent") { chrome.run(.indent(-1)) }
                BarIcon(symbol: "increase.indent", label: "Indent") { chrome.run(.indent(1)) }
                BarIcon(symbol: "arrow.up.to.line", label: "Move up") { chrome.run(.move(-1)) }
                BarIcon(symbol: "arrow.down.to.line", label: "Move down") { chrome.run(.move(1)) }
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 56)
        .glassEffectInteractiveIOS26(in: Capsule())
    }
}

/// The commands for what's typed after a slash. With nothing typed yet it lists them by section; once filtering
/// it's one list, best match first.
struct LexicalSlashCard: View {
    let chrome: LexicalEditorChrome
    let query: String

    var body: some View {
        let commands = SlashCommand.matching(query)
        PickerCard(title: query.isEmpty ? "Turn into" : "/" + query, close: { chrome.run(.closeSlash) }) {
            if commands.isEmpty {
                CardNote(text: "No matching commands")
            } else if query.isEmpty {
                ForEach(SlashCommand.Section.allCases, id: \.self) { section in
                    Text(section.rawValue)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 2)
                    ForEach(commands.filter { $0.section == section }) { row($0) }
                }
            } else {
                ForEach(commands) { row($0) }
            }
        }
    }

    private func row(_ command: SlashCommand) -> some View {
        Button { chrome.run(.slash(command)) } label: {
            CardRow(title: command.title, color: command == .delete ? .red : .primary) {
                Image(systemName: command.symbol)
                    .font(.system(size: 17))
                    .foregroundStyle(command == .delete ? Color.red : Color.Control.accent100)
            }
        }
    }
}

/// The block kinds the highlighted blocks can be turned into.
struct LexicalBlockStyleCard: View {
    let chrome: LexicalEditorChrome

    var body: some View {
        PickerCard(title: "Turn into", close: { chrome.run(.showBlockStyles(false)) }) {
            ForEach(SlashCommand.allCases.filter { $0.style != nil }) { command in
                Button { command.style.map { chrome.run(.setStyle($0)) } } label: {
                    CardRow(title: command.title) {
                        Image(systemName: command.symbol)
                            .font(.system(size: 17))
                            .foregroundStyle(Color.Control.accent100)
                    }
                }
            }
        }
    }
}

/// The objects matching what's typed after "@", and a way to create one with that name.
struct LexicalMentionCard: View {
    let chrome: LexicalEditorChrome
    let query: String

    var body: some View {
        let name = query.trimmingCharacters(in: .whitespaces)
        PickerCard(title: "Mention", close: { chrome.run(.closeMention) }) {
            ForEach(chrome.mentionResults, id: \.id) { details in
                Button { chrome.run(.mention(details)) } label: {
                    CardRow(title: details.objectName, subtitle: details.objectType.displayName) {
                        IconView(icon: details.objectIconImage).frame(width: 24, height: 24)
                    }
                }
            }
            if !name.isEmpty {
                Button { chrome.run(.createMention) } label: {
                    CardRow(title: "Create “\(name)”") { Image(systemName: "plus").foregroundStyle(Color.Control.accent100) }
                }
            } else if chrome.mentionResults.isEmpty {
                CardNote(text: "Type to search")
            }
        }
    }
}

/// The floating card above the keyboard that the slash and mention lists share.
private struct PickerCard<Rows: View>: View {
    let title: String
    let close: () -> Void
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.headline).lineLimit(1)
                Spacer()
                GlassIconButton(symbol: "xmark", label: "Close", action: close)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 4)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) { rows() }
                    .padding(.bottom, 8)
            }
            .frame(maxHeight: 300)
            .fixedSize(horizontal: false, vertical: true)
        }
        .glassEffectIOS26(in: RoundedRectangle(cornerRadius: 28))
    }
}

private struct CardRow<Icon: View>: View {
    let title: String
    var subtitle = ""
    var color = Color.primary
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        HStack(spacing: 14) {
            icon().frame(width: 28)
            Text(title).foregroundStyle(color).lineLimit(1)
            Spacer()
            Text(subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .contentShape(Rectangle())
    }
}

private struct CardNote: View {
    let text: String

    var body: some View {
        Text(text).foregroundStyle(.secondary).padding(16)
    }
}

/// Notes' find bar: close, the query with a menu for replace and wider search, and previous/next. A replace row
/// joins it when replacing.
struct LexicalFindBar: View {
    @Bindable var chrome: LexicalEditorChrome
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 10) {
            if chrome.find.isReplacing {
                replaceRow
            }
            HStack(spacing: 10) {
                GlassIconButton(symbol: "xmark", label: "Close") { chrome.run(.showFind(false)) }
                field
                HStack(spacing: 0) {
                    BarIcon(symbol: "chevron.up", label: "Previous match") { chrome.run(.stepFind(-1)) }
                    BarIcon(symbol: "chevron.down", label: "Next match") { chrome.run(.stepFind(1)) }
                }
                .disabled(chrome.find.matchCount == 0)
                .padding(.horizontal, 4)
                .glassEffectInteractiveIOS26(in: Capsule())
            }
        }
        .onAppear { focused = true }
        .onChange(of: chrome.find.query) { chrome.run(.find) }
    }

    private var field: some View {
        HStack(spacing: 6) {
            Menu {
                Picker("Mode", selection: $chrome.find.isReplacing) {
                    Text("Find").tag(false)
                    Text("Find and Replace").tag(true)
                }
                Divider()
                Button { chrome.run(.searchEverywhere) } label: {
                    Label("Search All Objects", systemImage: "square.stack.3d.up")
                }
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "magnifyingglass")
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(Color.primary)
            }
            TextField("Find", text: $chrome.find.query)
                .focused($focused)
                .submitLabel(.search)
                .onSubmit { chrome.run(.stepFind(1)) }
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !chrome.find.query.isEmpty {
                Text(counter).font(.footnote).foregroundStyle(.secondary)
                Button { chrome.find.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .glassEffectInteractiveIOS26(in: Capsule())
    }

    private var replaceRow: some View {
        HStack(spacing: 10) {
            TextField("Replace", text: $chrome.find.replacement)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .glassEffectInteractiveIOS26(in: Capsule())
            HStack(spacing: 0) {
                Button("Replace") { chrome.run(.replace) }
                    .padding(.horizontal, 12)
                Divider().frame(height: 24)
                Button("All") { chrome.run(.replaceAll) }
                    .padding(.horizontal, 12)
            }
            .frame(height: 44)
            .foregroundStyle(Color.primary)
            .disabled(chrome.find.matchCount == 0)
            .glassEffectInteractiveIOS26(in: Capsule())
        }
    }

    private var counter: String {
        guard let current = chrome.find.current else { return "0" }
        return "\(current + 1)/\(chrome.find.matchCount)"
    }
}

/// The Format card, for inline formatting only; block styles live in the slash card. It takes the keyboard's
/// place, floating with rounded corners.
struct LexicalFormatPanel: View {
    let chrome: LexicalEditorChrome
    /// A link needs a stretch of text, so it's left out for whole blocks.
    var showsLink = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Format").font(.title2.bold())
                Spacer()
                GlassIconButton(symbol: "xmark", label: "Close") { chrome.run(.showFormatPanel(false)) }
            }
            Segments(items: InlineFormat.allCases.map { format in
                .init(symbol: format.symbol, isOn: chrome.formats.contains(format)) { chrome.run(.toggle(format)) }
            } + (showsLink ? [.init(symbol: "link", isOn: false) { chrome.run(.editLink) }] : []))
            ColorRow(title: "Text", selected: chrome.textColor, background: false, chrome: chrome)
            ColorRow(title: "Highlight", selected: chrome.backgroundColor, background: true, chrome: chrome)
        }
        .padding(20)
        .background(Color(.systemBackground).opacity(0.001))
        .glassEffectIOS26(in: RoundedRectangle(cornerRadius: 36))
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

/// Anytype's text or highlight colours; the first swatch takes the colour off.
private struct ColorRow: View {
    let title: String
    let selected: MiddlewareColor?
    let background: Bool
    let chrome: LexicalEditorChrome

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(MiddlewareColor.allCases, id: \.self) { color in
                        swatch(color)
                    }
                }
                .padding(2)
            }
        }
    }

    private func swatch(_ color: MiddlewareColor) -> some View {
        let isOn = (selected ?? .default) == color
        return Button { chrome.run(.setColor(color == .default ? nil : color, background: background)) } label: {
            Circle()
                .fill(fill(color))
                .frame(width: 30, height: 30)
                .overlay {
                    if color == .default && background {
                        Image(systemName: "slash.circle").foregroundStyle(.secondary)
                    }
                }
                .overlay { Circle().strokeBorder(isOn ? Color.Control.accent100 : Color(.separator), lineWidth: isOn ? 3 : 1) }
        }
        .accessibilityLabel("\(title) \(color.rawValue)")
    }

    private func fill(_ color: MiddlewareColor) -> Color {
        if color == .default { return background ? Color.clear : Color.Text.primary }
        return Color(uiColor: background ? UIColor.Light.uiColor(from: color) : UIColor.Dark.uiColor(from: color))
    }
}

/// Notes' list button: a menu of Anytype's list kinds, showing the one the caret is in. Choosing the current
/// kind again turns the block back into text.
private struct ListMenu: View {
    let chrome: LexicalEditorChrome

    private static let kinds: [SlashCommand] = [.checkbox, .bulleted, .numbered]

    var body: some View {
        let current = Self.kinds.first { $0.style == chrome.style }
        Menu {
            ForEach(Self.kinds) { kind in
                Button {
                    chrome.run(.setStyle(kind == current ? .text : kind.style ?? .text))
                } label: {
                    Label(kind.title, systemImage: kind.symbol)
                }
            }
        } label: {
            Image(systemName: current?.symbol ?? "list.bullet")
                .font(.system(size: 19))
                .frame(width: 44, height: 44)
                .foregroundStyle(current == nil ? Color.primary : Color.white)
                .activePill(current != nil)
        }
        .accessibilityLabel("List")
    }
}

private struct AttachMenu: View {
    let chrome: LexicalEditorChrome

    var body: some View {
        Menu {
            Button { chrome.run(.attach(.photos)) } label: { Label("Photo or video", systemImage: "photo") }
            Button { chrome.run(.attach(.files)) } label: { Label("File", systemImage: "doc") }
        } label: {
            Image(systemName: "paperclip")
                .font(.system(size: 19))
                .frame(width: 44, height: 44)
                .foregroundStyle(Color.primary)
        }
        .accessibilityLabel("Attach")
    }
}

private struct Segments: View {
    struct Item {
        let symbol: String
        let isOn: Bool
        let action: () -> Void
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                Button(action: item.action) {
                    Image(systemName: item.symbol)
                        .font(.system(size: 18, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(item.isOn ? Color.white : Color.primary)
                        .background(item.isOn ? Color.Control.accent100 : Color.clear)
                }
                if index < items.count - 1 { Divider().frame(height: 28) }
            }
        }
        .frame(height: 50)
        .background(Color(.tertiarySystemFill))
        .clipShape(Capsule())
    }
}

private struct BarIcon: View {
    let symbol: String
    let label: String
    var isOn = false
    /// The corner buttons while not typing, as big as Notes' ones.
    var large = false
    var tint: Color?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: large ? 23 : 19))
                .frame(width: large ? 56 : 44, height: large ? 52 : 44)
                .foregroundStyle(isOn ? Color.white : !isEnabled ? Color(.tertiaryLabel) : tint ?? Color.primary)
                .activePill(isOn)
        }
        .accessibilityLabel(label)
    }
}

private extension View {
    /// Notes marks an active ribbon button with a white glyph on an accent pill, not by tint alone.
    func activePill(_ isOn: Bool) -> some View {
        background {
            if isOn { Capsule().fill(Color.Control.accent100).padding(.vertical, 2) }
        }
        .animation(.snappy(duration: 0.2), value: isOn)
    }
}

/// The slash button: turn the block into another kind. Drawn with Anytype's own boxed slash.
private struct SlashIcon: View {
    var large = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(asset: .X32.slashMenu)
                .renderingMode(.template)
                .frame(width: large ? 56 : 44, height: large ? 52 : 44)
                .foregroundStyle(Color.primary)
        }
        .accessibilityLabel("Turn into")
    }
}

/// Anytype's sync status: a coloured dot, or its spinner image while syncing.
private struct SyncDot: View {
    let status: SyncStatusData

    var body: some View {
        switch status.icon {
        case let .image(image): Image(uiImage: image)
        case let .animation(_, image): Image(uiImage: image).resizable().frame(width: 18, height: 18)
        }
    }
}

private struct GlassIconButton: View {
    let symbol: String
    let label: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 44, height: 44)
                .foregroundStyle(prominent ? Color.white : Color.primary)
                .background(prominent ? Color.Control.accent100 : Color.clear, in: Circle())
        }
        .glassEffectInteractiveIOS26(in: Circle())
        .accessibilityLabel(label)
    }
}

private extension InlineFormat {
    var symbol: String {
        switch self {
        case .bold: "bold"
        case .italic: "italic"
        case .underline: "underline"
        case .strikethrough: "strikethrough"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }
}
