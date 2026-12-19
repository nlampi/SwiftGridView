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
