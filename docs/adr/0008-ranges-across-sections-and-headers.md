---
status: accepted
date: 2026-12-21
---

# Ranges across sections, and selecting rows and columns from headers

[ADR 0007](0007-range-selection.md) kept a range within one section and left header taps alone. A grid with several sections then can't select a whole column, nor rows that run past a section's end, and a spreadsheet's way of selecting a column or row, by its header, isn't there. SwiftGridView is a library, so grids with one section and grids with many both need this to work.

## Decision

**A range may span sections.** A range still runs from an anchor cell to an end cell, but the two may be in different sections. Its cells are those whose section and row lie between its top and bottom corners, taking sections in order and rows in order within each, in the columns between its left and right edges. Section headers and footers between its sections are not in it: the tint and border pause there and carry on below, and the border closes only at the range's first and last rows.

- `SwiftGridSelectionRange` gains `sections`, and `topLeft`, `bottomRight` and `contains(_:)` work across sections. None of them need to know how many rows a section has.
- What does need row counts moves to the grid, which has them: `indexPaths(in:)`, `numberOfCells(in:)` and `rows(of:inSection:)`.
- The range's `section`, `rows`, `count` and `indexPaths` stay, correct for a range within one section, and are deprecated in favour of those. 1.x stays source compatible. Removing them can wait for 2.0.0.
- The precondition that both corners share a section goes. A corner in a section with no cells still clears the range.

**Stretching crosses sections.** A handle, a pointer drag or a shift-click can reach any cell. Auto-scroll runs over the whole grid, not only the anchor's section. VoiceOver's Extend Selection Up and Down step from a section's last row to the next section's first, skipping sections with no cells.

**Column headers select columns.** In range mode a tap on a grid header column selects that column through every section; a grouped header selects its columns. With a pointer, a shift-click stretches the range to the tapped header's columns. `selectsColumnsFromHeaders` turns this off. It is on by default because headers selected nothing in range mode before.

**Frozen cells can select rows, when asked.** `selectsRowsFromFrozenColumns`, off by default, makes a tap on a cell in a frozen column select its whole row, and a shift-click stretch the range over the rows between. Off, such a tap selects the one cell as before, so no app's taps change meaning without asking.

**Apps style headers.** A grid header learns, through `isInSelectedRange` on `SwiftGridReusableView`, when the range covers every cell in its columns, and VoiceOver reads it as selected. In range mode headers read as one element each, as cells do. How a selected header looks is up to the app; the grid doesn't tint it. A row's frozen cell is in the range already and draws it.

**Helpers.** `rangeForColumns(_:)` and `rangeForRows(from:through:)` on the grid build whole-column and whole-row ranges, since only the grid knows where the last row is.

## Consequences

- An app reading `rows` or `count` on a range that spans sections gets numbers for one section; the deprecation warnings point to the grid methods.
- A whole-column range has handles in the first and last sections, which may be far apart. That is right, since those are its corners.
- Header taps in range mode now change the selection. An app that used them for something else in 1.5.0 turns `selectsColumnsFromHeaders` off.
- Section header and footer taps are unchanged. Selecting a column within one section from its section header can follow.
