import AnytypeCore
import BlockSync
import EditorHistoryPlugin
@preconcurrency import Lexical
import OSLog
import Services
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct LexicalEditorView: View {
    let data: EditorPageObject
    let output: (any EditorPageModuleOutput)?
    @State private var chrome = LexicalEditorChrome()
    @State private var settingsOutput: LexicalSettingsOutput
    @State private var globalSearch: GlobalSearchModuleData?
    @State private var linkPicker: LinkToObjectSearchModuleData?
    @State private var showsLegacyEditor = false
    @Environment(\.dismiss) private var dismiss

    init(data: EditorPageObject, output: (any EditorPageModuleOutput)?) {
        self.data = data
        self.output = output
        self._settingsOutput = State(initialValue: LexicalSettingsOutput(data: data, output: output))
    }

    var body: some View {
        ZStack {
            GeometryReader { geometry in
                LexicalEditorRepresentable(data: data, chrome: chrome, routes: routes, safeArea: geometry.safeAreaInsets)
                    // The text view scrolls under the bars and the keyboard, so it insets its own content.
                    .ignoresSafeArea()
            }
            // Without this the safe area includes the keyboard, which the text view already makes room for.
            .ignoresSafeArea(.keyboard)
            VStack(spacing: 0) {
                LexicalTopBar(chrome: chrome, objectId: data.objectId, spaceId: data.spaceId, settingsOutput: settingsOutput) { dismiss() }
                Spacer(minLength: 0)
                LexicalBottomBar(chrome: chrome)
            }
        }
            .homeBottomPanelHidden(true, animated: false)
            .sheet(isPresented: $showsLegacyEditor) { LegacyEditorPageView(data: data, output: output, showHeader: true).ignoresSafeArea() }
            .sheet(item: $globalSearch) { GlobalSearchView(data: $0) }
            .sheet(item: $linkPicker) { LinkToObjectSearchView(data: $0) { output?.showEditorScreen(data: $0) } }
    }

    private var routes: LexicalEditorRoutes {
        LexicalEditorRoutes(
            showSyncStatus: { [output, data] in output?.showSyncStatusInfo(spaceId: data.spaceId) },
            searchEverywhere: { [output, data] in
                globalSearch = GlobalSearchModuleData(spaceId: data.spaceId) { output?.showEditorScreen(data: $0) }
            },
            pickLink: { linkPicker = $0 },
            showScreen: { [output] in output?.showEditorScreen(data: $0) },
            showLegacyEditor: { showsLegacyEditor = true },
            pickPage: { [output] in output?.showBlockObjectSearch(data: $0) }
        )
    }
}

/// Screens the editor opens that belong to the app around it.
struct LexicalEditorRoutes {
    let showSyncStatus: () -> Void
    let searchEverywhere: () -> Void
    let pickLink: (LinkToObjectSearchModuleData) -> Void
    let showScreen: (ScreenData) -> Void
    let showLegacyEditor: () -> Void
    let pickPage: (BlockObjectSearchData) -> Void
}

private struct LexicalEditorRepresentable: UIViewControllerRepresentable {
    let data: EditorPageObject
    let chrome: LexicalEditorChrome
    let routes: LexicalEditorRoutes
    let safeArea: EdgeInsets

    func makeUIViewController(context: Context) -> LexicalEditorController {
        LexicalEditorController(data: data, chrome: chrome, routes: routes)
    }

    func updateUIViewController(_ controller: LexicalEditorController, context: Context) {
        controller.setSafeArea(top: safeArea.top, bottom: safeArea.bottom)
    }
}

let lexicalLog = Logger(subsystem: "io.anytype.lexical", category: "editor")

/// Shows a page in Lexical and keeps it in sync with the middleware. Local edits are diffed against `shadow` and sent
/// in order through the executor; remote changes are merged in only while nothing of ours is in flight.
@MainActor
final class LexicalEditorController: UIViewController, UIGestureRecognizerDelegate {

    @Injected(\.openedDocumentProvider)
    private var documentProvider: any OpenedDocumentsProviderProtocol
    @Injected(\.blockService)
    private var blockService: any BlockServiceProtocol
    @Injected(\.textServiceHandler)
    private var textService: any TextServiceProtocol
    @Injected(\.fileActionsService)
    private var fileActionsService: any FileActionsServiceProtocol
    @Injected(\.accountManager)
    private var accountManager: any AccountManagerProtocol
    @Injected(\.pasteboardHelper)
    private var pasteboardHelper: any PasteboardHelperProtocol
    @Injected(\.pasteboardMiddleService)
    private var pasteboardMiddleware: any PasteboardMiddlewareServiceProtocol

    private let data: EditorPageObject
    private let history = EditorHistoryPlugin()
    private lazy var lexicalView = LexicalView(editorConfig: EditorConfig(theme: Self.makeTheme(), plugins: [history]), featureFlags: FeatureFlags())
    private let chrome: LexicalEditorChrome
    private let routes: LexicalEditorRoutes
    private lazy var formatPanel = makeFormatPanel()
    private let numbers = ListNumbers()
    private let attachments = AttachmentPicker()
    private lazy var chevrons = FoldChevrons(textView: lexicalView.textView, editor: editor)
    private lazy var blockSelection = BlockSelection(textView: lexicalView.textView)
    private var document: (any BaseDocumentProtocol)?
    private var executor: BlockOpExecutor?
    /// The page as the middleware has it once every op we've queued lands. Local edits are diffed against it.
    private var shadow: FlatDocument?
    /// Set while we replace the editor content ourselves, so that change isn't sent back as an edit.
    private var applyingRemote = false
    private var remotePending = false
    private var flushTask: Task<Void, Never>?
    private var syncTask: Task<Void, Never>?
    private var syncStatusTask: Task<Void, Never>?
    /// Where the "/" or "@" that opened a card sits in the text view.
    private var trigger: Trigger?
    /// The next typed "/" or "@" came from a button, so it opens its card even straight after a word.
    private var triggeredByButton = false
    private var typeTitleWhenEditable = false
    /// Where the caret goes once a middleware paste shows up in the page.
    private var caretAfterPaste: LexicalPageMapper.Caret?
    private var mentionSearch: Task<Void, Never>?
    /// Whether the keyboard was already up when the current tap began: a tap on a link then only places the caret.
    private var wasEditingBeforeTap = false
    private var findMatches: [NSRange] = []
    private let findHighlights = CALayer()
    #if DEBUG
    private let scrollBenchmark = ScrollBenchmark()
    #endif

    private var editor: Editor { lexicalView.editor }

    init(data: EditorPageObject, chrome: LexicalEditorChrome, routes: LexicalEditorRoutes) {
        self.data = data
        self.chrome = chrome
        self.routes = routes
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        setUpView()
        setUpEditor()
        observeKeyboardAndBackground()
        chrome.run = { [weak self] in self?.run($0) }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        syncTask = Task { await sync() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flush()
        syncTask?.cancel()
        syncStatusTask?.cancel()
        #if DEBUG
        scrollBenchmark.stop()
        #endif
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        chevrons.update()
        blockSelection.refresh()
    }

    // MARK: Setup

    private static func makeTheme() -> Theme {
        let theme = Theme()
        theme.indentSize = Double(BlockAppearance.indentSize)
        theme.setValue(.text, forSubtype: TextNodeThemeSubtype.code, value: [
            .fontFamily: "monospace", .backgroundColor: UIColor.tertiarySystemFill,
        ])
        return theme
    }

    private func setUpView() {
        let textView = lexicalView.textView
        textView.isEditable = false
        // UIKit doesn't always pass the safe area down to a pushed page, so `setSafeArea` insets the text instead.
        textView.contentInsetAdjustmentBehavior = .never
        setSafeArea(top: 0, bottom: 0)
        textView.keyboardDismissMode = .interactive
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        textView.addGestureRecognizer(tap)
        lexicalView.frame = view.bounds
        lexicalView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(lexicalView)
        setUpBlockSelection()
    }

    private func setUpBlockSelection() {
        blockSelection.canSelect = { [weak self] in
            self?.executor != nil && self?.document?.permissions.canEditBlocks == true
        }
        blockSelection.onChange = { [weak self] in self?.blockSelectionChanged() }
        blockSelection.carried = { [weak self] ids in
            guard let self else { return ids }
            return BlockCommands.carriedIds(ids, in: editor)
        }
        blockSelection.onMove = { [weak self] ids, beforeId in
            guard let self else { return }
            BlockCommands.moveBlocks(ids, before: beforeId, in: editor)
        }
    }

    private func setUpEditor() {
        do {
            try editor.registerNode(nodeType: BlockNode.nodeType, class: BlockNode.self)
            try editor.registerNode(nodeType: TitleNode.nodeType, class: TitleNode.self)
            try editor.registerNode(nodeType: BlockCardNode.nodeType, class: BlockCardNode.self)
            try BlockAppearance.registerDrawing(on: editor, numbers: numbers)
            LexicalMarks.register()
        } catch {
            anytypeAssertionFailure("Lexical editor setup failed", info: ["error": "\(error)"])
        }
        EditingRules.register(on: editor)
        _ = editor.registerCommand(type: .paste, listener: { [weak self] payload in
            guard let pasteboard = payload as? UIPasteboard else { return false }
            return MainActor.assumeIsolated { self?.pasteFromOutside(pasteboard) ?? false }
        }, priority: .High)
        _ = editor.registerUpdateListener { [weak self] state, _, dirtyNodes in
            // After every listener has run, so the history plugin has recorded this update.
            let textChanged = !dirtyNodes.isEmpty
            DispatchQueue.main.async { self?.refreshChrome(state, textChanged: textChanged) }
            // Selection-only updates leave no dirty nodes, so there's nothing to send.
            guard !dirtyNodes.isEmpty else { return }
            MainActor.assumeIsolated { self?.editorDidUpdate(state) }
        }
    }

    // MARK: Chrome

    private func run(_ command: EditorCommand) {
        switch command {
        case .undo: replayHistory(.undo)
        case .redo: replayHistory(.redo)
        case .endEditing:
            showFormatPanel(false)
            lexicalView.textView.resignFirstResponder()
            blockSelection.clear()
        case let .showFormatPanel(show): showFormatPanel(show)
        case let .setStyle(style) where blockSelection.isActive:
            chrome.isPickingBlockStyle = false
            BlockCommands.setStyle(style, of: blockSelection.highlightedIds, in: editor)
        case let .setStyle(style): BlockCommands.setStyle(style, in: editor)
        case let .toggle(format) where blockSelection.isActive: BlockCommands.toggleFormat(format.lexical, of: blockSelection.highlightedIds, in: editor)
        case let .setColor(color, background) where blockSelection.isActive: setColorOfBlocks(color, background: background)
        case let .indent(delta): BlockCommands.indent(delta, in: editor)
        case let .move(direction): BlockCommands.move(direction, in: editor)
        case let .toggle(format): BlockCommands.toggleFormat(format.lexical, in: editor)
        case let .attach(source): attach(source)
        case .newPage: openNewPage()
        case .startSlash: startTrigger("/")
        case .closeSlash: dismissCard()
        case let .slash(command): runSlash(command)
        case .startMention: startTrigger("@")
        case .closeMention: dismissCard()
        case let .mention(details): mention(details)
        case .createMention: createMention()
        case let .setColor(color, background): setColor(color, background: background)
        case .editLink: editLink()
        case let .showFind(show): showFind(show)
        case .find: find()
        case let .stepFind(step): stepFind(step)
        case .replace: replace(all: false)
        case .replaceAll: replace(all: true)
        case .showSyncStatus: routes.showSyncStatus()
        case .searchEverywhere:
            showFind(false)
            routes.searchEverywhere()
        case let .showBlockStyles(show): chrome.isPickingBlockStyle = show
        case .copyBlocks: copyBlocks()
        case .duplicateBlocks:
            BlockCommands.duplicateBlocks(Set(blockSelection.ids), in: editor)
            blockSelection.clear()
        case .moveBlocksToPage: moveBlocksToPage()
        case .deleteBlocks:
            BlockCommands.deleteBlocks(Set(blockSelection.ids), in: editor)
            blockSelection.clear()
        }
    }

    // MARK: Block selection

    private func blockSelectionChanged() {
        chrome.selectedBlockCount = blockSelection.highlightedIds.count
        if blockSelection.isActive {
            showFormatPanel(false)
            lexicalView.textView.resignFirstResponder()
        } else {
            chrome.isPickingBlockStyle = false
            chrome.isFormatPanelShown = false
        }
        // No caret or text selection while blocks are highlighted, so a tap picks a block instead.
        lexicalView.textView.isSelectable = !blockSelection.isActive
        updateEditable()
    }

    private func setColorOfBlocks(_ color: MiddlewareColor?, background: Bool) {
        let type = background ? LexicalMarks.backgroundColor : LexicalMarks.textColor
        let key = color.map { MarkKey(type: type, param: $0.rawValue) }
        BlockCommands.forEachWholeBlock(blockSelection.highlightedIds, in: editor) { _ in try LexicalMarks.set(key, replacing: [type]) }
    }

    private func copyBlocks() {
        guard let copy = BlockCommands.encodeBlocks(Set(blockSelection.ids), in: editor) else { return }
        UIPasteboard.general.items = [["x-lexical-nodes": copy.nodes], [UTType.utf8PlainText.identifier: copy.text]]
        blockSelection.clear()
    }

    /// The middleware moves the blocks; the page then loses them like any remote change.
    private func moveBlocksToPage() {
        guard let document, let executor else { return }
        let ids = BlockCommands.movableIds(Set(blockSelection.ids), in: editor)
        routes.pickPage(BlockObjectSearchData(
            title: Loc.moveTo,
            spaceId: document.spaceId,
            excludedObjectIds: [document.objectId],
            excludedLayouts: DetailsLayout.fileAndMediaLayouts + DetailsLayout.listLayouts + [.participant, .objectType],
            onSelect: { [weak self, blockService] details in
                self?.flush()
                executor.enqueue { try await blockService.moveToPage(objectId: document.objectId, blockIds: ids, pageId: details.id) }
                self?.blockSelection.clear()
            }
        ))
    }

    // MARK: Slash and mention

    struct Trigger {
        let character: Character
        let location: Int
        let openedByButton: Bool
    }

    /// Types "/" or "@", which the update listener sees and opens the card for. With no caret, it goes on a new
    /// empty block at the end of the page, or the last block if that's already empty.
    private func startTrigger(_ character: Character) {
        let textView = lexicalView.textView
        guard textView.isEditable else { return }
        let placeAtEnd = !textView.isFirstResponder
        if placeAtEnd { textView.becomeFirstResponder() }
        triggeredByButton = true
        try? editor.update {
            if placeAtEnd { try selectEmptyLastBlock() }
            guard let selection = try getSelection() as? RangeSelection else { return }
            // Typing would replace highlighted text, so the trigger goes after it instead.
            if !selection.isCollapsed() {
                let end = try selection.isBackward() ? selection.anchor : selection.focus
                selection.anchor.updatePoint(key: end.key, offset: end.offset, type: end.type)
                selection.focus.updatePoint(key: end.key, offset: end.offset, type: end.type)
            }
            try selection.insertText(String(character))
        }
    }

    private func selectEmptyLastBlock() throws {
        guard let root = getRoot() else { return }
        if let last = root.getLastChild() as? BlockNode, !last.kind.isOpaque, last.getTextContent().isEmpty {
            _ = try last.selectEnd()
            return
        }
        let block = BlockNode(blockId: BlockIdGenerator.mint(), kind: BlockNode.textKind)
        try root.append([block])
        _ = try block.selectEnd()
    }

    /// Opens a card when "/" or "@" is typed at the start of a block or after a space, keeps its query in step
    /// with typing after it, and closes it once the caret leaves.
    private func updateCards(textChanged: Bool) {
        let textView = lexicalView.textView
        let text = textView.textStorage.string as NSString
        let caret = textView.selectedRange
        guard textView.isFirstResponder, caret.length == 0, chrome.style != nil else { return closeCard() }

        if let trigger {
            let start = trigger.location
            guard caret.location > start, start < text.length, text.substring(with: NSRange(location: start, length: 1)) == String(trigger.character) else {
                return closeCard()
            }
            let query = text.substring(with: NSRange(location: start + 1, length: caret.location - start - 1))
            // Two spaces, a new line, or a space with nothing matching means it was just text.
            guard !query.contains("\n"), !query.contains("  "), !(query.hasSuffix(" ") && !hasMatches(query, for: trigger)) else {
                return closeCard()
            }
            show(query, for: trigger)
        } else if textChanged, caret.location > 0 {
            let typed = text.substring(with: NSRange(location: caret.location - 1, length: 1))
            let before = caret.location == 1 ? " " : text.substring(with: NSRange(location: caret.location - 2, length: 1))
            guard typed == "/" || typed == "@", triggeredByButton || before.first?.isWhitespace == true else { return }
            let trigger = Trigger(character: Character(typed), location: caret.location - 1, openedByButton: triggeredByButton)
            triggeredByButton = false
            self.trigger = trigger
            show("", for: trigger)
        }
    }

    private func show(_ query: String, for trigger: Trigger) {
        if trigger.character == "/" {
            chrome.slashQuery = query
        } else if chrome.mentionQuery != query {
            chrome.mentionQuery = query
            searchMentions(query)
        }
    }

    private func hasMatches(_ query: String, for trigger: Trigger) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        return trigger.character == "/" ? !SlashCommand.matching(query).isEmpty : !chrome.mentionResults.isEmpty
    }

    private func closeCard() {
        trigger = nil
        mentionSearch?.cancel()
        if chrome.slashQuery != nil { chrome.slashQuery = nil }
        if chrome.mentionQuery != nil {
            chrome.mentionQuery = nil
            chrome.mentionResults = []
        }
    }

    /// The card's close button: a "/" or "@" the button typed goes too.
    private func dismissCard() {
        let typedByButton = trigger?.openedByButton == true ? typedRange() : nil
        closeCard()
        guard let typedByButton else { return }
        try? editor.update {
            guard let selection = try getSelection() as? RangeSelection else { return }
            try selection.applySelectionRange(typedByButton, affinity: .forward)
            try selection.insertText("")
        }
    }

    /// The trigger and the query typed after it.
    private func typedRange() -> NSRange? {
        guard let start = trigger?.location else { return nil }
        let end = lexicalView.textView.selectedRange.location
        return end > start ? NSRange(location: start, length: end - start) : nil
    }

    /// Removes the slash and the query, then applies the command, as one undo step.
    private func runSlash(_ command: SlashCommand) {
        guard let typed = typedRange() else { return }
        closeCard()
        try? editor.update {
            guard let selection = try getSelection() as? RangeSelection else { return }
            try selection.applySelectionRange(typed, affinity: .forward)
            try selection.insertText("")
            if let style = command.style {
                BlockCommands.setStyle(style, in: editor)
                return
            }
            switch command {
            case .indent: BlockCommands.indent(1, in: editor)
            case .outdent: BlockCommands.indent(-1, in: editor)
            case .moveUp: BlockCommands.move(-1, in: editor)
            case .moveDown: BlockCommands.move(1, in: editor)
            case .delete: BlockCommands.deleteBlock(in: editor)
            case .divider: try BlockCommands.insertCard(.divider(BlockDivider(style: .line)))
            default: break
            }
        }
        // These need a screen or a request first, so they run once "/query" is gone.
        switch command {
        case .linkToObject: pickBlockLink()
        case .newPage: createPage()
        case .photo: attach(.photos)
        case .file: attach(.files)
        default: break
        }
    }

    private func insertCard(_ content: BlockContent, at selected: NSRange) {
        try? editor.update {
            try (getSelection() as? RangeSelection)?.applySelectionRange(selected, affinity: .forward)
            try BlockCommands.insertCard(content)
        }
    }

    /// Uploads the picked photo or file to the space and puts it where the caret was.
    private func attach(_ source: AttachmentPicker.Source) {
        let textView = lexicalView.textView
        let selected = textView.selectedRange
        attachments.pick(source, from: self) { [weak self] picked in
            Task { await self?.upload(picked, at: selected) }
        }
    }

    private func upload(_ picked: FileUploadingSource, at selected: NSRange) async {
        do {
            let file = try await fileActionsService.uploadImage(
                spaceId: data.spaceId, source: picked, origin: .none, createdInContext: data.objectId, createdInContextRef: ""
            )
            let metadata = FileMetadata(targetObjectId: file.id)
            insertCard(.file(BlockFile(metadata: metadata, contentType: file.fileContentType, state: .done)), at: selected)
        } catch {
            lexicalLog.error("upload failed: \(error, privacy: .public)")
            let alert = UIAlertController(title: "Couldn't add the file", message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
        }
    }

    /// A link block to the picked object. A web address becomes a text link.
    private func pickBlockLink() {
        let textView = lexicalView.textView
        let selected = textView.selectedRange
        textView.resignFirstResponder()
        routes.pickLink(LinkToObjectSearchModuleData(
            spaceId: data.spaceId,
            currentLinkUrl: nil,
            currentLinkString: nil,
            route: .link,
            setLinkToObject: { [weak self] id in
                self?.insertCard(.link(.empty(targetBlockID: id)), at: selected)
            },
            setLinkToUrl: { [weak self] url in
                self?.applyLink(MarkKey(type: LexicalMarks.link, param: url.absoluteString), title: url.absoluteString, over: selected)
            },
            removeLink: {},
            willShowNextScreen: nil
        ))
    }

    private func createPage() {
        let selected = lexicalView.textView.selectedRange
        Task { [weak self, objectSearch] in
            guard let details = try? await objectSearch.createObject(name: "") else { return }
            self?.insertCard(.link(.empty(targetBlockID: details.id)), at: selected)
            self?.routes.showScreen(details.screenData())
        }
    }

    /// Notes' compose button: opens a new, empty page in this space.
    private func openNewPage() {
        Task { [weak self, objectSearch] in
            guard let details = try? await objectSearch.createObject(name: "") else { return }
            self?.routes.showScreen(details.screenData())
        }
    }

    // MARK: Mentions, links and colours

    private var objectSearch: BlockObjectsSearchInteractor {
        BlockObjectsSearchInteractor(spaceId: data.spaceId, excludedObjectIds: [data.objectId], excludedLayouts: [])
    }

    private func searchMentions(_ query: String) {
        mentionSearch?.cancel()
        mentionSearch = Task { [weak self, objectSearch] in
            let results = try? await objectSearch.search(text: query)
            guard !Task.isCancelled, let self, self.chrome.mentionQuery == query else { return }
            self.chrome.mentionResults = Array((results ?? []).prefix(20))
        }
    }

    /// Replaces "@query" with the object's name as a mention.
    private func mention(_ details: ObjectDetails) {
        guard let typed = typedRange() else { return }
        closeCard()
        try? editor.update {
            try (getSelection() as? RangeSelection)?.applySelectionRange(typed, affinity: .forward)
            try LexicalMarks.insert(details.objectName, mark: MarkKey(type: LexicalMarks.mention, param: details.id), followedBy: " ")
        }
    }

    private func createMention() {
        guard let name = chrome.mentionQuery?.trimmingCharacters(in: .whitespaces), !name.isEmpty else { return }
        Task { [weak self, objectSearch] in
            guard let details = try? await objectSearch.createObject(name: name) else { return }
            self?.mention(details)
        }
    }

    private func setColor(_ color: MiddlewareColor?, background: Bool) {
        let type = background ? LexicalMarks.backgroundColor : LexicalMarks.textColor
        let key = color.map { MarkKey(type: type, param: $0.rawValue) }
        try? editor.update { try LexicalMarks.set(key, replacing: [type]) }
        refreshChrome(editor.getEditorState())
    }

    private func editLink() {
        let textView = lexicalView.textView
        let existing = link(at: textView.selectedRange.location)
        // A caret inside a link edits the whole link.
        let selected = textView.selectedRange.length == 0 ? existing?.range ?? textView.selectedRange : textView.selectedRange
        showFormatPanel(false)
        textView.resignFirstResponder()
        let apply: (MarkKey?, String) -> Void = { [weak self] key, title in
            self?.applyLink(key, title: title, over: selected)
        }
        routes.pickLink(LinkToObjectSearchModuleData(
            spaceId: data.spaceId,
            currentLinkUrl: existing.flatMap { $0.key.type == LexicalMarks.link ? URL(string: $0.key.param) : nil },
            currentLinkString: existing.flatMap { $0.key.type == LexicalMarks.link ? nil : $0.key.param },
            route: .link,
            setLinkToObject: { [weak self] id in
                let title = self?.document?.detailsStorage.get(id: id)?.objectName
                apply(MarkKey(type: LexicalMarks.object, param: id), title ?? Loc.untitled)
            },
            setLinkToUrl: { apply(MarkKey(type: LexicalMarks.link, param: $0.absoluteString), $0.absoluteString) },
            removeLink: { apply(nil, "") },
            willShowNextScreen: nil
        ))
    }

    /// The link or mention covering a character.
    private func link(at index: Int) -> (key: MarkKey, range: NSRange)? {
        let storage = lexicalView.textView.textStorage
        guard index < storage.length else { return nil }
        var range = NSRange()
        let value = storage.attribute(LexicalMarks.targetKey, at: index, longestEffectiveRange: &range, in: NSRange(location: 0, length: storage.length))
        guard let key = (value as? String).flatMap({ MarkKey.decode($0).first }) else { return nil }
        return (key, range)
    }

    /// Links the selected text, or with no selection types `title` as the link.
    private func applyLink(_ key: MarkKey?, title: String, over selected: NSRange) {
        try? editor.update {
            try (getSelection() as? RangeSelection)?.applySelectionRange(selected, affinity: .forward)
            if let key, selected.length == 0 {
                try LexicalMarks.insert(title, mark: key)
            } else {
                try LexicalMarks.set(key, replacing: LexicalMarks.links)
            }
        }
    }

    /// Opens what a tapped card stands for. Anything else, like tables and sets, can only be edited in the old editor.
    private func openCard(_ content: BlockContent) {
        switch content {
        case let .file(file): showObject(file.metadata.targetObjectId)
        case let .link(link): showObject(link.targetBlockID)
        case let .bookmark(bookmark):
            if let url = bookmark.source?.url { UIApplication.shared.open(url) }
        case .divider: break
        default: routes.showLegacyEditor()
        }
    }

    private func showObject(_ id: String) {
        guard let details = document?.detailsStorage.get(id: id) else { return }
        routes.showScreen(details.screenData())
    }

    /// Opens what a tapped link or mention points at.
    private func openTarget(at point: CGPoint) -> Bool {
        let textView = lexicalView.textView
        let layoutManager = textView.layoutManager
        let inContainer = CGPoint(x: point.x - textView.textContainerInset.left, y: point.y - textView.textContainerInset.top)
        guard textView.textStorage.length > 0 else { return false }
        let glyph = layoutManager.glyphIndex(for: inContainer, in: textView.textContainer)
        guard layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textView.textContainer).contains(inContainer) else { return false }
        let index = layoutManager.characterIndexForGlyph(at: glyph)
        guard let target = link(at: index)?.key else { return false }
        if target.type == LexicalMarks.link {
            guard let url = URL(string: target.param) else { return false }
            UIApplication.shared.open(url)
        } else {
            showObject(target.param)
        }
        return true
    }

    // MARK: Find

    private func showFind(_ show: Bool) {
        if show {
            try? editor.update { try BlockFolding.unfoldAll() }
        }
        guard chrome.find.isShown != show else { return }
        if show {
            closeCard()
            showFormatPanel(false)
            lexicalView.textView.resignFirstResponder()
            chrome.find = FindState(isShown: true)
        } else {
            chrome.find = FindState()
            highlight([], current: nil)
            findMatches = []
        }
    }

    /// Finds every case-insensitive match and shows the first one at or after what's on screen.
    private func find() {
        let query = chrome.find.query
        let text = lexicalView.textView.textStorage.string as NSString
        var matches: [NSRange] = []
        var searchRange = NSRange(location: 0, length: text.length)
        while !query.isEmpty, searchRange.length > 0 {
            let found = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: searchRange)
            guard found.location != NSNotFound else { break }
            matches.append(found)
            searchRange = NSRange(location: found.upperBound, length: text.length - found.upperBound)
        }
        findMatches = matches
        chrome.find.matchCount = matches.count
        let visible = visibleCharacterRange()
        let current = matches.isEmpty ? nil : matches.firstIndex { $0.location >= visible.location } ?? 0
        showMatch(current)
    }

    private func stepFind(_ step: Int) {
        guard !findMatches.isEmpty else { return }
        let current = chrome.find.current ?? -step
        showMatch((current + step + findMatches.count) % findMatches.count)
    }

    private func showMatch(_ index: Int?) {
        chrome.find.current = index
        highlight(findMatches, current: index)
        guard let index else { return }
        let textView = lexicalView.textView
        let layoutManager = textView.layoutManager
        let glyphs = layoutManager.glyphRange(forCharacterRange: findMatches[index], actualCharacterRange: nil)
        var rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textView.textContainer)
        rect.origin.y += textView.textContainerInset.top
        // Clear of the top bar above and the find bar below.
        textView.scrollRectToVisible(rect.insetBy(dx: 0, dy: -120), animated: true)
    }

    /// Highlights matches on a layer behind the text, so the page itself isn't touched.
    private func highlight(_ matches: [NSRange], current: Int?) {
        let textView = lexicalView.textView
        let layoutManager = textView.layoutManager
        findHighlights.sublayers?.forEach { $0.removeFromSuperlayer() }
        if findHighlights.superlayer == nil { textView.layer.insertSublayer(findHighlights, at: 0) }
        let length = textView.textStorage.length
        for (index, range) in matches.enumerated() where range.upperBound <= length {
            let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            let color = UIColor.Control.accent100.withAlphaComponent(index == current ? 0.6 : 0.2)
            layoutManager.enumerateEnclosingRects(forGlyphRange: glyphs, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: textView.textContainer) { rect, _ in
                let mark = CALayer()
                mark.frame = rect.offsetBy(dx: textView.textContainerInset.left, dy: textView.textContainerInset.top).insetBy(dx: -2, dy: 0)
                mark.backgroundColor = color.cgColor
                mark.cornerRadius = 4
                self.findHighlights.addSublayer(mark)
            }
        }
    }

    private func visibleCharacterRange() -> NSRange {
        let textView = lexicalView.textView
        var visible = textView.bounds
        visible.origin.y -= textView.textContainerInset.top
        let glyphs = textView.layoutManager.glyphRange(forBoundingRect: visible, in: textView.textContainer)
        return textView.layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
    }

    /// Replaces the current match, or every match, in one undo step. Matches are replaced from the last one back,
    /// so the ones before keep their place.
    private func replace(all: Bool) {
        guard lexicalView.textView.isEditable, let current = chrome.find.current else { return }
        let targets = all ? findMatches : [findMatches[current]]
        let replacement = chrome.find.replacement
        try? editor.update {
            guard let selection = try (getSelection() as? RangeSelection) ?? getRoot()?.selectEnd() else { return }
            for range in targets.reversed() {
                try selection.applySelectionRange(range, affinity: .forward)
                // Opaque blocks (files, bookmarks...) can't change, so their matches are left alone.
                if let block = try selection.anchor.getNode().getTopLevelElement() as? BlockNode, block.kind.isOpaque { continue }
                try selection.insertText(replacement)
            }
        }
        find()
    }

    /// Undo swaps in a whole earlier state without marking nodes dirty, so the update listener skips it.
    /// The page is compared and sent here instead.
    private func replayHistory(_ command: CommandType) {
        editor.dispatchCommand(type: command)
        let state = editor.getEditorState()
        try? state.read { BlockFolding.rememberCurrent() }
        editorDidUpdate(state)
    }

    /// Notes' Format panel takes the keyboard's place; closing it brings the keyboard back.
    private func showFormatPanel(_ show: Bool) {
        // Highlighted blocks have no keyboard to swap out; the panel floats above the page.
        if blockSelection.isActive {
            chrome.isFormatPanelShown = show
            return
        }
        let textView = lexicalView.textView
        guard textView.isEditable, chrome.isFormatPanelShown != show else { return }
        chrome.isFormatPanelShown = show
        textView.inputView = show ? formatPanel : nil
        if textView.isFirstResponder {
            textView.reloadInputViews()
        } else {
            textView.becomeFirstResponder()
        }
    }

    private func makeFormatPanel() -> UIView {
        let host = UIHostingController(rootView: LexicalFormatPanel(chrome: chrome))
        host.view.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 320)
        host.view.autoresizingMask = [.flexibleWidth]
        host.view.backgroundColor = .clear
        addChild(host)
        host.didMove(toParent: self)
        return host.view
    }

    private func refreshChrome(_ state: EditorState, textChanged: Bool = false) {
        chrome.canUndo = history.canUndo
        chrome.canRedo = history.canRedo
        let current = try? state.read { () -> (BlockText.Style?, Set<InlineFormat>, MiddlewareColor?, MiddlewareColor?) in
            guard let selection = try getSelection() as? RangeSelection else { return (nil, [], nil, nil) }
            let node = try selection.anchor.getNode()
            let block = node.getTopLevelElement() as? BlockNode
            // The selection's style is what typing would use; a selected range shows its first character's.
            let style = selection.isCollapsed() ? selection.style : (node as? TextNode)?.getStyle() ?? ""
            let colors = MarkKey.decode(style)
            return (
                block?.textStyle,
                Set(InlineFormat.allCases.filter { selection.hasFormat(type: $0.lexical) }),
                colors.first { $0.type == LexicalMarks.textColor }.flatMap { MiddlewareColor(rawValue: $0.param) },
                colors.first { $0.type == LexicalMarks.backgroundColor }.flatMap { MiddlewareColor(rawValue: $0.param) }
            )
        }
        chrome.style = current?.0
        chrome.formats = current?.1 ?? []
        chrome.textColor = current?.2
        chrome.backgroundColor = current?.3
        matchTypingAttributes(state)
        updateCards(textChanged: textChanged)
        chevrons.update()
        blockSelection.refresh()
        if chrome.find.isShown, textChanged { find() }
    }

    /// An empty block has no text to carry its look, so UIKit gives its caret the previous line's: a body line
    /// under the title got a title-sized caret. Handing the block's look to the caret fixes that.
    private func matchTypingAttributes(_ state: EditorState) {
        let theme = editor.getTheme()
        let attributes = try? state.read { () -> [NSAttributedString.Key: Any]? in
            guard let selection = try getSelection() as? RangeSelection, selection.isCollapsed(),
                  let block = try selection.anchor.getNode() as? ElementNode, block.getChildrenSize() == 0 else { return nil }
            return AttributeUtils.attributedStringStyles(from: block, state: state, theme: theme)
        }
        guard let attributes = attributes ?? nil else { return }
        lexicalView.textView.typingAttributes = attributes
    }

    nonisolated func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        wasEditingBeforeTap = lexicalView.textView.isFirstResponder
        // A fold button's tap is not a tap in the text.
        return !(touch.view is UIButton)
    }

    /// A tap in a checkbox's margin toggles it. The tap still places the caret, as in any text.
    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        if blockSelection.isActive {
            return blockSelection.tap(at: gesture.location(in: lexicalView.textView))
        }
        if !wasEditingBeforeTap, openTarget(at: gesture.location(in: lexicalView.textView)) {
            // The tap also started editing, which following a link shouldn't.
            DispatchQueue.main.async { self.lexicalView.textView.resignFirstResponder() }
            return
        }
        guard executor != nil, let blockId = checkboxBlockId(at: gesture.location(in: lexicalView.textView)) else { return }
        BlockCommands.toggleChecked(blockId: blockId, in: editor)
    }

    private func checkboxBlockId(at point: CGPoint) -> String? {
        let textView = lexicalView.textView
        let layoutManager = textView.layoutManager
        let storage = textView.textStorage
        let inContainer = CGPoint(x: point.x - textView.textContainerInset.left, y: point.y - textView.textContainerInset.top)
        guard storage.length > 0 else { return nil }
        let index = layoutManager.characterIndex(for: inContainer, in: textView.textContainer, fractionOfDistanceBetweenInsertionPoints: nil)
        var run = NSRange()
        guard index < storage.length,
              let value = storage.attribute(BlockAppearance.markerKey, at: index, longestEffectiveRange: &run, in: NSRange(location: 0, length: storage.length)),
              case .checkbox = Marker(value: value) else { return nil }
        // Only the box itself, on the block's first line: left of where its text starts.
        let first = layoutManager.lineFragmentRect(forGlyphAt: layoutManager.glyphIndexForCharacter(at: run.location), effectiveRange: nil)
        let textStart = layoutManager.location(forGlyphAt: layoutManager.glyphIndexForCharacter(at: run.location)).x + first.minX
        guard inContainer.y >= first.minY, inContainer.y <= first.maxY, inContainer.x < textStart else { return nil }
        return Marker.blockId(in: value)
    }

    private func observeKeyboardAndBackground() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(keyboardWillChangeFrame), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        center.addObserver(self, selector: #selector(flushNow), name: UIResponder.keyboardWillHideNotification, object: nil)
        center.addObserver(self, selector: #selector(flushNow), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(editingChanged), name: UITextView.textDidBeginEditingNotification, object: lexicalView.textView)
        center.addObserver(self, selector: #selector(editingChanged), name: UITextView.textDidEndEditingNotification, object: lexicalView.textView)
    }

    @objc private func editingChanged() {
        chrome.isEditing = lexicalView.textView.isFirstResponder
        if !chrome.isEditing { showFormatPanel(false) }
        chevrons.update()
    }

    @objc private func keyboardWillChangeFrame(_ notification: Foundation.Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let keyboard = max(0, view.bounds.maxY - view.convert(frame, from: nil).minY)
        // The ribbon floats on the keyboard, so the caret has to stay above both.
        let overlap = keyboard > 0 ? keyboard + Self.ribbonHeight : 0
        lexicalView.textView.contentInset.bottom = overlap
        lexicalView.textView.verticalScrollIndicatorInsets.bottom = overlap
    }

    /// The ribbon's 56pt plus its 8pt gap above the keyboard.
    private static let ribbonHeight: CGFloat = 64

    @objc private func flushNow() { flush() }

    // MARK: Remote → editor

    private func sync() async {
        if shadow == nil {
            await open()
        } else {
            remoteDidChange()
        }
        guard let document, executor != nil else { return }
        observeSyncStatus(of: document)
        for await _ in document.syncPublisher.values {
            updateEditable()
            remoteDidChange()
        }
    }

    private func open() async {
        let document = documentProvider.document(objectId: data.objectId, spaceId: data.spaceId, mode: data.mode)
        self.document = document
        BlockCards(document: document) { [weak self] in self?.openCard($0) }.register(for: editor)
        do {
            try await document.open()
        } catch {
            anytypeAssertionFailure("Lexical editor failed to open document", info: ["error": "\(error)"])
            return
        }
        guard let page = incomingPage() else {
            anytypeAssertionFailure("Lexical editor can't show this page layout")
            return
        }
        #if DEBUG
        if SyntheticBlocks.count > 0 {
            show(SyntheticBlocks.appended(to: page))
            scrollBenchmark.startIfEnabled(lexicalView.textView)
            return
        }
        #endif
        executor = BlockOpExecutor(
            contextId: document.objectId,
            blockService: blockService,
            textService: textService,
            onIdle: { [weak self] in self?.applyPendingRemote() },
            onFailure: { [weak self] in self?.resync(after: $0) }
        )
        show(page)
        shadow = page
        typeTitleWhenEditable = isBlank(page)
        updateEditable()
        #if DEBUG
        checkRoundTrip(page)
        scrollBenchmark.startIfEnabled(lexicalView.textView)
        #endif
    }

    /// A new page opens ready to type its title, as a new note does in Notes.
    private func isBlank(_ page: FlatDocument) -> Bool {
        (page.title?.text.isEmpty ?? true) && page.blocks.allSatisfy { !$0.kind.isOpaque && $0.text.isEmpty }
    }

    private func observeSyncStatus(of document: any BaseDocumentProtocol) {
        syncStatusTask = Task { [weak self] in
            for await status in document.syncStatusDataPublisher.values {
                guard let self else { return }
                self.chrome.syncStatus = SyncStatusData(
                    status: status.syncStatus,
                    networkId: self.accountManager.account.info.networkId,
                    isHidden: status.layout == .participant
                )
            }
        }
    }

    /// Merges a middleware change with what the user has typed since. Waits while our own ops are in flight: their
    /// echoes would otherwise look like remote edits and undo newer typing.
    private func remoteDidChange() {
        guard let executor, let shadow else { return }
        guard executor.isIdle, !editor.isComposing() else {
            remotePending = true
            return
        }
        remotePending = false
        guard let incoming = incomingPage(), incoming != shadow, let mine = currentPage(anchorId: shadow.anchorId) else { return }
        let merged = Merge.merge(base: shadow, theirs: incoming, mine: mine)
        if merged != mine {
            show(merged)
            placeCaretAfterPaste()
        }
        self.shadow = incoming
        flush()
    }

    private func applyPendingRemote() {
        if remotePending {
            remoteDidChange()
        }
    }

    /// An op was refused, so the middleware and the editor may disagree. The middleware's page wins.
    private func resync(after error: any Error) {
        anytypeAssertionFailure("Lexical sync failed, reloading the page", info: ["error": "\(error)"])
        guard let incoming = incomingPage() else { return }
        flushTask?.cancel()
        flushTask = nil
        show(incoming)
        shadow = incoming
        remotePending = false
    }

    private func show(_ page: FlatDocument) {
        let started = CFAbsoluteTimeGetCurrent()
        applyingRemote = true
        defer { applyingRemote = false }
        do {
            try editor.update {
                let caret = LexicalPageMapper.caret()
                try LexicalPageMapper.render(page)
                if let caret { try LexicalPageMapper.restore(caret) }
            }
        } catch {
            anytypeAssertionFailure("Lexical render failed", info: ["error": "\(error)"])
        }
        redrawIfNumbersChanged(page)
        // The undo stack describes the page as it was before this, so it can't be applied to the new one.
        history.forgetHistory()
        let ms = Int((CFAbsoluteTimeGetCurrent() - started) * 1000)
        lexicalLog.notice("rendered \(page.blocks.count, privacy: .public) blocks in \(ms, privacy: .public) ms")
    }

    /// Room for the status bar and the floating top bar above, and the home indicator and the capsule below.
    func setSafeArea(top: CGFloat, bottom: CGFloat) {
        let inset = UIEdgeInsets(top: top + 60, left: 20, bottom: bottom + 80, right: 20)
        guard lexicalView.textView.textContainerInset != inset else { return }
        lexicalView.textView.textContainerInset = inset
    }

    private func updateEditable() {
        let textView = lexicalView.textView
        textView.isEditable = executor != nil && document?.permissions.canEditBlocks == true && !blockSelection.isActive
        // A page's permissions can arrive after it's shown.
        guard textView.isEditable, typeTitleWhenEditable else { return }
        typeTitleWhenEditable = false
        textView.becomeFirstResponder()
        try? editor.update { _ = try (getRoot()?.getFirstChild() as? ElementNode)?.selectStart() }
    }

    // MARK: Paste

    private struct PasteTarget {
        let blockId: String
        let range: NSRange
    }

    /// Lexical pastes its own copies and a single line of text. Anything richer (blocks from Anytype's other apps,
    /// a web page, Markdown, files) goes to the middleware, which turns it into blocks as the old editor does.
    private func pasteFromOutside(_ pasteboard: UIPasteboard) -> Bool {
        guard let executor, needsMiddleware(pasteboard), let target = try? pasteTarget() else { return false }
        // The middleware pastes into the block as it has it, so what was typed goes first.
        flush()
        executor.enqueue { [weak self] in await self?.paste(into: target) }
        return true
    }

    private func needsMiddleware(_ pasteboard: UIPasteboard) -> Bool {
        // Lexical's copy is two items, rich text then its nodes, so every item is checked, not just the first.
        let holds = { pasteboard.contains(pasteboardTypes: [$0], inItemSet: nil) }
        guard !holds("x-lexical-nodes") else { return false }
        if holds(UTType.blockSlot.identifier) || holds(UTType.html.identifier) || pasteboard.hasImages { return true }
        return pasteboard.string?.contains(where: \.isNewline) ?? false
    }

    /// The caret or a selection within one text block. A selection across blocks is left to Lexical.
    private func pasteTarget() throws -> PasteTarget? {
        guard let selection = try getSelection() as? RangeSelection,
              let block = try selection.anchor.getNode().getTopLevelElement() as? BlockNode,
              !block.kind.isOpaque,
              try selection.focus.getNode().getTopLevelElement()?.key == block.key else { return nil }
        let anchor = try LexicalPageMapper.offset(of: selection.anchor, in: block)
        let focus = try LexicalPageMapper.offset(of: selection.focus, in: block)
        return PasteTarget(blockId: block.blockId, range: NSRange(location: min(anchor, focus), length: abs(focus - anchor)))
    }

    private func paste(into target: PasteTarget) async {
        guard let document else { return }
        let task = PasteboardTask(
            objectId: document.objectId,
            spaceId: document.spaceId,
            pasteboardHelper: pasteboardHelper,
            pasteboardMiddlewareService: pasteboardMiddleware,
            context: .focused(blockId: target.blockId, range: target.range)
        )
        guard let result = try? await task.start() else { return }
        // Pasted blocks put the caret at the end of the last one; pasted text, after itself.
        if result.isSameBlockCaret || result.blockIds.isEmpty {
            caretAfterPaste = .init(blockId: target.blockId, offset: result.caretPosition)
        } else {
            caretAfterPaste = result.blockIds.last.map { .init(blockId: $0, offset: .max) }
        }
    }

    private func placeCaretAfterPaste() {
        guard let caret = caretAfterPaste else { return }
        caretAfterPaste = nil
        try? editor.update { try LexicalPageMapper.restore(caret) }
    }

    // MARK: Editor → middleware

    private func editorDidUpdate(_ state: EditorState) {
        guard !applyingRemote, let shadow, let current = currentPage(anchorId: shadow.anchorId, state: state), current != shadow else { return }
        redrawIfNumbersChanged(current)
        // Typing waits a moment so a burst of keys goes out as one save; a new, moved or deleted block goes now.
        if current.hasSameShape(as: shadow) {
            scheduleFlush()
        } else {
            flush()
        }
    }

    private func scheduleFlush() {
        guard flushTask == nil else { return }
        flushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    private func flush() {
        flushTask?.cancel()
        flushTask = nil
        guard let shadow, let executor, !applyingRemote else { return }
        // Half-typed input (a dead key, a kana composition) isn't text yet.
        guard !editor.isComposing() else {
            scheduleFlush()
            return
        }
        guard let current = currentPage(anchorId: shadow.anchorId) else { return }
        self.shadow = current
        executor.enqueue(Diff.ops(from: shadow, to: current))
        if executor.isIdle {
            applyPendingRemote()
        }
    }

    // MARK: Pages

    private func incomingPage() -> FlatDocument? {
        guard let document else { return nil }
        return FlatDocument.make(rootId: document.objectId, container: document.infoContainer)
    }

    /// Nil only if Lexical refuses the read. Never stands in an empty page: diffed, that would delete everything.
    private func currentPage(anchorId: String, state: EditorState? = nil) -> FlatDocument? {
        let state = state ?? editor.getEditorState()
        do {
            return try state.read { LexicalPageMapper.read(anchorId: anchorId) }
        } catch {
            anytypeAssertionFailure("Lexical read failed", info: ["error": "\(error)"])
            return nil
        }
    }

    private func redrawIfNumbersChanged(_ page: FlatDocument) {
        guard numbers.update(from: page) else { return }
        let layoutManager = lexicalView.textView.layoutManager
        layoutManager.invalidateDisplay(forCharacterRange: NSRange(location: 0, length: lexicalView.textView.textStorage.length))
    }

    #if DEBUG
    /// The editor must read back exactly the page it was given, or every open would send spurious edits.
    private func checkRoundTrip(_ page: FlatDocument) {
        guard let read = currentPage(anchorId: page.anchorId), read != page else { return }
        let differing = zip(read.blocks, page.blocks).first { $0 != $1 }
        lexicalLog.error("round trip differs: title \(read.title == page.title, privacy: .public), blocks \(read.blocks.count, privacy: .public)/\(page.blocks.count, privacy: .public), first \(String(describing: differing), privacy: .public)")
    }
    #endif
}

private extension InlineFormat {
    var lexical: TextFormatType {
        switch self {
        case .bold: .bold
        case .italic: .italic
        case .underline: .underline
        case .strikethrough: .strikethrough
        case .code: .code
        }
    }
}
