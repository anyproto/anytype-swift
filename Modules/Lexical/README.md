Copied from https://github.com/meta/lexical-ios at 03fb52c8cc121c37c3a85a2545c7601d4e283dba (MIT, see LICENSE).
Core `Lexical` target and `EditorHistoryPlugin` only. Local patches are marked with `// ANYTYPE:`.

Patches that fill gaps upstream may close (check on every update, then drop ours):
- Empty last block (`Reconciler.emptyLastBlockAttributes`, `LayoutManager.drawExtraLineFragment`): upstream sets
  `TextStorage.extraLineFragmentAttributes` only for nodes with block-level attributes and never draws with it, so an
  empty last list item showed no bullet until typed in.
