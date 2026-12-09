import AnytypeCore
import BlockSync
@preconcurrency import Lexical
import OSLog
import Services
import SwiftUI
import UIKit

struct LexicalEditorView: View {
    let data: EditorPageObject

    var body: some View {
        LexicalEditorRepresentable(data: data)
            .ignoresSafeArea(.container, edges: .bottom)
    }
}

private struct LexicalEditorRepresentable: UIViewControllerRepresentable {
    let data: EditorPageObject

    func makeUIViewController(context: Context) -> LexicalEditorController {
        LexicalEditorController(data: data)
    }

    func updateUIViewController(_ controller: LexicalEditorController, context: Context) {}
}

let lexicalLog = Logger(subsystem: "io.anytype.lexical", category: "editor")

/// Shows a page in Lexical and keeps it in sync with the middleware. Local edits are diffed against `shadow` and sent
/// in order through the executor; remote changes are merged in only while nothing of ours is in flight.
@MainActor
final class LexicalEditorController: UIViewController {

    @Injected(\.openedDocumentProvider)
    private var documentProvider: any OpenedDocumentsProviderProtocol
    @Injected(\.blockService)
    private var blockService: any BlockServiceProtocol
    @Injected(\.textServiceHandler)
    private var textService: any TextServiceProtocol

    private let data: EditorPageObject
    private let lexicalView = LexicalView(editorConfig: EditorConfig(theme: makeTheme(), plugins: []), featureFlags: FeatureFlags())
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
    #if DEBUG
    private let scrollBenchmark = ScrollBenchmark()
    #endif

    private var editor: Editor { lexicalView.editor }

    init(data: EditorPageObject) {
        self.data = data
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        setUpView()
        setUpEditor()
        observeKeyboardAndBackground()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        syncTask = Task { await sync() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flush()
        syncTask?.cancel()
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
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 20, bottom: 40, right: 20)
        textView.keyboardDismissMode = .interactive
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
            // Selection-only updates leave no dirty nodes, so there's nothing to send.
            guard !dirtyNodes.isEmpty else { return }
            MainActor.assumeIsolated { self?.editorDidUpdate(state) }
        }
    }

    private func observeKeyboardAndBackground() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(keyboardWillChangeFrame), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        center.addObserver(self, selector: #selector(flushNow), name: UIResponder.keyboardWillHideNotification, object: nil)
        center.addObserver(self, selector: #selector(flushNow), name: UIApplication.didEnterBackgroundNotification, object: nil)
    }

    @objc private func keyboardWillChangeFrame(_ notification: Foundation.Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let overlap = max(0, view.bounds.maxY - view.convert(frame, from: nil).minY)
        lexicalView.textView.contentInset.bottom = overlap
        lexicalView.textView.verticalScrollIndicatorInsets.bottom = overlap
    }

    @objc private func flushNow() { flush() }

    // MARK: Remote → editor

    private func sync() async {
        if shadow == nil {
            await open()
        } else {
            remoteDidChange()
        }
        guard let document, executor != nil else { return }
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
        let ms = Int((CFAbsoluteTimeGetCurrent() - started) * 1000)
        lexicalLog.notice("rendered \(page.blocks.count, privacy: .public) blocks in \(ms, privacy: .public) ms")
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
