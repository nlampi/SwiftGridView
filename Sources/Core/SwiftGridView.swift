// SwiftGridView.swift
// Copyright (c) 2016 - Present Nathan Lampi (http://nathanlampi.com/)
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import Foundation
import UIKit

/// String identifier for Header elements
public let SwiftGridElementKindHeader: String = "SwiftGridElementKindHeader"
/// String identifier for Grouped Header elements
public let SwiftGridElementKindGroupedHeader: String = "SwiftGridElementKindGroupedHeader"
/// String identifier for Section Header elements (matches `UICollectionView.elementKindSectionHeader`)
public let SwiftGridElementKindSectionHeader: String = "UICollectionElementKindSectionHeader"
/// String identifier for Footer elements
public let SwiftGridElementKindFooter: String = "SwiftGridElementKindFooter"
/// String identifier for Section Footer elements (matches `UICollectionView.elementKindSectionFooter`)
public let SwiftGridElementKindSectionFooter: String = "UICollectionElementKindSectionFooter"
/// The handles at the corners of the selected range, which the grid supplies
/// itself.
let SwiftGridElementKindRangeHandle: String = "SwiftGridElementKindRangeHandle"

// MARK: - SwiftGridView Class

/**
 `SwiftGridView` is the primary view class, utilizing a UICollectionView and a custom layout handler.
 */
open class SwiftGridView: UIView, UICollectionViewDataSource, UICollectionViewDelegate, SwiftGridLayoutDelegate, SwiftGridReusableViewDelegate,
    UIContextMenuInteractionDelegate
{

    // MARK: - Init

    public required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)

        initDefaults()
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)

        initDefaults()
    }

    fileprivate func initDefaults() {
        sgCollectionViewLayout = SwiftGridLayout()

        // FIXME: Use constraints!?
        collectionView = UICollectionView(frame: bounds, collectionViewLayout: sgCollectionViewLayout)
        collectionView.dataSource = self  // TODO: Separate DataSource/Delegate?
        collectionView.delegate = self
        collectionView.backgroundColor = backgroundColor
        collectionView.allowsMultipleSelection = true
        // One interaction for cells, headers and footers, which the collection
        // view's own context menus don't reach.
        collectionView.addInteraction(UIContextMenuInteraction(delegate: self))
        collectionView.addGestureRecognizer(sgRowMoveRecognizer)
        collectionView.addGestureRecognizer(sgRangeHandleRecognizer)
        collectionView.addGestureRecognizer(sgRangePointerRecognizer)
        collectionView.register(
            SwiftGridRangeHandleView.self, forSupplementaryViewOfKind: SwiftGridElementKindRangeHandle,
            withReuseIdentifier: SwiftGridRangeHandleView.reuseIdentifier)

        // Zooms and invalidations rebuild the size in the layout, which reports
        // each rebuild. reloadData() reports its own once the reload is done.
        sgCollectionViewLayout.contentSizeMayHaveChanged = { [weak self] in
            self?.contentHeightMayHaveChanged()
        }

        addSubview(collectionView)
    }

    // MARK: - Private Properties

    fileprivate var sgCollectionViewLayout: SwiftGridLayout!
    fileprivate lazy var sgPinchGestureRecognizer: UIPinchGestureRecognizer = UIPinchGestureRecognizer.init(
        target: self, action: #selector(SwiftGridView.handlePinchGesture(_:)))
    fileprivate lazy var sgTwoTapGestureRecognizer: UITapGestureRecognizer = UITapGestureRecognizer.init(
        target: self, action: #selector(SwiftGridView.handleTwoFingerTapGesture(_:)))

    /// Zoom scale when the current pinch began. `UIPinchGestureRecognizer.scale`
    /// is relative to that moment, so the zoom is derived from the two together
    /// rather than accumulated one event at a time: clamping or snapping a step
    /// must not throw away the finger movement that produced it.
    /// Whether a pinch is in flight, which suppresses selection unless the grid
    /// is configured to allow it.
    fileprivate var sgIsZooming: Bool = false

    fileprivate var sgZoomScaleAtGestureStart: CGFloat = 1.0
    /// `recognizer.scale` when that baseline was taken. The gesture is measured
    /// relative to this, so the baseline can be retaken mid pinch.
    fileprivate var sgGestureScaleAtBaseline: CGFloat = 1.0
    /// Zoom scale this class last applied from a pinch. A difference from the
    /// current zoom means something else moved it.
    fileprivate var sgZoomScaleLastAppliedByPinch: CGFloat = 1.0

    fileprivate var _sgSectionCount: Int = 0

    /// What the current context menu is for, in collection view terms, so its
    /// preview can lift that view.
    fileprivate var sgContextMenuTarget: (category: UICollectionView.ElementCategory, kind: String?, indexPath: IndexPath)?
    /// Where the selected range showed when the menu opened, if the menu is for
    /// it. Kept for the menu's life: an action such as clearing the range runs
    /// before the menu goes, and the preview must land where it was lifted.
    fileprivate var sgContextMenuRangeRect: CGRect?
    /// Lifts a row while `isReorderingRows` is on. Other ways to start a move,
    /// such as a drag handle, can feed the same row move session.
    fileprivate(set) lazy var sgRowMoveRecognizer: UILongPressGestureRecognizer = {
        let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(SwiftGridView.handleRowMoveGesture(_:)))
        recognizer.minimumPressDuration = 0.25
        recognizer.isEnabled = false

        return recognizer
    }()
    fileprivate(set) var sgRowMoveSession: SwiftGridRowMoveSession?

    /// Decides when the range recognizers begin, apart from the grid, whose
    /// own `gestureRecognizerShouldBegin(_:)` is UIView's.
    fileprivate lazy var sgRangeGestureDelegate = SwiftGridRangeGestureDelegate(grid: self)
    /// Drags a handle of the selected range with a finger or pencil. It begins
    /// on touch down near a handle, before the scroll view's pan can.
    fileprivate(set) lazy var sgRangeHandleRecognizer: UILongPressGestureRecognizer = {
        let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(SwiftGridView.handleRangeGesture(_:)))
        recognizer.minimumPressDuration = 0
        recognizer.allowableMovement = .greatestFiniteMagnitude
        recognizer.allowedTouchTypes = [UITouch.TouchType.direct.rawValue as NSNumber, UITouch.TouchType.pencil.rawValue as NSNumber]
        recognizer.delegate = sgRangeGestureDelegate
        recognizer.isEnabled = false

        return recognizer
    }()
    /// Selects, stretches and shift-clicks a range with a pointer on iPad.
    fileprivate(set) lazy var sgRangePointerRecognizer: UILongPressGestureRecognizer = {
        let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(SwiftGridView.handleRangeGesture(_:)))
        recognizer.minimumPressDuration = 0
        recognizer.allowableMovement = .greatestFiniteMagnitude
        recognizer.allowedTouchTypes = [UITouch.TouchType.indirectPointer.rawValue as NSNumber]
        recognizer.delegate = sgRangeGestureDelegate
        recognizer.isEnabled = false

        return recognizer
    }()
    fileprivate(set) var sgRangeDragSession: SwiftGridRangeDragSession?
    /// Where, in content coordinates, the touch came down that a range
    /// recognizer was allowed to begin for. The recognizer reports that it
    /// began a moment later, when the touch may have moved off the handle.
    fileprivate var sgRangeGestureStart: CGPoint?
    fileprivate var sgSectionCount: Int {
        get {
            if (_sgSectionCount == 0) {
                _sgSectionCount = dataSource!.numberOfSectionsInDataGridView(self)
            }

            return _sgSectionCount
        }
    }

    fileprivate var _sgColumnCount: Int = 0
    fileprivate var sgColumnCount: Int {
        get {
            if (_sgColumnCount == 0) {
                _sgColumnCount = dataSource!.numberOfColumnsInDataGridView(self)
            }

            return _sgColumnCount
        }
    }

    fileprivate var _sgColumnWidth: CGFloat = 0
    fileprivate var sgColumnWidth: CGFloat {
        get {
            if (_sgColumnWidth == 0) {

                for columnIndex in 0..<sgColumnCount {
                    _sgColumnWidth += delegate!.dataGridView(self, widthOfColumnAtIndex: columnIndex)
                }
            }

            return _sgColumnWidth
        }
    }

    fileprivate var _groupedColumns: [[Int]]?
    fileprivate var groupedColumns: [[Int]] {
        get {
            if _groupedColumns == nil {
                if let groupedColumns = dataSource?.columnGroupingsForDataGridView(self) {
                    _groupedColumns = groupedColumns
                } else {
                    _groupedColumns = [[Int]]()
                }
            }

            return _groupedColumns!
        }
    }

    // Cache selected items.
    fileprivate var selectedHeaders: NSMutableDictionary = NSMutableDictionary()
    fileprivate var selectedGroupedHeaders: NSMutableDictionary = NSMutableDictionary()
    fileprivate var selectedSectionHeaders: NSMutableDictionary = NSMutableDictionary()
    fileprivate var selectedSectionFooters: NSMutableDictionary = NSMutableDictionary()
    fileprivate var selectedFooters: NSMutableDictionary = NSMutableDictionary()

    // MARK: - Public Properties

    /**
     Internal Collectionview. Open to allow for custom interaction, modify at own risk.
     */
    open internal(set) var collectionView: UICollectionView!

    /// Required dataSource  link of type `SwiftGridViewDataSource`
    open weak var dataSource: SwiftGridViewDataSource?
    /// Required delegate link of type `SwiftGridViewDelegate`
    open weak var delegate: SwiftGridViewDelegate?

    /// Enable or disable selection for the entire gridview.
    open var allowsSelection: Bool {
        set(allowsSelection) {
            collectionView.allowsSelection = allowsSelection
        }
        get {
            return collectionView.allowsSelection
        }
    }

    /// When enabled, multiple cells can be selected. If row selection is enabled, then multiple rows can be selected.
    open var allowsMultipleSelection: Bool = false

    /**
     Whether cells and supplementary views can be selected while a pinch is in
     flight. Defaults to false: a pinch is easy to land a third finger in, and
     that stray touch would otherwise select whatever it came down on.

     Selection made before the pinch began is left alone, and programmatic
     selection is unaffected.
     */
    open var allowsSelectionDuringZoom: Bool = false

    /// If row selection is enabled, then entire rows will be selected rather than individual cells. This applies to section headers/footers in addition to rows.
    open var rowSelectionEnabled: Bool = false

    /**
     Whether the user can move rows: a touch and hold on a row lifts it, and dragging moves it within its section,
     the other rows making room. Off by default; turn it on for an edit mode, say.

     Which rows can move is up to ``SwiftGridViewDataSource/dataGridView(_:canMoveRowAt:)``, and the data source moves
     the row in its model in ``SwiftGridViewDataSource/dataGridView(_:moveRowAt:to:)``. Frozen rows never move. While
     it is on, the touch and hold moves rows rather than showing context menus. Turning it off ends a move in
     progress, leaving the row where it started.
     */
    open var isReorderingRows: Bool = false {
        didSet {
            // Disabling the recognizer cancels it, which ends any move.
            sgRowMoveRecognizer.isEnabled = isReorderingRows
        }
    }

    /**
     How the user selects cells. ``SwiftGridSelectionMode/cells``, the default, selects them one by one, as
     `allowsMultipleSelection` and `rowSelectionEnabled` say.

     In ``SwiftGridSelectionMode/range`` mode a tap selects a cell and shows a handle at its top-left and bottom-right
     corners; dragging a handle stretches the selection into a range of cells, across sections if need be, scrolling
     near the grid's edges. With a pointer on iPad, a click and drag selects a range and a shift-click stretches it. A
     tap on a column header selects the whole column, as ``selectsColumnsFromHeaders`` says, and with
     ``selectsRowsFromFrozenColumns`` a tap on a frozen cell selects its row. The range,
     reported by ``selectedRange``, is the selection: no cell is selected one by one, `indexPathsForSelectedItems` is
     empty, and `allowsMultipleSelection` and `rowSelectionEnabled` don't apply. `allowsSelection` still turns taps
     off, and ``SwiftGridViewDelegate/dataGridView(_:didSelectCellAtIndexPath:)`` still reports the tapped cell.

     Switching to range mode deselects every cell; switching back clears the range. As when the app deselects cells
     itself, ``SwiftGridViewDelegate/dataGridView(_:didDeselectCellAtIndexPath:)`` isn't called for them, and
     ``SwiftGridViewDelegate/dataGridView(_:didChangeSelectedRange:)`` is called for the cleared range.
     */
    open var selectionMode: SwiftGridSelectionMode = .cells {
        didSet {
            guard selectionMode != oldValue else {

                return
            }

            let ranges = selectionMode == .range
            sgRangeHandleRecognizer.isEnabled = ranges
            sgRangePointerRecognizer.isEnabled = ranges

            if ranges {
                for indexPath in collectionView.indexPathsForSelectedItems ?? [] {
                    collectionView.deselectItem(at: indexPath, animated: false)
                }
            } else {
                endRangeDrag()
                changeSelectedRange(to: nil)
            }

            // Cells read as one element each in range mode, and not otherwise.
            if window != nil {
                UIAccessibility.post(notification: .layoutChanged, argument: nil)
            }
        }
    }

    /// Whether the user is in the middle of stretching the range: holding a
    /// handle, or dragging with a pointer. False again once they let go, when
    /// ``SwiftGridViewDelegate/dataGridView(_:didFinishSelectingRange:)`` is
    /// called.
    ///
    /// A `reloadData()` cuts such a drag short, keeping the range as it is, so
    /// an app whose data changes on its own can hold off reloading while this
    /// is true and catch up when the user lets go.
    open var isSelectingRange: Bool {

        return sgRangeDragSession != nil
    }

    /// Whether, in ``SwiftGridSelectionMode/range`` mode, a tap on a grid
    /// header selects its column through every section, and on a grouped
    /// header its columns. With a pointer, a shift-click stretches the range to
    /// the header's columns. On by default; the delegate still hears the tap.
    /// A header learns its columns are selected through
    /// ``SwiftGridReusableView/isInSelectedRange``.
    open var selectsColumnsFromHeaders: Bool = true

    /// Whether, in ``SwiftGridSelectionMode/range`` mode, a tap on a cell in a
    /// frozen column selects its whole row, and with a pointer a shift-click
    /// stretches the range over the rows between, across sections if need be.
    /// Off by default, when such a tap selects the one cell. Does nothing
    /// without frozen columns.
    open var selectsRowsFromFrozenColumns: Bool = false

    /// How the selected range and its handles are drawn: their colors, the
    /// border's width and the handles' size. By default they follow the grid's
    /// `tintColor`.
    open var selectedRangeStyle: SwiftGridSelectionStyle {
        get {

            return sgCollectionViewLayout.selectedRangeStyle
        }
        set {
            sgCollectionViewLayout.selectedRangeStyle = newValue
        }
    }

    /**
     The range of cells selected in ``SwiftGridSelectionMode/range`` mode, or nil if none is.

     Set it to select a range from code: ``rangeForColumns(_:)`` and ``rangeForRows(from:through:)`` make whole
     columns and rows. A range may span sections. A range reaching past the grid's rows or columns is cut back to fit,
     and one with a corner in a section with no cells clears the selection, as does one set before the grid has a
     data source and its data. Setting it in ``SwiftGridSelectionMode/cells`` mode does nothing. Moving a row with
     ``SwiftGridView/SwiftGridView/isReorderingRows`` clears a range over any of the rows it shifts. The delegate hears every change in ``SwiftGridViewDelegate/dataGridView(_:didChangeSelectedRange:)``.
     */
    open var selectedRange: SwiftGridSelectionRange? {
        get {

            return sgCollectionViewLayout.selectedRange
        }
        set {
            guard selectionMode == .range else {

                return
            }

            changeSelectedRange(to: newValue)
        }
    }

    /**
     The rows a range covers in one of its sections.

     - Parameter range: A range, perhaps spanning sections.
     - Parameter section: The section to look in.
     - Returns: The rows, top to bottom, or nil if the range doesn't reach the section or it has no rows.
     */
    open func rows(of range: SwiftGridSelectionRange, inSection section: Int) -> ClosedRange<Int>? {
        guard dataSource != nil, range.sections.contains(section), section >= 0, section < sgSectionCount else {

            return nil
        }

        let rowCount = numberOfRowsInSection(section)
        let top = range.topLeft
        let bottom = range.bottomRight
        let first = section == top.sgSection ? max(top.sgRow, 0) : 0
        let last = section == bottom.sgSection ? min(bottom.sgRow, rowCount - 1) : rowCount - 1

        return first <= last ? first...last : nil
    }

    /// The number of cells a range covers, through every section it reaches.
    open func numberOfCells(in range: SwiftGridSelectionRange) -> Int {

        return range.sections.reduce(0) { total, section in total + (rows(of: range, inSection: section)?.count ?? 0) * range.columns.count }
    }

    /// The cells a range covers, section by section, row by row, left to right.
    open func indexPaths(in range: SwiftGridSelectionRange) -> [IndexPath] {

        return range.sections.flatMap { section in
            (rows(of: range, inSection: section).map(Array.init) ?? []).flatMap { row in
                range.columns.map { IndexPath(forSGRow: row, atColumn: $0, inSection: section) }
            }
        }
    }

    /**
     A range covering whole columns: every row of every section, from the first section with cells to the last.

     - Parameter columns: The columns, cut back to the grid's.
     - Returns: The range, or nil if the grid has no cells.
     */
    open func rangeForColumns(_ columns: ClosedRange<Int>) -> SwiftGridSelectionRange? {

        return columnRange(from: columns.lowerBound, to: columns.upperBound)
    }

    /**
     A range covering whole rows, every column of them, from one row to another, across sections if need be.

     - Parameter first: The first row's Swift Grid index path; its column doesn't matter.
     - Parameter last: The last row's, which may come before `first`.
     - Returns: The range, anchored on `first`, or nil if the grid has no columns.
     */
    open func rangeForRows(from first: IndexPath, through last: IndexPath) -> SwiftGridSelectionRange? {
        guard dataSource != nil, sgColumnCount > 0 else {

            return nil
        }

        let lastColumn = sgColumnCount - 1
        let anchor = IndexPath(forSGRow: first.sgRow, atColumn: 0, inSection: first.sgSection)
        let end = IndexPath(forSGRow: last.sgRow, atColumn: lastColumn, inSection: last.sgSection)
        let isBackward = (last.sgSection, last.sgRow) < (first.sgSection, first.sgRow)

        return isBackward
            ? SwiftGridSelectionRange(
                anchor: IndexPath(forSGRow: first.sgRow, atColumn: lastColumn, inSection: first.sgSection),
                end: IndexPath(forSGRow: last.sgRow, atColumn: 0, inSection: last.sgSection))
            : SwiftGridSelectionRange(anchor: anchor, end: end)
    }

    /// Whole columns from one column to another, anchored on the first.
    fileprivate func columnRange(from anchorColumn: Int, to endColumn: Int) -> SwiftGridSelectionRange? {
        guard dataSource != nil, let rows = sgCollectionViewLayout.firstAndLastRows else {

            return nil
        }

        let lastColumn = sgColumnCount - 1
        let anchorColumn = min(max(anchorColumn, 0), lastColumn)
        let endColumn = min(max(endColumn, 0), lastColumn)

        return SwiftGridSelectionRange(
            anchor: IndexPath(forSGRow: rows.first.sgRow, atColumn: anchorColumn, inSection: rows.first.sgSection),
            end: IndexPath(forSGRow: rows.last.sgRow, atColumn: endColumn, inSection: rows.last.sgSection))
    }

    /// Array of `SwiftGridCell` for all visible cells.
    open var visibleCells: [SwiftGridCell] {
        get {
            let cells = collectionView.visibleCells as! [SwiftGridCell]

            return cells
        }
    }

    /// Array of `IndexPath` for all visible cells.
    open var indexPathsForVisibleItems: [IndexPath] {
        get {
            var indexPaths = [IndexPath]()
            for indexPath in collectionView.indexPathsForVisibleItems {
                let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)
                indexPaths.append(convertedPath)
            }

            return indexPaths
        }
    }

    /// Array of `IndexPath` for any selected cells
    open var indexPathsForSelectedItems: [IndexPath] {
        get {
            return (collectionView.indexPathsForSelectedItems ?? []).map { convertCVIndexPathToSGIndexPath($0) }
        }
    }

    /// When directional lock is enabled, the grid is only scrollable in one direction at a time (vertically or horizontally)
    open var isDirectionalLockEnabled: Bool {
        set(isDirectionalLockEnabled) {
            collectionView.isDirectionalLockEnabled = isDirectionalLockEnabled
        }
        get {
            return collectionView.isDirectionalLockEnabled
        }
    }

    /// Enables bouncing for the gridvies
    open var bounces: Bool {
        set(bounces) {
            collectionView.bounces = bounces
        }
        get {
            return collectionView.bounces
        }
    }

    /// Determines whether section headers will stick while scrolling vertically or scroll off screen.
    open var stickySectionHeaders: Bool {
        set(stickySectionHeaders) {
            sgCollectionViewLayout.stickySectionHeaders = stickySectionHeaders
        }
        get {
            return sgCollectionViewLayout.stickySectionHeaders
        }
    }

    /**
     Determines whether the grid header, grouped headers included, stays pinned to the top while scrolling vertically
     or scrolls off screen with the content. The default value is true.

     When it scrolls away, sticky section headers and frozen rows pin to the top of the grid in its place.
     */
    open var stickyGridHeader: Bool {
        set(stickyGridHeader) {
            sgCollectionViewLayout.stickyGridHeader = stickyGridHeader
            sgCollectionViewLayout.invalidateLayout()
        }
        get {
            return sgCollectionViewLayout.stickyGridHeader
        }
    }

    /**
     Determines whether the grid footer stays pinned to the bottom while scrolling vertically, or sits after the last
     section and scrolls into view with the content. The default value is true.
     */
    open var stickyGridFooter: Bool {
        set(stickyGridFooter) {
            sgCollectionViewLayout.stickyGridFooter = stickyGridFooter
            sgCollectionViewLayout.invalidateLayout()
        }
        get {
            return sgCollectionViewLayout.stickyGridFooter
        }
    }

    /**
     When true, the grid reports the height of its content, from the grid header to the grid footer, as its
     `intrinsicContentSize` and from `sizeThatFits(_:)`, and grows or shrinks to match as rows are added or removed
     and as the zoom changes. The default value is false, leaving the grid's height to its frame or constraints.

     Use it to show every row and scroll horizontally only, for example inside a table cell or a vertical scroll view.
     The grid's width is unaffected. Constraints that fix the grid's height take precedence over its intrinsic height,
     in which case it scrolls vertically as usual.

     Every row is then on screen as far as the grid can tell, so it creates a cell for every row in the columns it
     shows rather than reusing a screenful. Keep it to grids of modest size.
     */
    open var sizesToFitContentHeight: Bool = false {
        didSet {
            if sizesToFitContentHeight != oldValue {
                reportedContentHeight = fittingContentHeight
                invalidateIntrinsicContentSize()
            }
        }
    }

    open override var intrinsicContentSize: CGSize {
        guard let height = fittingContentHeight else {
            return super.intrinsicContentSize
        }

        return CGSize(width: UIView.noIntrinsicMetric, height: height)
    }

    open override func sizeThatFits(_ size: CGSize) -> CGSize {
        guard let height = fittingContentHeight else {
            return super.sizeThatFits(size)
        }

        return CGSize(width: size.width, height: height)
    }

    /// The height last reported as the intrinsic height, to tell a change that
    /// needs Auto Layout or SwiftUI to measure again from one that does not.
    fileprivate var reportedContentHeight: CGFloat?

    /// Invalidates the intrinsic size if the content height differs from the one
    /// last reported. Every invalidation lays out the views around the grid
    /// again, and a pinch changes the zoom at gesture rate, so a reload or zoom
    /// that leaves the height alone must not cause one.
    fileprivate func contentHeightMayHaveChanged() {
        guard sizesToFitContentHeight else {
            return
        }

        let height = fittingContentHeight

        if height != reportedContentHeight {
            reportedContentHeight = height
            invalidateIntrinsicContentSize()
        }
    }

    /// The content height reported while `sizesToFitContentHeight` is on, or nil
    /// when it is off or the grid has nothing to measure yet.
    fileprivate var fittingContentHeight: CGFloat? {
        guard sizesToFitContentHeight, dataSource != nil, delegate != nil else {
            return nil
        }

        return sgCollectionViewLayout.collectionViewContentSize.height
    }

    /// default NO. if YES and bounces is YES, even if content is smaller than bounds, allow drag vertically
    open var alwaysBounceVertical: Bool {
        set(alwaysBounceVertical) {
            collectionView.alwaysBounceVertical = alwaysBounceVertical
        }
        get {
            return collectionView.alwaysBounceVertical
        }
    }

    /// default NO. if YES and bounces is YES, even if content is smaller than bounds, allow drag horizontally
    open var alwaysBounceHorizontal: Bool {
        set(alwaysBounceHorizontal) {
            collectionView.alwaysBounceHorizontal = alwaysBounceHorizontal
        }
        get {
            return collectionView.alwaysBounceHorizontal
        }
    }

    /**
     A Boolean value that controls whether the horizontal scroll indicator is visible.
     The default value is true. The indicator is visible while tracking is underway and fades out after tracking.
    */
    open var showsHorizontalScrollIndicator: Bool {
        set(showsHorizontalScrollIndicator) {
            collectionView.showsHorizontalScrollIndicator = showsHorizontalScrollIndicator
        }
        get {
            return collectionView.showsHorizontalScrollIndicator
        }
    }

    /**
     A Boolean value that controls whether the vertical scroll indicator is visible.
     The default value is true. The indicator is visible while tracking is underway and fades out after tracking.
     */
    open var showsVerticalScrollIndicator: Bool {
        set(showsVerticalScrollIndicator) {
            collectionView.showsVerticalScrollIndicator = showsVerticalScrollIndicator
        }
        get {
            return collectionView.showsVerticalScrollIndicator
        }
    }

    /// Enables pinch to zoom the grid, and a two finger tap to reset the zoom to 1.0.
    open var pinchExpandEnabled: Bool = false {
        didSet {
            if (!pinchExpandEnabled) {
                collectionView.removeGestureRecognizer(sgPinchGestureRecognizer)
                collectionView.removeGestureRecognizer(sgTwoTapGestureRecognizer)
            } else {
                collectionView.addGestureRecognizer(sgPinchGestureRecognizer)
                sgTwoTapGestureRecognizer.numberOfTouchesRequired = 2
                collectionView.addGestureRecognizer(sgTwoTapGestureRecognizer)
            }
        }
    }

    /**
     Which measurements a zoom applies to. Defaults to `.horizontal`, scaling
     column widths only; use `.both` for spreadsheet style zoom that scales row
     heights as well.

     Setting this re-lays out the grid at the current `zoomScale`. It does not
     change `zoomScale`, so no zoom callback is sent: a host that scales its own
     cell content should refresh that content after changing the axis, since the
     effective scale depends on both.
     */
    open var zoomAxis: SwiftGridZoomAxis {
        set(zoomAxis) {
            sgCollectionViewLayout.zoomAxis = zoomAxis
        }
        get {
            return sgCollectionViewLayout.zoomAxis
        }
    }

    /// Smallest zoom scale the grid can reach. Narrowing the range brings the
    /// current `zoomScale` back inside it. Default is 0.35.
    open var minimumZoomScale: CGFloat = 0.35 {
        didSet {
            constrainZoomScaleToLimits()
        }
    }

    /// Largest zoom scale the grid can reach. Narrowing the range brings the
    /// current `zoomScale` back inside it. Default is 5.0.
    open var maximumZoomScale: CGFloat = 5.0 {
        didSet {
            constrainZoomScaleToLimits()
        }
    }

    /**
     Exponent applied to a pinch before it reaches the zoom scale. Values below
     1.0 make zooming less sensitive: at 0.5 the zoom follows the square root of
     the gesture, so a 2x pinch is a 1.41x zoom and a 4x pinch a 2x zoom. 1.0,
     the default, tracks the gesture exactly.

     An exponent rather than a multiplier keeps damping symmetric, since scale is
     a ratio: pinching by k and by 1/k give reciprocal zooms, and both ends of
     the zoom range stay reachable.
     */
    open var zoomSpeed: CGFloat = 1.0

    /**
     Discrete scales the zoom snaps to while pinching, which avoids the jitter
     of a continuously changing layout. Empty by default, meaning the zoom is
     continuous. Values outside `minimumZoomScale...maximumZoomScale` are
     ignored.
     */
    open var zoomStops: [CGFloat] = []

    /**
     Current zoom scale of the grid. Setting it clamps to
     `minimumZoomScale...maximumZoomScale` and notifies the delegate; it does
     not snap to `zoomStops`, which only apply to pinching.
     */
    open var zoomScale: CGFloat {
        set(zoomScale) {
            applyZoomScale(clampedZoomScale(zoomScale), anchor: nil)
        }
        get {
            return sgCollectionViewLayout.zoomScale
        }
    }

    /// - Returns: YES if user has touched. may not yet have started draggin
    open var isTracking: Bool {
        get {
            return collectionView.isTracking
        }
    }

    /// - Returns: YES if user has started scrolling. this may require some time and or distance to move to initiate dragging
    open var isDragging: Bool {
        get {
            return collectionView.isDragging
        }
    }
    /// - Returns: YES if user isn't dragging (touch up) but scroll view is still moving
    open var isDecelerating: Bool {
        get {
            return collectionView.isDecelerating
        }
    }

    /// Whether or not the gridView will automatically scroll to top when the status bar is tapped. Default is YES.
    open var scrollsToTop: Bool {
        set(scrollsToTop) {
            collectionView.scrollsToTop = scrollsToTop
        }
        get {
            return collectionView.scrollsToTop
        }
    }

    open var refreshControl: UIRefreshControl? {
        set(refreshControl) {
            collectionView.refreshControl = refreshControl
        }
        get {
            return collectionView.refreshControl
        }
    }

    // MARK: - Layout Subviews

    // TODO: Is this how resize should be handled?
    open override func layoutSubviews() {
        super.layoutSubviews()

        if (collectionView.frame != bounds) {
            collectionView.frame = bounds
        }
    }

    // MARK: - Public Methods

    /**
     Reloads all data for the `SwiftGridView`

     Resetting the size returns the zoom to 1.0, reported through
     `dataGridView(_:didChangeZoomScale:)` so a host scaling its own cell content
     can follow. That callback is sent synchronously, before this returns.
     */
    open func reloadData(_ resetSize: Bool = true) {
        // Resetting the size drops the zoom back to 1.0. Track it so the
        // delegate is told, otherwise a host scaling its own cell content by
        // the zoom scale would be left out of sync with the grid.
        let previousZoomScale = sgCollectionViewLayout.zoomScale

        // Rows may have changed under a move or a range drag in progress:
        // drop them.
        abandonRowMove()
        endRangeDrag()

        _sgSectionCount = 0
        _sgColumnCount = 0
        _sgColumnWidth = 0
        _groupedColumns = nil

        selectedHeaders = NSMutableDictionary()
        selectedGroupedHeaders = NSMutableDictionary()
        selectedSectionHeaders = NSMutableDictionary()
        selectedSectionFooters = NSMutableDictionary()
        selectedFooters = NSMutableDictionary()

        sgCollectionViewLayout.resetCachedParameters(resetSize)

        collectionView.reloadData()

        if !resetSize {
            // The cached size survives so the zoom can, but the sections, rows and
            // heights it was built from may not have: rebuild it at this zoom.
            // After the collection view's reload, which the section count is read
            // from.
            sgCollectionViewLayout.recalculateLayoutSize()
        }

        // Pull the offset back if the content now ends above the bottom of the
        // visible area, bottom inset included. Never past the top inset, where
        // the content rests when it is shorter than the view.
        var contentOffset = collectionView.contentOffset
        let maxOffsetY = boundedContentOffset(CGPoint(x: 0, y: CGFloat.greatestFiniteMagnitude), clampingX: false, clampingY: true).y
        if contentOffset.y > maxOffsetY {
            contentOffset.y = maxOffsetY

            collectionView.setContentOffset(contentOffset, animated: false)
        }

        contentHeightMayHaveChanged()

        // Keep the range within what the grid now has.
        changeSelectedRange(to: sgCollectionViewLayout.selectedRange)

        if sgCollectionViewLayout.zoomScale != previousZoomScale {
            delegate?.dataGridView(self, didChangeZoomScale: sgCollectionViewLayout.zoomScale)
        }
    }

    /**
     Reloads the specified items by their indexPath(s).
     - Parameter indexPaths: Array of `IndexPath` to reload
     - Parameter animated: Whether to animate the change or not
     */
    open func reloadCellsAtIndexPaths(_ indexPaths: [IndexPath], animated: Bool) {
        reloadCellsAtIndexPaths(indexPaths, animated: animated, completion: nil)
    }

    /**
     Recalculates the grid layout without reloading data from the dataSource.
     Call after changing sizing the delegate reports (row heights or column
     widths) to have the change take effect.
     */
    open func invalidateLayout() {
        // The total column width is cached here, not in the layout, so it has to
        // be dropped for the delegate's new widths to be picked up.
        _sgColumnWidth = 0

        sgCollectionViewLayout.recalculateLayoutSize()
    }

    /**
     Reloads the specified items by their indexPath(s).
     - Parameter indexPaths: Array of `IndexPath` to reload
     - Parameter animated: Whether to animate the change or not
     - Parameter completion: Completion handler executed upon reload
    */
    open func reloadCellsAtIndexPaths(_ indexPaths: [IndexPath], animated: Bool, completion: ((Bool) -> Void)?) {
        let convertedPaths = reverseIndexPathConversionForIndexPaths(indexPaths)

        if (animated) {
            collectionView.performBatchUpdates(
                {
                    collectionView.reloadItems(at: convertedPaths)
                },
                completion: { completed in
                    completion?(completed)
                })
        } else {
            collectionView.reloadItems(at: convertedPaths)
            completion?(true)  // TODO: Fix!
        }
    }

    /**
     Get the cell indexPath at the provided point.

     The point is in the grid's content coordinates, the space
     `location(for:)` returns and `rectForCell(at:)` uses. It may lie anywhere
     in the content, including outside the visible area. Frozen rows and
     columns are found where they are pinned. A point covered by a header or
     footer returns nil: use `indexPathForSupplementaryView(at:)` for those.

     - Parameter point: `CGPoint` to search for, in content coordinates
     - Returns: The indexPath for the cell drawn at the point, if any
     */
    open func indexPathForItem(at point: CGPoint) -> IndexPath? {
        guard dataSource != nil, let attributes = sgCollectionViewLayout.topmostAttributes(at: point), attributes.representedElementCategory == .cell else {

            return nil
        }

        return convertCVIndexPathToSGIndexPath(attributes.indexPath)
    }

    /**
     Get the header or footer view at the provided point.

     The point is in the grid's content coordinates, as for
     `indexPathForItem(at:)`. Sticky headers and footers are found where they
     are pinned.

     - Parameter point: `CGPoint` to search for, in content coordinates
     - Returns: The element kind (`SwiftGridElementKind...`) and indexPath of
       the header or footer drawn at the point, or nil if a cell or nothing is
       there. The indexPath matches the one passed to the data source for the
       view; for a grouped header its column is the grouping index.
     */
    open func indexPathForSupplementaryView(at point: CGPoint) -> (kind: String, indexPath: IndexPath)? {
        guard dataSource != nil, let attributes = sgCollectionViewLayout.topmostAttributes(at: point),
            attributes.representedElementCategory == .supplementaryView,
            let kind = attributes.representedElementKind
        else {

            return nil
        }

        return (kind, convertCVIndexPathToSGIndexPath(attributes.indexPath))
    }

    /**
     Where the selected range shows, to anchor a menu or popover on it once the user has selected it, say from
     ``SwiftGridViewDelegate/dataGridView(_:didFinishSelectingRange:)``.

     The rect is in the grid's content coordinates, as for `rectForCell(at:)`: convert it with `collectionView` as
     the source view to place it in another view. It covers the range's cells where they are drawn, frozen rows and
     columns where they are pinned, cut to the part not covered by the pinned grid header and footer.

     - Returns: The rect of the range's visible part, or nil if no range is selected or none of it is in view.
     */
    open func rectForSelectedRange() -> CGRect? {
        guard let range = sgCollectionViewLayout.selectedRange, let topLeft = rectForCell(at: range.topLeft),
            let bottomRight = rectForCell(at: range.bottomRight)
        else {

            return nil
        }

        let layout = sgCollectionViewLayout!
        var visible = layout.unobscuredVisibleRect
        visible.origin.y += layout.pinnedGridHeaderHeight
        visible.size.height = max(visible.height - layout.pinnedGridHeaderHeight - layout.pinnedGridFooterHeight, 0)
        let rect = topLeft.union(bottomRight).intersection(visible)

        return rect.isNull || rect.isEmpty ? nil : rect
    }

    /**
     Get the frame of a cell, whether or not it is visible.

     The frame is in the grid's content coordinates, as for
     `indexPathForItem(at:)`. Frozen rows and columns are given where they are
     currently pinned. Convert it with `collectionView` as the source view to
     place it in another view, for example as a menu's target rect.

     - Parameter indexPath: Swift Grid index path of the cell
     - Returns: The cell's frame, or nil if the index path is outside the grid
     */
    open func rectForCell(at indexPath: IndexPath) -> CGRect? {
        guard isValidCellIndexPath(indexPath) else {

            return nil
        }

        return sgCollectionViewLayout.layoutAttributesForItem(at: reverseIndexPathConversion(indexPath))?.frame
    }

    /**
     Get the frame of a whole row, across every column, whether or not it is
     visible.

     The frame is in the grid's content coordinates, as for
     `rectForCell(at:)`, and spans the full content width. A frozen row is
     given where it is currently pinned.

     - Parameter indexPath: Swift Grid index path in the row. The column is
       ignored.
     - Returns: The row's frame, or nil if the row is outside the grid
     */
    open func rectForRow(at indexPath: IndexPath) -> CGRect? {
        guard indexPath.count == 3 else {

            return nil
        }

        let firstCell = IndexPath(forSGRow: indexPath.sgRow, atColumn: 0, inSection: indexPath.sgSection)

        guard let cellFrame = rectForCell(at: firstCell) else {

            return nil
        }

        return CGRect(x: 0, y: cellFrame.minY, width: sgCollectionViewLayout.collectionViewContentSize.width, height: cellFrame.height)
    }

    fileprivate func isValidCellIndexPath(_ indexPath: IndexPath) -> Bool {
        guard dataSource != nil, indexPath.count == 3, indexPath.sgSection >= 0, indexPath.sgSection < sgSectionCount else {

            return false
        }

        return indexPath.sgColumn >= 0 && indexPath.sgColumn < sgColumnCount
            && indexPath.sgRow >= 0 && indexPath.sgRow < numberOfRowsInSection(indexPath.sgSection)
    }

    /**
     Get the item indexPath for the provided cell
     - Parameter cell: Instance of `SwiftGridCell`
     - Returns: The indexPath for the appropriate item if it exists
     */
    open func indexPath(for cell: SwiftGridCell) -> IndexPath? {
        if let cvIndexPath: IndexPath = collectionView.indexPath(for: cell) {
            let convertedPath: IndexPath = convertCVIndexPathToSGIndexPath(cvIndexPath)

            return convertedPath
        }

        return nil
    }

    /**
     Get the selected indexPath(s) for the provided supplementary view kind
     - Parameter kind: View type `SwiftGridViewElementKind...`
     - Returns: Array of `IndexPath` for the selected view(s)
     */
    open func selectedIndexPathsForSupplementaryView(ofElementKind kind: String) -> [IndexPath] {
        let selectedElements: NSDictionary?

        switch kind {
        case SwiftGridElementKindSectionHeader:
            selectedElements = selectedSectionHeaders
        case SwiftGridElementKindSectionFooter:
            selectedElements = selectedSectionFooters
        case SwiftGridElementKindHeader:
            selectedElements = selectedHeaders
        case SwiftGridElementKindGroupedHeader:
            selectedElements = selectedGroupedHeaders
        case SwiftGridElementKindFooter:
            selectedElements = selectedFooters
        default:
            return []
        }

        return selectedElements?.compactMap { ($0.value as? Bool) == true ? $0.key as? IndexPath : nil } ?? []
    }

    /**
     Get the cell for the provided indexPath
     - Parameter indexPath: IndexPath to search for.
     - Returns: The `SwiftGridCell` instance for the provided indexPath
     */
    open func cellForItem(at indexPath: IndexPath) -> SwiftGridCell? {
        let revertedPath: IndexPath = reverseIndexPathConversion(indexPath)
        let cell = collectionView.cellForItem(at: revertedPath) as? SwiftGridCell

        return cell
    }

    /**
     Get the supplementary view for the provided indexPath
     - Parameter kind: View type `SwiftGridViewElementKind...`
     - Parameter indexPath: IndexPath to search for.
     - Returns: The `SwiftGridReusableView` instance for the provided indexPath
     */
    open func supplementaryView(ofElementKind kind: String, at indexPath: IndexPath) -> SwiftGridReusableView? {
        let revertedPath = reverseIndexPathConversion(indexPath)

        return collectionView.supplementaryView(forElementKind: kind, at: revertedPath) as? SwiftGridReusableView
    }

    // FIXME: Doesn't work as intended.
    //    public func reloadSupplementaryViewsOfKind(elementKind: String, atIndexPaths indexPaths: [NSIndexPath]) {
    //        let convertedPaths = reverseIndexPathConversionForIndexPaths(indexPaths)
    //        let context = UICollectionViewLayoutInvalidationContext()
    //        context.invalidateSupplementaryElementsOfKind(elementKind, atIndexPaths: convertedPaths)
    //
    //        sgCollectionViewLayout.invalidateLayoutWithContext(context)
    //    }

    /// Register the provided class for row cell reuse within the `SwiftGridView`
    open func register(_ cellClass: Swift.AnyClass?, forCellWithReuseIdentifier identifier: String) {
        collectionView.register(cellClass, forCellWithReuseIdentifier: identifier)
    }

    /// Register the provided nib for row cell reuse within the `SwiftGridView`
    open func register(_ nib: UINib?, forCellWithReuseIdentifier identifier: String) {
        collectionView.register(nib, forCellWithReuseIdentifier: identifier)
    }

    /// Register the provided class for supplementary cell reuse within the `SwiftGridView`
    open func register(_ viewClass: Swift.AnyClass?, forSupplementaryViewOfKind elementKind: String, withReuseIdentifier identifier: String) {
        collectionView.register(viewClass, forSupplementaryViewOfKind: elementKind, withReuseIdentifier: identifier)
    }

    /// Register the provided class for supplementary cell reuse within the `SwiftGridView`
    open func register(_ nib: UINib?, forSupplementaryViewOfKind kind: String, withReuseIdentifier identifier: String) {
        collectionView.register(nib, forSupplementaryViewOfKind: kind, withReuseIdentifier: identifier)
    }

    /// Dequeue Row Cell
    open func dequeueReusableCellWithReuseIdentifier(_ identifier: String, forIndexPath indexPath: IndexPath!) -> SwiftGridCell {
        let revertedPath: IndexPath = reverseIndexPathConversion(indexPath)

        return collectionView.dequeueReusableCell(withReuseIdentifier: identifier, for: revertedPath) as! SwiftGridCell
    }

    /// Dequeue Supplementary Cell  by column
    open func dequeueReusableSupplementaryViewOfKind(_ elementKind: String, withReuseIdentifier identifier: String, atColumn column: Int)
        -> SwiftGridReusableView
    {
        let revertedPath: IndexPath = IndexPath(item: column, section: 0)

        return collectionView.dequeueReusableSupplementaryView(ofKind: elementKind, withReuseIdentifier: identifier, for: revertedPath)
            as! SwiftGridReusableView
    }

    /// Dequeue Supplementary Cell  by `IndexPath`
    open func dequeueReusableSupplementaryViewOfKind(_ elementKind: String, withReuseIdentifier identifier: String, forIndexPath indexPath: IndexPath)
        -> SwiftGridReusableView
    {
        let revertedPath: IndexPath = reverseIndexPathConversion(indexPath)

        return collectionView.dequeueReusableSupplementaryView(ofKind: elementKind, withReuseIdentifier: identifier, for: revertedPath)
            as! SwiftGridReusableView
    }

    /// Selects the cell at the provided indexPath
    open func selectCellAtIndexPath(_ indexPath: IndexPath, animated: Bool) {
        if (rowSelectionEnabled) {
            selectRowAtIndexPath(indexPath, animated: animated)
        } else {
            let convertedPath = reverseIndexPathConversion(indexPath)
            collectionView.selectItem(at: convertedPath, animated: animated, scrollPosition: UICollectionView.ScrollPosition())
        }
    }

    /// Deselects the cell at the provided indexPath
    open func deselectCellAtIndexPath(_ indexPath: IndexPath, animated: Bool) {
        if (rowSelectionEnabled) {
            deselectRowAtIndexPath(indexPath, animated: animated)
        } else {
            let convertedPath = reverseIndexPathConversion(indexPath)
            collectionView.deselectItem(at: convertedPath, animated: animated)
        }
    }

    /// Selects the header at the provided indexPath
    open func selectHeaderAtIndexPath(_ indexPath: IndexPath) {
        selectReusableViewOfKind(SwiftGridElementKindHeader, atIndexPath: indexPath)
    }

    /// Deselects the header at the provided indexPath
    open func deselectHeaderAtIndexPath(_ indexPath: IndexPath) {
        deselectReusableViewOfKind(SwiftGridElementKindHeader, atIndexPath: indexPath)
    }

    /// Select the section header at the provided indexPath
    open func selectSectionHeaderAtIndexPath(_ indexPath: IndexPath) {
        if (rowSelectionEnabled) {
            toggleSelectedOnReusableViewRowOfKind(SwiftGridElementKindSectionHeader, atIndexPath: indexPath, selected: true)
        } else {
            selectReusableViewOfKind(SwiftGridElementKindSectionHeader, atIndexPath: indexPath)
        }
    }

    /// Deselect the section header at the provided indexPath
    open func deselectSectionHeaderAtIndexPath(_ indexPath: IndexPath) {
        if (rowSelectionEnabled) {
            toggleSelectedOnReusableViewRowOfKind(SwiftGridElementKindSectionHeader, atIndexPath: indexPath, selected: false)
        } else {
            deselectReusableViewOfKind(SwiftGridElementKindSectionHeader, atIndexPath: indexPath)
        }
    }

    /// Select the section footer at the provided indexPath
    open func selectSectionFooterAtIndexPath(_ indexPath: IndexPath) {
        if (rowSelectionEnabled) {
            toggleSelectedOnReusableViewRowOfKind(SwiftGridElementKindSectionFooter, atIndexPath: indexPath, selected: true)
        } else {
            selectReusableViewOfKind(SwiftGridElementKindSectionFooter, atIndexPath: indexPath)
        }
    }

    /// Deselect the section footer at the provided indexPath
    open func deselectSectionFooterAtIndexPath(_ indexPath: IndexPath) {
        if (rowSelectionEnabled) {
            toggleSelectedOnReusableViewRowOfKind(SwiftGridElementKindSectionFooter, atIndexPath: indexPath, selected: false)
        } else {
            deselectReusableViewOfKind(SwiftGridElementKindSectionFooter, atIndexPath: indexPath)
        }
    }

    /**
     Scroll to the cell at the provided indexPath. If the cell scroll position would not fit without pushing the grid outside of its normal scroll bounds, the position will be the closest compatible
     - Parameter indexPath: IndexPath of the cell to scroll to
     - Parameter scrollPosition: Position to use when scrolling.
     - Parameter animated: Whether to animate the scroll action
     */
    open func scrollToCellAtIndexPath(_ indexPath: IndexPath, atScrollPosition scrollPosition: UICollectionView.ScrollPosition, animated: Bool) {
        let convertedPath = reverseIndexPathConversion(indexPath)
        let position = sgCollectionViewLayout.rectForItem(at: convertedPath, atScrollPosition: scrollPosition).origin

        // The position is where the top left of the visible area should be.
        // That area starts inside the inset, so the offset is that much less,
        // and it is kept to the content, inset included, at both ends.
        let inset = collectionView.adjustedContentInset
        let target = CGPoint(x: position.x - inset.left, y: position.y - inset.top)

        collectionView.setContentOffset(boundedContentOffset(target, clampingX: true, clampingY: true), animated: animated)
    }

    /// Manually set the content offset for the gridview
    open func setContentOffset(_ contentOffset: CGPoint, animated: Bool) {

        collectionView.setContentOffset(contentOffset, animated: animated)
    }

    /// - Returns: The `CGPoint` location for the provided gesture in the gridview context
    open func location(for gestureRecognizer: UIGestureRecognizer) -> CGPoint {

        return gestureRecognizer.location(in: collectionView)
    }

    // MARK: Private Pinch Recognizer

    @objc internal func handlePinchGesture(_ recognizer: UIPinchGestureRecognizer) {
        switch recognizer.state {
        case .began:
            sgIsZooming = true
            sgZoomScaleAtGestureStart = zoomScale
            sgGestureScaleAtBaseline = recognizer.scale
            sgZoomScaleLastAppliedByPinch = zoomScale
            delegate?.dataGridViewWillBeginZooming(self)
        case .changed:
            // A pinch can carry more than two touches; fewer means a finger was
            // lifted and the scale is no longer meaningful.
            guard recognizer.numberOfTouches >= 2 else {

                return
            }

            guard recognizer.scale > 0, sgGestureScaleAtBaseline > 0 else {

                return
            }

            // If the zoom moved out from under the gesture, from a reload or a
            // host setting zoomScale, take the baseline again. Otherwise the
            // fingers would still be measured against the zoom they started
            // from and the next event would step away from where it now is.
            if zoomScale != sgZoomScaleLastAppliedByPinch {
                sgZoomScaleAtGestureStart = zoomScale
                sgGestureScaleAtBaseline = recognizer.scale
                sgZoomScaleLastAppliedByPinch = zoomScale
            }

            // Map the gesture straight onto a zoom: `scale` is relative to where
            // the pinch began, so the whole movement is represented every time.
            // Nothing is accumulated here, which is what lets a clamped or
            // snapped step be revisited as the fingers keep moving.
            //
            // Damping is applied as an exponent rather than a multiplier on the
            // difference from 1. Scale is a ratio, so a linear damping is lopsided:
            // it is unbounded pinching out but cannot fall below `1 - zoomSpeed`
            // pinching in, which puts low zoom scales out of reach. An exponent is
            // symmetric, since pinching by k and by 1/k give reciprocal results.
            let damped: CGFloat = pow(recognizer.scale / sgGestureScaleAtBaseline, zoomSpeed)
            let proposed = snappedZoomScale(clampedZoomScale(sgZoomScaleAtGestureStart * damped))

            guard proposed != zoomScale else {

                return
            }

            applyZoomScale(proposed, anchor: recognizer.location(in: collectionView))
            sgZoomScaleLastAppliedByPinch = proposed
        case .ended, .cancelled, .failed:
            sgIsZooming = false
            delegate?.dataGridView(self, didEndZoomingAtScale: zoomScale)
        default:
            break
        }
    }

    @objc internal func handleTwoFingerTapGesture(_ recognizer: UITapGestureRecognizer) {

        if (zoomScale != 1.0) {
            applyZoomScale(clampedZoomScale(1.0), anchor: nil)
        }
    }

    /// Whether a touch should be allowed to change the selection right now.
    fileprivate var suppressesSelectionForZoom: Bool {

        return sgIsZooming && !allowsSelectionDuringZoom
    }

    /**
     Puts a reusable view back to the selection the grid holds for it.

     A `SwiftGridReusableView` toggles itself before telling its delegate, so
     refusing the change here would otherwise leave it looking selected while the
     grid does not consider it so.
     */
    fileprivate func restoreTrackedSelection(of reusableView: SwiftGridReusableView) {
        let tracked = selectedIndexPathsForSupplementaryView(ofElementKind: reusableView.elementKind)

        reusableView.selected = tracked.contains(reusableView.indexPath)
        reusableView.highlighted = false
    }

    // MARK: Private Zoom Handling

    /**
     Brings the current zoom back inside the limits after they change.

     Applying a zoom lays the grid out, which reads from the dataSource and
     delegate, so this waits until both are set. Configuring limits on a fresh
     grid is inert, as it was before the limits constrained anything.
     */
    fileprivate func constrainZoomScaleToLimits() {
        guard dataSource != nil, delegate != nil else {

            return
        }

        applyZoomScale(clampedZoomScale(zoomScale), anchor: nil)
    }

    /// Limits a scale to the configured zoom range.
    fileprivate func clampedZoomScale(_ scale: CGFloat) -> CGFloat {

        return min(max(scale, minimumZoomScale), maximumZoomScale)
    }

    /// Snaps a scale to the nearest usable entry in `zoomStops`, if any.
    fileprivate func snappedZoomScale(_ scale: CGFloat) -> CGFloat {
        let usableStops = zoomStops.filter { $0 >= minimumZoomScale && $0 <= maximumZoomScale }

        guard let closest = usableStops.min(by: { abs($0 - scale) < abs($1 - scale) }) else {

            return scale
        }

        return closest
    }

    /**
     Applies a zoom scale and notifies the delegate.
     - Parameter scale: The new zoom scale, already clamped.
     - Parameter anchor: Point in collectionView coordinates to keep visually
       fixed, or nil to leave the content offset alone.
     */
    fileprivate func applyZoomScale(_ scale: CGFloat, anchor: CGPoint?) {
        let previousScale = sgCollectionViewLayout.zoomScale

        guard scale != previousScale else {

            return
        }

        sgCollectionViewLayout.zoomScale = scale

        if let anchor = anchor {
            let ratio = scale / previousScale
            let offset = collectionView.contentOffset
            // The anchor sits at `anchor - offset` within the viewport; keep it
            // there once the content it points at has moved to `anchor * ratio`.
            var adjusted = offset

            if zoomAxis.scalesHorizontally {
                adjusted.x = anchor.x * ratio - (anchor.x - offset.x)
            }

            if zoomAxis.scalesVertically {
                adjusted.y = anchor.y * ratio - (anchor.y - offset.y)
            }

            collectionView.contentOffset = boundedContentOffset(
                adjusted, clampingX: zoomAxis.scalesHorizontally, clampingY: zoomAxis.scalesVertically)
        }

        delegate?.dataGridView(self, didChangeZoomScale: scale)
    }

    /**
     Keeps a content offset within the scrollable area.

     The bounds are the scroll view's, not the content's: with a content inset,
     from a navigation bar for instance, the resting offset is negative rather
     than zero, and clamping to zero would jerk the content by the inset.

     - Parameter clampingX: Whether to bound the horizontal offset. Only the axes
       the zoom actually moved should be bounded, or an untouched offset that is
       legitimately outside the range, mid bounce, would be dragged into it.
     */
    fileprivate func boundedContentOffset(_ offset: CGPoint, clampingX: Bool, clampingY: Bool) -> CGPoint {
        let contentSize = sgCollectionViewLayout.collectionViewContentSize
        let inset = collectionView.adjustedContentInset
        var bounded = offset

        if clampingX {
            let minX = -inset.left
            let maxX = max(contentSize.width + inset.right - collectionView.bounds.width, minX)
            bounded.x = min(max(offset.x, minX), maxX)
        }

        if clampingY {
            let minY = -inset.top
            let maxY = max(contentSize.height + inset.bottom - collectionView.bounds.height, minY)
            bounded.y = min(max(offset.y, minY), maxY)
        }

        return bounded
    }

    // MARK: - Private conversion Methods

    fileprivate func convertCVIndexPathToSGIndexPath(_ indexPath: IndexPath) -> IndexPath {
        let row: Int = indexPath.row / sgColumnCount
        let column: Int = indexPath.row % sgColumnCount

        let convertedPath: IndexPath = IndexPath(forSGRow: row, atColumn: column, inSection: indexPath.section)

        return convertedPath
    }

    fileprivate func reverseIndexPathConversion(_ indexPath: IndexPath) -> IndexPath {
        let item: Int = indexPath.sgRow * sgColumnCount + indexPath.sgColumn
        let revertedPath: IndexPath = IndexPath(item: item, section: indexPath.sgSection)

        return revertedPath
    }

    fileprivate func reverseIndexPathConversionForIndexPaths(_ indexPaths: [IndexPath]) -> [IndexPath] {
        let convertedPaths = NSMutableArray()

        for indexPath in indexPaths {
            let convertedPath = reverseIndexPathConversion(indexPath)
            convertedPaths.add(convertedPath)
        }

        return convertedPaths.copy() as! [IndexPath]
    }

    fileprivate func numberOfRowsInSection(_ section: Int) -> Int {

        return dataSource!.dataGridView(self, numberOfRowsInSection: section)
    }

    // MARK: - UIContextMenuInteractionDelegate Methods

    /// Finds the cell, header or footer at the location, in content
    /// coordinates, and asks the delegate for its menu.
    public func contextMenuInteraction(_ interaction: UIContextMenuInteraction, configurationForMenuAtLocation location: CGPoint)
        -> UIContextMenuConfiguration?
    {
        sgContextMenuTarget = nil
        sgContextMenuRangeRect = nil

        // While rows can be moved, a touch and hold moves them instead.
        guard !isReorderingRows, let delegate, dataSource != nil, let attributes = sgCollectionViewLayout.topmostAttributes(at: location) else {

            return nil
        }

        let indexPath = convertCVIndexPathToSGIndexPath(attributes.indexPath)
        let configuration: UIContextMenuConfiguration?

        switch attributes.representedElementCategory {
        case .cell:
            configuration = delegate.dataGridView(self, contextMenuConfigurationForCellAt: indexPath, point: location)
        case .supplementaryView:
            guard let kind = attributes.representedElementKind else {

                return nil
            }

            configuration = delegate.dataGridView(self, contextMenuConfigurationForSupplementaryViewOfKind: kind, at: indexPath, point: location)
        default:
            configuration = nil
        }

        if configuration != nil {
            sgContextMenuTarget = (attributes.representedElementCategory, attributes.representedElementKind, attributes.indexPath)

            if attributes.representedElementCategory == .cell, let range = sgCollectionViewLayout.selectedRange, !range.isSingleCell, range.contains(indexPath)
            {
                sgContextMenuRangeRect = rectForSelectedRange()
            }
        }

        return configuration
    }

    @available(iOS 16.0, *)
    public func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, configuration: UIContextMenuConfiguration, highlightPreviewForItemWithIdentifier identifier: any NSCopying
    ) -> UITargetedPreview? {

        return contextMenuTargetPreview()
    }

    @available(iOS 16.0, *)
    public func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, configuration: UIContextMenuConfiguration, dismissalPreviewForItemWithIdentifier identifier: any NSCopying
    ) -> UITargetedPreview? {

        return contextMenuTargetPreview()
    }

    /// iOS 15; iOS 16 and later ask with the item identifier instead.
    public func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, previewForHighlightingMenuWithConfiguration configuration: UIContextMenuConfiguration
    )
        -> UITargetedPreview?
    {

        return contextMenuTargetPreview()
    }

    /// iOS 15; iOS 16 and later ask with the item identifier instead.
    public func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, previewForDismissingMenuWithConfiguration configuration: UIContextMenuConfiguration
    )
        -> UITargetedPreview?
    {

        return contextMenuTargetPreview()
    }

    /// The cell or view the menu is for, lifted on its own. Nil, for the
    /// system's default, if it has gone from the screen: UIKit can keep a
    /// scrolled-off cell prepared and in the window, so it must also still
    /// overlap the visible bounds.
    fileprivate func contextMenuTargetPreview() -> UITargetedPreview? {
        guard let target = sgContextMenuTarget else {

            return nil
        }

        // A menu on a cell in the selected range is for the range: lift what
        // shows of all of it.
        // The held cell's touch highlight would stand out in a picture of the
        // whole range: clear it first, and take the picture after the update.
        if let rect = contextMenuRangePreviewRect(),
            let snapshot = {
                collectionView.cellForItem(at: target.indexPath)?.isHighlighted = false

                return collectionView.resizableSnapshotView(from: rect, afterScreenUpdates: true, withCapInsets: .zero)
            }()
        {
            let parameters = UIPreviewParameters()
            parameters.backgroundColor = backgroundColor ?? .systemBackground

            return UITargetedPreview(
                view: snapshot, parameters: parameters, target: UIPreviewTarget(container: collectionView, center: CGPoint(x: rect.midX, y: rect.midY)))
        }

        let view: UIView?

        switch target.category {
        case .cell:
            view = collectionView.cellForItem(at: target.indexPath)
        case .supplementaryView:
            view = target.kind.flatMap { collectionView.supplementaryView(forElementKind: $0, at: target.indexPath) }
        default:
            view = nil
        }

        guard let view, view.window != nil, view.superview === collectionView, view.frame.intersects(collectionView.bounds) else {

            return nil
        }

        return UITargetedPreview(view: view)
    }

    /// What showed of the selected range, in content coordinates, when the
    /// menu opened for a cell in a range of several cells; otherwise nil, and
    /// the cell lifts on its own. It doesn't follow later changes to the range,
    /// so a menu action that clears it still lets the preview settle where it
    /// was lifted.
    func contextMenuRangePreviewRect() -> CGRect? {

        return sgContextMenuTarget == nil ? nil : sgContextMenuRangeRect
    }

    // MARK: - Moving Rows

    @objc internal func handleRowMoveGesture(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            beginRowMove(at: recognizer.location(in: collectionView), touchY: recognizer.location(in: self).y)
        case .changed:
            moveRow(touchY: recognizer.location(in: self).y)
        case .ended:
            endRowMove(cancelled: false)
        case .cancelled, .failed:
            endRowMove(cancelled: true)
        default:
            break
        }
    }

    /// Swift Grid index path of a row, with column 0.
    fileprivate func rowIndexPath(_ row: Int, inSection section: Int) -> IndexPath {

        return IndexPath(forSGRow: row, atColumn: 0, inSection: section)
    }

    /// Lifts the row under a point in content coordinates, if it can move: a
    /// snapshot of what is drawn of it, frozen columns included, follows the
    /// touch, and the row itself leaves a gap where it is headed.
    func beginRowMove(at location: CGPoint, touchY: CGFloat) {
        let layout = sgCollectionViewLayout!

        guard sgRowMoveSession == nil, layout.rowMove == nil, let dataSource, let attributes = layout.topmostAttributes(at: location),
            attributes.representedElementCategory == .cell
        else {

            return
        }

        let section = attributes.indexPath.section
        let row = attributes.indexPath.item / sgColumnCount

        guard row >= layout.frozenRowCount(inSection: section), dataSource.dataGridView(self, canMoveRowAt: rowIndexPath(row, inSection: section)) else {

            return
        }

        let visible = collectionView.bounds
        let rowRect = CGRect(x: visible.minX, y: attributes.frame.minY, width: visible.width, height: attributes.frame.height)

        // A view that is not on screen has nothing to snapshot: an empty view
        // stands in, so the row still moves.
        let snapshot = collectionView.resizableSnapshotView(from: rowRect, afterScreenUpdates: false, withCapInsets: .zero) ?? UIView()
        snapshot.frame = convert(rowRect, from: collectionView)
        snapshot.layer.shadowColor = UIColor.black.cgColor
        snapshot.layer.shadowOffset = CGSize(width: 0, height: 4)
        snapshot.layer.shadowRadius = 8
        snapshot.layer.shadowOpacity = 0
        addSubview(snapshot)

        let session = SwiftGridRowMoveSession(section: section, row: row, snapshot: snapshot, touchOffset: touchY - snapshot.frame.minY, touchY: touchY)
        sgRowMoveSession = session

        UIView.animate(withDuration: 0.2) {
            snapshot.layer.shadowOpacity = 0.3
            snapshot.alpha = 0.95
        }

        layout.rowMove = SwiftGridLayout.RowMove(section: section, row: row, destination: row)
        delegate?.dataGridView(self, didBeginMovingRowAt: rowIndexPath(row, inSection: section))

        let displayLink = CADisplayLink(target: self, selector: #selector(SwiftGridView.autoScrollRowMove(_:)))
        displayLink.add(to: .main, forMode: .common)
        session.displayLink = displayLink
    }

    /// Follows the touch, which is in the grid's coordinates.
    func moveRow(touchY: CGFloat) {
        guard let session = sgRowMoveSession else {

            return
        }

        session.touchY = touchY
        positionRowMoveSnapshot(session)
        retargetRowMove(session)
    }

    /// Keeps the snapshot under the touch and inside the collection view.
    fileprivate func positionRowMoveSnapshot(_ session: SwiftGridRowMoveSession) {
        let area = collectionView.frame
        var frame = session.snapshot.frame
        frame.origin.y = min(max(session.touchY - session.touchOffset, area.minY - frame.height / 2), area.maxY - frame.height / 2)
        session.snapshot.frame = frame
    }

    /// Picks where the row would go: after every other movable row whose
    /// middle, where it is drawn now, lies above the snapshot's middle. As rows
    /// make room they move away from the snapshot, so it must travel past a
    /// row's middle to swap with it, and back past it to swap again.
    fileprivate func retargetRowMove(_ session: SwiftGridRowMoveSession) {
        let layout = sgCollectionViewLayout!
        let section = session.section
        let rowCount = numberOfRowsInSection(section)
        let frozenRowCount = layout.frozenRowCount(inSection: section)
        let offsets = layout.displayedRowOffsets(inSection: section)
        let snapshotMiddle = convert(CGPoint(x: 0, y: session.snapshot.frame.midY), to: collectionView).y - layout.rowsTop(inSection: section)

        var proposed = 0

        for position in 0..<rowCount where layout.row(displayedAt: position, inSection: section) != session.row {
            if (offsets[position] + offsets[position + 1]) / 2 < snapshotMiddle {
                proposed += 1
            }
        }

        proposed = min(max(proposed, frozenRowCount), rowCount - 1)

        var target = proposed

        if let delegate {
            let targetPath = delegate.dataGridView(
                self, targetIndexPathForMoveFromRowAt: rowIndexPath(session.row, inSection: section),
                toProposedIndexPath: rowIndexPath(proposed, inSection: section))

            // Moves stay in their section, clear of its frozen rows.
            guard targetPath.sgSection == section, targetPath.sgRow >= frozenRowCount, targetPath.sgRow < rowCount else {

                return
            }

            target = targetPath.sgRow
        }

        guard target != layout.rowMove?.destination else {

            return
        }

        collectionView.performBatchUpdates {
            layout.rowMove?.destination = target
        }
    }

    /// Scrolls while the touch is near the top or bottom of the rows, faster
    /// the closer it gets to the edge.
    @objc internal func autoScrollRowMove(_ displayLink: CADisplayLink) {
        guard let session = sgRowMoveSession else {
            displayLink.invalidate()

            return
        }

        let area = autoScrollArea
        let speed = Self.autoScrollSpeed(at: session.touchY, from: area.minY, to: area.maxY)
        let offsetY = autoScrolledOffsetY(speed: speed, inSection: session.section, area: area, displayLink: displayLink)

        guard offsetY != collectionView.contentOffset.y else {

            return
        }

        collectionView.contentOffset.y = offsetY
        retargetRowMove(session)
    }

    // MARK: - Auto-Scrolling

    /// Where cells scroll, in the grid's coordinates: inside the content inset,
    /// below the pinned grid header, above the pinned grid footer and right of
    /// the frozen columns.
    fileprivate var autoScrollArea: CGRect {
        let layout = sgCollectionViewLayout!
        let area = collectionView.frame.inset(by: collectionView.adjustedContentInset)
        let top = area.minY + layout.pinnedGridHeaderHeight
        let bottom = area.maxY - layout.pinnedGridFooterHeight
        let left = min(area.minX + layout.frozenColumnsWidth, area.maxX)

        return CGRect(x: left, y: top, width: area.maxX - left, height: max(bottom - top, 0))
    }

    /// How fast to scroll for a touch at `position`, from -1 to 1: faster the
    /// further it is into the zone by either edge, toward that edge, and 0
    /// outside the zones.
    static func autoScrollSpeed(at position: CGFloat, from low: CGFloat, to high: CGFloat) -> CGFloat {
        let zone = min(60, (high - low) / 4)

        guard zone > 0 else {

            return 0
        }

        if position < low + zone {

            return -(1 - max(position - low, 0) / zone)
        } else if position > high - zone {

            return 1 - max(high - position, 0) / zone
        }

        return 0
    }

    /// The vertical offset to scroll to at `speed` for one frame, up to 900
    /// points a second, and, given a section, no further than brings its rows
    /// below its frozen ones to the edge: what is dragged cannot leave it.
    /// Without one, within the content.
    fileprivate func autoScrolledOffsetY(speed: CGFloat, inSection section: Int?, area: CGRect, displayLink: CADisplayLink) -> CGFloat {
        let currentY = collectionView.contentOffset.y

        guard speed != 0 else {

            return currentY
        }

        let inset = collectionView.adjustedContentInset
        let step = speed * 900 * CGFloat(displayLink.targetTimestamp - displayLink.timestamp)

        guard let section else {
            let maxOffsetY = max(-inset.top, collectionView.contentSize.height + inset.bottom - collectionView.bounds.height)

            return min(max(currentY + step, -inset.top), maxOffsetY)
        }

        let layout = sgCollectionViewLayout!
        let offsets = layout.displayedRowOffsets(inSection: section)
        let rowsTop = layout.rowsTop(inSection: section)
        let sectionTop = rowsTop + offsets[layout.frozenRowCount(inSection: section)]
        let sectionBottom = rowsTop + offsets[offsets.count - 1]
        let minOffsetY = max(-inset.top, min(sectionTop - (area.minY - collectionView.frame.minY), currentY))
        let maxOffsetY = min(
            max(-inset.top, collectionView.contentSize.height + inset.bottom - collectionView.bounds.height),
            max(sectionBottom - (area.maxY - collectionView.frame.minY), currentY))

        return min(max(currentY + step, minOffsetY), maxOffsetY)
    }

    /// The horizontal offset to scroll to at `speed` for one frame, within the
    /// content.
    fileprivate func autoScrolledOffsetX(speed: CGFloat, displayLink: CADisplayLink) -> CGFloat {
        let currentX = collectionView.contentOffset.x

        guard speed != 0 else {

            return currentX
        }

        let inset = collectionView.adjustedContentInset
        let maxOffsetX = max(-inset.left, collectionView.contentSize.width + inset.right - collectionView.bounds.width)
        let step = speed * 900 * CGFloat(displayLink.targetTimestamp - displayLink.timestamp)

        return min(max(currentX + step, -inset.left), maxOffsetX)
    }

    /// Drops the row where it is headed, or, cancelled, back where it started.
    func endRowMove(cancelled: Bool) {
        guard let session = sgRowMoveSession else {

            return
        }

        sgRowMoveSession = nil
        session.displayLink?.invalidate()

        let layout = sgCollectionViewLayout!
        let section = session.section
        let source = session.row

        if cancelled, layout.rowMove?.destination != source {
            collectionView.performBatchUpdates {
                layout.rowMove?.destination = source
            }
        }

        let destination = layout.rowMove?.destination ?? source
        let landing = layout.layoutAttributesForItem(at: IndexPath(item: source * sgColumnCount, section: section))!.frame
        let visible = collectionView.bounds
        let landingFrame = convert(CGRect(x: visible.minX, y: landing.minY, width: visible.width, height: landing.height), from: collectionView)
        UIView.animate(
            withDuration: 0.25,
            animations: {
                session.snapshot.frame = landingFrame
                session.snapshot.layer.shadowOpacity = 0
                session.snapshot.alpha = 1
            },
            completion: { _ in
                self.finishRowMove(inSection: section, from: source, to: destination)
                session.snapshot.removeFromSuperview()
            })
    }

    /// Moves the row in the data source and shows the rows in their new order,
    /// selection following them.
    fileprivate func finishRowMove(inSection section: Int, from source: Int, to destination: Int) {
        let layout = sgCollectionViewLayout!

        let sourcePath = rowIndexPath(source, inSection: section)
        let destinationPath = rowIndexPath(destination, inSection: section)

        // A reload while the row was landing dropped the move: the row stays
        // where it started, and the delegate still hears that the move ended.
        guard layout.rowMove?.section == section, layout.rowMove?.row == source else {
            delegate?.dataGridView(self, didEndMovingRowAt: sourcePath, to: sourcePath)

            return
        }

        guard source != destination else {
            layout.rowMove = nil
            delegate?.dataGridView(self, didEndMovingRowAt: sourcePath, to: sourcePath)

            return
        }

        let columns = sgColumnCount
        let rows = min(source, destination)...max(source, destination)
        let selected = (collectionView.indexPathsForSelectedItems ?? []).filter { $0.section == section && rows.contains($0.item / columns) }
        let reselected = selected.map {
            IndexPath(item: layout.displayedRow($0.item / columns, inSection: section) * columns + $0.item % columns, section: section)
        }

        for indexPath in selected {
            collectionView.deselectItem(at: indexPath, animated: false)
        }

        dataSource?.dataGridView(self, moveRowAt: sourcePath, to: destinationPath)

        // The rows between the two places now hold other data, so a range over
        // any of them no longer covers what the user chose.
        if let range = sgCollectionViewLayout.selectedRange, let covered = self.rows(of: range, inSection: section), covered.overlaps(rows) {
            changeSelectedRange(to: nil)
        }

        // Rows may differ in height, so their offsets are rebuilt.
        layout.rowMove = nil
        layout.resetCachedParameters(false)

        let items = rows.flatMap { row in (0..<columns).map { IndexPath(item: row * columns + $0, section: section) } }

        UIView.performWithoutAnimation {
            collectionView.reloadItems(at: items)
        }

        for indexPath in reselected {
            collectionView.selectItem(at: indexPath, animated: false, scrollPosition: [])
        }

        delegate?.dataGridView(self, didEndMovingRowAt: sourcePath, to: destinationPath)
    }

    /// Ends a move at once, leaving the row where it started, when the rows it
    /// was moving among may have changed.
    fileprivate func abandonRowMove() {
        guard let session = sgRowMoveSession else {
            sgCollectionViewLayout.rowMove = nil

            return
        }

        sgRowMoveSession = nil
        session.displayLink?.invalidate()
        session.snapshot.removeFromSuperview()
        sgCollectionViewLayout.rowMove = nil

        // Cancel the touch, so the recognizer starts afresh.
        sgRowMoveRecognizer.isEnabled = false
        sgRowMoveRecognizer.isEnabled = isReorderingRows

        delegate?.dataGridView(
            self, didEndMovingRowAt: rowIndexPath(session.row, inSection: session.section), to: rowIndexPath(session.row, inSection: session.section))
    }

    // MARK: - Selecting a Range with VoiceOver

    /// A way to stretch the selected range by a cell, from VoiceOver.
    enum RangeStep: CaseIterable {
        case up, down, left, right

        var name: String {
            switch self {
            case .up: SwiftGridView.localized("ExtendSelectionUp", "Extend Selection Up")
            case .down: SwiftGridView.localized("ExtendSelectionDown", "Extend Selection Down")
            case .left: SwiftGridView.localized("ExtendSelectionLeft", "Extend Selection Left")
            case .right: SwiftGridView.localized("ExtendSelectionRight", "Extend Selection Right")
            }
        }
    }

    /// The actions VoiceOver offers on a cell in the selected range: one for
    /// each way its moving corner can go, as Shift and an arrow key would in a
    /// spreadsheet. None for a cell outside it, or outside range mode.
    func rangeAccessibilityActions(for cell: UICollectionViewCell) -> [UIAccessibilityCustomAction] {
        guard selectionMode == .range, let range = sgCollectionViewLayout.selectedRange, let itemPath = collectionView.indexPath(for: cell),
            range.contains(convertCVIndexPathToSGIndexPath(itemPath))
        else {

            return []
        }

        return RangeStep.allCases.compactMap { step in
            guard steppedRange(range, step) != nil else {

                return nil
            }

            return UIAccessibilityCustomAction(name: step.name) { [weak self] _ in

                return self?.stepSelectedRange(step) ?? false
            }
        }
    }

    /// The range with its moving corner a cell further in `step`'s direction,
    /// or nil if it is already at the edge of the grid.
    fileprivate func steppedRange(_ range: SwiftGridSelectionRange, _ step: RangeStep) -> SwiftGridSelectionRange? {
        let end = range.end
        var section = end.sgSection
        var row = end.sgRow + (step == .down ? 1 : step == .up ? -1 : 0)
        let column = end.sgColumn + (step == .right ? 1 : step == .left ? -1 : 0)

        // Past a section's first or last row, go on into the next section with
        // rows, if there is one.
        if row < 0, let previous = (0..<section).last(where: { numberOfRowsInSection($0) > 0 }) {
            section = previous
            row = numberOfRowsInSection(previous) - 1
        } else if row >= numberOfRowsInSection(section), let next = (section + 1..<sgSectionCount).first(where: { numberOfRowsInSection($0) > 0 }) {
            section = next
            row = 0
        }

        let stepped = SwiftGridSelectionRange(anchor: range.anchor, end: IndexPath(forSGRow: row, atColumn: column, inSection: section))

        return fittedRange(stepped).flatMap { $0 == range ? nil : $0 }
    }

    /// Stretches the selected range a cell, as one VoiceOver action: the
    /// delegate hears it changed and that the user finished, the moving corner
    /// is scrolled into view, and VoiceOver moves there and says how big the
    /// range now is.
    @discardableResult
    func stepSelectedRange(_ step: RangeStep) -> Bool {
        guard selectionMode == .range, let range = sgCollectionViewLayout.selectedRange, let stepped = steppedRange(range, step) else {

            return false
        }

        changeSelectedRange(to: stepped)
        delegate?.dataGridView(self, didFinishSelectingRange: stepped)
        revealCell(at: stepped.end)
        collectionView.layoutIfNeeded()

        let cell = collectionView.cellForItem(at: reverseIndexPathConversion(stepped.end))
        UIAccessibility.post(notification: .layoutChanged, argument: cell)
        announceSelectedRange(stepped)

        return true
    }

    /// What VoiceOver hears, from the app's `SwiftGridView` strings table if
    /// it has one, or else in English. Keys are prefixed `SwiftGridView.`.
    nonisolated static func localized(_ key: String, _ english: String) -> String {

        return Bundle.main.localizedString(forKey: "SwiftGridView." + key, value: english, table: "SwiftGridView")
    }

    /// A count in words, as `"%d rows"` in the strings table: a `.stringsdict`
    /// entry there gives each language its plural forms. Without one, English
    /// picks between its two.
    nonisolated static func localizedCount(_ key: String, _ count: Int, one: String, other: String) -> String {

        return String.localizedStringWithFormat(localized(key, count == 1 ? one : other), count)
    }

    /// How VoiceOver describes a range: its size in rows, through every
    /// section it reaches, and columns.
    func accessibilityDescription(of range: SwiftGridSelectionRange) -> String {
        let rowCount = range.sections.reduce(0) { $0 + (rows(of: range, inSection: $1)?.count ?? 0) }

        return Self.accessibilityDescription(rows: rowCount, columns: range.columns.count)
    }

    /// How VoiceOver describes a range of so many rows and columns.
    static func accessibilityDescription(rows rowCount: Int, columns columnCount: Int) -> String {
        guard rowCount * columnCount > 1 else {

            return localized("OneCellSelected", "1 cell selected")
        }

        let rows = localizedCount("Rows", rowCount, one: "%d row", other: "%d rows")
        let columns = localizedCount("Columns", columnCount, one: "%d column", other: "%d columns")
        let cells = localizedCount("Cells", rowCount * columnCount, one: "%d cell", other: "%d cells")

        return String(format: localized("RangeSelected", "%1$@ by %2$@ selected, %3$@"), rows, columns, cells)
    }

    /// Says the range's size to VoiceOver once it has said what it was already
    /// saying.
    fileprivate func announceSelectedRange(_ range: SwiftGridSelectionRange) {
        UIAccessibility.post(
            notification: .announcement,
            argument: NSAttributedString(string: accessibilityDescription(of: range), attributes: [.accessibilitySpeechQueueAnnouncement: true]))
    }

    /// Scrolls just enough for a cell to show whole beside the frozen rows and
    /// columns and the pinned headers and footers; a frozen one stays put.
    fileprivate func revealCell(at indexPath: IndexPath) {
        guard isValidCellIndexPath(indexPath) else {

            return
        }

        let itemPath = reverseIndexPathConversion(indexPath)
        let layout = sgCollectionViewLayout!
        let visible = layout.unobscuredVisibleRect.origin
        // Where the top left of the visible area would be with the cell at
        // each edge: anywhere between the two keeps it whole.
        let first = layout.rectForItem(at: itemPath, atScrollPosition: [.top, .left]).origin
        let last = layout.rectForItem(at: itemPath, atScrollPosition: [.bottom, .right]).origin
        let x = min(max(visible.x, min(first.x, last.x)), max(first.x, last.x))
        let y = min(max(visible.y, min(first.y, last.y)), max(first.y, last.y))

        guard x != visible.x || y != visible.y else {

            return
        }

        let inset = collectionView.adjustedContentInset
        collectionView.setContentOffset(
            boundedContentOffset(CGPoint(x: x - inset.left, y: y - inset.top), clampingX: true, clampingY: true), animated: false)
    }

    // MARK: - Selecting a Range

    /// Selects a range, cut back to fit the grid, and tells the delegate if it
    /// changed.
    fileprivate func changeSelectedRange(to range: SwiftGridSelectionRange?) {
        let fitted = range.flatMap(fittedRange(_:))

        guard fitted != sgCollectionViewLayout.selectedRange else {

            return
        }

        sgCollectionViewLayout.selectedRange = fitted
        delegate?.dataGridView(self, didChangeSelectedRange: fitted)
    }

    /// A range with its corners moved into their sections' rows and the
    /// grid's columns, or nil if a corner's section has no cells.
    fileprivate func fittedRange(_ range: SwiftGridSelectionRange) -> SwiftGridSelectionRange? {
        guard dataSource != nil else {

            return nil
        }

        let sectionCount = collectionView.numberOfSections
        let columnCount = sgColumnCount

        func fit(_ indexPath: IndexPath) -> IndexPath? {
            let section = indexPath.sgSection

            guard section >= 0, section < sectionCount, columnCount > 0 else {

                return nil
            }

            let rowCount = numberOfRowsInSection(section)

            guard rowCount > 0 else {

                return nil
            }

            return IndexPath(
                forSGRow: min(max(indexPath.sgRow, 0), rowCount - 1), atColumn: min(max(indexPath.sgColumn, 0), columnCount - 1),
                inSection: section)
        }

        guard let anchor = fit(range.anchor), let end = fit(range.end) else {

            return nil
        }

        return SwiftGridSelectionRange(anchor: anchor, end: end)
    }

    /// The handle of the selected range within reach of a point in content
    /// coordinates, the nearer if both are: 0 at the top-left corner, 1 at the
    /// bottom-right.
    func rangeHandle(at point: CGPoint) -> Int? {
        guard let range = sgCollectionViewLayout.selectedRange else {

            return nil
        }

        let reach = max(22, sgCollectionViewLayout.selectedRangeStyle.handleDiameter / 2 + 10)
        var nearest: (handle: Int, distance: CGFloat)?

        for handle in 0..<2 {
            let corner = handle == 0 ? range.topLeft : range.bottomRight
            let attributes = sgCollectionViewLayout.layoutAttributesForRangeHandle(at: IndexPath(item: handle, section: corner.sgSection))

            guard !attributes.isHidden else {

                continue
            }

            let frame = attributes.frame
            let distance = hypot(frame.midX - point.x, frame.midY - point.y)

            if distance <= reach, distance < nearest?.distance ?? .greatestFiniteMagnitude {
                nearest = (handle, distance)
            }
        }

        return nearest?.handle
    }

    /// Whether a range recognizer may begin: a finger or pencil only on a
    /// handle, a pointer's primary button also on a cell.
    func rangeGestureShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard selectionMode == .range, allowsSelection, !suppressesSelectionForZoom, sgRowMoveSession == nil, dataSource != nil else {

            return false
        }

        let point = recognizer.location(in: collectionView)
        let begins: Bool

        if recognizer === sgRangePointerRecognizer {
            begins = recognizer.buttonMask == .primary && (rangeHandle(at: point) != nil || indexPathForItem(at: point) != nil)
        } else {
            begins = rangeHandle(at: point) != nil
        }

        sgRangeGestureStart = begins ? point : nil

        return begins
    }

    @objc internal func handleRangeGesture(_ recognizer: UILongPressGestureRecognizer) {
        let touch = recognizer.location(in: self)

        switch recognizer.state {
        case .began:
            // Pick up what was under the touch when it came down, then follow
            // it to where it is now.
            let start = sgRangeGestureStart ?? convert(touch, to: collectionView)
            sgRangeGestureStart = nil
            beginRangeDrag(at: start, touch: convert(start, from: collectionView), extending: recognizer.modifierFlags.contains(.shift))
            dragRange(touch: touch)
        case .changed:
            dragRange(touch: touch)
        case .ended:
            endRangeDrag(finished: true)
        default:
            endRangeDrag()
        }
    }

    /**
     Starts stretching the range from a point in content coordinates: from a
     handle there, its opposite corner staying put; otherwise from the cell
     there, which a pointer click selects, or with shift held stretches the
     range to.

     - Parameter point: Where the drag starts, in content coordinates.
     - Parameter touch: The same point in the grid's coordinates.
     - Parameter extending: Whether to stretch the range to the cell rather
       than select it.
     */
    func beginRangeDrag(at point: CGPoint, touch: CGPoint, extending: Bool = false) {
        guard sgRangeDragSession == nil else {

            return
        }

        // A handle sits on a corner shared by four cells: track the middle of
        // its own corner cell instead, as far from the touch as it started.
        var offset = CGVector.zero
        // The corner staying put. A handle's is kept in the session alone: the
        // range is only re-anchored once the drag changes which cells it covers,
        // so picking up a handle reports no change.
        var anchor: IndexPath?
        // Whether the drag selects whole rows, having started on a frozen cell.
        var wholeRows = false

        if let handle = rangeHandle(at: point), let range = sgCollectionViewLayout.selectedRange {
            anchor = handle == 0 ? range.bottomRight : range.topLeft
            let corner = handle == 0 ? range.topLeft : range.bottomRight

            if let frame = rectForCell(at: corner) {
                offset = CGVector(dx: frame.midX - point.x, dy: frame.midY - point.y)
            }
        } else if let cell = indexPathForItem(at: point) {
            wholeRows = selectsRowFromFrozenColumn(cell)

            if extending, let range = sgCollectionViewLayout.selectedRange {
                changeSelectedRange(to: wholeRows ? rangeForRows(from: range.anchor, through: cell) : SwiftGridSelectionRange(anchor: range.anchor, end: cell))
            } else {
                changeSelectedRange(to: wholeRows ? rangeForRows(from: cell, through: cell) : SwiftGridSelectionRange(cell: cell))
                delegate?.dataGridView(self, didSelectCellAtIndexPath: cell)
            }
        }

        guard let range = sgCollectionViewLayout.selectedRange else {

            return
        }

        let session = SwiftGridRangeDragSession(anchor: anchor ?? range.anchor, touch: touch, offset: offset)
        session.wholeRows = wholeRows
        let displayLink = CADisplayLink(target: self, selector: #selector(SwiftGridView.autoScrollRangeDrag(_:)))
        displayLink.add(to: .main, forMode: .common)
        session.displayLink = displayLink
        sgRangeDragSession = session
    }

    /// Stretches the range to the cell nearest the touch, in the grid's
    /// coordinates, in any section.
    func dragRange(touch: CGPoint) {
        guard let session = sgRangeDragSession else {

            return
        }

        session.touch = touch
        stretchRange(session)
    }

    fileprivate func stretchRange(_ session: SwiftGridRangeDragSession) {
        // Look among the cells the user can see: past the edges, or over a
        // pinned header or footer, the nearest visible row or column counts.
        let scrollArea = autoScrollArea
        let area = collectionView.frame.inset(by: collectionView.adjustedContentInset)
        let touch = CGPoint(
            x: min(max(session.touch.x + session.offset.dx, area.minX + 0.5), area.maxX - 0.5),
            y: min(max(session.touch.y + session.offset.dy, scrollArea.minY + 0.5), max(scrollArea.maxY - 0.5, scrollArea.minY + 0.5)))
        guard let itemPath = sgCollectionViewLayout.cellIndexPath(nearest: convert(touch, to: collectionView)) else {

            return
        }

        let cell = convertCVIndexPathToSGIndexPath(itemPath)

        guard
            let stretched = session.wholeRows
                ? rangeForRows(from: session.anchor, through: cell) : SwiftGridSelectionRange(anchor: session.anchor, end: cell)
        else {

            return
        }

        // The same cells with the corners named the other way round is no change.
        if let range = sgCollectionViewLayout.selectedRange, range.topLeft == stretched.topLeft, range.bottomRight == stretched.bottomRight {

            return
        }

        changeSelectedRange(to: stretched)
    }

    /// Ends stretching the range, leaving it as it is. When the user lets go,
    /// rather than a reload or a mode change cutting the drag short, the
    /// delegate hears they have finished selecting.
    func endRangeDrag(finished: Bool = false) {
        guard let session = sgRangeDragSession else {

            return
        }

        session.displayLink?.invalidate()
        sgRangeDragSession = nil

        if finished, let range = sgCollectionViewLayout.selectedRange {
            delegate?.dataGridView(self, didFinishSelectingRange: range)
        }
    }

    /// Scrolls while the touch is near an edge of the cells, then stretches the
    /// range to what came into view.
    @objc internal func autoScrollRangeDrag(_ displayLink: CADisplayLink) {
        guard let session = sgRangeDragSession else {
            displayLink.invalidate()

            return
        }

        let area = autoScrollArea
        let offset = CGPoint(
            x: autoScrolledOffsetX(speed: Self.autoScrollSpeed(at: session.touch.x, from: area.minX, to: area.maxX), displayLink: displayLink),
            y: autoScrolledOffsetY(
                speed: Self.autoScrollSpeed(at: session.touch.y, from: area.minY, to: area.maxY), inSection: nil,
                area: area, displayLink: displayLink))

        guard offset != collectionView.contentOffset else {

            return
        }

        collectionView.contentOffset = offset
        stretchRange(session)
    }

    // MARK: - Selecting Rows and Columns

    /// Whether a tap on a cell selects its row: in range mode, with
    /// ``selectsRowsFromFrozenColumns`` on, for a cell in a frozen column.
    fileprivate func selectsRowFromFrozenColumn(_ cell: IndexPath) -> Bool {

        return selectionMode == .range && selectsRowsFromFrozenColumns
            && cell.sgColumn < collectionView(collectionView, numberOfFrozenColumnsForLayout: sgCollectionViewLayout)
    }

    /**
     Selects a grid header's column, or a grouped header's columns, through every section, when a tap on it does in
     range mode, and tells the delegate of the tap as before. Each tap selects; a header doesn't stay selected itself.

     - Returns: Whether the tap was taken as selecting columns.
     */
    fileprivate func selectColumns(from reusableView: SwiftGridReusableView, at indexPath: IndexPath) -> Bool {
        guard selectionMode == .range, selectsColumnsFromHeaders, allowsSelection, dataSource != nil else {

            return false
        }

        let columns: ClosedRange<Int>

        switch reusableView.elementKind {
        case SwiftGridElementKindHeader:
            columns = indexPath.sgColumn...indexPath.sgColumn
        case SwiftGridElementKindGroupedHeader:
            let grouping = groupedColumns[indexPath.sgColumn]
            columns = grouping[0]...max(grouping[1], grouping[0])
        default:
            return false
        }

        reusableView.selected = false

        // A shift-click stretches the range from its anchor's column to the
        // far side of the tapped columns.
        let range: SwiftGridSelectionRange?

        if reusableView.sgLastModifierFlags.contains(.shift), let current = sgCollectionViewLayout.selectedRange {
            let anchorColumn = current.anchor.sgColumn
            range = columnRange(from: anchorColumn, to: columns.upperBound >= anchorColumn ? columns.upperBound : columns.lowerBound)
        } else {
            range = columnRange(from: columns.lowerBound, to: columns.upperBound)
        }

        changeSelectedRange(to: range)

        if reusableView.elementKind == SwiftGridElementKindGroupedHeader {
            delegate?.dataGridView(self, didSelectGroupedHeader: groupedColumns[indexPath.sgColumn], at: indexPath.sgColumn)
        } else {
            delegate?.dataGridView(self, didSelectHeaderAtIndexPath: indexPath)
        }

        if let selected = sgCollectionViewLayout.selectedRange {
            delegate?.dataGridView(self, didFinishSelectingRange: selected)
            announceSelectedRange(selected)
        }

        return true
    }

    // MARK: - SwiftGridReusableViewDelegate Methods

    /// Internal to SwiftGridView, do not use
    open func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didSelectViewAtIndexPath indexPath: IndexPath) {
        guard !suppressesSelectionForZoom else {
            restoreTrackedSelection(of: reusableView)

            return
        }

        if selectColumns(from: reusableView, at: indexPath) {

            return
        }

        switch (reusableView.elementKind) {
        case SwiftGridElementKindSectionHeader:
            selectReusableViewOfKind(reusableView.elementKind, atIndexPath: reusableView.indexPath as IndexPath)

            if (rowSelectionEnabled) {
                toggleSelectedOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, selected: true)
            }

            delegate?.dataGridView(self, didSelectSectionHeaderAtIndexPath: indexPath)
            break
        case SwiftGridElementKindSectionFooter:
            selectReusableViewOfKind(reusableView.elementKind, atIndexPath: reusableView.indexPath as IndexPath)

            if (rowSelectionEnabled) {
                toggleSelectedOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, selected: true)
            }

            delegate?.dataGridView(self, didSelectSectionFooterAtIndexPath: indexPath)
            break
        case SwiftGridElementKindHeader:
            selectReusableViewOfKind(reusableView.elementKind, atIndexPath: indexPath)

            delegate?.dataGridView(self, didSelectHeaderAtIndexPath: indexPath)
            break
        case SwiftGridElementKindGroupedHeader:
            selectReusableViewOfKind(reusableView.elementKind, atIndexPath: indexPath)

            delegate?.dataGridView(self, didSelectGroupedHeader: groupedColumns[indexPath.sgColumn], at: indexPath.sgColumn)
            break
        case SwiftGridElementKindFooter:
            selectReusableViewOfKind(reusableView.elementKind, atIndexPath: indexPath)

            delegate?.dataGridView(self, didSelectFooterAtIndexPath: indexPath)
            break
        default:
            break
        }
    }

    /// Internal to SwiftGridView, do not use
    open func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didDeselectViewAtIndexPath indexPath: IndexPath) {
        guard !suppressesSelectionForZoom else {
            restoreTrackedSelection(of: reusableView)

            return
        }

        if selectColumns(from: reusableView, at: indexPath) {

            return
        }

        switch (reusableView.elementKind) {
        case SwiftGridElementKindSectionHeader:
            deselectReusableViewOfKind(reusableView.elementKind, atIndexPath: reusableView.indexPath as IndexPath)

            if (rowSelectionEnabled) {
                toggleSelectedOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, selected: false)
            }

            delegate?.dataGridView(self, didDeselectSectionHeaderAtIndexPath: indexPath)
            break
        case SwiftGridElementKindSectionFooter:
            deselectReusableViewOfKind(reusableView.elementKind, atIndexPath: reusableView.indexPath as IndexPath)

            if (rowSelectionEnabled) {
                toggleSelectedOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, selected: false)
            }

            delegate?.dataGridView(self, didDeselectSectionFooterAtIndexPath: indexPath)
            break
        case SwiftGridElementKindHeader:
            deselectReusableViewOfKind(reusableView.elementKind, atIndexPath: indexPath)

            delegate?.dataGridView(self, didDeselectHeaderAtIndexPath: indexPath)
            break
        case SwiftGridElementKindGroupedHeader:
            deselectReusableViewOfKind(reusableView.elementKind, atIndexPath: indexPath)

            delegate?.dataGridView(self, didDeselectGroupedHeader: groupedColumns[indexPath.sgColumn], at: indexPath.sgColumn)
            break
        case SwiftGridElementKindFooter:
            deselectReusableViewOfKind(reusableView.elementKind, atIndexPath: indexPath)

            delegate?.dataGridView(self, didDeselectFooterAtIndexPath: indexPath)
            break
        default:
            break
        }
    }

    /// Internal to SwiftGridView, do not use
    open func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didHighlightViewAtIndexPath indexPath: IndexPath) {
        guard !suppressesSelectionForZoom else {
            restoreTrackedSelection(of: reusableView)

            return
        }

        switch (reusableView.elementKind) {
        case SwiftGridElementKindSectionHeader:

            if (rowSelectionEnabled) {
                toggleHighlightOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, highlighted: true)
            }
            break
        case SwiftGridElementKindSectionFooter:

            if (rowSelectionEnabled) {
                toggleHighlightOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, highlighted: true)
            }
            break
        case SwiftGridElementKindHeader:
            break
        case SwiftGridElementKindGroupedHeader:
            break
        case SwiftGridElementKindFooter:
            break
        default:
            break
        }
    }

    /// Internal to SwiftGridView, do not use
    open func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didUnhighlightViewAtIndexPath indexPath: IndexPath) {
        guard !suppressesSelectionForZoom else {
            restoreTrackedSelection(of: reusableView)

            return
        }

        switch (reusableView.elementKind) {
        case SwiftGridElementKindSectionHeader:

            if (rowSelectionEnabled) {
                toggleHighlightOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, highlighted: false)
            }
            break
        case SwiftGridElementKindSectionFooter:

            if (rowSelectionEnabled) {
                toggleHighlightOnReusableViewRowOfKind(reusableView.elementKind, atIndexPath: indexPath, highlighted: false)
            }
            break
        case SwiftGridElementKindHeader:
            break
        case SwiftGridElementKindGroupedHeader:
            break
        case SwiftGridElementKindFooter:
            break
        default:
            break
        }
    }

    fileprivate func toggleSelectedOnReusableViewRowOfKind(_ kind: String, atIndexPath indexPath: IndexPath, selected: Bool) {
        for columnIndex in 0..<sgCollectionViewLayout.numberOfViews(ofKind: kind, inSection: indexPath.sgSection) {
            let sgPath = IndexPath.init(forSGRow: indexPath.sgRow, atColumn: columnIndex, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)

            if (selected) {
                selectReusableViewOfKind(kind, atIndexPath: sgPath)
            } else {
                deselectReusableViewOfKind(kind, atIndexPath: sgPath)
            }

            guard let reusableView = collectionView.supplementaryView(forElementKind: kind, at: itemPath) as? SwiftGridReusableView
            else {
                continue
            }

            reusableView.selected = selected
        }
    }

    fileprivate func selectReusableViewOfKind(_ kind: String, atIndexPath indexPath: IndexPath) {
        switch (kind) {
        case SwiftGridElementKindSectionHeader:
            selectedSectionHeaders[indexPath] = true
            break
        case SwiftGridElementKindSectionFooter:
            selectedSectionFooters[indexPath] = true
            break
        case SwiftGridElementKindHeader:
            selectedHeaders[indexPath] = true
            break
        case SwiftGridElementKindGroupedHeader:
            selectedGroupedHeaders[indexPath] = true
            break
        case SwiftGridElementKindFooter:
            selectedFooters[indexPath] = true
            break
        default:
            break
        }
    }

    fileprivate func deselectReusableViewOfKind(_ kind: String, atIndexPath indexPath: IndexPath) {
        switch (kind) {
        case SwiftGridElementKindSectionHeader:
            selectedSectionHeaders.removeObject(forKey: indexPath)
            break
        case SwiftGridElementKindSectionFooter:
            selectedSectionFooters.removeObject(forKey: indexPath)
            break
        case SwiftGridElementKindHeader:
            selectedHeaders.removeObject(forKey: indexPath)
            break
        case SwiftGridElementKindGroupedHeader:
            selectedGroupedHeaders.removeObject(forKey: indexPath)
            break
        case SwiftGridElementKindFooter:
            selectedFooters.removeObject(forKey: indexPath)
            break
        default:
            break
        }
    }

    fileprivate func toggleHighlightOnReusableViewRowOfKind(_ kind: String, atIndexPath indexPath: IndexPath, highlighted: Bool) {
        for columnIndex in 0..<sgCollectionViewLayout.numberOfViews(ofKind: kind, inSection: indexPath.sgSection) {
            let sgPath = IndexPath.init(forSGRow: indexPath.sgRow, atColumn: columnIndex, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)
            guard let reusableView = collectionView.supplementaryView(forElementKind: kind, at: itemPath) as? SwiftGridReusableView
            else {
                continue
            }

            reusableView.highlighted = highlighted
        }
    }

    // MARK: - SwiftGridLayoutDelegate Methods

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAtIndexPath indexPath: IndexPath
    ) -> CGSize {
        let convertedPath: IndexPath = convertCVIndexPathToSGIndexPath(indexPath)
        let colWidth: CGFloat = delegate!.dataGridView(self, widthOfColumnAtIndex: convertedPath.sgColumn)
        let rowHeight: CGFloat = delegate!.dataGridView(self, heightOfRowAtIndexPath: convertedPath)

        return CGSize(width: colWidth, height: rowHeight)
    }

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, heightFor row: Int, at indexPath: IndexPath
    ) -> CGFloat {
        let convertedPath: IndexPath = IndexPath(forSGRow: row, atColumn: 0, inSection: indexPath.section)

        return delegate!.dataGridView(self, heightOfRowAtIndexPath: convertedPath)
    }

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, heightForSupplementaryViewOfKind kind: String,
        atIndexPath indexPath: IndexPath
    ) -> CGFloat {
        var rowHeight: CGFloat = 0

        switch (kind) {
        case SwiftGridElementKindHeader:
            if let delegateHeight = delegate?.heightForGridHeaderInDataGridView(self) {
                if delegateHeight > 0 {
                    rowHeight = delegateHeight
                }
            }
            break
        case SwiftGridElementKindFooter:
            if let delegateHeight = delegate?.heightForGridFooterInDataGridView(self) {
                if (delegateHeight > 0) {
                    rowHeight = delegateHeight
                }
            }
            break
        case SwiftGridElementKindSectionHeader:
            if let delegateHeight = delegate?.dataGridView(self, heightOfHeaderInSection: indexPath.section) {
                if (delegateHeight > 0) {
                    rowHeight = delegateHeight
                }
            }
            break
        case SwiftGridElementKindSectionFooter:
            if let delegateHeight = delegate?.dataGridView(self, heightOfFooterInSection: indexPath.section) {
                if (delegateHeight > 0) {
                    rowHeight = delegateHeight
                }
            }
            break
        case SwiftGridElementKindGroupedHeader:
            if let delegateHeight = delegate?.heightForGridHeaderInDataGridView(self) {
                if (delegateHeight > 0) {
                    rowHeight = delegateHeight
                }
            }
            break
        default:
            rowHeight = 0
            break
        }

        return rowHeight
    }

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForSupplementaryViewOfKind kind: String,
        atIndexPath indexPath: IndexPath
    ) -> CGSize {
        var colWidth: CGFloat = 0.0
        let rowHeight: CGFloat = self.collectionView(
            collectionView, layout: collectionViewLayout, heightForSupplementaryViewOfKind: kind, atIndexPath: indexPath)

        if (indexPath.count != 0 && kind != SwiftGridElementKindGroupedHeader) {
            colWidth = delegate!.dataGridView(self, widthOfColumnAtIndex: indexPath.row)
        } else if kind == SwiftGridElementKindGroupedHeader {
            let grouping = groupedColumns[indexPath.item]

            for column in grouping[0]...grouping[1] {
                colWidth += delegate!.dataGridView(self, widthOfColumnAtIndex: column)
            }
        }

        return CGSize(width: colWidth, height: rowHeight)
    }

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, numberOfRowsInSection sectionIndex: Int
    ) -> Int {

        return numberOfRowsInSection(sectionIndex)
    }

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, numberOfFrozenRowsInSection sectionIndex: Int
    ) -> Int {

        if let frozenRows = dataSource?.dataGridView(self, numberOfFrozenRowsInSection: sectionIndex) {

            return frozenRows
        }

        return 0
    }

    internal func collectionView(_ collectionView: UICollectionView, numberOfColumnsForLayout collectionViewLayout: UICollectionViewLayout) -> Int {

        return sgColumnCount
    }

    internal func collectionView(_ collectionView: UICollectionView, groupedColumnsForLayout collectionViewLayout: UICollectionViewLayout) -> [[Int]] {

        return groupedColumns
    }

    internal func collectionView(_ collectionView: UICollectionView, numberOfFrozenColumnsForLayout collectionViewLayout: UICollectionViewLayout) -> Int {

        if let frozenCount = dataSource?.numberOfFrozenColumnsInDataGridView(self) {

            return frozenCount
        } else {

            return 0
        }
    }

    internal func collectionView(_ collectionView: UICollectionView, totalColumnWidthForLayout collectionViewLayout: UICollectionViewLayout) -> CGFloat {

        return sgColumnWidth
    }

    internal func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, widthOfColumnAtIndex columnIndex: Int)
        -> CGFloat
    {

        return delegate!.dataGridView(self, widthOfColumnAtIndex: columnIndex)
    }

    internal func collectionView(
        _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, spanOfSupplementaryViewOfKind kind: String,
        inSection section: Int
    ) -> SwiftGridSpan {
        guard let dataSource else {

            return .perColumn
        }

        switch kind {
        case SwiftGridElementKindSectionHeader:
            return dataSource.dataGridView(self, spanOfHeaderInSection: section)
        case SwiftGridElementKindSectionFooter:
            return dataSource.dataGridView(self, spanOfFooterInSection: section)
        case SwiftGridElementKindFooter:
            return dataSource.spanOfGridFooterInDataGridView(self)
        default:
            return .perColumn
        }
    }

    // MARK: - UICollectionView DataSource

    /// Internal to SwiftGridView, do not use
    open func numberOfSections(in collectionView: UICollectionView) -> Int {

        return sgSectionCount
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        let numberOfCells: Int = sgColumnCount * numberOfRowsInSection(section)

        return numberOfCells
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = dataSource!.dataGridView(self, cellAtIndexPath: convertCVIndexPathToSGIndexPath(indexPath))

        return cell
    }

    // TODO: Make this more fail friendly?
    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath)
        -> UICollectionReusableView
    {
        if kind == SwiftGridElementKindRangeHandle {

            return collectionView.dequeueReusableSupplementaryView(
                ofKind: kind, withReuseIdentifier: SwiftGridRangeHandleView.reuseIdentifier, for: indexPath)
        }

        var reusableView: SwiftGridReusableView
        let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)

        switch (kind) {
        case SwiftGridElementKindSectionHeader:
            reusableView = dataSource!.dataGridView(self, sectionHeaderCellAtIndexPath: convertedPath)
            reusableView.selected = selectedSectionHeaders[convertedPath] != nil ? true : false
            break
        case SwiftGridElementKindSectionFooter:
            reusableView = dataSource!.dataGridView(self, sectionFooterCellAtIndexPath: convertedPath)
            reusableView.selected = selectedSectionFooters[convertedPath] != nil ? true : false
            break
        case SwiftGridElementKindHeader:
            reusableView = dataSource!.dataGridView(self, gridHeaderViewForColumn: convertedPath.sgColumn)
            reusableView.selected = selectedHeaders[convertedPath] != nil ? true : false
            break
        case SwiftGridElementKindGroupedHeader:
            reusableView = dataSource!.dataGridView(self, groupedHeaderViewFor: groupedColumns[indexPath.item], at: indexPath.item)
            reusableView.selected = selectedGroupedHeaders[convertedPath] != nil ? true : false
            break
        case SwiftGridElementKindFooter:
            reusableView = dataSource!.dataGridView(self, gridFooterViewForColumn: convertedPath.sgColumn)
            reusableView.selected = selectedFooters[convertedPath] != nil ? true : false
            break
        default:
            reusableView = SwiftGridReusableView.init(frame: CGRect.zero)
            break
        }

        reusableView.delegate = self
        reusableView.indexPath = convertedPath
        reusableView.elementKind = kind

        return reusableView
    }

    // MARK: - UICollectionView Delegate

    open func selectColumnAtIndexPath(_ indexPath: IndexPath, animated: Bool, includeHeader: Bool = true) {
        guard indexPath.sgRow >= 0,
            indexPath.sgRow < numberOfRowsInSection(indexPath.sgSection)
        else {
            return
        }

        if includeHeader {
            selectHeaderAtIndexPath(indexPath)
        }

        for rowIndex in 0...(numberOfRowsInSection(indexPath.sgSection) - 1) {
            let sgPath = IndexPath.init(forSGRow: rowIndex, atColumn: indexPath.sgColumn, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)
            collectionView.selectItem(at: itemPath, animated: animated, scrollPosition: UICollectionView.ScrollPosition())
        }
    }

    open func deselectColumnAtIndexPath(_ indexPath: IndexPath, animated: Bool, includeHeader: Bool = true) {
        guard indexPath.sgRow >= 0,
            indexPath.sgRow < numberOfRowsInSection(indexPath.sgSection)
        else {
            return
        }

        if includeHeader {
            deselectHeaderAtIndexPath(indexPath)
        }

        for rowIndex in 0...(numberOfRowsInSection(indexPath.sgSection) - 1) {
            let sgPath = IndexPath.init(forSGRow: rowIndex, atColumn: indexPath.sgColumn, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)
            collectionView.deselectItem(at: itemPath, animated: animated)
        }
    }

    open func selectRowAtIndexPath(_ indexPath: IndexPath, animated: Bool) {
        guard indexPath.sgRow >= 0,
            indexPath.sgRow < numberOfRowsInSection(indexPath.sgSection)
        else {
            return
        }

        for columnIndex in 0..<sgColumnCount {
            let sgPath = IndexPath.init(forSGRow: indexPath.sgRow, atColumn: columnIndex, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)
            collectionView.selectItem(at: itemPath, animated: animated, scrollPosition: UICollectionView.ScrollPosition())
        }
    }

    open func deselectRowAtIndexPath(_ indexPath: IndexPath, animated: Bool) {
        guard indexPath.sgRow >= 0,
            indexPath.sgRow < numberOfRowsInSection(indexPath.sgSection)
        else {
            return
        }

        for columnIndex in 0..<sgColumnCount {
            let sgPath = IndexPath.init(forSGRow: indexPath.sgRow, atColumn: columnIndex, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)
            collectionView.deselectItem(at: itemPath, animated: animated)
        }
    }

    fileprivate func deselectAllItemsIgnoring(_ indexPath: IndexPath, animated: Bool) {
        for itemPath in collectionView.indexPathsForSelectedItems ?? [] {
            if (itemPath.item == indexPath.item) {
                continue
            }
            collectionView.deselectItem(at: itemPath, animated: animated)
        }
    }

    fileprivate func toggleHighlightOnRowAtIndexPath(_ indexPath: IndexPath, highlighted: Bool) {
        for columnIndex in 0..<sgColumnCount {
            let sgPath = IndexPath.init(forSGRow: indexPath.sgRow, atColumn: columnIndex, inSection: indexPath.sgSection)
            let itemPath = reverseIndexPathConversion(sgPath)
            collectionView.cellForItem(at: itemPath)?.isHighlighted = highlighted
        }
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, shouldHighlightItemAt indexPath: IndexPath) -> Bool {

        return !suppressesSelectionForZoom
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, shouldSelectItemAt indexPath: IndexPath) -> Bool {
        guard !suppressesSelectionForZoom else {

            return false
        }

        // In range mode a tap selects a range of the one cell rather than the
        // cell itself.
        guard selectionMode == .cells else {
            let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)
            let tapped = SwiftGridSelectionRange(cell: convertedPath)
            changeSelectedRange(to: selectsRowFromFrozenColumn(convertedPath) ? rangeForRows(from: convertedPath, through: convertedPath) : tapped)
            delegate?.dataGridView(self, didSelectCellAtIndexPath: convertedPath)

            if let range = sgCollectionViewLayout.selectedRange {
                delegate?.dataGridView(self, didFinishSelectingRange: range)
                // A tap in a larger range shrinks it to the one cell: say so,
                // as an action stretching it would.
                announceSelectedRange(range)
            }

            return false
        }

        return true
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, didHighlightItemAt indexPath: IndexPath) {
        let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)

        // Rows aren't selected in range mode, so they aren't highlighted.
        if rowSelectionEnabled, selectionMode == .cells {
            toggleHighlightOnRowAtIndexPath(convertedPath, highlighted: true)
        }
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, didUnhighlightItemAt indexPath: IndexPath) {
        let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)

        if rowSelectionEnabled, selectionMode == .cells {
            toggleHighlightOnRowAtIndexPath(convertedPath, highlighted: false)
        }
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)

        if (!allowsMultipleSelection) {
            deselectAllItemsIgnoring(indexPath, animated: false)
        }

        if (rowSelectionEnabled) {
            selectRowAtIndexPath(convertedPath, animated: false)
        }

        delegate?.dataGridView(self, didSelectCellAtIndexPath: convertedPath)
    }

    /// Internal to SwiftGridView, do not use
    open func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        let convertedPath = convertCVIndexPathToSGIndexPath(indexPath)

        if (rowSelectionEnabled) {
            deselectRowAtIndexPath(convertedPath, animated: false)
        }

        delegate?.dataGridView(self, didDeselectCellAtIndexPath: convertedPath)
    }

}

/// A row being moved: what was lifted, the snapshot following the touch, and
/// the display link that scrolls near the edges.
@MainActor
final class SwiftGridRowMoveSession {
    let section: Int
    let row: Int
    let snapshot: UIView
    /// From the snapshot's top to the touch, in the grid's coordinates.
    let touchOffset: CGFloat
    /// The touch, in the grid's coordinates.
    var touchY: CGFloat
    var displayLink: CADisplayLink?

    init(section: Int, row: Int, snapshot: UIView, touchOffset: CGFloat, touchY: CGFloat) {
        self.section = section
        self.row = row
        self.snapshot = snapshot
        self.touchOffset = touchOffset
        self.touchY = touchY
    }
}

/// A range being stretched: the corner that stays put, the touch, and the
/// display link that scrolls near the edges.
@MainActor
final class SwiftGridRangeDragSession {
    let anchor: IndexPath
    /// In the grid's coordinates.
    var touch: CGPoint
    /// From the touch to the point the range stretches to: for a handle, the
    /// middle of its corner cell when the drag began.
    let offset: CGVector
    var displayLink: CADisplayLink?
    /// Whether the range stays whole rows as it stretches.
    var wholeRows = false

    init(anchor: IndexPath, touch: CGPoint, offset: CGVector) {
        self.anchor = anchor
        self.touch = touch
        self.offset = offset
    }
}

/// Lets the range recognizers begin only where they apply.
final class SwiftGridRangeGestureDelegate: NSObject, UIGestureRecognizerDelegate {
    weak var grid: SwiftGridView?

    init(grid: SwiftGridView) {
        self.grid = grid
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {

        return grid?.rangeGestureShouldBegin(gestureRecognizer) ?? false
    }
}

/// A handle at a corner of the selected range: a dot in the grid's tint, ringed
/// in white. The grid's recognizers handle its touches.
final class SwiftGridRangeHandleView: UICollectionReusableView {
    static let reuseIdentifier = "SwiftGridRangeHandle"

    private(set) var style = SwiftGridSelectionStyle()
    private let dot = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)

        isUserInteractionEnabled = false
        dot.layer.borderWidth = 2
        dot.layer.shadowOpacity = 0.25
        dot.layer.shadowRadius = 1
        dot.layer.shadowOffset = CGSize(width: 0, height: 0.5)
        addSubview(dot)
        tintColorDidChange()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)

        if let style = (layoutAttributes as? SwiftGridLayoutAttributes)?.selectedRangeStyle, style != self.style {
            self.style = style
            tintColorDidChange()
            setNeedsLayout()
        }
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()

        dot.backgroundColor = style.handleColor ?? tintColor
        dot.layer.borderColor = style.handleRingColor.resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)

        // A dynamic ring color resolves for the new appearance.
        dot.layer.borderColor = style.handleRingColor.resolvedColor(with: traitCollection).cgColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let size = style.handleDiameter
        dot.layer.cornerRadius = size / 2
        dot.frame = CGRect(x: (bounds.width - size) / 2, y: (bounds.height - size) / 2, width: size, height: size)
    }
}
