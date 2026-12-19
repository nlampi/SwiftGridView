# Grid Anatomy

Learn the pieces that make up a grid and the vocabulary the API uses.

## Overview

A grid is a two-dimensional surface of sections, rows, and columns. The word "header" in particular means three distinct things in this API, so it is worth getting the terms straight before you start.

### Cells and reusable views

There are two kinds of content in a grid, and they map to two base classes:

- A **cell** is the data-bearing content at a single row and column position. Subclass ``SwiftGridCell`` for row content.
- A **reusable view** is a supplementary view used for headers and footers of every kind. Subclass ``SwiftGridReusableView`` for those.

Both are dequeued and reused exactly as in `UICollectionView`. Register your classes or nibs up front, then dequeue them in the corresponding datasource methods.

### The three kinds of header

These are separate concepts — do not conflate them:

- A **grid header** (and **grid footer**) spans the top (or bottom) of the entire grid, organized per column. By default it stays pinned to the top (or bottom) of the visible area while the grid scrolls; set ``SwiftGridView/SwiftGridView/stickyGridHeader`` or ``SwiftGridView/SwiftGridView/stickyGridFooter`` to false to have it scroll with the content instead. Provided by ``SwiftGridViewDataSource/dataGridView(_:gridHeaderViewForColumn:)``.
- A **section header** (and **section footer**) belongs to a single section and can stick while that section scrolls. Provided by ``SwiftGridViewDataSource/dataGridView(_:sectionHeaderCellAtIndexPath:)``.
- A section header, section footer or grid footer can instead **span** the full width: a single view, provided at column 0, covering what the rows around it cover and staying put while the grid scrolls sideways. Where the grid runs under a side inset, such as edge to edge on a phone in landscape, the view reaches under it like the rows do, and its ``SwiftGridReusableView/contentView`` is inset to keep clear of it; views that lay out their own subviews, such as those built in a nib, read ``SwiftGridReusableView/contentInsets``. Return ``SwiftGridSpan/fullWidth`` from ``SwiftGridViewDataSource/dataGridView(_:spanOfHeaderInSection:)``, ``SwiftGridViewDataSource/dataGridView(_:spanOfFooterInSection:)`` or ``SwiftGridViewDataSource/spanOfGridFooterInDataGridView(_:)``. Return ``SwiftGridSpan/allColumns`` instead for a single view across every column that scrolls sideways with them, as wide as the grid's content.
- A **grouped header** spans a contiguous group of columns, sitting above the per-column grid header. Provided by ``SwiftGridViewDataSource/dataGridView(_:groupedHeaderViewFor:at:)`` when you return column groupings.

Each header and footer is displayed only when the delegate returns a height greater than zero for it.

### Frozen rows and columns

A **frozen column** stays pinned to the leading edge while the rest of the grid scrolls horizontally; a **frozen row** stays pinned to the top of its section while the grid scrolls vertically. Frozen columns start from the left and frozen rows start from the top of each section. Return counts from ``SwiftGridViewDataSource/numberOfFrozenColumnsInDataGridView(_:)`` and ``SwiftGridViewDataSource/dataGridView(_:numberOfFrozenRowsInSection:)``.

### Column groupings

A **column grouping** declares that a contiguous range of columns belongs together, enabling a grouped header to span them. Return an array of `[first, last]` column-index pairs from ``SwiftGridViewDataSource/columnGroupingsForDataGridView(_:)``. Columns cannot belong to more than one grouping. For example, `[[1, 4], [5, 8]]` creates two groups.

### Index paths

Grid positions use an extended `IndexPath`. Build one with `IndexPath(forSGRow:atColumn:inSection:)` and read its components with `sgRow`, `sgColumn`, and `sgSection` rather than the raw `item`/`section`, which are used internally for the backing `UICollectionView`.

## Topics

### Related Types

- ``SwiftGridCell``
- ``SwiftGridReusableView``
- ``SwiftGridViewDataSource``
- ``SwiftGridViewDelegate``
