import AnytypeCore
import BlockSync
import EditorHistoryPlugin
@preconcurrency import Lexical
import OSLog
import Services
import SwiftUI
import UIKit

struct LexicalEditorView: View {
    let data: EditorPageObject
    let output: (any EditorPageModuleOutput)?
    @State private var chrome = LexicalEditorChrome()
    @State private var settingsOutput: LexicalSettingsOutput
    @State private var globalSearch: GlobalSearchModuleData?
    @Environment(\.dismiss) private var dismiss

    init(data: EditorPageObject, output: (any EditorPageModuleOutput)?) {
        self.data = data
        self.output = output
        self._settingsOutput = State(initialValue: LexicalSettingsOutput(data: data, output: output))
    }

    var body: some View {
        GeometryReader { geometry in
            LexicalEditorRepresentable(data: data, chrome: chrome, routes: routes, safeArea: geometry.safeAreaInsets)
                // The text view scrolls under the bars and the keyboard, so it insets its own content.
                .ignoresSafeArea()
        }
            .overlay(alignment: .top) {
                LexicalTopBar(chrome: chrome, objectId: data.objectId, spaceId: data.spaceId, settingsOutput: settingsOutput) { dismiss() }
            }
            .overlay(alignment: .bottom) { LexicalBottomBar(chrome: chrome) }
            .homeBottomPanelHidden(true, animated: false)
            .sheet(item: $globalSearch) { GlobalSearchView(data: $0) }
    }

    private var routes: LexicalEditorRoutes {
        LexicalEditorRoutes(
            showSyncStatus: { [output, data] in output?.showSyncStatusInfo(spaceId: data.spaceId) },
            searchEverywhere: { [output, data] in
                globalSearch = GlobalSearchModuleData(spaceId: data.spaceId) { output?.showEditorScreen(data: $0) }
            }
        )
    }
}

/// Screens the editor opens that belong to the app around it.
struct LexicalEditorRoutes {
    let showSyncStatus: () -> Void
    let searchEverywhere: () -> Void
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
    @Injected(\.accountManager)
    private var accountManager: any AccountManagerProtocol

    private let data: EditorPageObject
    private let history = EditorHistoryPlugin()
    private lazy var lexicalView = LexicalView(editorConfig: EditorConfig(theme: Self.makeTheme(), plugins: [history]), featureFlags: FeatureFlags())
    private let chrome: LexicalEditorChrome
    private let routes: LexicalEditorRoutes
    private lazy var formatPanel = makeFormatPanel()
    private let numbers = ListNumbers()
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
    /// Where the slash that opened the slash card sits in the text view.
    private var slashLocation: Int?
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

    // MARK: Setup

    private static func makeTheme() -> Theme {
        let theme = Theme()
        theme.indentSize = Double(BlockAppearance.indentSize)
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
    }

    private func setUpEditor() {
        do {
            try editor.registerNode(nodeType: BlockNode.nodeType, class: BlockNode.self)
            try editor.registerNode(nodeType: TitleNode.nodeType, class: TitleNode.self)
            try BlockAppearance.registerDrawing(on: editor, numbers: numbers)
        } catch {
            anytypeAssertionFailure("Lexical editor setup failed", info: ["error": "\(error)"])
        }
        EditingRules.register(on: editor)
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
        case let .showFormatPanel(show): showFormatPanel(show)
        case let .setStyle(style): BlockCommands.setStyle(style, in: editor)
        case let .indent(delta): BlockCommands.indent(delta, in: editor)
        case let .move(direction): BlockCommands.move(direction, in: editor)
        case let .toggle(format): BlockCommands.toggleFormat(format.lexical, in: editor)
        case .startSlash: startSlash()
        case .closeSlash: closeSlash()
        case let .slash(command): runSlash(command)
        case let .showFind(show): showFind(show)
        case .find: find()
        case let .stepFind(step): stepFind(step)
        case .replace: replace(all: false)
        case .replaceAll: replace(all: true)
        case .showSyncStatus: routes.showSyncStatus()
        case .searchEverywhere:
            showFind(false)
            routes.searchEverywhere()
        }
    }

    // MARK: Slash

    /// Types a slash, which the update listener sees and opens the card for. With no caret, the slash goes on a
    /// new empty block at the end of the page, or the last block if that's already empty.
    private func startSlash() {
        let textView = lexicalView.textView
        guard textView.isEditable else { return }
        let placeAtEnd = !textView.isFirstResponder
        if placeAtEnd { textView.becomeFirstResponder() }
        try? editor.update {
            if placeAtEnd { try selectEmptyLastBlock() }
            try (getSelection() as? RangeSelection)?.insertText("/")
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

    /// Opens the card when a slash is typed at the start of a block or after a space, keeps the query in step
    /// with typing after it, and closes it once the caret leaves.
    private func updateSlash(textChanged: Bool) {
        let textView = lexicalView.textView
        let text = textView.textStorage.string as NSString
        let caret = textView.selectedRange
        guard textView.isFirstResponder, caret.length == 0, chrome.style != nil else { return closeSlash() }

        if let start = slashLocation {
            guard caret.location > start, start < text.length, text.character(at: start) == slashCharacter else { return closeSlash() }
            let query = text.substring(with: NSRange(location: start + 1, length: caret.location - start - 1))
            // Two spaces, a new line, or a space with nothing matching means the slash was just text.
            guard !query.contains("\n"), !query.contains("  "), !(query.hasSuffix(" ") && SlashCommand.matching(query.trimmingCharacters(in: .whitespaces)).isEmpty) else {
                return closeSlash()
            }
            chrome.slashQuery = query
        } else if textChanged, caret.location > 0, text.character(at: caret.location - 1) == slashCharacter,
                  caret.location == 1 || CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(text.character(at: caret.location - 2)) ?? " ") {
            slashLocation = caret.location - 1
            chrome.slashQuery = ""
        }
    }

    private var slashCharacter: unichar { ("/" as NSString).character(at: 0) }

    private func closeSlash() {
        slashLocation = nil
        if chrome.slashQuery != nil { chrome.slashQuery = nil }
    }

    /// Removes the slash and the query, then applies the command, as one undo step.
    private func runSlash(_ command: SlashCommand) {
        guard let start = slashLocation else { return }
        let typed = NSRange(location: start, length: lexicalView.textView.selectedRange.location - start)
        closeSlash()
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
            default: break
            }
        }
    }

    // MARK: Find

    private func showFind(_ show: Bool) {
        guard chrome.find.isShown != show else { return }
        if show {
            closeSlash()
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
        editorDidUpdate(editor.getEditorState())
    }

    /// Notes' Format panel takes the keyboard's place; closing it brings the keyboard back.
    private func showFormatPanel(_ show: Bool) {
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
        host.view.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 170)
        host.view.autoresizingMask = [.flexibleWidth]
        host.view.backgroundColor = .clear
        addChild(host)
        host.didMove(toParent: self)
        return host.view
    }

    private func refreshChrome(_ state: EditorState, textChanged: Bool = false) {
        chrome.canUndo = history.canUndo
        chrome.canRedo = history.canRedo
        let current = try? state.read { () -> (BlockText.Style?, Set<InlineFormat>) in
            guard let selection = try getSelection() as? RangeSelection else { return (nil, []) }
            let block = try selection.anchor.getNode().getTopLevelElement() as? BlockNode
            return (block?.textStyle, Set(InlineFormat.allCases.filter { selection.hasFormat(type: $0.lexical) }))
        }
        chrome.style = current?.0
        chrome.formats = current?.1 ?? []
        updateSlash(textChanged: textChanged)
        if chrome.find.isShown, textChanged { find() }
    }

    nonisolated func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    /// A tap in a checkbox's margin toggles it. The tap still places the caret, as in any text.
    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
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
        updateEditable()
        #if DEBUG
        checkRoundTrip(page)
        scrollBenchmark.startIfEnabled(lexicalView.textView)
        #endif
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
        lexicalView.textView.isEditable = executor != nil && document?.permissions.canEditBlocks == true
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
        }
    }
}
