//
// SwiftGridViewRangeSelectionTests.swift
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

import Testing
import UIKit

@testable import SwiftGridView

/// Range selection: the range type, how the layout draws a range and places its
/// handles, and how taps, handle drags and pointer clicks change it. The
/// geometry grid is 320 x 480, with rows of 40, 50 and 60 points in turn,
/// columns of 80, 100 and 120, a 40 point grid header and 25 point section
/// headers.
@MainActor
@Suite struct SwiftGridViewRangeSelectionTests {

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let window: UIWindow
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var layout: SwiftGridLayout { grid.collectionView.collectionViewLayout as! SwiftGridLayout }
        var columns: Int { dataSource.columns }

        func itemPath(row: Int, column: Int, section: Int = 0) -> IndexPath {
            IndexPath(item: row * columns + column, section: section)
        }

        func attributes(row: Int, column: Int, section: Int = 0) -> SwiftGridLayoutAttributes {
            layout.layoutAttributesForItem(at: itemPath(row: row, column: column, section: section)) as! SwiftGridLayoutAttributes
        }

        /// The middle of a cell, in content coordinates.
        func middle(row: Int, column: Int, section: Int = 0) -> CGPoint {
            let frame = attributes(row: row, column: column, section: section).frame

            return CGPoint(x: frame.midX, y: frame.midY)
        }

        /// A cell's top-left corner, in content coordinates.
        func topLeft(row: Int, column: Int, section: Int = 0) -> CGPoint {
            attributes(row: row, column: column, section: section).frame.origin
        }

        /// A cell's bottom-right corner, in content coordinates.
        func bottomRight(row: Int, column: Int, section: Int = 0) -> CGPoint {
            let frame = attributes(row: row, column: column, section: section).frame

            return CGPoint(x: frame.maxX, y: frame.maxY)
        }

        /// The middle of a range handle, in content coordinates.
        func handleCenter(_ handle: Int, section: Int = 0) -> CGPoint {
            let frame = layout.layoutAttributesForRangeHandle(at: IndexPath(item: handle, section: section)).frame

            return CGPoint(x: frame.midX, y: frame.midY)
        }

        /// A point in content coordinates, in the grid's coordinates.
        func gridPoint(_ point: CGPoint) -> CGPoint {
            grid.convert(point, from: grid.collectionView)
        }

        /// Drags from a point to another, both in content coordinates, and lets
        /// go.
        func drag(from start: CGPoint, to end: CGPoint, extending: Bool = false) {
            grid.beginRangeDrag(at: start, touch: gridPoint(start), extending: extending)
            grid.dragRange(touch: gridPoint(end))
            grid.endRangeDrag(finished: true)
        }

        var interaction: UIContextMenuInteraction {
            grid.collectionView.interactions.compactMap { $0 as? UIContextMenuInteraction }.first!
        }
    }

    private func makeGrid(rowCounts: [Int] = [12, 12], frozenColumns: Int = 0, frozenRows: Int = 0) -> Fixture {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let grid = SwiftGridView(frame: window.bounds)
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.rowCounts = rowCounts
        dataSource.frozenColumns = frozenColumns
        dataSource.frozenRowsPerSection = frozenRows
        grid.dataSource = dataSource
        grid.delegate = delegate
        grid.selectionMode = .range

        grid.register(SwiftGridTestCell.self, forCellWithReuseIdentifier: SwiftGridTestCell.reuseIdentifier())
        for kind in [
            SwiftGridElementKindHeader, SwiftGridElementKindGroupedHeader, SwiftGridElementKindFooter, SwiftGridElementKindSectionHeader,
            SwiftGridElementKindSectionFooter,
        ] {
            grid.register(SwiftGridReusableView.self, forSupplementaryViewOfKind: kind, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier())
        }

        window.addSubview(grid)
        window.isHidden = false
        grid.reloadData()
        grid.layoutIfNeeded()

        // Start at the top, below the window's safe area, as a grid on screen
        // would: otherwise the pinned headers cover the first rows' corners.
        grid.collectionView.contentOffset = CGPoint(x: 0, y: -grid.collectionView.adjustedContentInset.top)
        grid.layoutIfNeeded()

        return Fixture(grid: grid, window: window, dataSource: dataSource, delegate: delegate)
    }

    private func cell(row: Int, column: Int, section: Int = 0) -> IndexPath {
        IndexPath(forSGRow: row, atColumn: column, inSection: section)
    }

    // MARK: The Range

    /// A range puts its corners in order whichever way it was stretched.
    @Test func aRangeOrdersItsCorners() {
        let range = SwiftGridSelectionRange(anchor: cell(row: 5, column: 3, section: 1), end: cell(row: 2, column: 1, section: 1))

        #expect(range.sections == 1...1)
        #expect(range.columns == 1...3)
        #expect(range.topLeft == cell(row: 2, column: 1, section: 1))
        #expect(range.bottomRight == cell(row: 5, column: 3, section: 1))
        #expect(!range.isSingleCell)
        #expect(range.contains(cell(row: 4, column: 2, section: 1)))
        #expect(!range.contains(cell(row: 4, column: 2, section: 0)))
        #expect(!range.contains(cell(row: 6, column: 2, section: 1)))
    }

    /// The one-section properties, deprecated, still describe a range within
    /// one section.
    @available(*, deprecated)
    @Test func theOneSectionPropertiesStillWork() {
        let range = SwiftGridSelectionRange(anchor: cell(row: 5, column: 3, section: 1), end: cell(row: 2, column: 1, section: 1))

        #expect(range.section == 1)
        #expect(range.rows == 2...5)
        #expect(range.count == 12)
        #expect(range.indexPaths.count == 12)
        #expect(range.indexPaths.first == range.topLeft)
        #expect(range.indexPaths.last == range.bottomRight)
    }

    /// A range across sections runs from its top corner's row to the end of
    /// that section and on from the next section's first row; the grid counts
    /// its cells, which takes each section's rows.
    @Test func aRangeSpansSections() {
        let fixture = makeGrid(rowCounts: [12, 0, 12])
        let grid = fixture.grid
        let range = SwiftGridSelectionRange(anchor: cell(row: 1, column: 2, section: 2), end: cell(row: 10, column: 1, section: 0))

        #expect(range.sections == 0...2)
        #expect(range.topLeft == cell(row: 10, column: 1, section: 0))
        #expect(range.bottomRight == cell(row: 1, column: 2, section: 2))
        #expect(range.contains(cell(row: 11, column: 1, section: 0)))
        #expect(range.contains(cell(row: 0, column: 2, section: 2)))
        #expect(!range.contains(cell(row: 9, column: 1, section: 0)))
        #expect(!range.contains(cell(row: 2, column: 1, section: 2)))
        #expect(!range.contains(cell(row: 11, column: 0, section: 0)))

        #expect(grid.rows(of: range, inSection: 0) == 10...11)
        #expect(grid.rows(of: range, inSection: 1) == nil)
        #expect(grid.rows(of: range, inSection: 2) == 0...1)
        #expect(grid.numberOfCells(in: range) == 8)
        #expect(
            grid.indexPaths(in: range) == [
                cell(row: 10, column: 1), cell(row: 10, column: 2), cell(row: 11, column: 1), cell(row: 11, column: 2),
                cell(row: 0, column: 1, section: 2), cell(row: 0, column: 2, section: 2), cell(row: 1, column: 1, section: 2),
                cell(row: 1, column: 2, section: 2),
            ])
        #expect(grid.accessibilityDescription(of: range) == "4 rows by 2 columns selected, 8 cells")
    }

    /// Across sections the border closes only at the range's first and last
    /// rows, and each handle sits in its own corner's section. (Below section
    /// 1's first row, the pinned grid footer covers the rows.)
    @Test func aRangeAcrossSectionsDrawsOneBorder() {
        let fixture = makeGrid(rowCounts: [4, 4])
        // Row 0 starts both sections, so a border drawn per section would show.
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 0, column: 1), end: cell(row: 0, column: 1, section: 1))

        #expect(fixture.attributes(row: 0, column: 1).selectedRangeEdges == [.top, .left, .right])
        #expect(fixture.attributes(row: 3, column: 1).selectedRangeEdges == [.left, .right])
        #expect(fixture.attributes(row: 0, column: 1, section: 1).selectedRangeEdges == [.bottom, .left, .right])
        #expect(fixture.attributes(row: 1, column: 1, section: 1).selectedRangeEdges == nil)

        #expect(fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 1, section: 0)).isHidden)
        #expect(fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 0, section: 1)).isHidden)
        let topLeft = fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 0, section: 0))
        let bottomRight = fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 1, section: 1))
        #expect(!topLeft.isHidden && !bottomRight.isHidden)
        #expect(topLeft.center == fixture.topLeft(row: 0, column: 1))
        #expect(bottomRight.center == fixture.bottomRight(row: 0, column: 1, section: 1))
    }

    // MARK: Drawing

    /// Every cell in the range carries its share, the edges on the range's
    /// border; no other cell carries any. The visible ones draw it.
    @Test func cellsDrawTheirShareOfTheRange() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2))
        fixture.grid.layoutIfNeeded()

        for row in 0..<8 {
            for column in 0..<4 {
                var expected: UIRectEdge? = nil

                if (2...4).contains(row), (1...2).contains(column) {
                    var edges: UIRectEdge = []
                    if row == 2 { edges.insert(.top) }
                    if row == 4 { edges.insert(.bottom) }
                    if column == 1 { edges.insert(.left) }
                    if column == 2 { edges.insert(.right) }
                    expected = edges
                }

                #expect(fixture.attributes(row: row, column: column).selectedRangeEdges == expected, "row \(row), column \(column)")

                if let visible = fixture.grid.collectionView.cellForItem(at: fixture.itemPath(row: row, column: column)) as? SwiftGridCell {
                    #expect(visible.isInSelectedRange == (expected != nil), "row \(row), column \(column)")
                    #expect(visible.accessibilityTraits.contains(.selected) == (expected != nil), "row \(row), column \(column)")
                }
            }
        }

        #expect(fixture.grid.collectionView.indexPathsForSelectedItems?.isEmpty ?? true)
    }

    /// Clearing the range clears every cell's share of it.
    @Test func clearingTheRangeClearsTheCells() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 2, column: 1))
        fixture.grid.layoutIfNeeded()
        fixture.grid.selectedRange = nil
        fixture.grid.layoutIfNeeded()

        let visible = fixture.grid.collectionView.visibleCells.compactMap { $0 as? SwiftGridCell }

        #expect(!visible.isEmpty)
        #expect(visible.allSatisfy { !$0.isInSelectedRange })
    }

    /// The handles sit centred on the range's top-left and bottom-right
    /// corners, and hit testing looks through them to the cells.
    @Test func handlesSitOnTheRangesCorners() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 4, column: 2), end: cell(row: 2, column: 1))

        let topLeft = fixture.attributes(row: 2, column: 1).frame
        let bottomRight = fixture.attributes(row: 4, column: 2).frame

        #expect(fixture.handleCenter(0) == topLeft.origin)
        #expect(fixture.handleCenter(1) == CGPoint(x: bottomRight.maxX, y: bottomRight.maxY))

        let visible = fixture.layout.layoutAttributesForElements(in: fixture.grid.collectionView.bounds) ?? []
        let handles = visible.filter { $0.representedElementKind == SwiftGridElementKindRangeHandle }

        #expect(handles.map(\.indexPath.item).sorted() == [0, 1])
        #expect(fixture.grid.indexPathForItem(at: fixture.handleCenter(1).applying(.init(translationX: -2, y: -2))) == cell(row: 4, column: 2))
    }

    /// A handle whose corner shows is drawn whole, over everything: over
    /// frozen columns, frozen rows and the pinned grid header.
    @Test func handlesGoOverEverything() {
        let fixture = makeGrid(frozenColumns: 1, frozenRows: 2)
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2))

        let elements = fixture.layout.layoutAttributesForElements(in: fixture.grid.collectionView.bounds) ?? []
        let handles = elements.filter { $0.representedElementKind == SwiftGridElementKindRangeHandle }
        let others = elements.filter { $0.representedElementKind != SwiftGridElementKindRangeHandle }

        #expect(handles.count == 2)
        #expect(handles.allSatisfy { handle in others.allSatisfy { $0.zIndex < handle.zIndex } })
    }

    /// Once its corner scrolls under something pinned, a handle hides, and
    /// can't be picked up; the other, still in view, stays.
    @Test func aCoveredHandleHides() {
        let fixture = makeGrid(frozenRows: 2)
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 5, column: 1), end: cell(row: 8, column: 2))

        // Row 5's top goes 20 points under the top of the view: under the grid
        // header, the section header and the frozen rows pinned there.
        let rowTop = fixture.attributes(row: 5, column: 1).frame.minY
        fixture.grid.collectionView.contentOffset.y = rowTop - 20 - fixture.grid.collectionView.adjustedContentInset.top
        fixture.grid.layoutIfNeeded()

        let topLeft = fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 0, section: 0))
        let bottomRight = fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 1, section: 0))

        #expect(topLeft.isHidden)
        #expect(!bottomRight.isHidden)
        #expect(fixture.grid.rangeHandle(at: CGPoint(x: topLeft.frame.midX, y: topLeft.frame.midY)) == nil)

        let elements = fixture.layout.layoutAttributesForElements(in: fixture.grid.collectionView.bounds) ?? []

        #expect(elements.filter { $0.representedElementKind == SwiftGridElementKindRangeHandle }.map(\.indexPath.item) == [1])
    }

    /// A handle on the grid's edge is pulled in just far enough to show whole.
    @Test func handlesKeepInsideTheGrid() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 0))

        let visible = fixture.layout.unobscuredVisibleRect
        let cellFrame = fixture.attributes(row: 2, column: 0).frame

        #expect(fixture.handleCenter(0) == CGPoint(x: visible.minX + fixture.layout.rangeHandleInset, y: cellFrame.minY))
        #expect(fixture.handleCenter(1) == CGPoint(x: cellFrame.maxX, y: cellFrame.maxY))
    }

    // MARK: Selecting

    /// In range mode a tap selects a range of the tapped cell, not the cell.
    @Test func aTapSelectsARangeOfOneCell() {
        let fixture = makeGrid()
        let grid = fixture.grid

        let selects = grid.collectionView(grid.collectionView, shouldSelectItemAt: fixture.itemPath(row: 3, column: 2))

        #expect(!selects)
        #expect(grid.selectedRange == SwiftGridSelectionRange(cell: cell(row: 3, column: 2)))
        #expect(fixture.delegate.rangeChanges == [SwiftGridSelectionRange(cell: cell(row: 3, column: 2))])
        #expect(fixture.delegate.selectedCells == [cell(row: 3, column: 2)])
    }

    /// Dragging the bottom-right handle stretches the range from the top-left
    /// corner, which stays put.
    @Test func draggingAHandleStretchesTheRange() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1))

        fixture.drag(from: fixture.handleCenter(1), to: fixture.bottomRight(row: 5, column: 2))

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 5, column: 2)))
        #expect(fixture.grid.sgRangeDragSession == nil)
    }

    /// Pressing a handle changes nothing, though its centre is the corner of
    /// four cells: the range follows the middle of the handle's own cell, so
    /// it takes a cell's height of movement to stretch it a row.
    @Test func aHandleFollowsItsOwnCell() {
        let fixture = makeGrid()
        let range = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 3, column: 1))
        fixture.grid.selectedRange = range
        let start = fixture.handleCenter(1)
        let touch = fixture.gridPoint(start)

        fixture.grid.beginRangeDrag(at: start, touch: touch)
        fixture.grid.dragRange(touch: CGPoint(x: touch.x + 3, y: touch.y + 3))

        #expect(fixture.grid.selectedRange == range)

        // Row 4 is 50 points high: a little over half of it reaches its middle.
        fixture.grid.dragRange(touch: CGPoint(x: touch.x, y: touch.y + 30))

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 1)))

        fixture.grid.endRangeDrag()
    }

    /// Dragging the top-left handle moves that corner, past the other one if
    /// need be, while the bottom-right corner stays put.
    @Test func draggingTheTopLeftHandleKeepsTheOtherCorner() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2))

        fixture.drag(from: fixture.handleCenter(0), to: fixture.topLeft(row: 0, column: 0))

        #expect(fixture.grid.selectedRange?.anchor == cell(row: 4, column: 2))
        #expect(fixture.grid.selectedRange?.topLeft == cell(row: 0, column: 0))
        #expect(fixture.grid.selectedRange?.bottomRight == cell(row: 4, column: 2))

        fixture.drag(from: fixture.handleCenter(0), to: fixture.topLeft(row: 6, column: 2))

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 4, column: 2), end: cell(row: 6, column: 2)))
    }

    /// A handle dragged into the next section takes the range into it, and a
    /// shift-click there stretches it as far.
    @Test func aRangeCrossesSections() {
        let fixture = makeGrid(rowCounts: [4, 4])
        fixture.grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 1, column: 0))

        // A handle tracks its corner cell's middle, so the drag ends on the
        // target cell's bottom-right corner.
        fixture.drag(from: fixture.handleCenter(1), to: fixture.bottomRight(row: 0, column: 1, section: 1))

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 0, column: 1, section: 1)))

        fixture.drag(from: fixture.middle(row: 0, column: 2, section: 1), to: fixture.middle(row: 0, column: 2, section: 1), extending: true)

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 0, column: 2, section: 1)))
    }

    /// A pointer click selects the cell under it, a drag from there stretches
    /// the range, and a shift-click stretches it from the same anchor.
    @Test func pointerClicksSelectAndShiftClicksStretch() {
        let fixture = makeGrid()

        fixture.drag(from: fixture.middle(row: 1, column: 0), to: fixture.middle(row: 3, column: 1))

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 3, column: 1)))
        #expect(fixture.delegate.selectedCells == [cell(row: 1, column: 0)])

        fixture.drag(from: fixture.middle(row: 5, column: 2), to: fixture.middle(row: 5, column: 2), extending: true)

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 5, column: 2)))
        #expect(fixture.delegate.selectedCells == [cell(row: 1, column: 0)])
    }

    /// Only a point near a handle picks it up, the nearer when both are in
    /// reach.
    @Test func onlyHandlesPickUpTheRange() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 0), end: cell(row: 4, column: 1))

        #expect(fixture.grid.rangeHandle(at: fixture.handleCenter(0)) == 0)
        #expect(fixture.grid.rangeHandle(at: fixture.handleCenter(1).applying(.init(translationX: 10, y: 10))) == 1)
        #expect(fixture.grid.rangeHandle(at: fixture.middle(row: 3, column: 1)) == nil)

        fixture.grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0))
        let topLeft = fixture.handleCenter(0)

        #expect(fixture.grid.rangeHandle(at: topLeft.applying(.init(translationX: 1, y: 1))) == 0)
    }

    /// Row selection doesn't apply in range mode: touching a cell doesn't
    /// highlight the rest of its row.
    @Test func rangeModeDoesNotHighlightRows() {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.rowSelectionEnabled = true

        grid.collectionView(grid.collectionView, didHighlightItemAt: fixture.itemPath(row: 2, column: 1))

        let others = [0, 2].compactMap { grid.collectionView.cellForItem(at: fixture.itemPath(row: 2, column: $0)) }

        #expect(others.count == 2)
        #expect(others.allSatisfy { !$0.isHighlighted })

        grid.selectionMode = .cells
        grid.collectionView(grid.collectionView, didHighlightItemAt: fixture.itemPath(row: 2, column: 1))

        #expect(others.allSatisfy { $0.isHighlighted })
    }

    // MARK: Setting the Range

    /// A range set from code is cut back to the grid's rows and columns, one
    /// in a section with no rows clears the selection, and the delegate hears
    /// each change once.
    @Test func settingTheRangeFitsItToTheGrid() {
        let fixture = makeGrid(rowCounts: [12, 0])

        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 10, column: 6), end: cell(row: 40, column: 20))

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 10, column: 6), end: cell(row: 11, column: 7)))

        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 10, column: 6), end: cell(row: 40, column: 20))
        fixture.grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0, section: 1))

        #expect(fixture.grid.selectedRange == nil)
        #expect(fixture.delegate.rangeChanges.count == 2)
    }

    /// Switching to range mode deselects every cell and turns the range
    /// gestures on; switching back clears the range and turns them off. A
    /// range set in cells mode is ignored.
    @Test func switchingModesSwitchesTheSelection() {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectionMode = .cells

        #expect(!grid.sgRangeHandleRecognizer.isEnabled)
        #expect(!grid.sgRangePointerRecognizer.isEnabled)

        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0))

        #expect(grid.selectedRange == nil)

        grid.collectionView.selectItem(at: fixture.itemPath(row: 1, column: 1), animated: false, scrollPosition: [])
        grid.selectionMode = .range

        #expect(grid.collectionView.indexPathsForSelectedItems?.isEmpty ?? true)
        #expect(grid.sgRangeHandleRecognizer.isEnabled)
        #expect(grid.sgRangePointerRecognizer.isEnabled)

        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 1, column: 1))
        grid.selectionMode = .cells

        #expect(grid.selectedRange == nil)
        #expect(fixture.delegate.rangeChanges == [SwiftGridSelectionRange(cell: cell(row: 1, column: 1)), nil])
    }

    /// A reload keeps the range within the rows that are left.
    @Test func reloadingKeepsTheRangeWithinTheRows() {
        let fixture = makeGrid()
        fixture.grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 10, column: 3))

        fixture.dataSource.rowCounts = [5, 5]
        fixture.grid.reloadData()

        #expect(fixture.grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 3)))
        #expect(fixture.delegate.rangeChanges.last == fixture.grid.selectedRange)
    }

    // MARK: Finishing

    /// The delegate hears the user finished selecting once per tap, handle
    /// drag or pointer drag, but not when a drag is cut short or the app sets
    /// the range.
    @Test func finishingIsReportedOncePerGesture() {
        let fixture = makeGrid()
        let grid = fixture.grid

        _ = grid.collectionView(grid.collectionView, shouldSelectItemAt: fixture.itemPath(row: 2, column: 1))

        #expect(fixture.delegate.finishedRanges == [SwiftGridSelectionRange(cell: cell(row: 2, column: 1))])

        fixture.drag(from: fixture.handleCenter(1), to: fixture.bottomRight(row: 4, column: 2))

        #expect(fixture.delegate.finishedRanges.last == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2)))
        #expect(fixture.delegate.finishedRanges.count == 2)

        // Cut short by a reload, or set by the app: no finish.
        grid.beginRangeDrag(at: fixture.handleCenter(1), touch: fixture.gridPoint(fixture.handleCenter(1)))
        grid.dragRange(touch: fixture.gridPoint(fixture.bottomRight(row: 6, column: 2)))
        grid.reloadData()
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0))

        #expect(grid.sgRangeDragSession == nil)
        #expect(fixture.delegate.finishedRanges.count == 2)
    }

    /// The grid says the user is selecting from the moment they pick up a
    /// handle until they let go, before the delegate hears they finished, and
    /// not after a reload cuts the drag short.
    @Test func isSelectingRangeSpansTheDrag() {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1))

        #expect(!grid.isSelectingRange)

        let start = fixture.handleCenter(1)
        grid.beginRangeDrag(at: start, touch: fixture.gridPoint(start))

        // Picked up, but not yet moved to another cell.
        #expect(grid.isSelectingRange)
        #expect(fixture.delegate.rangeChanges.count == 1)

        grid.dragRange(touch: fixture.gridPoint(fixture.bottomRight(row: 4, column: 2)))
        grid.endRangeDrag(finished: true)

        #expect(!grid.isSelectingRange)
        #expect(fixture.delegate.finishedRanges.count == 1)

        grid.beginRangeDrag(at: fixture.handleCenter(1), touch: fixture.gridPoint(fixture.handleCenter(1)))

        #expect(grid.isSelectingRange)

        grid.reloadData()

        #expect(!grid.isSelectingRange)
        #expect(fixture.delegate.finishedRanges.count == 1)
    }

    /// Picking up the top-left handle re-anchors the range at the bottom
    /// right without reporting a change; the drag reports one once it covers
    /// other cells, anchored there.
    @Test func pickingUpAHandleReportsNoChange() {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2))
        let start = fixture.handleCenter(0)

        grid.beginRangeDrag(at: start, touch: fixture.gridPoint(start))
        grid.dragRange(touch: fixture.gridPoint(start))

        #expect(fixture.delegate.rangeChanges.count == 1)
        #expect(grid.selectedRange?.anchor == cell(row: 2, column: 1))

        grid.dragRange(touch: fixture.gridPoint(fixture.topLeft(row: 1, column: 0)))
        grid.endRangeDrag(finished: true)

        #expect(fixture.delegate.rangeChanges.count == 2)
        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 4, column: 2), end: cell(row: 1, column: 0)))
    }

    /// Moving a row shifts the rows between where it was and where it lands:
    /// a range over any of them is cleared, one clear of them is kept.
    @Test func movingRowsThroughTheRangeClearsIt() async throws {
        let fixture = makeGrid()
        let grid = fixture.grid
        fixture.dataSource.rowsCanMove = true
        grid.isReorderingRows = true
        let range = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 3, column: 2))
        grid.selectedRange = range

        func move(row: Int, toRow target: Int) async throws {
            let start = fixture.middle(row: row, column: 1)
            grid.beginRowMove(at: start, touchY: fixture.gridPoint(start).y)
            grid.moveRow(touchY: fixture.gridPoint(fixture.middle(row: target, column: 1)).y)

            UIView.setAnimationsEnabled(false)
            defer { UIView.setAnimationsEnabled(true) }

            grid.endRowMove(cancelled: false)

            for _ in 0..<200 where fixture.layout.rowMove != nil {
                try await Task.sleep(nanoseconds: 10_000_000)
            }
        }

        try await move(row: 6, toRow: 5)

        #expect(fixture.dataSource.moves.count == 1)
        #expect(grid.selectedRange == range)

        try await move(row: 5, toRow: 1)

        #expect(fixture.dataSource.moves.count == 2)
        #expect(grid.selectedRange == nil)
        #expect(fixture.delegate.rangeChanges.last == .some(nil))
    }

    /// The range's rect covers its corner cells where they are drawn, cut to
    /// what the pinned grid header leaves in view; with no range, or none of
    /// it in view, there is none.
    @Test func theRangesRectCoversWhatShows() {
        let fixture = makeGrid()
        let grid = fixture.grid

        #expect(grid.rectForSelectedRange() == nil)

        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 4, column: 2), end: cell(row: 2, column: 1))
        let expected = fixture.attributes(row: 2, column: 1).frame.union(fixture.attributes(row: 4, column: 2).frame)

        #expect(grid.rectForSelectedRange() == expected)

        // Scroll the range's top 10 points under the grid header.
        let header = fixture.delegate.gridHeaderHeight
        let visibleTop = expected.minY - header + 10
        grid.collectionView.contentOffset.y = visibleTop - grid.collectionView.adjustedContentInset.top
        grid.layoutIfNeeded()

        #expect(grid.rectForSelectedRange()?.minY == visibleTop + header)
        #expect(grid.rectForSelectedRange()?.maxY == expected.maxY)

        grid.collectionView.contentOffset.y = expected.maxY + 400
        grid.layoutIfNeeded()

        #expect(grid.rectForSelectedRange() == nil)
    }

    /// A menu on a cell in a range of more than one cell previews the range;
    /// a menu elsewhere, or on a range of one cell, previews the cell.
    @Test func menusInTheRangePreviewTheRange() {
        let fixture = makeGrid()
        let grid = fixture.grid
        fixture.delegate.offersContextMenus = true
        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2))

        _ = grid.contextMenuInteraction(fixture.interaction, configurationForMenuAtLocation: fixture.middle(row: 3, column: 2))

        let lifted = grid.rectForSelectedRange()

        #expect(lifted != nil)
        #expect(grid.contextMenuRangePreviewRect() == lifted)

        // A menu action clearing the range runs before the menu goes: the
        // preview still settles where it was lifted.
        grid.selectedRange = nil

        #expect(grid.contextMenuRangePreviewRect() == lifted)

        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2))

        let outside = grid.contextMenuInteraction(fixture.interaction, configurationForMenuAtLocation: fixture.middle(row: 6, column: 2))

        #expect(outside != nil)
        #expect(grid.contextMenuRangePreviewRect() == nil)

        // A range of just the cell the menu is for.
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 6, column: 2))
        _ = grid.contextMenuInteraction(fixture.interaction, configurationForMenuAtLocation: fixture.middle(row: 6, column: 2))

        #expect(grid.contextMenuRangePreviewRect() == nil)
    }

    // MARK: VoiceOver

    /// In range mode a cell reads as one element, joining what its contents
    /// read, and says it is selected when in the range. In cell mode, or when
    /// told otherwise, it is left as it was.
    @Test func cellsReadAsOneInRangeMode() throws {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1))
        grid.layoutIfNeeded()

        let selected = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 2, column: 1)) as? SwiftGridCell)
        let other = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 3, column: 1)) as? SwiftGridCell)
        // Views set up as UIKit's labels are when VoiceOver runs: tests load
        // without UIKit's accessibility, so a UILabel doesn't say so itself.
        func element(_ label: String, value: String? = nil) -> UIView {
            let view = UIView()
            view.isAccessibilityElement = true
            view.accessibilityLabel = label
            view.accessibilityValue = value

            return view
        }

        let name = element("Ada")
        let hidden = element("Hidden")
        hidden.isHidden = true
        // Elements inside a plain container are read too.
        let group = UIView()
        group.addSubview(element("Total", value: "42"))
        let amount = group
        selected.contentView.addSubview(name)
        selected.contentView.addSubview(hidden)
        selected.contentView.addSubview(amount)

        #expect(selected.isAccessibilityElement)
        #expect(selected.accessibilityLabel == "Ada, Total, 42")
        #expect(selected.accessibilityTraits.contains(.selected))
        #expect(other.isAccessibilityElement)
        #expect(!other.accessibilityTraits.contains(.selected))

        selected.accessibilityLabel = "Custom"

        #expect(selected.accessibilityLabel == "Custom")

        // A cell told to keep its contents separate does.
        other.isAccessibilityElement = false

        #expect(!other.isAccessibilityElement)
        #expect(other.accessibilityCustomActions == nil)

        grid.selectionMode = .cells

        #expect(!selected.isAccessibilityElement)
        #expect(selected.accessibilityCustomActions == nil)
    }

    /// The actions stretch the range from a cell in it, one for each way its
    /// moving corner can still go; cells outside the range offer none.
    @Test func cellsInTheRangeOfferActions() throws {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 3, column: 2))
        grid.layoutIfNeeded()

        let inside = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 2, column: 1)))
        let outside = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 5, column: 1)))

        #expect(
            inside.accessibilityCustomActions?.map(\.name) == [
                "Extend Selection Up", "Extend Selection Down", "Extend Selection Left", "Extend Selection Right",
            ])
        #expect(outside.accessibilityCustomActions == nil)

        // At the grid's top-left corner the end can only go down or right.
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0))
        grid.layoutIfNeeded()

        let corner = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 0, column: 0)))

        #expect(corner.accessibilityCustomActions?.map(\.name) == ["Extend Selection Down", "Extend Selection Right"])
    }

    /// Actions an app sets on a cell, such as its menu's commands, come
    /// before the range's, and stay when the cell leaves the range.
    @Test func appActionsComeBeforeTheRanges() throws {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0))
        grid.layoutIfNeeded()

        let corner = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 0, column: 0)))
        corner.accessibilityCustomActions = [UIAccessibilityCustomAction(name: "Copy") { _ in true }]

        #expect(corner.accessibilityCustomActions?.map(\.name) == ["Copy", "Extend Selection Down", "Extend Selection Right"])

        grid.selectedRange = nil
        grid.layoutIfNeeded()

        #expect(corner.accessibilityCustomActions?.map(\.name) == ["Copy"])
    }

    /// An action moves the range's end a cell, keeping its anchor, and tells
    /// the delegate the range changed and that the user finished; stepping
    /// back toward the anchor shrinks it.
    @Test func actionsStepTheRangesEnd() throws {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1))
        grid.layoutIfNeeded()

        let cell21 = try #require(grid.collectionView.cellForItem(at: fixture.itemPath(row: 2, column: 1)))
        let down = try #require(cell21.accessibilityCustomActions?.first { $0.name == "Extend Selection Down" })

        #expect(down.actionHandler?(down) == true)

        grid.stepSelectedRange(.down)
        grid.stepSelectedRange(.right)

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 4, column: 2)))
        #expect(fixture.delegate.finishedRanges.count == 3)
        #expect(fixture.delegate.rangeChanges.count == 4)
        #expect(grid.accessibilityDescription(of: grid.selectedRange!) == "3 rows by 2 columns selected, 6 cells")

        grid.stepSelectedRange(.up)
        grid.stepSelectedRange(.left)

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 3, column: 1)))
        #expect(grid.accessibilityDescription(of: grid.selectedRange!) == "2 rows by 1 column selected, 2 cells")
        #expect(
            grid.accessibilityDescription(of: SwiftGridSelectionRange(anchor: cell(row: 0, column: 0), end: cell(row: 0, column: 2)))
                == "1 row by 3 columns selected, 3 cells")

        // Past the grid's edge nothing happens.
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 0, column: 0))

        #expect(!grid.stepSelectedRange(.up))
        #expect(grid.selectedRange == SwiftGridSelectionRange(cell: cell(row: 0, column: 0)))
        #expect(grid.accessibilityDescription(of: grid.selectedRange!) == "1 cell selected")
    }

    /// Stepping down from a section's last row goes on to the next section
    /// with rows, and back up again.
    @Test func actionsStepAcrossSections() {
        let fixture = makeGrid(rowCounts: [3, 0, 3])
        let grid = fixture.grid
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1))

        #expect(grid.stepSelectedRange(.down))
        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 1), end: cell(row: 0, column: 1, section: 2)))

        #expect(grid.stepSelectedRange(.up))
        #expect(grid.selectedRange == SwiftGridSelectionRange(cell: cell(row: 2, column: 1)))

        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1, section: 2))

        #expect(!grid.stepSelectedRange(.down))
    }

    /// Stepping to a cell out of view scrolls just enough to show it whole,
    /// and not at all for one already in view.
    @Test func steppingRevealsTheEnd() {
        let fixture = makeGrid()
        let grid = fixture.grid
        let collectionView = grid.collectionView!
        let start = collectionView.contentOffset
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 1, column: 1))

        grid.stepSelectedRange(.down)

        #expect(collectionView.contentOffset == start)

        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 9, column: 2))
        grid.stepSelectedRange(.down)
        grid.stepSelectedRange(.right)
        grid.layoutIfNeeded()

        let end = grid.rectForCell(at: cell(row: 10, column: 3))!
        let visible = fixture.layout.unobscuredVisibleRect

        #expect(collectionView.contentOffset.y > start.y)
        #expect(collectionView.contentOffset.x > start.x)
        #expect(visible.contains(end))
        // Just enough: the end sits at the bottom and right edges.
        #expect(abs(end.maxX - visible.maxX) < 0.5)
    }

    // MARK: Styling

    /// The style reaches the cells in the range and the handles, which draw
    /// with it; cells outside the range carry none.
    @Test func theStyleReachesCellsAndHandles() {
        let fixture = makeGrid()
        let grid = fixture.grid
        let style = SwiftGridSelectionStyle(
            fillColor: .systemYellow, borderColor: .systemOrange, borderWidth: 4, handleColor: .systemRed, handleRingColor: .black,
            handleDiameter: 20)
        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 2, column: 0), end: cell(row: 3, column: 1))
        grid.selectedRangeStyle = style
        grid.layoutIfNeeded()

        #expect(fixture.attributes(row: 2, column: 1).selectedRangeStyle == style)
        #expect(fixture.attributes(row: 5, column: 1).selectedRangeStyle == nil)

        let handle = fixture.layout.layoutAttributesForRangeHandle(at: IndexPath(item: 1, section: 0)) as! SwiftGridLayoutAttributes

        #expect(handle.selectedRangeStyle == style)
        #expect(handle.frame.width == 32)
        #expect(fixture.layout.rangeHandleInset == 12)

        let visible = grid.collectionView.cellForItem(at: fixture.itemPath(row: 2, column: 1)) as? SwiftGridCell

        #expect(visible?.rangeView?.style == style)
        #expect(visible?.rangeView?.backgroundColor == .systemYellow)
    }

    /// With no colors set, the range follows the grid's tint.
    @Test func theDefaultStyleFollowsTheTint() {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.tintColor = .systemPink
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 2, column: 1))
        grid.layoutIfNeeded()

        let visible = grid.collectionView.cellForItem(at: fixture.itemPath(row: 2, column: 1)) as? SwiftGridCell

        #expect(visible?.rangeView?.backgroundColor == UIColor.systemPink.withAlphaComponent(0.12))
    }

    // MARK: Auto-Scrolling

    /// Auto-scroll runs toward an edge only in the zone along it, faster
    /// deeper in.
    @Test func autoScrollSpeedsUpTowardTheEdges() {
        let speed = { SwiftGridView.autoScrollSpeed(at: $0, from: 100, to: 500) }

        #expect(speed(300) == 0)
        #expect(speed(160) == 0)
        #expect(speed(130) == -0.5)
        #expect(speed(90) == -1)
        #expect(speed(470) == 0.5)
        #expect(speed(520) == 1)
        #expect(SwiftGridView.autoScrollSpeed(at: 5, from: 10, to: 10) == 0)
    }

    // MARK: Rows and Columns

    /// A header standing in for one the grid vended.
    private func header(_ kind: String = SwiftGridElementKindHeader, column: Int, grid: SwiftGridView) -> SwiftGridReusableView {
        let view = SwiftGridReusableView(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
        view.delegate = grid
        view.elementKind = kind
        view.indexPath = IndexPath(forSGRow: 0, atColumn: column, inSection: 0)

        return view
    }

    /// The grid's helpers make ranges of whole columns, through every section
    /// with rows, and whole rows, every column.
    @Test func helpersMakeWholeColumnsAndRows() {
        let fixture = makeGrid(rowCounts: [0, 5, 3, 0])
        let grid = fixture.grid

        #expect(grid.rangeForColumns(2...3) == SwiftGridSelectionRange(anchor: cell(row: 0, column: 2, section: 1), end: cell(row: 2, column: 3, section: 2)))
        #expect(grid.rangeForColumns(6...20)?.columns == 6...7)
        #expect(
            grid.rangeForRows(from: cell(row: 4, column: 3, section: 1), through: cell(row: 1, column: 0, section: 2))
                == SwiftGridSelectionRange(anchor: cell(row: 4, column: 0, section: 1), end: cell(row: 1, column: 7, section: 2)))
        #expect(
            grid.rangeForRows(from: cell(row: 1, column: 0, section: 2), through: cell(row: 4, column: 0, section: 1))?.topLeft
                == cell(row: 4, column: 0, section: 1))
        #expect(
            grid.rangeForRows(from: cell(row: 1, column: 0, section: 2), through: cell(row: 4, column: 0, section: 1))?.bottomRight
                == cell(row: 1, column: 7, section: 2))
    }

    /// In range mode a tap on a column header selects its column through every
    /// section, a grouped header its columns, and a shift-click stretches the
    /// range to the tapped column; the header learns its column is selected.
    @Test func headersSelectColumns() {
        let fixture = makeGrid()
        fixture.dataSource.columnGroupings = [[4, 5]]
        fixture.grid.reloadData()
        let grid = fixture.grid
        let column3 = header(column: 3, grid: grid)

        grid.swiftGridReusableView(column3, didSelectViewAtIndexPath: column3.indexPath)

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 0, column: 3), end: cell(row: 11, column: 3, section: 1)))
        #expect(!column3.selected)
        #expect(fixture.delegate.finishedRanges.last == grid.selectedRange)
        #expect(
            (fixture.layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 3, section: 0))
                as? SwiftGridLayoutAttributes)?.isInSelectedRange == true)
        #expect(
            (fixture.layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 2, section: 0))
                as? SwiftGridLayoutAttributes)?.isInSelectedRange == false)

        // A second tap selects again rather than deselecting.
        grid.swiftGridReusableView(column3, didDeselectViewAtIndexPath: column3.indexPath)

        #expect(grid.selectedRange?.columns == 3...3)

        let column1 = header(column: 1, grid: grid)
        column1.sgLastModifierFlags = .shift
        grid.swiftGridReusableView(column1, didSelectViewAtIndexPath: column1.indexPath)

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 0, column: 3), end: cell(row: 11, column: 1, section: 1)))

        let grouped = header(SwiftGridElementKindGroupedHeader, column: 0, grid: grid)
        grid.swiftGridReusableView(grouped, didSelectViewAtIndexPath: grouped.indexPath)

        #expect(grid.selectedRange?.columns == 4...5)
        #expect(
            (fixture.layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindGroupedHeader, at: IndexPath(item: 0, section: 0))
                as? SwiftGridLayoutAttributes)?.isInSelectedRange == true)

        // A range short of the last row doesn't cover the column.
        grid.selectedRange = SwiftGridSelectionRange(anchor: cell(row: 0, column: 3), end: cell(row: 10, column: 3, section: 1))

        #expect(
            (fixture.layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 3, section: 0))
                as? SwiftGridLayoutAttributes)?.isInSelectedRange == false)
    }

    /// With column selection off, or in cells mode, a header tap leaves the
    /// range alone.
    @Test func headersCanLeaveTheRangeAlone() {
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.selectsColumnsFromHeaders = false
        grid.selectedRange = SwiftGridSelectionRange(cell: cell(row: 1, column: 1))
        let column3 = header(column: 3, grid: grid)

        grid.swiftGridReusableView(column3, didSelectViewAtIndexPath: column3.indexPath)

        #expect(grid.selectedRange == SwiftGridSelectionRange(cell: cell(row: 1, column: 1)))
    }

    /// With frozen-column row selection on, a tap on a frozen cell selects its
    /// row, and a pointer drag or shift-click from there selects whole rows,
    /// across sections; other cells still select one cell. Off, a frozen cell
    /// selects itself.
    @Test func frozenCellsSelectRowsWhenAsked() {
        let fixture = makeGrid(rowCounts: [4, 4], frozenColumns: 1)
        let grid = fixture.grid

        _ = grid.collectionView(grid.collectionView, shouldSelectItemAt: fixture.itemPath(row: 2, column: 0))

        #expect(grid.selectedRange == SwiftGridSelectionRange(cell: cell(row: 2, column: 0)))

        grid.selectsRowsFromFrozenColumns = true
        _ = grid.collectionView(grid.collectionView, shouldSelectItemAt: fixture.itemPath(row: 2, column: 0))

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 2, column: 0), end: cell(row: 2, column: 7)))

        _ = grid.collectionView(grid.collectionView, shouldSelectItemAt: fixture.itemPath(row: 1, column: 2))

        #expect(grid.selectedRange == SwiftGridSelectionRange(cell: cell(row: 1, column: 2)))

        fixture.drag(from: fixture.middle(row: 1, column: 0), to: fixture.middle(row: 3, column: 0))

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 3, column: 7)))

        fixture.drag(from: fixture.middle(row: 0, column: 0, section: 1), to: fixture.middle(row: 0, column: 0, section: 1), extending: true)

        #expect(grid.selectedRange == SwiftGridSelectionRange(anchor: cell(row: 1, column: 0), end: cell(row: 0, column: 7, section: 1)))
    }

    /// In range mode a grid header reads as one element, joining its contents,
    /// and as selected when its column is; section headers are left alone.
    @Test func headersReadAsSelected() throws {
        let fixture = makeGrid()
        let grid = fixture.grid
        let view = header(column: 3, grid: grid)
        let label = UIView()
        label.isAccessibilityElement = true
        label.accessibilityLabel = "Price"
        view.contentView.addSubview(label)
        grid.collectionView.addSubview(view)

        #expect(view.isAccessibilityElement)
        #expect(view.accessibilityLabel == "Price")
        #expect(!view.accessibilityTraits.contains(.selected))

        grid.selectedRange = grid.rangeForColumns(3...3)
        view.apply(fixture.layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 3, section: 0))!)

        #expect(view.isInSelectedRange)
        #expect(view.accessibilityTraits.contains(.selected))

        let sectionHeader = header(SwiftGridElementKindSectionHeader, column: 0, grid: grid)
        grid.collectionView.addSubview(sectionHeader)

        #expect(!sectionHeader.isAccessibilityElement)

        grid.selectionMode = .cells

        #expect(!view.isAccessibilityElement)
    }
}
