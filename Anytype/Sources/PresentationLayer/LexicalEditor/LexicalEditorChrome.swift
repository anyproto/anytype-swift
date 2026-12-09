import Observation
import Services

/// Inline formats from Notes' Format panel.
enum InlineFormat: CaseIterable {
    case bold, italic, underline, strikethrough
}

enum EditorCommand {
    case undo, redo, endEditing
    case showFormatPanel(Bool)
    case setStyle(BlockText.Style)
    case indent(Int)
    case move(Int)
    case toggle(InlineFormat)
    /// Types a slash at the caret, or at the end of the page when nothing is being edited, which opens the slash card.
    case startSlash
    case closeSlash
    case slash(SlashCommand)
    case showFind(Bool)
    /// The find query changed.
    case find
    case stepFind(Int)
    case replace
    case replaceAll
    case showSyncStatus
    /// Opens Anytype's search across all objects.
    case searchEverywhere
}

/// What the Notes-style bars show. The controller keeps it current; the bars send commands back through `run`.
@MainActor @Observable
final class LexicalEditorChrome {
    var isEditing = false
    var canUndo = false
    var canRedo = false
    var isFormatPanelShown = false
    var style: BlockText.Style?
    var formats: Set<InlineFormat> = []
    /// What's typed after the slash; nil while the slash card is closed.
    var slashQuery: String?
    var syncStatus: SyncStatusData?
    var find = FindState()
    @ObservationIgnored var run: (EditorCommand) -> Void = { _ in }
}

/// Notes' find bar: one query, the match being shown, and an optional replace row.
struct FindState {
    var isShown = false
    var isReplacing = false
    var query = ""
    var replacement = ""
    var matchCount = 0
    /// Index of the highlighted match, or nil when there's none.
    var current: Int?
}
