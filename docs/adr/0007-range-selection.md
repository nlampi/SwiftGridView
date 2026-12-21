---
status: accepted
date: 2026-12-19
---

# Range selection: a selection mode, drawn by the cells

Issue [#22](https://github.com/nlampi/SwiftGridView/issues/22) asks for a rectangular selection with drag handles, as spreadsheets have. The grid today selects cells one by one through `UICollectionView` (`allowsSelection`, `allowsMultipleSelection`, `rowSelectionEnabled`). A range differs in three ways: it can cover thousands of cells, it is one shape rather than a set, and it has to be drawn correctly against frozen rows, frozen columns and pinned headers and footers, which overlap the cells as the grid scrolls.

## Decision

**A selection mode.** `SwiftGridView.selectionMode` is `.cells`, today's behaviour and the default, or `.range`. In range mode the range *is* the selection: no cell is selected through the collection view, so a range of any size costs the same, and `selectedRange: SwiftGridSelectionRange?` reports it. Apps that never set the mode see no change.

**Tap, then handles.** In range mode a tap on a cell selects that cell alone and shows two round handles, at the range's top-left and bottom-right corners. Dragging a handle moves that corner while the opposite one stays put, with auto-scroll near the grid's edges. A plain drag still scrolls, and touch and hold keeps showing context menus or moving rows, so no gesture changes meaning. With a pointer on iPad, a drag across cells or a shift-click stretches the range as well. The app can set `selectedRange` itself, and the delegate hears every change in `dataGridView(_:didChangeSelectedRange:)`.

**One section, ready for more.** (Superseded by [ADR 0008](0008-ranges-across-sections-and-headers.md), which lets ranges span sections.) A range stays within the section it starts in; a handle dragged past the section's edge stops at its first or last row. `SwiftGridSelectionRange` stores its two corners as full Swift Grid index paths, so ranges across sections can follow without changing the API.

**Drawn by the cells.** The range is not one overlay view on top of the grid. An overlay would have to be cut into four pieces (the frozen corner, the frozen rows, the frozen columns and the rest) and kept under pinned headers and footers as the grid scrolls, which is the hard part the roadmap warned of. Instead:

- The layout gives each cell's attributes its share of the range: whether the cell is in it, and which of its edges lie on the range's border.
- `SwiftGridCell` draws that share in a view above its content: a tint, and a border on the outer edges. A cell that overrides `apply(_:)` must call `super`.
- Each handle is a small view of an internal supplementary kind, which the layout centres on its corner. A handle is not clipped with its cell: one cut in half by a pinned header or the grid's edge looks broken rather than scrolled away. It draws whole, in a `zIndex` band above everything, while the corner it marks is in view, that is while its corner cell is what is drawn just inside that corner; once something pinned covers the corner, or it scrolls away, the handle hides. At the edges of the visible area it is pulled in just far enough to show whole.

Because the layout already layers cells, frozen rows and columns, and pinned headers and footers correctly, the range itself is clipped correctly with no extra work, at any zoom and under any content inset. The handles need only the one check of what is drawn at their corner.

## Consequences

- A range change invalidates the layout, which re-applies attributes to the visible cells only: no per-cell selection state to update.
- App cells draw over their own content view as before; the range is drawn above it. A cell that replaces `apply(_:)` without calling `super` shows no range.
- Range mode ignores `allowsMultipleSelection` and `rowSelectionEnabled`, and `indexPathsForSelectedItems` is empty in it; `didSelectCellAtIndexPath` still fires for the tapped cell.
- Header and footer taps don't select ranges yet. Selecting a column from its header, or a row from its frozen first cell, can follow.
- VoiceOver users can't drag handles, so cells in the range offer actions that move the range's end a cell each way, as Shift and an arrow key would. For those actions and the selected trait to reach VoiceOver, a cell must be the element it focuses rather than the labels inside it, so in range mode each cell reads as one element, joining its contents' labels and values. A cell that sets `isAccessibilityElement` itself is left alone, which keeps buttons inside cells reachable for apps that need them. After an action the end is scrolled into view and focused, and the range's size is announced. The names and the size are looked up in the app's `SwiftGridView` strings table, English by default: the package ships no translations, and a table in the app is the one place an app can supply them. Because each action is a finished selection, `didFinishSelectingRange` fires per step, and apps that show a menu then should skip it under VoiceOver.
- The auto-scroll that moving rows uses is shared with the handle drag rather than written twice.
- The look is set through `selectedRangeStyle`, carried to cells and handles in their layout attributes like the range itself, so a style change re-applies to the visible ones only.
- Actions on a range go through the menus apps already have rather than a menu the grid shows itself: a context menu on a cell in the range lifts the range and reads `selectedRange`, and `dataGridView(_:didFinishSelectingRange:)` with `rectForSelectedRange()` lets the app show its own edit menu when the user lets go. The grid stays out of presenting menus, which differs between iOS 15 and 16.
