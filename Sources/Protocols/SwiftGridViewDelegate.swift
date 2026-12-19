// SwiftGridViewDelegate.swift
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

// MARK: - SwiftGridViewDelegate

/**
 The `SwiftGridViewDelegate` protocol is used much like a UICollectionView or UITableView delegate for handling interactions and sizing of the data grid.

 Methods with default implementations are optional. Height methods default to `0`, which disables the corresponding header or footer.
 Selection callbacks default to doing nothing.
 */
@MainActor
public protocol SwiftGridViewDelegate: AnyObject {

    // MARK: Sizing

    /**
     Returns the width of the specified column in the data grid.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter columnIndex: Current column index.
     - Returns: Width to be used for all views and cells in the provided column.
     */
    func dataGridView(_ dataGridView: SwiftGridView, widthOfColumnAtIndex columnIndex: Int) -> CGFloat

    /**
     Returns the height of the specified row in the data grid.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the row. Section and Row are provided values, Column is ignored.
     - Returns: Height to be used for all cells in the provided row.
     */
    func dataGridView(_ dataGridView: SwiftGridView, heightOfRowAtIndexPath indexPath: IndexPath) -> CGFloat

    // MARK: Header Methods

    /**
     Returns the height of the header views in the data grid. Defaults to `0` (no grid header).

     - Parameter dataGridView: The swift grid view instance.
     - Returns: Height to be used for all views in the grid header.
     */
    func heightForGridHeaderInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat

    /**
     Called when a header view is selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the header.  Column is the provided value, Row and Section are ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didSelectHeaderAtIndexPath indexPath: IndexPath)

    /**
     Called when a header view is deselected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the header.  Column is the provided value, Row and Section are ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectHeaderAtIndexPath indexPath: IndexPath)

    /**
     Called when a grouped header view is selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter columnGrouping: Current grouping.
     - Parameter index: Grouped header index.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didSelectGroupedHeader columnGrouping: [Int], at index: Int)

    /**
     Called when a grouped header view is deselected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter columnGrouping: Current grouping.
     - Parameter index: Grouped header index.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectGroupedHeader columnGrouping: [Int], at index: Int)

    // MARK: Footer Methods

    /**
     Returns the height of the footer views in the data grid. Defaults to `0` (no grid footer).

     - Parameter dataGridView: The swift grid view instance.
     - Returns: Height to be used for all views in the grid footer.
     */
    func heightForGridFooterInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat

    /**
     Called when a footer view is selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the footer.  Column is the provided value, Row and Section are ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didSelectFooterAtIndexPath indexPath: IndexPath)

    /**
     Called when a footer view is deselected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the footer.  Column is the provided value, Row and Section are ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectFooterAtIndexPath indexPath: IndexPath)

    // MARK: Section Header Methods

    /**
     Returns the height of the header views in the provided data grid section. Defaults to `0` (no section header).

     - Parameter dataGridView: The swift grid view instance.
     - Parameter section: Current section index.
     - Returns: Height to be used for all views in the section's header.
     */
    func dataGridView(_ dataGridView: SwiftGridView, heightOfHeaderInSection section: Int) -> CGFloat

    /**
     Called when a section header view is selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the section header.  Section and Column are provided, Row is ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didSelectSectionHeaderAtIndexPath indexPath: IndexPath)

    /**
     Called when a section header view is deselected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the section header.  Section and Column are provided, Row is ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectSectionHeaderAtIndexPath indexPath: IndexPath)

    // MARK: Section Footer Methods

    /**
     Returns the height of the footer views in the provided data grid section. Defaults to `0` (no section footer).

     - Parameter dataGridView: The swift grid view instance.
     - Parameter section: Current section index.
     - Returns: Height to be used for all views in the section's footer.
     */
    func dataGridView(_ dataGridView: SwiftGridView, heightOfFooterInSection section: Int) -> CGFloat

    /**
     Called when a section footer view is selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the section footer.  Section and Column are provided, Row is ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didSelectSectionFooterAtIndexPath indexPath: IndexPath)

    /**
     Called when a section footer view is deselected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the section footer.  Section and Column are provided, Row is ignored.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectSectionFooterAtIndexPath indexPath: IndexPath)

    // MARK: Cell Methods

    /**
     Called when a cell is selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the selected cell.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didSelectCellAtIndexPath indexPath: IndexPath)

    /**
     Called when a cell is deselected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Current Swift Grid index path for the deselected cell.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectCellAtIndexPath indexPath: IndexPath)

    // MARK: - Context Menus

    /**
     Asks for the context menu to show when the user touches and holds a cell,
     or right-clicks it with a pointer.

     The menu leaves the selection as it is. Its preview lifts the cell. The
     configuration is used as is, so its identifier, preview provider and
     actions are yours to set.

     A `UILongPressGestureRecognizer` of your own on the grid takes the touch
     first and stops the menu from showing: offer its action in the menu
     instead, or remove it.

     VoiceOver users open the menu by double-tapping a cell and holding on the
     second tap; it isn't listed among the cell's actions. VoiceOver reads the
     menu's title when it opens, so give the menu a title that says what it
     acts on, such as the range's size. To list the menu's commands among the
     actions as well, set `accessibilityCustomActions` in
     ``SwiftGridViewDataSource/dataGridView(_:cellAtIndexPath:)`` on the
     element VoiceOver reads: the cell in `.range` mode, where your actions
     come before the range's, and otherwise the view inside it that VoiceOver
     focuses, such as its label.

     Defaults to `nil`: no menu.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Swift Grid index path of the cell.
     - Parameter point: Where the touch is, in the grid's content coordinates,
       as `indexPathForItem(at:)` takes them.
     - Returns: The menu to show, or `nil` for none.
     */
    func dataGridView(_ dataGridView: SwiftGridView, contextMenuConfigurationForCellAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration?

    /**
     Asks for the context menu to show when the user touches and holds a
     header or footer, or right-clicks it with a pointer.

     Covers every kind: grid headers and footers, grouped headers, and section
     headers and footers, full width ones included. Sticky ones are found
     where they are pinned. The preview lifts the view.

     Defaults to `nil`: no menu.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter kind: The element kind, one of the `SwiftGridElementKind...`
       constants.
     - Parameter indexPath: The index path the data source was given for the
       view, as `indexPathForSupplementaryView(at:)` reports it; for a grouped
       header its column is the grouping index.
     - Parameter point: Where the touch is, in the grid's content coordinates.
     - Returns: The menu to show, or `nil` for none.
     */
    func dataGridView(
        _ dataGridView: SwiftGridView, contextMenuConfigurationForSupplementaryViewOfKind kind: String, at indexPath: IndexPath, point: CGPoint
    ) -> UIContextMenuConfiguration?

    // MARK: - Zoom

    /**
     Called when a pinch to zoom gesture begins.

     - Parameter dataGridView: The data grid view instance.
     */
    func dataGridViewWillBeginZooming(_ dataGridView: SwiftGridView)

    /**
     Called whenever the zoom scale changes, whether from a pinch gesture or from
     setting `zoomScale` directly. Cell content is not scaled by the grid: use
     this to resize fonts and other content alongside it.

     - Parameter dataGridView: The data grid view instance.
     - Parameter zoomScale: The new zoom scale.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didChangeZoomScale zoomScale: CGFloat)

    /**
     Called when a pinch to zoom gesture ends or is cancelled.

     - Parameter dataGridView: The data grid view instance.
     - Parameter scale: The zoom scale settled on.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didEndZoomingAtScale scale: CGFloat)

    // MARK: Moving Rows

    /**
     Asks where a row being moved should go, given where the user is dragging it. Return the proposed index path to
     accept it, or another to redirect the drop: to keep a row among others of its kind, say. A target outside the
     row's section, or among its frozen rows, is ignored and the row stays where it was last shown.

     Defaults to the proposed index path.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter sourceIndexPath: Swift Grid index path of the row being moved, with column 0.
     - Parameter proposedIndexPath: Swift Grid index path the row would move to, with column 0.
     - Returns: The index path the row should move to.
     */
    func dataGridView(
        _ dataGridView: SwiftGridView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedIndexPath: IndexPath
    ) -> IndexPath

    /**
     Called when the user lifts a row to move it.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter indexPath: Swift Grid index path of the row, with column 0.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didBeginMovingRowAt indexPath: IndexPath)

    /**
     Called when the user drops a row, once the data source has moved it and the grid shows it in its new place. When
     the move is cancelled, or the row is dropped where it started, the two index paths are the same and the data
     source was not told.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter sourceIndexPath: Swift Grid index path of the row before the move, with column 0.
     - Parameter destinationIndexPath: Swift Grid index path of the row after the move, with column 0.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didEndMovingRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath)

    // MARK: Selecting a Range

    /**
     Called whenever the selected range changes in ``SwiftGridSelectionMode/range`` mode: as the user taps a cell or
     drags a handle, when the app sets ``SwiftGridView/selectedRange``, and when a reload shrinks or clears it. Not
     called when the range is set to the one already selected.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter range: The range now selected, or nil if none is.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didChangeSelectedRange range: SwiftGridSelectionRange?)

    /**
     Called once the user has finished selecting a range: when they tap a cell, let go of a handle, end a pointer
     click or drag, or stretch the range a cell with a VoiceOver action. ``dataGridView(_:didChangeSelectedRange:)`` has already reported each step on the way. Not called
     when the app sets the range, or when a reload or a mode change cuts a drag short.

     A good moment to offer actions on the range: anchor an edit menu or popover on
     ``SwiftGridView/rectForSelectedRange()``. ``SwiftGridView/isSelectingRange`` is false again by now, so it is
     also the moment to apply any reload held off while the user was dragging. With VoiceOver, it is called after
     each action that stretches the range, and a menu shown then would take VoiceOver's focus each time: skip it while
     `UIAccessibility.isVoiceOverRunning`.

     - Parameter dataGridView: The swift grid view instance.
     - Parameter range: The range the user selected.
     */
    func dataGridView(_ dataGridView: SwiftGridView, didFinishSelectingRange range: SwiftGridSelectionRange)
}

// MARK: - Default Implementations

extension SwiftGridViewDelegate {

    public func dataGridView(
        _ dataGridView: SwiftGridView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedIndexPath: IndexPath
    ) -> IndexPath {
        return proposedIndexPath
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didBeginMovingRowAt indexPath: IndexPath) {
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didEndMovingRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didChangeSelectedRange range: SwiftGridSelectionRange?) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didFinishSelectingRange range: SwiftGridSelectionRange) {}

    public func heightForGridHeaderInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat {
        return 0
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didSelectHeaderAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didDeselectHeaderAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didSelectGroupedHeader columnGrouping: [Int], at index: Int) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didDeselectGroupedHeader columnGrouping: [Int], at index: Int) {}

    public func heightForGridFooterInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat {
        return 0
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didSelectFooterAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didDeselectFooterAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, heightOfHeaderInSection section: Int) -> CGFloat {
        return 0
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didSelectSectionHeaderAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didDeselectSectionHeaderAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, heightOfFooterInSection section: Int) -> CGFloat {
        return 0
    }

    public func dataGridView(_ dataGridView: SwiftGridView, didSelectSectionFooterAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didDeselectSectionFooterAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didSelectCellAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didDeselectCellAtIndexPath indexPath: IndexPath) {}

    public func dataGridView(_ dataGridView: SwiftGridView, contextMenuConfigurationForCellAt indexPath: IndexPath, point: CGPoint)
        -> UIContextMenuConfiguration?
    {

        return nil
    }

    public func dataGridView(
        _ dataGridView: SwiftGridView, contextMenuConfigurationForSupplementaryViewOfKind kind: String, at indexPath: IndexPath, point: CGPoint
    ) -> UIContextMenuConfiguration? {

        return nil
    }

    public func dataGridViewWillBeginZooming(_ dataGridView: SwiftGridView) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didChangeZoomScale zoomScale: CGFloat) {}

    public func dataGridView(_ dataGridView: SwiftGridView, didEndZoomingAtScale scale: CGFloat) {}
}
