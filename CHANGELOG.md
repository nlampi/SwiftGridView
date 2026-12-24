# Change Log
All notable changes to this project will be documented in this file.

--- 
## [Unreleased]

### Added
- Ranges can span sections. A `SwiftGridSelectionRange`'s anchor and end may be in different sections: the range covers, in its columns, every row from its top corner's to its bottom corner's, section by section, leaving out the section headers and footers between, where its border stays open. Handles, pointer drags and shift-clicks reach any section, auto-scroll runs over the whole grid, and VoiceOver's Extend Selection Up and Down step into the next section with rows. `sections` and `isSingleCell` join the range, and `topLeft`, `bottomRight` and `contains(_:)` work across sections. The grid counts what needs each section's rows: `numberOfCells(in:)`, `indexPaths(in:)` and `rows(of:inSection:)`. See [ADR 0008](docs/adr/0008-ranges-across-sections-and-headers.md).
- In range mode a tap on a column header selects its whole column, through every section, and on a grouped header its columns; with a pointer a shift-click stretches the range to them. On by default with `selectsColumnsFromHeaders`. `selectsRowsFromFrozenColumns`, off by default, makes a tap on a frozen cell select its whole row, and a drag or shift-click from it select whole rows. `rangeForColumns(_:)` and `rangeForRows(from:through:)` build those ranges in code.
- `SwiftGridReusableView.isInSelectedRange` tells a grid header or grouped header that the range covers all of its columns, for the app to style it. In range mode grid headers read to VoiceOver as one element, as cells do, and as selected when their columns are.

### Changed
- In range mode, a tap on a grid header or grouped header now selects its columns, still reporting the tap to the delegate. Set `selectsColumnsFromHeaders` to `false` to keep the 1.5.0 behaviour.

### Deprecated
- `SwiftGridSelectionRange`'s `section`, `rows`, `count` and `indexPaths` describe a range within one section. Use `sections` and the grid's `rows(of:inSection:)`, `numberOfCells(in:)` and `indexPaths(in:)`, which handle ranges across sections.

### Documentation
- VoiceOver doesn't list a cell's context menu among its actions. The context menu and range selection docs now show how to offer the menu's commands as `accessibilityCustomActions` too, and the UIKit example offers Copy that way.

## [1.5.0](https://github.com/nlampi/SwiftGridView/releases/tag/1.5.0) (2026-12-19)
Range selection ([#22](https://github.com/nlampi/SwiftGridView/issues/22)): in the new `.range` selection mode users select a rectangle of cells by tap, handles, pointer or VoiceOver, with a style, finish callback and whole-range menu preview for apps to build on. Backwards compatible: every new delegate method has a default and `selectionMode` stays `.cells` until an app changes it. A `SwiftGridCell` subclass that overrides `apply(_:)` must call `super` for a range to show on it.

### Added
- `selectionMode`, `.cells` by default. In `.range` mode a tap selects a cell and shows a handle at its top-left and bottom-right corners; dragging a handle stretches the selection into a rectangular range of cells within the section, scrolling near the grid's edges ([#22](https://github.com/nlampi/SwiftGridView/issues/22)). With a pointer on iPad, a click and drag selects a range and a shift-click stretches it. The range, a `SwiftGridSelectionRange` of an anchor and an end cell, is the selection: `selectedRange` reports it and can set it, and the delegate method `dataGridView(_:didChangeSelectedRange:)` hears every change. Each cell in the range draws its share above its content in the grid's tint, a border on the range's outer edges, so the range is clipped correctly by frozen rows and columns and pinned headers and footers; a `SwiftGridCell` subclass that overrides `apply(_:)` must call `super` for it to show. `isInSelectedRange` tells a cell it is in the range, and VoiceOver reads such cells as selected. A range's corners carry their section, ready for ranges across sections later. Moving a row with `isReorderingRows` clears a range over any of the rows it shifts.
- `selectedRangeStyle`, a `SwiftGridSelectionStyle`, sets the range's fill color, border color and width, and the handles' color, ring color and size. Colors left nil follow the grid's `tintColor`, as by default.
- The delegate method `dataGridView(_:didFinishSelectingRange:)`, called once the user has finished selecting a range: on a tap, or on letting go of a handle or a pointer drag. Not called when the app sets the range. `rectForSelectedRange()` gives where the range shows, to anchor an edit menu or popover on it then. `isSelectingRange` is true while the user holds a handle or drags with a pointer, so an app with live data can hold off a `reloadData()`, which would cut the drag short, until they let go.
- A context menu on a cell in a selected range of several cells lifts the whole visible range in its preview, rather than the one cell.
- VoiceOver can select ranges. In range mode each cell reads as one element, joining what its contents read, so VoiceOver says when it is in the range. This changes how cells read when switching to `.range`: a button, switch or other control inside a cell can't be reached on its own with VoiceOver. A cell that sets `isAccessibilityElement` itself keeps its own choice, so a cell with controls can set it to `false` to keep them reachable, giving up the range actions on it. Cells in the range offer Extend Selection Up, Down, Left and Right, which move the range's end a cell as Shift and an arrow key would in a spreadsheet: the end is scrolled into view, VoiceOver moves to it and says the range's size, and the delegate hears the change and that the user finished, so an app that shows a menu when a selection finishes should skip it while VoiceOver runs. A tap announces the size too. The action names and the size are English unless the app translates them in a `SwiftGridView` strings table, with a `.stringsdict` for plurals; the keys are `SwiftGridView.ExtendSelectionUp`, `…Down`, `…Left`, `…Right`, `SwiftGridView.OneCellSelected`, `SwiftGridView.Rows`, `SwiftGridView.Columns`, `SwiftGridView.Cells` and `SwiftGridView.RangeSelected`.

## [1.4.0](https://github.com/nlampi/SwiftGridView/releases/tag/1.4.0) (2026-12-19)
Context menus for cells, headers and footers, rows the user can drag to a new place ([#68](https://github.com/nlampi/SwiftGridView/issues/68)), headers and footers that span every column, and a fix for section headers drawing over the grid header. Backwards compatible, with one exception: a `switch` over `SwiftGridSpan` with no `default` needs a case for `.allColumns`. Every new delegate and data source method has a default, and both new behaviours are off until asked for: context menus appear only for configurations the delegate returns, and rows move only with `isReorderingRows` on.

### Added
- `isReorderingRows`, default false. While it is on, a touch and hold on a row lifts it, frozen columns included, and dragging moves it within its section, the other rows sliding aside and the grid scrolling near its top and bottom edges ([#68](https://github.com/nlampi/SwiftGridView/issues/68)). The data source methods `dataGridView(_:canMoveRowAt:)`, default false, and `dataGridView(_:moveRowAt:to:)` say which rows move and move them in the model; the delegate methods `dataGridView(_:targetIndexPathForMoveFromRowAt:toProposedIndexPath:)`, `dataGridView(_:didBeginMovingRowAt:)` and `dataGridView(_:didEndMovingRowAt:to:)` can redirect a drop and follow the move. Frozen rows stay put, selection follows the moved rows, and touch and hold moves rows rather than showing context menus while it is on. Index paths carry their section, ready for moves between sections later.
- `SwiftGridSpan.allColumns`: a single header or footer across every column, as wide as the grid's content, that scrolls sideways with the rows, where `.fullWidth` stays put across the visible width. Like `.fullWidth`, the data source is asked for it, and reports it, at column 0; it still pins vertically when sticky, and it scrolls under a side inset as the cells do, so its `contentInsets` are zero. A `switch` over `SwiftGridSpan` with no `default` needs a case for it.
- The delegate methods `dataGridView(_:contextMenuConfigurationForCellAt:point:)` and `dataGridView(_:contextMenuConfigurationForSupplementaryViewOfKind:at:point:)`, both defaulting to `nil`. Return a `UIContextMenuConfiguration` to show a menu when the user touches and holds, or right-clicks, a cell or any header or footer, sticky and full width ones included. The menu leaves the selection as it is, which the double tap and `UIMenuController` workaround from [#41](https://github.com/nlampi/SwiftGridView/issues/41) could not, and its preview lifts just that cell or view. The point comes in the grid's content coordinates, as for `indexPathForItem(at:)`. A long press gesture recognizer of your own on the grid takes the touch first.

### Fixed
- A sticky section header pushed up by the next section now goes under the grid header in every column. A full width one drew over grid header columns 2 and up. Elements are now layered by kind, top first: the grid header, its grouped headers and the grid footer; section headers; section footers; cells in frozen columns; every other cell. Section headers and footers therefore always draw over cells in frozen columns.

## [1.3.0](https://github.com/nlampi/SwiftGridView/releases/tag/1.3.0) (2026-12-18)
Sizing to content, unpinned grid headers and footers, and full width headers and footers ([#66](https://github.com/nlampi/SwiftGridView/issues/66), [#67](https://github.com/nlampi/SwiftGridView/issues/67), [#64](https://github.com/nlampi/SwiftGridView/issues/64)), and a grid that respects its content inset. Backwards compatible: existing code builds unchanged. A grid with a content inset, such as one under a navigation bar or edge to edge in landscape, now keeps its pinned elements inside it, and `scrollToCellAtIndexPath` puts cells where its scroll position asks.

### Added
- `sizesToFitContentHeight`, default false, makes the grid report the height of its content as its `intrinsicContentSize` and from `sizeThatFits(_:)`, updating it as rows are added or removed and as the zoom changes. Under Auto Layout, or in SwiftUI through `SwiftGrid`, the grid then shows every row and scrolls horizontally only ([#66](https://github.com/nlampi/SwiftGridView/issues/66)). Every row's cells are created, so it suits grids of modest size.
- `stickyGridHeader` and `stickyGridFooter`, both default true, matching `stickySectionHeaders`. Set to false, the grid header (grouped headers included) scrolls off with the content, and the grid footer sits after the last section rather than pinned to the bottom ([#64](https://github.com/nlampi/SwiftGridView/issues/64)). Sticky section headers and frozen rows pin to the top in place of a header that scrolls away, and `scrollToCellAtIndexPath(_:atScrollPosition:animated:)` leaves no gap for it.
- `SwiftGridSpan` and the data source methods `dataGridView(_:spanOfHeaderInSection:)`, `dataGridView(_:spanOfFooterInSection:)` and `spanOfGridFooterInDataGridView(_:)`, all defaulting to `.perColumn`. Return `.fullWidth` to show a single view across the visible width in place of one per column, for a long section title or an image in the grid footer ([#67](https://github.com/nlampi/SwiftGridView/issues/67), [#64](https://github.com/nlampi/SwiftGridView/issues/64)). The view is requested and reported at column 0, stays put while the grid scrolls sideways, and still pins as before. Row selection selects it alone.
- `SwiftGridReusableView.contentInsets`, read-only: for a full width header or footer, the part of the view under a side inset. `contentView` is inset by it automatically; a view that lays out its own subviews, such as one built in a nib, reads it in `apply(_:)` to keep its content clear.

### Fixed
- Pinned elements ignored the collection view's `adjustedContentInset`, so a grid running under a navigation bar or toolbar, or edge to edge on a phone in landscape, slid them under the inset: the sticky grid header and sticky section headers under the top, frozen rows likewise, frozen columns under the notch, and the sticky grid footer under the home indicator. They now pin to the area the inset leaves clear. Full width headers and footers cover what the rows cover, under the side insets too, with their `contentView` inset to keep clear of them; `SwiftGridReusableView.contentInsets` gives the same insets to views that lay out their own subviews, such as those built in a nib. With no inset nothing moves.
- `scrollToCellAtIndexPath(_:atScrollPosition:animated:)` ignored the content inset, leaving the cell under a top bar or beside the left inset, and its limit at the end of the content ignored the bottom inset. It now lands the cell inside the inset and keeps the scroll position within the content, inset included, sideways as well as vertically.
- `scrollToCellAtIndexPath(_:atScrollPosition:animated:)` with `.bottom` or `.right` scrolled the cell just out of view, past the start of the visible area, and the centred positions left it half off the top or left edge. The cell now lands at the top, bottom, left or right of the area the pinned headers, frozen rows and columns, sticky grid footer and content inset leave free, or centred in it; a cell taller than that area keeps the alignment and runs past the other edge, as in `UICollectionView`. With `stickySectionHeaders` off, the section header is no longer counted as pinned, so `.top` no longer leaves a gap of its height above the cell. Scrolling to a frozen column leaves the horizontal offset where it is, and to a frozen row already pinned on screen, the vertical offset; a frozen row whose section is off screen scrolls to the top of that section.
- `reloadData` ignored the content inset when it pulled the scroll position back after the content shrank. It scrolled content shorter than the view up under a top inset, such as a navigation bar, and moved content at its end by the bottom inset.
- `reloadData(false)` kept the content height it had before the reload, so rows or sections added or removed while keeping the zoom left the grid too long or cut it short.
- `selectRowAtIndexPath(_:animated:)` and `deselectRowAtIndexPath(_:animated:)` crashed on a grid with no columns. They now do nothing.

## [1.2.0](https://github.com/nlampi/SwiftGridView/releases/tag/1.2.0) (2026-12-18)
Reliable hit-testing and geometry ([#41](https://github.com/nlampi/SwiftGridView/issues/41)). Backwards compatible.

### Added
- `indexPathForSupplementaryView(at:)` returns the element kind and indexPath of the header or footer at a point, sticky ones included.
- `rectForCell(at:)` and `rectForRow(at:)` return the frame of a cell or a whole row whether or not it is visible, with frozen rows and columns where they are currently pinned.

### Fixed
- `indexPathForItem(at:)` returns nil after scrolling ([#41](https://github.com/nlampi/SwiftGridView/issues/41)). The layout looked for rows starting at the scroll position rather than at the area it was asked about, so anything above the visible rows went missing. The grid now works out the answer from its own layout, so any point in the content can be looked up, visible or not.
- `indexPathForItem(at:)` returns nil where a header or footer covers the point, rather than the cell underneath it, and finds frozen rows and columns where they are pinned.
- Frozen rows of differing heights stop at the end of their section. The stopping point was worked out from the height of each frozen row in turn, so rows taller or shorter than the others overlapped or left a gap.
- Grouped headers span exactly the column headers beneath them at every zoom. Their width was totalled and rounded separately from the columns', leaving a point-wide gap before the next header at some zoom levels, and a grouping that starts in a frozen column used unzoomed widths for its edges.
- An area to the left of the visible columns could be reported empty when frozen columns are pinned, because a pinned column beyond it ended the search along a row early.

### Changed
- Positions come from cached running totals of column widths and row heights instead of being summed on each lookup, so laying out a row no longer gets slower the further down its section it is. Sections outside the area being laid out are skipped entirely.

## [1.1.0](https://github.com/nlampi/SwiftGridView/releases/tag/1.1.0) (2026-09-09)
Pinch to zoom overhaul ([#34](https://github.com/nlampi/SwiftGridView/issues/34)). Backwards compatible: zoom still scales column widths only unless `zoomAxis` is changed.

### Added
- `zoomAxis` (`SwiftGridZoomAxis`) selects what a zoom scales: column widths (`.horizontal`, the default, matching 1.0.0 behavior), row heights (`.vertical`), or both together (`.both`) for spreadsheet style zooming. The axis also exposes `scalesHorizontally` and `scalesVertically`.
- `zoomScale` is now readable and settable on `SwiftGridView`, so a zoom level can be restored or driven programmatically.
- `minimumZoomScale` and `maximumZoomScale` replace the hard-coded 0.35 and 5.0 limits.
- `zoomSpeed` dampens how quickly a pinch changes the zoom.
- `zoomStops` snaps the zoom to discrete scales while pinching, avoiding a continuously relayed out grid.
- `invalidateLayout()` recalculates sizing from the delegate without reloading data from the dataSource.
- `allowsSelectionDuringZoom`, default false, stops a touch selecting a cell or supplementary view while a pinch is in flight. A pinch is easy to land a stray third finger in, which would otherwise select whatever it came down on. Selection made before the pinch, and programmatic selection, are unaffected.
- `SwiftGrid` gains an `update` closure, run on every SwiftUI update after any reload, so grid properties can be driven from SwiftUI state. `configure` still runs once at creation, and a lone trailing closure still means `configure`.
- `SwiftGridViewDelegate` gains `dataGridViewWillBeginZooming(_:)`, `dataGridView(_:didChangeZoomScale:)` and `dataGridView(_:didEndZoomingAtScale:)`, all with default implementations. Use `didChangeZoomScale` to scale cell content, which the grid does not scale itself.

### Fixed
- Zoom is cumulative across gestures. `UIPinchGestureRecognizer.scale` is relative to the start of each gesture, so every new pinch previously snapped the grid back to 1.0.
- Pinching beyond the zoom limits clamps to them instead of being ignored, which made the grid appear to stop responding.
- Zooming keeps the content under the pinch anchored, rather than growing from the origin.
- The pinch handler now follows the gesture's state, so a zoom is no longer applied from a stale `.possible` or `.ended` recognizer.
- A pinch no longer sticks at the zoom limits or on a `zoomStops` entry. Movement behind a step that clamping or snapping rejected was discarded, so a slow pinch could never accumulate enough to leave a stop, while a fast one occasionally cleared it in a single event.
- A pinch carrying more than two touches keeps zooming. Resting a third finger mid-pinch used to stop it dead.
- `reloadData()` reports the zoom reset it performs through `dataGridView(_:didChangeZoomScale:)`, so a host scaling its own cell content is no longer left out of sync with the grid.

### Changed
- Pinch to zoom is no longer documented as experimental.

## [1.0.0](https://github.com/nlampi/SwiftGridView/releases/tag/1.0.0) (2026-08-12)
Major modernization release. **Breaking changes** — see the migration notes below.

### Breaking
- **Pure-Swift API**: the `SwiftGridViewDataSource` and `SwiftGridViewDelegate` protocols are no longer `@objc`. Formerly-`optional` methods now have default implementations: feature toggles (frozen rows/columns, column groupings, header/footer heights) default to "off", and view-providing methods (`gridHeaderViewForColumn`, `sectionHeaderCellAtIndexPath`, etc.) `fatalError` if the corresponding feature is enabled without implementing them. Objective-C consumers are no longer supported.
- **`dataSource`/`delegate` can no longer be Interface Builder outlets**: as a consequence of the pure-Swift protocols, assign them in code (`grid.dataSource = self`). A leftover storyboard/XIB outlet connection raises `NSUnknownKeyException` at load.
- **iOS 15+ / Swift 6**: minimum deployment target raised from iOS 12 to iOS 15; the package builds in Swift 6 language mode with the public API `@MainActor`-isolated.
- **SPM only**: CocoaPods support removed (podspec deleted). Install via Swift Package Manager.
- `SwiftGridElementKindSectionHeader`/`SectionFooter` are now literal constants matching `UICollectionView.elementKindSectionHeader`/`Footer` (same values as before).

### Added
- **SwiftUI support**: new `SwiftGrid` view (a `UIViewRepresentable` wrapping `SwiftGridView`) ships in the library.
- Swift Testing test suite running headless on the iOS Simulator.
- GitHub Actions CI: build & test, strict swift-format lint, DocC deployment to GitHub Pages, and tag-triggered releases.

### Changed
- Documentation is now generated with DocC instead of jazzy. Existing documentation URLs (`/Classes/*.html` etc.) are replaced by DocC paths (`/documentation/swiftgridview/...`) without redirects.
- Examples reduced to two (UIKit `SwiftGridExample` and `SwiftUIDemo`), both consuming the package via local SPM path reference.

## [0.7.8](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.8) (2025-02-13)
Fixed broken documentation.

## [0.7.7](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.7) (2025-02-13)
Updated methods to allow retrieval of selected indexPaths for cells and supplementary views.

## [0.7.6](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.6) (2022-03-02)
Fixed minor deprecation warning. Updated deployment target to 12.0.

## [0.7.5](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.5) (2021-02-13)
Fixed issue where sticky rows are not offset correctly when scrolling and section headers are not sticky. Issue #61

## [0.7.4](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.4) (2021-02-05)
Updated functionality and demos for ObjC usage.
Included pull request #57

## [0.7.3](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.3) (2020-04-10)
Added Demo project using SwiftUI

## [0.7.2](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.2) (2020-04-07)
Added SPM compatibility

## [0.7.1](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.1) (2019-06-02)
Updated build to Swift 5.0. Separated Height gathering from size to prevent odd width requests.

## [0.7.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.7.0) (2019-03-17)
Updated build to Swift 4.2. Added sorting demo to Pretty Example.

## [0.6.7](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.7) (2018-10-28)
Exposed get for internal collectionview. Cleaned up Pretty Example.

## [0.6.6](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.6) (2018-10-13)
Added ability to get gesture locations for internal collectionView. (Issue #41) Renamed Source folder. 

## [0.6.5](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.5) (2018-08-29)
Fixed an issue when scrolling to frozen columns. (Issue #39)

## [0.6.4](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.4) (2018-07-01)
Fixed a memory leak. (Issue #37)

## [0.6.3](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.3) (2018-05-27)
Fixed issues when scrolling to rows in sections with frozen rows as well as scrolling to rows that would push the content area outside of the expected view frame. (Issue #35)

## [0.6.2](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.2) (2018-02-19)
Built using cocoapods 1.4.0. Slight update to documentation/example.

## [0.6.1](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.1) (2017-10-22)
Added methods and properties around getting cells and index paths for visible cells.

## [0.6.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.6.0) (2017-10-01)
Updated to use Swift 4 settings.

## [0.5.2](https://github.com/nlampi/SwiftGridView/releases/tag/0.5.2) (2017-09-18)
Fixed issues with scrolling to cells. All cell based scrolling will position correctly now (Issue #27)

## [0.5.1](https://github.com/nlampi/SwiftGridView/releases/tag/0.5.1) (2017-08-24)
Fixed problem where row heights were not properly used when calculating row position. (Issue #24) 

## [0.5.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.5.0) (2017-06-17)
Added the ability to use NIBs for cells and reusable views (Issue #17). Improved the ability to use IB. Separated classes to improve readability. Note: Swift cell registration methods have been renamed to be cleaner.

## [0.4.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.4.0) (2017-05-13)
Updated the project structure to be cleaner and allow for further optimization.

## [0.3.6](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.6) (2017-05-07)
Fixed some logic issues with frozen rows.

## [0.3.5](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.5) (2017-05-07)
Added the ability freeze rows. Requested in issue #13

## [0.3.4](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.4) (2017-03-25)
Added some missing common functionality reported in issue #10

## [0.3.3](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.3) (2017-02-22)
Fixed grouped header height issue reported in issue #8

## [0.3.2](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.2) (2017-02-20)
Fixed a reference issue reported in issue-6

## [0.3.1](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.1) (2017-01-28)
Added grouped headers. Fixed minor issues with section footers and example project paths.

## [0.3.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.3.0) (2016-12-05)
Updated to Swift 3.0

## [0.2.1](https://github.com/nlampi/SwiftGridView/releases/tag/0.2.1) (2016-04-02)
Added in some documentation/commenting.

## [0.2.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.2.0) (2016-03-25)
Small update to address Swift 3 compatibility and some naming issues.

## [0.1.0](https://github.com/nlampi/SwiftGridView/releases/tag/0.1.0) (2016-02-27)
Initial Release.
 

