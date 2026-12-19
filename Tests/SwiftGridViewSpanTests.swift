//
// SwiftGridViewSpanTests.swift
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

/// The geometry grid is 320 x 480 with eight columns 780 points wide in all, so
/// it scrolls sideways up to x 460.
@MainActor
@Suite struct SwiftGridViewSpanTests {

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var layout: UICollectionViewLayout { grid.collectionView.collectionViewLayout }

        func scroll(to offset: CGPoint) {
            grid.setContentOffset(offset, animated: false)
            grid.layoutIfNeeded()
        }

        /// Attributes of a kind in a rect, as the collection view would get them.
        func attributes(ofKind kind: String, section: Int = 0, in rect: CGRect? = nil) -> [UICollectionViewLayoutAttributes] {
            let rect = rect ?? CGRect(origin: grid.collectionView.contentOffset, size: grid.bounds.size)

            return (layout.layoutAttributesForElements(in: rect) ?? [])
                .filter { $0.representedElementKind == kind && $0.indexPath.section == section }
        }

        func frame(ofKind kind: String, column: Int = 0, section: Int = 0) -> CGRect {
            layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: column, section: section))!.frame
        }

        var everything: CGRect { CGRect(origin: .zero, size: layout.collectionViewContentSize) }
    }

    private func makeGrid(
        sectionHeaders: [Int: SwiftGridSpan] = [:], sectionFooters: [Int: SwiftGridSpan] = [:], gridFooter: SwiftGridSpan = .perColumn,
        frozenColumns: Int = 0, columnWidths: [CGFloat]? = nil, rowSelection: Bool = false
    ) -> Fixture {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.sectionHeaderSpans = sectionHeaders
        dataSource.sectionFooterSpans = sectionFooters
        dataSource.gridFooterSpan = gridFooter
        dataSource.frozenColumns = frozenColumns
        if let columnWidths { delegate.columnWidthPattern = columnWidths }
        grid.dataSource = dataSource
        grid.delegate = delegate
        grid.rowSelectionEnabled = rowSelection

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

    // MARK: Defaults

    @Test func spansDefaultToOneViewPerColumn() {
        let grid = SwiftGridView(frame: .zero)
        let dataSource = SGMockBasicDataSource()

        #expect(dataSource.dataGridView(grid, spanOfHeaderInSection: 0) == .perColumn)
        #expect(dataSource.dataGridView(grid, spanOfFooterInSection: 0) == .perColumn)
        #expect(dataSource.spanOfGridFooterInDataGridView(grid) == .perColumn)

        let fixture = makeGrid()

        for kind in [SwiftGridElementKindSectionHeader, SwiftGridElementKindSectionFooter, SwiftGridElementKindFooter] {
            #expect(fixture.attributes(ofKind: kind, in: fixture.everything).count == fixture.dataSource.columns, "\(kind)")
        }
    }

    // MARK: Full width section headers

    @Test(arguments: [0, 200, 460] as [CGFloat])
    func fullWidthSectionHeaderSpansTheVisibleArea(scrollX: CGFloat) throws {
        let fixture = makeGrid(sectionHeaders: [0: .fullWidth])
        fixture.scroll(to: CGPoint(x: scrollX, y: 0))

        let headers = fixture.attributes(ofKind: SwiftGridElementKindSectionHeader)
        let header = try #require(headers.first)

        #expect(headers.count == 1)
        #expect(header.indexPath.item == 0)
        #expect(header.frame == CGRect(x: scrollX, y: fixture.delegate.gridHeaderHeight, width: 320, height: fixture.delegate.sectionHeaderHeight))

        // Other sections keep their own span.
        #expect(fixture.attributes(ofKind: SwiftGridElementKindSectionHeader, section: 1, in: fixture.everything).count == fixture.dataSource.columns)
    }

    @Test func fullWidthSectionHeaderStillPins() {
        let fixture = makeGrid(sectionHeaders: [0: .fullWidth])
        fixture.scroll(to: CGPoint(x: 100, y: 500))

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).origin == CGPoint(x: 100, y: 500 + fixture.delegate.gridHeaderHeight))
    }

    @Test func fullWidthIsNoWiderThanTheColumns() {
        let fixture = makeGrid(sectionHeaders: [0: .fullWidth], columnWidths: [20])

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).width == 160)
    }

    @Test func fullWidthKeepsToTheVisibleAreaWhenZoomed() {
        let fixture = makeGrid(sectionHeaders: [0: .fullWidth])
        fixture.grid.zoomScale = 2
        fixture.scroll(to: CGPoint(x: 1000, y: 0))

        #expect(fixture.layout.collectionViewContentSize.width == 1560)
        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).minX == 1000)
        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).width == 320)
    }

    // MARK: Full width footers

    @Test func fullWidthSectionFooterSpansTheVisibleArea() throws {
        let perColumn = makeGrid().frame(ofKind: SwiftGridElementKindSectionFooter)
        let fixture = makeGrid(sectionFooters: [0: .fullWidth])
        fixture.scroll(to: CGPoint(x: 200, y: perColumn.minY - 300))

        let footers = fixture.attributes(ofKind: SwiftGridElementKindSectionFooter)
        let footer = try #require(footers.first)

        #expect(footers.count == 1)
        #expect(footer.frame == CGRect(x: 200, y: perColumn.minY, width: 320, height: perColumn.height))
    }

    @Test(arguments: [true, false])
    func fullWidthGridFooterSpansTheVisibleArea(sticky: Bool) throws {
        let fixture = makeGrid(gridFooter: .fullWidth)
        fixture.grid.stickyGridFooter = sticky

        let contentHeight = fixture.layout.collectionViewContentSize.height
        let offset = CGPoint(x: 200, y: sticky ? 500 : contentHeight - 480)
        fixture.scroll(to: offset)

        let footers = fixture.attributes(ofKind: SwiftGridElementKindFooter)
        let footer = try #require(footers.first)
        let bottom: CGFloat = sticky ? 500 + 480 : contentHeight

        #expect(footers.count == 1)
        #expect(footer.frame == CGRect(x: 200, y: bottom - fixture.delegate.gridFooterHeight, width: 320, height: fixture.delegate.gridFooterHeight))
    }

    // MARK: All columns

    /// An all columns view covers every column and scrolls sideways with them.
    @Test(arguments: [0, 200, 460] as [CGFloat])
    func allColumnsSectionHeaderCoversEveryColumn(scrollX: CGFloat) throws {
        let fixture = makeGrid(sectionHeaders: [0: .allColumns])
        fixture.scroll(to: CGPoint(x: scrollX, y: 0))

        let headers = fixture.attributes(ofKind: SwiftGridElementKindSectionHeader)
        let header = try #require(headers.first)

        #expect(headers.count == 1)
        #expect(header.indexPath.item == 0)
        #expect(header.frame == CGRect(x: 0, y: fixture.delegate.gridHeaderHeight, width: 780, height: fixture.delegate.sectionHeaderHeight))
        #expect((header as? SwiftGridLayoutAttributes)?.contentInsets == .zero)
    }

    @Test func allColumnsSectionHeaderStillPins() {
        let fixture = makeGrid(sectionHeaders: [0: .allColumns])
        fixture.scroll(to: CGPoint(x: 100, y: 500))

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).origin == CGPoint(x: 0, y: 500 + fixture.delegate.gridHeaderHeight))
    }

    @Test func allColumnsMatchesTheColumnsWhenNarrowAndZoomed() {
        #expect(makeGrid(sectionHeaders: [0: .allColumns], columnWidths: [20]).frame(ofKind: SwiftGridElementKindSectionHeader).width == 160)

        let fixture = makeGrid(sectionHeaders: [0: .allColumns])
        fixture.grid.zoomScale = 2
        fixture.scroll(to: CGPoint(x: 1000, y: 0))

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).minX == 0)
        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).width == 1560)
    }

    @Test(arguments: [true, false])
    func allColumnsFootersCoverEveryColumn(sticky: Bool) {
        let perColumn = makeGrid().frame(ofKind: SwiftGridElementKindSectionFooter)
        let fixture = makeGrid(sectionFooters: [0: .allColumns], gridFooter: .allColumns)
        fixture.grid.stickyGridFooter = sticky

        let contentHeight = fixture.layout.collectionViewContentSize.height
        fixture.scroll(to: CGPoint(x: 200, y: sticky ? 500 : contentHeight - 480))
        let bottom: CGFloat = sticky ? 500 + 480 : contentHeight

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionFooter) == CGRect(x: 0, y: perColumn.minY, width: 780, height: perColumn.height))
        #expect(
            fixture.frame(ofKind: SwiftGridElementKindFooter)
                == CGRect(x: 0, y: bottom - fixture.delegate.gridFooterHeight, width: 780, height: fixture.delegate.gridFooterHeight))
    }

    // MARK: Views, hit testing and selection

    @Test(arguments: [SwiftGridSpan.fullWidth, .allColumns])
    func dataSourceIsAskedForColumnZeroOnly(span: SwiftGridSpan) {
        let fixture = makeGrid(sectionHeaders: [0: span], sectionFooters: [0: span], gridFooter: span)
        let footerY = fixture.frame(ofKind: SwiftGridElementKindSectionFooter).minY

        for offset in [CGPoint(x: 0, y: 0), CGPoint(x: 300, y: 600), CGPoint(x: 460, y: footerY - 200)] {
            fixture.scroll(to: offset)
        }

        let requested = fixture.dataSource.requestedColumns

        #expect(requested[SwiftGridElementKindSectionHeader]?[0] == [0])
        #expect(requested[SwiftGridElementKindSectionFooter]?[0] == [0])
        #expect(requested[SwiftGridElementKindFooter]?[0] == [0])
    }

    @Test(arguments: [SwiftGridSpan.fullWidth, .allColumns])
    func hitTestingFindsASpannedHeaderOverFrozenColumns(span: SwiftGridSpan) {
        let fixture = makeGrid(sectionHeaders: [0: span], frozenColumns: 2)
        fixture.scroll(to: CGPoint(x: 200, y: 500))

        let y: CGFloat = 500 + fixture.delegate.gridHeaderHeight + 10
        let expected = IndexPath(forSGRow: 0, atColumn: 0, inSection: 0)

        for x in [200 + 10, 200 + 300] as [CGFloat] {
            let found = fixture.grid.indexPathForSupplementaryView(at: CGPoint(x: x, y: y))

            #expect(found?.kind == SwiftGridElementKindSectionHeader, "x \(x)")
            #expect(found?.indexPath == expected, "x \(x)")
        }
    }

    /// Every rect query must return exactly the views a brute-force check
    /// finds, a spanned row being a single view at column 0.
    @Test(arguments: [SwiftGridSpan.fullWidth, .allColumns])
    func rectQueriesMatchBruteForce(span: SwiftGridSpan) {
        let fixture = makeGrid(sectionHeaders: [1: span], sectionFooters: [0: span], gridFooter: span, frozenColumns: 2)
        let layout = fixture.layout
        let contentSize = layout.collectionViewContentSize
        let spanned: [String: Set<Int>] = [
            SwiftGridElementKindSectionHeader: [1], SwiftGridElementKindSectionFooter: [0], SwiftGridElementKindFooter: [0],
        ]

        for offset in [CGPoint.zero, CGPoint(x: 250, y: 1900), CGPoint(x: 460, y: 2100), CGPoint(x: 100, y: contentSize.height - 480)] {
            fixture.scroll(to: offset)

            for rect in [CGRect(origin: offset, size: fixture.grid.bounds.size), CGRect(x: offset.x + 30, y: offset.y + 20, width: 150, height: 200)] {
                var expected: Set<String> = []

                for (kind, spannedSections) in spanned {
                    let sections = kind == SwiftGridElementKindFooter ? [0] : Array(0..<fixture.dataSource.rowCounts.count)

                    for section in sections {
                        let columns = spannedSections.contains(section) ? 1 : fixture.dataSource.columns

                        for column in 0..<columns {
                            let attributes = layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: column, section: section))!

                            if attributes.frame.intersects(rect) {
                                expected.insert("\(kind) \(section)-\(column)")
                            }
                        }
                    }
                }

                let found = Set(
                    (layout.layoutAttributesForElements(in: rect) ?? [])
                        .filter { spanned.keys.contains($0.representedElementKind ?? "") }
                        .map { "\($0.representedElementKind!) \($0.indexPath.section)-\($0.indexPath.item)" })

                #expect(found == expected, "offset \(offset.debugDescription), rect \(rect.debugDescription)")
            }
        }
    }

    @Test(arguments: [SwiftGridElementKindSectionHeader, SwiftGridElementKindSectionFooter], [SwiftGridSpan.fullWidth, .allColumns])
    func rowSelectionOfASpannedRowSelectsOneView(kind: String, span: SwiftGridSpan) {
        let span: [Int: SwiftGridSpan] = [0: span]
        let fixture =
            kind == SwiftGridElementKindSectionHeader ? makeGrid(sectionHeaders: span, rowSelection: true) : makeGrid(sectionFooters: span, rowSelection: true)
        let grid = fixture.grid
        let indexPath = IndexPath(forSGRow: 0, atColumn: 0, inSection: 0)
        let view = SwiftGridReusableView(frame: .zero)
        view.delegate = grid
        view.elementKind = kind
        view.indexPath = indexPath

        grid.swiftGridReusableView(view, didSelectViewAtIndexPath: indexPath)

        #expect(grid.selectedIndexPathsForSupplementaryView(ofElementKind: kind) == [indexPath])

        grid.swiftGridReusableView(view, didDeselectViewAtIndexPath: indexPath)

        #expect(grid.selectedIndexPathsForSupplementaryView(ofElementKind: kind).isEmpty)
    }
}
