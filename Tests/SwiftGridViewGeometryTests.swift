// SwiftGridViewGeometryTests.swift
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

// MARK: - Geometry and Hit-Testing

/// Position lookups and hit-testing on a grid larger than its frame, with
/// varying column widths and row heights. Regression coverage for issue #41.
@MainActor
@Suite struct SwiftGridViewGeometryTests {

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var layout: UICollectionViewLayout { grid.collectionView.collectionViewLayout }

        func scroll(to offset: CGPoint) {
            grid.setContentOffset(offset, animated: false)
            grid.layoutIfNeeded()
        }

        /// Natural (unpinned) x of a column in content coordinates.
        func x(ofColumn column: Int) -> CGFloat {
            (0..<column).reduce(0) { $0 + delegate.columnWidth($1) }
        }

        /// Natural (unpinned) y of a row in content coordinates.
        func y(ofRow row: Int, inSection section: Int) -> CGFloat {
            var y = delegate.gridHeaderHeight

            for previous in 0..<section {
                y += delegate.sectionHeaderHeight + delegate.sectionFooterHeight
                y += (0..<dataSource.rowCounts[previous]).reduce(0) { $0 + delegate.rowHeight($1) }
            }

            y += delegate.sectionHeaderHeight

            return y + (0..<row).reduce(0) { $0 + delegate.rowHeight($1) }
        }

        /// Centre of a cell at its natural position.
        func centre(ofRow row: Int, column: Int, inSection section: Int) -> CGPoint {
            CGPoint(
                x: x(ofColumn: column) + delegate.columnWidth(column) / 2,
                y: y(ofRow: row, inSection: section) + delegate.rowHeight(row) / 2)
        }

        func cellAttributes(in rect: CGRect) -> [UICollectionViewLayoutAttributes] {
            (layout.layoutAttributesForElements(in: rect) ?? []).filter { $0.representedElementCategory == .cell }
        }
    }

    private func makeGrid(frozenColumns: Int = 0, frozenRows: Int = 0, groupings: [[Int]] = [], columnWidths: [CGFloat]? = nil) -> Fixture {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.frozenColumns = frozenColumns
        dataSource.frozenRowsPerSection = frozenRows
        dataSource.columnGroupings = groupings
        if let columnWidths {
            delegate.columnWidthPattern = columnWidths
        }
        grid.dataSource = dataSource
        grid.delegate = delegate

        grid.register(SwiftGridTestCell.self, forCellWithReuseIdentifier: SwiftGridTestCell.reuseIdentifier())
        for kind in [
            SwiftGridElementKindHeader, SwiftGridElementKindGroupedHeader, SwiftGridElementKindFooter, SwiftGridElementKindSectionHeader,
            SwiftGridElementKindSectionFooter,
        ] {
            grid.register(SwiftGridReusableView.self, forSupplementaryViewOfKind: kind, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier())
        }

        grid.reloadData()
        grid.layoutIfNeeded()

        return Fixture(grid: grid, dataSource: dataSource, delegate: delegate)
    }

    // MARK: Issue #41

    @Test func layoutReturnsCellsAboveTheScrollPosition() {
        let fixture = makeGrid()
        fixture.scroll(to: CGPoint(x: 0, y: 2000))

        // Rows 10-12 of section 0 sit well above the visible area.
        let top = fixture.y(ofRow: 10, inSection: 0)
        let rect = CGRect(x: 0, y: top, width: 320, height: 100)
        let rows = Set(fixture.cellAttributes(in: rect).map { IndexPath(item: $0.indexPath.item / fixture.dataSource.columns, section: $0.indexPath.section) })

        #expect(rows.contains(IndexPath(item: 10, section: 0)))
        #expect(rows.contains(IndexPath(item: 11, section: 0)))
    }

    @Test func indexPathForItemFindsCellsAfterScrolling() {
        let fixture = makeGrid()
        fixture.scroll(to: CGPoint(x: 300, y: 2200))

        // A point on screen, and one scrolled out of view above and to the left.
        for (row, column, section) in [(5, 4, 1), (3, 1, 0)] {
            let point = fixture.centre(ofRow: row, column: column, inSection: section)

            #expect(fixture.grid.indexPathForItem(at: point) == IndexPath(forSGRow: row, atColumn: column, inSection: section))
        }
    }

    // MARK: Layout queries

    /// Every rect query must return exactly the elements a brute-force check of
    /// every element finds, wherever the grid is scrolled and whatever is frozen.
    @Test(arguments: [(0, 0), (2, 0), (0, 2), (2, 2)])
    func rectQueriesMatchBruteForce(frozenColumns: Int, frozenRows: Int) {
        let fixture = makeGrid(frozenColumns: frozenColumns, frozenRows: frozenRows)
        let layout = fixture.layout
        let columns = fixture.dataSource.columns
        let contentSize = layout.collectionViewContentSize

        for offset in [CGPoint.zero, CGPoint(x: 250, y: 900), CGPoint(x: 400, y: 2100), CGPoint(x: 0, y: contentSize.height - 480)] {
            fixture.scroll(to: offset)

            let rects = [
                CGRect(origin: offset, size: fixture.grid.bounds.size),
                CGRect(x: 0, y: 0, width: contentSize.width, height: 300),
                CGRect(x: offset.x + 30, y: offset.y - 400, width: 200, height: 250),
            ]

            for rect in rects {
                var expected: Set<String> = []

                for section in 0..<fixture.dataSource.rowCounts.count {
                    for item in 0..<(columns * fixture.dataSource.rowCounts[section]) {
                        let attributes = layout.layoutAttributesForItem(at: IndexPath(item: item, section: section))!

                        if attributes.frame.intersects(rect) {
                            expected.insert("cell \(section)-\(item)")
                        }
                    }
                }

                let found = Set(fixture.cellAttributes(in: rect).map { "cell \($0.indexPath.section)-\($0.indexPath.item)" })

                #expect(found == expected, "offset \(offset.debugDescription), rect \(rect.debugDescription)")
            }
        }
    }

    @Test func cellFramesFollowVaryingSizes() throws {
        let fixture = makeGrid()

        for (row, column, section) in [(0, 0, 0), (7, 3, 0), (0, 5, 1), (39, 7, 1)] {
            let indexPath = IndexPath(forSGRow: row, atColumn: column, inSection: section)
            let frame = try #require(fixture.grid.rectForCell(at: indexPath))

            #expect(frame.origin == CGPoint(x: fixture.x(ofColumn: column), y: fixture.y(ofRow: row, inSection: section)))
            #expect(frame.size == CGSize(width: fixture.delegate.columnWidth(column), height: fixture.delegate.rowHeight(row)))
        }
    }

    @Test func contentSizeSumsEveryRowAndChrome() {
        let fixture = makeGrid()
        let lastSection = fixture.dataSource.rowCounts.count - 1
        let lastRow = fixture.dataSource.rowCounts[lastSection]
        let expectedHeight =
            fixture.y(ofRow: lastRow, inSection: lastSection) + fixture.delegate.sectionFooterHeight + fixture.delegate.gridFooterHeight

        #expect(fixture.layout.collectionViewContentSize.height == expectedHeight)
    }

    // MARK: Hit-testing

    @Test func indexPathForItemFindsPinnedFrozenColumns() {
        let fixture = makeGrid(frozenColumns: 2)
        fixture.scroll(to: CGPoint(x: 400, y: 0))
        let rowY = fixture.centre(ofRow: 2, column: 0, inSection: 0).y

        // Column 1 is pinned at x 480-580, over unfrozen column 4's natural place.
        #expect(fixture.grid.indexPathForItem(at: CGPoint(x: 530, y: rowY)) == IndexPath(forSGRow: 2, atColumn: 1, inSection: 0))
        // Column 5 sits just right of the pinned columns.
        #expect(fixture.grid.indexPathForItem(at: CGPoint(x: 590, y: rowY)) == IndexPath(forSGRow: 2, atColumn: 5, inSection: 0))
        // A frozen column's natural place, scrolled out of view, is empty.
        #expect(fixture.grid.indexPathForItem(at: CGPoint(x: 40, y: rowY)) == nil)
    }

    @Test func indexPathForItemFindsPinnedFrozenRows() throws {
        let fixture = makeGrid(frozenRows: 2)
        fixture.scroll(to: CGPoint(x: 0, y: 800))

        // With sticky headers, frozen rows pin below the grid and section headers.
        let pinnedTop = 800 + fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight
        let frozenRow1 = try #require(fixture.grid.rectForCell(at: IndexPath(forSGRow: 1, atColumn: 0, inSection: 0)))

        #expect(frozenRow1.minY == pinnedTop + fixture.delegate.rowHeight(0))
        #expect(fixture.grid.indexPathForItem(at: CGPoint(x: 10, y: frozenRow1.midY)) == IndexPath(forSGRow: 1, atColumn: 0, inSection: 0))
    }

    /// Frozen rows of differing heights stop at the end of their section,
    /// rather than overrunning it by the difference from the row they are in.
    @Test func frozenRowsStopAtTheirSectionEnd() throws {
        let fixture = makeGrid(frozenRows: 2)
        let sectionFooterTop = fixture.y(ofRow: fixture.dataSource.rowCounts[0], inSection: 0)
        fixture.scroll(to: CGPoint(x: 0, y: sectionFooterTop - 20))

        let row0 = try #require(fixture.grid.rectForCell(at: IndexPath(forSGRow: 0, atColumn: 0, inSection: 0)))
        let row1 = try #require(fixture.grid.rectForCell(at: IndexPath(forSGRow: 1, atColumn: 0, inSection: 0)))

        #expect(row1.maxY == sectionFooterTop)
        #expect(row0.maxY == row1.minY)
    }

    @Test func stickyHeadersAndFootersCoverCells() throws {
        let fixture = makeGrid()
        fixture.scroll(to: CGPoint(x: 0, y: 1000))

        // Grid header pinned at the top of the visible area.
        let header = try #require(fixture.grid.indexPathForSupplementaryView(at: CGPoint(x: 130, y: 1010)))
        #expect(header.kind == SwiftGridElementKindHeader)
        #expect(header.indexPath == IndexPath(forSGRow: 0, atColumn: 1, inSection: 0))
        #expect(fixture.grid.indexPathForItem(at: CGPoint(x: 130, y: 1010)) == nil)

        // Section header pinned below it.
        let sectionHeader = try #require(fixture.grid.indexPathForSupplementaryView(at: CGPoint(x: 10, y: 1050)))
        #expect(sectionHeader.kind == SwiftGridElementKindSectionHeader)
        #expect(sectionHeader.indexPath.sgSection == 0)

        // Grid footer pinned at the bottom of the visible area.
        let footer = try #require(fixture.grid.indexPathForSupplementaryView(at: CGPoint(x: 10, y: 1000 + 480 - 5)))
        #expect(footer.kind == SwiftGridElementKindFooter)

        // A cell below the pinned headers is a cell, not a header.
        let cellPoint = CGPoint(x: 10, y: 1200)
        #expect(fixture.grid.indexPathForSupplementaryView(at: cellPoint) == nil)
        #expect(fixture.grid.indexPathForItem(at: cellPoint) != nil)
    }

    @Test func pointsOutsideTheContentFindNothing() {
        let fixture = makeGrid()

        for point in [CGPoint(x: -5, y: 100), CGPoint(x: 100, y: -5), CGPoint(x: 10_000, y: 100), CGPoint(x: 100, y: 100_000)] {
            #expect(fixture.grid.indexPathForItem(at: point) == nil)
            #expect(fixture.grid.indexPathForSupplementaryView(at: point) == nil)
        }
    }

    @Test(arguments: [SwiftGridZoomAxis.horizontal, .vertical, .both])
    func hitTestingFollowsZoom(axis: SwiftGridZoomAxis) throws {
        let fixture = makeGrid()
        fixture.grid.zoomAxis = axis
        fixture.grid.zoomScale = 2
        fixture.grid.layoutIfNeeded()

        let indexPath = IndexPath(forSGRow: 4, atColumn: 2, inSection: 0)
        let frame = try #require(fixture.grid.rectForCell(at: indexPath))

        #expect(frame.width == fixture.delegate.columnWidth(2) * (axis.scalesHorizontally ? 2 : 1))
        #expect(frame.height == fixture.delegate.rowHeight(4) * (axis.scalesVertically ? 2 : 1))
        #expect(fixture.grid.indexPathForItem(at: CGPoint(x: frame.midX, y: frame.midY)) == indexPath)
    }

    // MARK: Grouped headers

    /// A grouped header must span exactly the column headers beneath it at
    /// every zoom, not round its total width separately from theirs.
    @Test(arguments: [0, 1])
    func groupedHeadersMeetTheirColumnHeadersAtEveryZoom(frozenColumns: Int) throws {
        // The UIKit example's widths: zoomed, they round unevenly column by column.
        let fixture = makeGrid(frozenColumns: frozenColumns, groupings: [[1, 3], [4, 6]], columnWidths: [200, 225, 250])
        fixture.grid.zoomAxis = .horizontal
        let layout = fixture.layout

        for step in 0...60 {
            let scale = 0.5 + CGFloat(step) * 0.025
            fixture.grid.zoomScale = scale
            fixture.grid.layoutIfNeeded()

            for (index, grouping) in [[1, 3], [4, 6]].enumerated() {
                let group = try #require(
                    layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindGroupedHeader, at: IndexPath(item: index, section: 0)))
                let first = try #require(
                    layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: grouping[0], section: 0)))
                let last = try #require(
                    layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: grouping[1], section: 0)))

                #expect(group.frame.minX == first.frame.minX, "grouping \(grouping) at zoom \(scale)")
                #expect(group.frame.maxX == last.frame.maxX, "grouping \(grouping) at zoom \(scale)")
            }
        }
    }

    /// A grouping that starts in a frozen column is pinned with it, but its
    /// right edge stays on its last column's header, zoomed or not.
    @Test(arguments: [1.0, 1.25, 0.75])
    func groupedHeaderOverFrozenColumnsKeepsItsRightEdge(scale: CGFloat) throws {
        let fixture = makeGrid(frozenColumns: 2, groupings: [[1, 3]], columnWidths: [200, 225, 250])
        fixture.grid.zoomAxis = .horizontal
        fixture.grid.zoomScale = scale
        fixture.scroll(to: CGPoint(x: 50, y: 0))

        let layout = fixture.layout
        let group = try #require(
            layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindGroupedHeader, at: IndexPath(item: 0, section: 0)))
        let pinnedFirst = try #require(
            layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 1, section: 0)))
        let last = try #require(
            layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 3, section: 0)))

        #expect(group.frame.minX == pinnedFirst.frame.minX)
        #expect(group.frame.maxX == last.frame.maxX)
    }

    // MARK: Rects

    @Test func rectForRowSpansTheContentWidth() throws {
        let fixture = makeGrid(frozenColumns: 2)
        fixture.scroll(to: CGPoint(x: 300, y: 0))

        let indexPath = IndexPath(forSGRow: 3, atColumn: 6, inSection: 1)
        let row = try #require(fixture.grid.rectForRow(at: indexPath))

        #expect(row.minX == 0)
        #expect(row.width == fixture.layout.collectionViewContentSize.width)
        #expect(row.minY == fixture.y(ofRow: 3, inSection: 1))
        #expect(row.height == fixture.delegate.rowHeight(3))
    }

    @Test func rectsAreNilOutsideTheGrid() {
        let fixture = makeGrid()

        for indexPath in [
            IndexPath(forSGRow: 40, atColumn: 0, inSection: 0), IndexPath(forSGRow: 0, atColumn: 0, inSection: 2),
            IndexPath(forSGRow: -1, atColumn: 0, inSection: 0), IndexPath(item: 0, section: 0),
        ] {
            #expect(fixture.grid.rectForCell(at: indexPath) == nil)
            #expect(fixture.grid.rectForRow(at: indexPath) == nil)
        }

        // A row ignores the column, so only the cell is out of range.
        let pastLastColumn = IndexPath(forSGRow: 0, atColumn: 8, inSection: 0)
        #expect(fixture.grid.rectForCell(at: pastLastColumn) == nil)
        #expect(fixture.grid.rectForRow(at: pastLastColumn) != nil)
    }

    @Test func geometryIsNilWithoutADataSource() {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))

        #expect(grid.indexPathForItem(at: .zero) == nil)
        #expect(grid.indexPathForSupplementaryView(at: .zero) == nil)
        #expect(grid.rectForCell(at: IndexPath(forSGRow: 0, atColumn: 0, inSection: 0)) == nil)
    }

    // MARK: Cache invalidation

    @Test func invalidateLayoutPicksUpNewRowHeights() throws {
        let fixture = makeGrid()
        fixture.delegate.gridHeaderHeight = 100
        fixture.grid.invalidateLayout()

        let frame = try #require(fixture.grid.rectForCell(at: IndexPath(forSGRow: 0, atColumn: 0, inSection: 0)))

        #expect(frame.minY == 100 + fixture.delegate.sectionHeaderHeight)
    }

    @Test func reloadDataPicksUpNewRowCounts() {
        let fixture = makeGrid()
        fixture.dataSource.rowCounts = [3, 2]
        fixture.grid.reloadData()

        #expect(fixture.grid.rectForCell(at: IndexPath(forSGRow: 3, atColumn: 0, inSection: 0)) == nil)
        #expect(fixture.layout.collectionViewContentSize.height == fixture.y(ofRow: 2, inSection: 1) + 20 + 30)
    }
}
