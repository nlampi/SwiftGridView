//
// SwiftGridViewRowMoveTests.swift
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

/// Moving rows: the layout makes room for a row being dragged, and the grid
/// lifts, moves and drops it. The geometry grid is 320 x 480, with rows of 40,
/// 50 and 60 points in turn, a 40 point grid header and 25 point section
/// headers.
@MainActor
@Suite struct SwiftGridViewRowMoveTests {

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let window: UIWindow
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var layout: SwiftGridLayout { grid.collectionView.collectionViewLayout as! SwiftGridLayout }
        var columns: Int { dataSource.columns }

        func frame(ofRow row: Int, section: Int = 0) -> CGRect {
            layout.layoutAttributesForItem(at: IndexPath(item: row * columns, section: section))!.frame
        }

        /// The middle of a row's second cell, in content coordinates.
        func middle(ofRow row: Int, section: Int = 0) -> CGPoint {
            let frame = layout.layoutAttributesForItem(at: IndexPath(item: row * columns + 1, section: section))!.frame

            return CGPoint(x: frame.midX, y: frame.midY)
        }

        /// A point in content coordinates, as a y in the grid's coordinates.
        func gridY(_ point: CGPoint) -> CGFloat {
            grid.convert(point, from: grid.collectionView).y
        }

        /// Lifts the row under a point and drags it by `distance`.
        func drag(row: Int, section: Int = 0, by distance: CGFloat) {
            let start = middle(ofRow: row, section: section)
            grid.beginRowMove(at: start, touchY: gridY(start))
            grid.moveRow(touchY: gridY(start) + distance)
        }

        /// Ends a move and waits for it to land: the landing animation's
        /// completion arrives on the main queue, which the wait gives back.
        func drop(cancelled: Bool = false) async throws {
            UIView.setAnimationsEnabled(false)
            defer { UIView.setAnimationsEnabled(true) }

            grid.endRowMove(cancelled: cancelled)

            for _ in 0..<200 where layout.rowMove != nil {
                try await Task.sleep(nanoseconds: 10_000_000)
            }
        }
    }

    private func makeGrid(rowCounts: [Int] = [12, 12], frozenRows: Int = 0, rowsCanMove: Bool = true) -> Fixture {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let grid = SwiftGridView(frame: window.bounds)
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.rowCounts = rowCounts
        dataSource.frozenRowsPerSection = frozenRows
        dataSource.rowsCanMove = rowsCanMove
        grid.dataSource = dataSource
        grid.delegate = delegate
        grid.isReorderingRows = true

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

        return Fixture(grid: grid, window: window, dataSource: dataSource, delegate: delegate)
    }

    // MARK: Layout

    /// The moving row is drawn hidden where it is headed; the rows it passes
    /// shift by its height, and the rest stay put.
    @Test(arguments: [(2, 5), (6, 1)] as [(Int, Int)])
    func rowsMakeRoomForAMovingRow(row: Int, destination: Int) {
        let fixture = makeGrid()
        let natural = (0..<12).map { fixture.frame(ofRow: $0) }

        fixture.layout.rowMove = SwiftGridLayout.RowMove(section: 0, row: row, destination: destination)

        let moving = fixture.layout.layoutAttributesForItem(at: IndexPath(item: row * fixture.columns, section: 0))!
        let height = natural[row].height

        #expect(moving.isHidden)

        if destination > row {
            #expect(moving.frame.minY == natural[destination].maxY - height)
        } else {
            #expect(moving.frame.minY == natural[destination].minY)
        }

        for other in 0..<12 where other != row {
            let shift: CGFloat
            if row < other && other <= destination {
                shift = -height
            } else if destination <= other && other < row {
                shift = height
            } else {
                shift = 0
            }

            #expect(fixture.frame(ofRow: other).minY == natural[other].minY + shift, "row \(other)")
        }

        // The other section is untouched.
        #expect(fixture.frame(ofRow: row, section: 1) == fixture.frame(ofRow: row, section: 1))
        #expect(fixture.layout.layoutAttributesForItem(at: IndexPath(item: row * fixture.columns, section: 1))!.isHidden == false)
    }

    @Test func positionsAndRowsAreInverse() {
        let fixture = makeGrid()

        for (row, destination) in [(2, 5), (6, 1), (4, 4), (0, 11)] {
            fixture.layout.rowMove = SwiftGridLayout.RowMove(section: 0, row: row, destination: destination)

            #expect(Set((0..<12).map { fixture.layout.displayedRow($0, inSection: 0) }) == Set(0..<12))

            for position in 0..<12 {
                #expect(fixture.layout.displayedRow(fixture.layout.row(displayedAt: position, inSection: 0), inSection: 0) == position)
            }
        }
    }

    /// Rect queries must return exactly the cells a brute-force check finds,
    /// though the moving row is no longer in order.
    @Test func rectQueriesMatchBruteForceDuringAMove() {
        let fixture = makeGrid(rowCounts: [30, 12])
        let layout = fixture.layout
        let itemCount = 30 * fixture.columns

        for (row, destination) in [(3, 20), (25, 2)] {
            layout.rowMove = SwiftGridLayout.RowMove(section: 0, row: row, destination: destination)

            for y in stride(from: CGFloat(0), through: 1200, by: 150) {
                fixture.grid.setContentOffset(CGPoint(x: 0, y: y), animated: false)
                fixture.grid.layoutIfNeeded()
                let rect = fixture.grid.collectionView.bounds

                let expected = Set(
                    (0..<itemCount).filter { layout.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))!.frame.intersects(rect) })
                let found = Set(
                    (layout.layoutAttributesForElements(in: rect) ?? [])
                        .filter { $0.representedElementCategory == .cell && $0.indexPath.section == 0 }
                        .map(\.indexPath.item))

                #expect(found == expected, "move \(row) to \(destination), offset \(y)")
            }
        }
    }

    /// Scrolling to a row the move has shifted puts it where it is drawn: at
    /// the top, under the grid header and its sticky section header.
    @Test(arguments: [(2, 30, 20), (30, 2, 10)] as [(Int, Int, Int)])
    func scrollingToAShiftedRowFindsIt(row: Int, destination: Int, target: Int) {
        let fixture = makeGrid(rowCounts: [40, 12])
        fixture.layout.rowMove = SwiftGridLayout.RowMove(section: 0, row: row, destination: destination)

        fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: target, atColumn: 1, inSection: 0), atScrollPosition: .top, animated: false)
        fixture.grid.layoutIfNeeded()

        let visibleTop = fixture.grid.collectionView.contentOffset.y + fixture.grid.collectionView.adjustedContentInset.top

        #expect(fixture.frame(ofRow: target).minY - visibleTop == fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight)
    }

    // MARK: Moving

    /// Dragging a row past the middles of three others moves it three places:
    /// the data source moves it, and the grid shows the rows in order again.
    @Test func draggingARowMovesIt() async throws {
        let fixture = makeGrid()
        let start = fixture.middle(ofRow: 2)
        let target = fixture.middle(ofRow: 5)

        fixture.drag(row: 2, by: target.y - start.y + 1)

        #expect(fixture.layout.rowMove == SwiftGridLayout.RowMove(section: 0, row: 2, destination: 5))
        #expect(fixture.grid.sgRowMoveSession?.snapshot.superview === fixture.grid)

        try await fixture.drop()

        #expect(
            fixture.dataSource.moves.map { [$0.from, $0.to] } == [
                [IndexPath(forSGRow: 2, atColumn: 0, inSection: 0), IndexPath(forSGRow: 5, atColumn: 0, inSection: 0)]
            ])
        #expect(fixture.delegate.rowMoveEvents == ["begin 0-2", "end 0-2 0-5"])
        #expect(fixture.grid.sgRowMoveSession == nil)
        #expect(fixture.grid.subviews.count == 1)
        #expect(fixture.layout.layoutAttributesForItem(at: IndexPath(item: 2 * fixture.columns, section: 0))!.isHidden == false)
    }

    /// Rows must be passed by their middle to swap, so a small drag back
    /// does not undo the move.
    @Test func aSmallDragBackKeepsTheTarget() async throws {
        let fixture = makeGrid()
        let start = fixture.middle(ofRow: 2)
        let distance = fixture.middle(ofRow: 3).y - start.y + 1

        fixture.drag(row: 2, by: distance)
        #expect(fixture.layout.rowMove?.destination == 3)

        fixture.grid.moveRow(touchY: fixture.gridY(start) + distance - 5)
        #expect(fixture.layout.rowMove?.destination == 3)

        try await fixture.drop()
    }

    @Test func selectionFollowsTheMovedRows() async throws {
        let fixture = makeGrid()
        let collectionView = fixture.grid.collectionView!
        // Row 2, column 3, and row 4, column 0.
        collectionView.selectItem(at: IndexPath(item: 2 * fixture.columns + 3, section: 0), animated: false, scrollPosition: [])
        collectionView.selectItem(at: IndexPath(item: 4 * fixture.columns, section: 0), animated: false, scrollPosition: [])

        fixture.drag(row: 2, by: fixture.middle(ofRow: 5).y - fixture.middle(ofRow: 2).y + 1)
        try await fixture.drop()

        let selected = Set((collectionView.indexPathsForSelectedItems ?? []).map { [$0.item / fixture.columns, $0.item % fixture.columns] })

        #expect(selected == [[5, 3], [3, 0]])
    }

    @Test func aCancelledMoveLeavesTheRow() async throws {
        let fixture = makeGrid()

        fixture.drag(row: 2, by: fixture.middle(ofRow: 6).y - fixture.middle(ofRow: 2).y + 1)
        #expect(fixture.layout.rowMove?.destination == 6)

        try await fixture.drop(cancelled: true)

        #expect(fixture.dataSource.moves.isEmpty)
        #expect(fixture.delegate.rowMoveEvents == ["begin 0-2", "end 0-2 0-2"])
    }

    @Test func droppingWhereItStartedMovesNothing() async throws {
        let fixture = makeGrid()

        fixture.drag(row: 2, by: 5)
        try await fixture.drop()

        #expect(fixture.dataSource.moves.isEmpty)
        #expect(fixture.delegate.rowMoveEvents == ["begin 0-2", "end 0-2 0-2"])
    }

    // MARK: Limits

    @Test func rowsTheDataSourceKeepsDoNotLift() {
        let fixture = makeGrid(rowsCanMove: false)

        fixture.drag(row: 2, by: 100)

        #expect(fixture.grid.sgRowMoveSession == nil)
        #expect(fixture.layout.rowMove == nil)
        #expect(fixture.delegate.rowMoveEvents.isEmpty)
    }

    /// Frozen rows neither lift nor let rows drop among them.
    @Test func frozenRowsStayPut() async throws {
        let fixture = makeGrid(frozenRows: 2)

        fixture.drag(row: 1, by: 100)
        #expect(fixture.grid.sgRowMoveSession == nil)

        fixture.drag(row: 4, by: fixture.middle(ofRow: 0).y - fixture.middle(ofRow: 4).y - 40)
        #expect(fixture.layout.rowMove?.destination == 2)

        try await fixture.drop()

        #expect(fixture.dataSource.moves.map(\.to.sgRow) == [2])
    }

    @Test func theDelegateCanRedirectTheTarget() async throws {
        let fixture = makeGrid()
        fixture.delegate.moveTarget = { _, proposed in IndexPath(forSGRow: min(proposed.sgRow, 4), atColumn: 0, inSection: 0) }

        fixture.drag(row: 2, by: fixture.middle(ofRow: 8).y - fixture.middle(ofRow: 2).y)
        #expect(fixture.layout.rowMove?.destination == 4)

        // A target in another section is ignored: the row stays where it was.
        fixture.delegate.moveTarget = { _, _ in IndexPath(forSGRow: 1, atColumn: 0, inSection: 1) }
        fixture.grid.moveRow(touchY: fixture.gridY(fixture.middle(ofRow: 2)))
        #expect(fixture.layout.rowMove?.destination == 4)

        try await fixture.drop()

        #expect(fixture.dataSource.moves.map(\.to.sgRow) == [4])
    }

    /// Rows only move in their section: dragged past its end, into the next
    /// section, a row goes to its own section's last place.
    @Test func rowsStayInTheirSection() async throws {
        let fixture = makeGrid(rowCounts: [4, 4])

        fixture.drag(row: 1, by: fixture.middle(ofRow: 2, section: 1).y - fixture.middle(ofRow: 1).y)
        #expect(fixture.layout.rowMove?.destination == 3)

        try await fixture.drop()

        #expect(fixture.dataSource.moves.map { [$0.to.sgSection, $0.to.sgRow] } == [[0, 3]])
    }

    // MARK: Mode

    @Test func reorderingTurnsTheGestureOnAndMenusOff() {
        let fixture = makeGrid()
        fixture.delegate.offersContextMenus = true
        let interaction = fixture.grid.collectionView.interactions.compactMap { $0 as? UIContextMenuInteraction }.first!

        #expect(fixture.grid.sgRowMoveRecognizer.isEnabled)
        #expect(fixture.grid.contextMenuInteraction(interaction, configurationForMenuAtLocation: fixture.middle(ofRow: 2)) == nil)

        fixture.grid.isReorderingRows = false

        #expect(fixture.grid.sgRowMoveRecognizer.isEnabled == false)
        #expect(fixture.grid.contextMenuInteraction(interaction, configurationForMenuAtLocation: fixture.middle(ofRow: 2)) != nil)
    }

    /// Reloading while a dropped row is still landing drops the move too, and
    /// the delegate still hears it end.
    @Test func reloadingWhileARowLandsStillEndsTheMove() async throws {
        let fixture = makeGrid()

        fixture.drag(row: 2, by: fixture.middle(ofRow: 5).y - fixture.middle(ofRow: 2).y + 1)

        UIView.setAnimationsEnabled(false)
        defer { UIView.setAnimationsEnabled(true) }

        // The landing finishes on a later turn of the main queue: reload first.
        fixture.grid.endRowMove(cancelled: false)
        #expect(fixture.layout.rowMove != nil)
        fixture.grid.reloadData()

        for _ in 0..<200 where fixture.delegate.rowMoveEvents.count < 2 {
            try await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(fixture.layout.rowMove == nil)
        #expect(fixture.dataSource.moves.isEmpty)
        #expect(fixture.delegate.rowMoveEvents == ["begin 0-2", "end 0-2 0-2"])
    }

    /// Reloading in the middle of a move drops it, leaving the row in place.
    @Test func reloadingDropsAMoveInProgress() {
        let fixture = makeGrid()

        fixture.drag(row: 2, by: 100)
        fixture.grid.reloadData()

        #expect(fixture.grid.sgRowMoveSession == nil)
        #expect(fixture.layout.rowMove == nil)
        #expect(fixture.grid.subviews.count == 1)
        #expect(fixture.dataSource.moves.isEmpty)
        #expect(fixture.delegate.rowMoveEvents == ["begin 0-2", "end 0-2 0-2"])
    }
}
