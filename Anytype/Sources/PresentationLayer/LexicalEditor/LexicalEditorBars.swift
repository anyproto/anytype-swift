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
            if chrome.isEditing {
                HStack(spacing: 0) {
                    BarIcon(symbol: "arrow.uturn.backward", label: "Undo") { chrome.run(.undo) }.disabled(!chrome.canUndo)
                    BarIcon(symbol: "arrow.uturn.forward", label: "Redo") { chrome.run(.redo) }.disabled(!chrome.canRedo)
                }
                .padding(.horizontal, 6)
                .glassEffectInteractiveIOS26(in: Capsule())
            }
            pill
            if chrome.isEditing {
                GlassIconButton(symbol: "checkmark", label: "Done", prominent: true) { chrome.run(.endEditing) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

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
/// small slash button in the corner. The slash card and the find bar take its place while open, and it hides
/// while the Format card is open.
struct LexicalBottomBar: View {
    let chrome: LexicalEditorChrome

    var body: some View {
        Group {
            if chrome.isFormatPanelShown {
                EmptyView()
            } else if chrome.find.isShown {
                LexicalFindBar(chrome: chrome)
            } else if let query = chrome.slashQuery {
                LexicalSlashCard(chrome: chrome, query: query)
            } else if chrome.isEditing {
                ribbon
            } else {
                SlashIcon { chrome.run(.startSlash) }
                    .glassEffectInteractiveIOS26(in: Circle())
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private var ribbon: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                SlashIcon { chrome.run(.startSlash) }
                BarIcon(symbol: "textformat", label: "Format") { chrome.run(.showFormatPanel(true)) }
                ListMenu(chrome: chrome)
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

/// The commands for what's typed after a slash, above the keyboard. With nothing typed yet it lists them by
/// section; once filtering it's one list, best match first.
struct LexicalSlashCard: View {
    let chrome: LexicalEditorChrome
    let query: String

    var body: some View {
        let commands = SlashCommand.matching(query)
        VStack(spacing: 0) {
            HStack {
                Text(query.isEmpty ? "Turn into" : "/" + query).font(.headline)
                Spacer()
                GlassIconButton(symbol: "xmark", label: "Close") { chrome.run(.closeSlash) }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 4)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if commands.isEmpty {
                        Text("No matching commands")
                            .foregroundStyle(.secondary)
                            .padding(16)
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
                .padding(.bottom, 8)
            }
            .frame(maxHeight: 300)
            .fixedSize(horizontal: false, vertical: true)
        }
        .glassEffectIOS26(in: RoundedRectangle(cornerRadius: 28))
    }

    private func row(_ command: SlashCommand) -> some View {
        Button { chrome.run(.slash(command)) } label: {
            HStack(spacing: 14) {
                Image(systemName: command.symbol)
                    .font(.system(size: 17))
                    .frame(width: 28)
                    .foregroundStyle(command == .delete ? Color.red : Color.Control.accent100)
                Text(command.title)
                    .foregroundStyle(command == .delete ? Color.red : Color.primary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Format").font(.title2.bold())
                Spacer()
                GlassIconButton(symbol: "xmark", label: "Close") { chrome.run(.showFormatPanel(false)) }
            }
            Segments(items: InlineFormat.allCases.map { format in
                .init(symbol: format.symbol, isOn: chrome.formats.contains(format)) { chrome.run(.toggle(format)) }
            })
        }
        .padding(20)
        .background(Color(.systemBackground).opacity(0.001))
        .glassEffectIOS26(in: RoundedRectangle(cornerRadius: 36))
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

/// Notes' list button: a menu of Anytype's list kinds, showing the one the caret is in. Choosing the current
/// kind again turns the block back into text.
private struct ListMenu: View {
    let chrome: LexicalEditorChrome

    private static let kinds: [SlashCommand] = [.checkbox, .bulleted, .numbered, .toggle]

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
                .foregroundStyle(current == nil ? Color.primary : Color.Control.accent100)
        }
        .accessibilityLabel("List")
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
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19))
                .frame(width: 44, height: 44)
                .foregroundStyle(isOn ? Color.Control.accent100 : isEnabled ? Color.primary : Color(.tertiaryLabel))
        }
        .accessibilityLabel(label)
    }
}

/// The slash button: turn the block into another kind. Drawn with Anytype's own boxed slash.
private struct SlashIcon: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(asset: .X32.slashMenu)
                .renderingMode(.template)
                .frame(width: 44, height: 44)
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
        }
    }
}
