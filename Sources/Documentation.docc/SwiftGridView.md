# ``SwiftGridView``

A fully customizable data grid for iOS, built on `UICollectionView`.

## Overview

`SwiftGridView` renders two-dimensional grids of sections, rows, and columns with headers, footers, frozen rows and columns, and grouped headers. It is driven by a datasource and delegate, much like `UITableView` or `UICollectionView`, and works in both UIKit and SwiftUI.

```swift
import SwiftGridView

let grid = SwiftGridView(frame: view.bounds)
grid.dataSource = self  // SwiftGridViewDataSource
grid.delegate = self    // SwiftGridViewDelegate
grid.register(MyCell.self, forCellWithReuseIdentifier: MyCell.reuseIdentifier())
view.addSubview(grid)
```

In SwiftUI, use ``SwiftGrid`` with the same datasource and delegate objects:

```swift
SwiftGrid(dataSource: model, delegate: model) { grid in
    grid.register(MyCell.self, forCellWithReuseIdentifier: MyCell.reuseIdentifier())
}
```

New to the component? Start with <doc:GridAnatomy> to learn the vocabulary the rest of the API uses.

## Topics

### Essentials

- <doc:GridAnatomy>
- ``SwiftGridView/SwiftGridView``
- ``SwiftGrid``

### Providing Content

- ``SwiftGridViewDataSource``
- ``SwiftGridViewDelegate``

### Sizing and Pinning

- ``SwiftGridView/SwiftGridView/sizesToFitContentHeight``
- ``SwiftGridView/SwiftGridView/stickyGridHeader``
- ``SwiftGridView/SwiftGridView/stickyGridFooter``
- ``SwiftGridView/SwiftGridView/stickySectionHeaders``

### Spanning Headers and Footers

A section header, section footer or grid footer can be a single view across the visible width rather than one view per column.

- ``SwiftGridSpan``
- ``SwiftGridViewDataSource/dataGridView(_:spanOfHeaderInSection:)``
- ``SwiftGridViewDataSource/dataGridView(_:spanOfFooterInSection:)``
- ``SwiftGridViewDataSource/spanOfGridFooterInDataGridView(_:)``

### Hit-Testing and Geometry

Points and rects are in the grid's content coordinates, the space ``SwiftGridView/SwiftGridView/location(for:)`` returns.

- ``SwiftGridView/SwiftGridView/location(for:)``
- ``SwiftGridView/SwiftGridView/indexPathForItem(at:)``
- ``SwiftGridView/SwiftGridView/indexPathForSupplementaryView(at:)``
- ``SwiftGridView/SwiftGridView/rectForCell(at:)``
- ``SwiftGridView/SwiftGridView/rectForRow(at:)``

### Context Menus

Touch and hold, or right-click with a pointer, a cell, header or footer to show a menu for it. Return a `UIContextMenuConfiguration` from the delegate; the default, `nil`, shows none. The menu leaves the selection as it is, and its preview lifts just the view under the touch.

- ``SwiftGridViewDelegate/dataGridView(_:contextMenuConfigurationForCellAt:point:)``
- ``SwiftGridViewDelegate/dataGridView(_:contextMenuConfigurationForSupplementaryViewOfKind:at:point:)``

### Moving Rows

Turn on ``SwiftGridView/SwiftGridView/isReorderingRows`` and a touch and hold on a row lifts it, frozen columns included; dragging moves it within its section, the other rows making room, and the grid scrolls when the row nears the top or bottom. The data source says which rows can move and moves them in its model. Frozen rows stay put, and while rows can move, touch and hold moves them rather than showing context menus.

- ``SwiftGridView/SwiftGridView/isReorderingRows``
- ``SwiftGridViewDataSource/dataGridView(_:canMoveRowAt:)``
- ``SwiftGridViewDataSource/dataGridView(_:moveRowAt:to:)``
- ``SwiftGridViewDelegate/dataGridView(_:targetIndexPathForMoveFromRowAt:toProposedIndexPath:)``
- ``SwiftGridViewDelegate/dataGridView(_:didBeginMovingRowAt:)``
- ``SwiftGridViewDelegate/dataGridView(_:didEndMovingRowAt:to:)``

### Selecting a Range

Set ``SwiftGridView/SwiftGridView/selectionMode`` to ``SwiftGridSelectionMode/range`` and a tap selects a cell with a handle at its top-left and bottom-right corners; dragging a handle stretches the selection into a range of cells, across sections if need be, and the grid scrolls when the handle nears an edge. With a pointer on iPad, a click and drag selects a range and a shift-click stretches it. The range is the selection, reported by ``SwiftGridView/SwiftGridView/selectedRange``, and each cell in it draws its share above its content in the grid's tint. A cell that overrides `apply(_:)` must call `super` for it to show. ``SwiftGridView/SwiftGridView/selectedRangeStyle`` sets the range's fill and border and the handles' colors and size; by default they follow the grid's `tintColor`.

A range spanning sections covers, in its columns, every row from its top corner's row to its bottom corner's, section by section; section headers and footers between aren't part of it. Only the grid knows how many rows that is, so ask it with ``SwiftGridView/SwiftGridView/numberOfCells(in:)``, ``SwiftGridView/SwiftGridView/indexPaths(in:)`` and ``SwiftGridView/SwiftGridView/rows(of:inSection:)``.

A tap on a column header selects the whole column through every section, and on a grouped header its columns; with a pointer, a shift-click on a header stretches the range to its columns. ``SwiftGridView/SwiftGridView/selectsColumnsFromHeaders`` turns that off. With ``SwiftGridView/SwiftGridView/selectsRowsFromFrozenColumns`` on, a tap on a cell in a frozen column selects its whole row, and a drag or shift-click from there selects whole rows. A header whose columns are all selected has ``SwiftGridReusableView/isInSelectedRange`` set, for the app to style it, and VoiceOver reads it as selected. ``SwiftGridView/SwiftGridView/rangeForColumns(_:)`` and ``SwiftGridView/SwiftGridView/rangeForRows(from:through:)`` make the same ranges in code.

Once the user lets go, ``SwiftGridViewDelegate/dataGridView(_:didFinishSelectingRange:)`` is the moment to offer actions: anchor an edit menu on ``SwiftGridView/SwiftGridView/rectForSelectedRange()``. A context menu on a cell in the range is a menu for the range: read ``SwiftGridView/SwiftGridView/selectedRange`` in ``SwiftGridViewDelegate/dataGridView(_:contextMenuConfigurationForCellAt:point:)``, and the grid lifts the whole visible range in the preview.

With VoiceOver, each cell reads as one element in range mode, joining what its contents read. Double-tapping a cell selects it, and the cells in the range offer actions to extend the selection a cell up, down, left or right, as Shift and an arrow key would in a spreadsheet. A cell that sets `isAccessibilityElement` itself keeps its own choice, and then offers no range actions unless it is an element: a cell with a button or switch inside can set it to `false` to keep the control reachable. After each action, and after a tap, VoiceOver says the range's size. To open the range's context menu, the user double-taps a cell in the range and holds on the second tap, and VoiceOver reads the menu's title. The menu isn't among the cell's actions: to offer its commands there too, set the cell's `accessibilityCustomActions` when the data source makes it, and they come before the range actions. The action names and the size are English unless the app adds a `SwiftGridView` strings table (`SwiftGridView.strings`, with a `SwiftGridView.stringsdict` for plural forms) to its own bundle. Its keys, with their English:

| Key | English |
|---|---|
| `SwiftGridView.ExtendSelectionUp` | Extend Selection Up |
| `SwiftGridView.ExtendSelectionDown` | Extend Selection Down |
| `SwiftGridView.ExtendSelectionLeft` | Extend Selection Left |
| `SwiftGridView.ExtendSelectionRight` | Extend Selection Right |
| `SwiftGridView.OneCellSelected` | 1 cell selected |
| `SwiftGridView.Rows` | `%d rows`, a count: give its plural forms in the `.stringsdict` |
| `SwiftGridView.Columns` | `%d columns`, a count |
| `SwiftGridView.Cells` | `%d cells`, a count |
| `SwiftGridView.RangeSelected` | `%1$@ by %2$@ selected, %3$@`: the rows, columns and cells counts |

- ``SwiftGridSelectionMode``
- ``SwiftGridSelectionRange``
- ``SwiftGridView/SwiftGridView/selectionMode``
- ``SwiftGridView/SwiftGridView/selectedRange``
- ``SwiftGridViewDelegate/dataGridView(_:didChangeSelectedRange:)``
- ``SwiftGridViewDelegate/dataGridView(_:didFinishSelectingRange:)``
- ``SwiftGridView/SwiftGridView/isSelectingRange``
- ``SwiftGridView/SwiftGridView/rectForSelectedRange()``
- ``SwiftGridView/SwiftGridView/selectedRangeStyle``
- ``SwiftGridSelectionStyle``
- ``SwiftGridCell/isInSelectedRange``
- ``SwiftGridReusableView/isInSelectedRange``
- ``SwiftGridView/SwiftGridView/selectsColumnsFromHeaders``
- ``SwiftGridView/SwiftGridView/selectsRowsFromFrozenColumns``
- ``SwiftGridView/SwiftGridView/rangeForColumns(_:)``
- ``SwiftGridView/SwiftGridView/rangeForRows(from:through:)``
- ``SwiftGridView/SwiftGridView/numberOfCells(in:)``
- ``SwiftGridView/SwiftGridView/indexPaths(in:)``
- ``SwiftGridView/SwiftGridView/rows(of:inSection:)``

### Cells and Reusable Views

- ``SwiftGridCell``
- ``SwiftGridReusableView``
- ``SwiftGridReusableViewDelegate``

### Element Kinds

- ``SwiftGridElementKindHeader``
- ``SwiftGridElementKindGroupedHeader``
- ``SwiftGridElementKindSectionHeader``
- ``SwiftGridElementKindFooter``
- ``SwiftGridElementKindSectionFooter``
