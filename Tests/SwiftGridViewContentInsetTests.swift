//
// SwiftGridViewContentInsetTests.swift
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

/// Pinned elements keep to the area inside the collection view's adjusted
/// content inset, as they do under a navigation bar or in landscape on a phone
/// with a notch. The geometry grid is 320 x 480; the inset here leaves a safe
/// area of 232 x 382 that starts at 44, 64 in the view.
@MainActor
@Suite struct SwiftGridViewContentInsetTests {

    private nonisolated static let inset = UIEdgeInsets(top: 64, left: 44, bottom: 34, right: 44)

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var layout: UICollectionViewLayout { grid.collectionView.collectionViewLayout }

        /// Scrolls so the safe area's top left corner shows `point` in the content.
        func scroll(toShow point: CGPoint) {
            let inset = grid.collectionView.adjustedContentInset
            grid.setContentOffset(CGPoint(x: point.x - inset.left, y: point.y - inset.top), animated: false)
            grid.layoutIfNeeded()
        }

        var contentOffset: CGPoint { grid.collectionView.contentOffset }

        /// The largest vertical offset, with the content's end at the top of the bottom inset.
        var maxOffsetY: CGFloat {
            layout.collectionViewContentSize.height + grid.collectionView.adjustedContentInset.bottom - grid.bounds.height
        }

        func frame(ofKind kind: String, column: Int = 0, section: Int = 0) -> CGRect {
            layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: column, section: section))!.frame
        }

        func frame(ofItem item: Int, section: Int = 0) -> CGRect {
            layout.layoutAttributesForItem(at: IndexPath(item: item, section: section))!.frame
        }
    }

    private func makeGrid(
        frozenColumns: Int = 0, frozenRows: Int = 0, fullWidth: Bool = false, rowCounts: [Int] = [40, 40], inset: UIEdgeInsets = Self.inset
    ) -> Fixture {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.frozenColumns = frozenColumns
        dataSource.frozenRowsPerSection = frozenRows
        dataSource.rowCounts = rowCounts
        if fullWidth {
            dataSource.sectionHeaderSpans = [0: .fullWidth]
            dataSource.sectionFooterSpans = [0: .fullWidth]
            dataSource.gridFooterSpan = .fullWidth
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

        grid.collectionView.contentInset = inset
        grid.reloadData()
        grid.layoutIfNeeded()

        return Fixture(grid: grid, dataSource: dataSource, delegate: delegate)
    }

    private var inset: UIEdgeInsets { Self.inset }

    @Test func theInsetIsTheAdjustedOne() {
        let fixture = makeGrid()

        #expect(fixture.grid.collectionView.adjustedContentInset == inset)
    }

    // MARK: At rest

    @Test func atRestNothingMoves() {
        let fixture = makeGrid(frozenColumns: 1, frozenRows: 1, fullWidth: true)
        fixture.scroll(toShow: .zero)

        #expect(fixture.frame(ofKind: SwiftGridElementKindHeader).origin == .zero)
        #expect(fixture.frame(ofItem: 0).origin == CGPoint(x: 0, y: fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight))
        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).origin == CGPoint(x: 0, y: fixture.delegate.gridHeaderHeight))
    }

    // MARK: Vertical pinning

    @Test func stickyGridHeaderPinsBelowTheTopInset() {
        let fixture = makeGrid()
        fixture.scroll(toShow: CGPoint(x: 0, y: 500))

        #expect(fixture.frame(ofKind: SwiftGridElementKindHeader).minY == 500)
    }

    @Test func stickySectionHeaderPinsBelowTheGridHeader() {
        let fixture = makeGrid()
        fixture.scroll(toShow: CGPoint(x: 0, y: 500))

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).minY == 500 + fixture.delegate.gridHeaderHeight)
    }

    @Test func frozenRowPinsBelowTheSectionHeader() {
        let fixture = makeGrid(frozenRows: 1)
        fixture.scroll(toShow: CGPoint(x: 0, y: 300))

        #expect(fixture.frame(ofItem: 0).minY == 300 + fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight)
    }

    @Test func stickyGridFooterPinsAboveTheBottomInset() {
        let fixture = makeGrid()
        fixture.scroll(toShow: CGPoint(x: 0, y: 500))

        let safeHeight = 480 - inset.top - inset.bottom

        #expect(fixture.frame(ofKind: SwiftGridElementKindFooter).maxY == 500 + safeHeight)
    }

    @Test func stickyGridFooterClearsALargeBottomInset() {
        // The safe area is 180 tall, shorter than the content.
        let fixture = makeGrid(inset: UIEdgeInsets(top: 0, left: 0, bottom: 300, right: 0))
        let contentHeight = fixture.layout.collectionViewContentSize.height

        #expect(contentHeight > 180)
        fixture.scroll(toShow: .zero)
        #expect(fixture.frame(ofKind: SwiftGridElementKindFooter).maxY == 180)
    }

    // MARK: Horizontal pinning

    @Test func frozenColumnPinsInsideTheLeftInset() {
        let fixture = makeGrid(frozenColumns: 1)
        fixture.scroll(toShow: CGPoint(x: 200, y: 0))

        #expect(fixture.frame(ofItem: 0).minX == 200)
        #expect(fixture.frame(ofKind: SwiftGridElementKindHeader).minX == 200)
        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).minX == 200)
    }

    /// A full-width view covers what the rows cover: the visible bounds, under
    /// the side insets too, but no further than the columns. Its content view
    /// is inset by the part under each side inset.
    @Test(
        arguments: [
            (0, 0, 276, 0, 44),  // At rest: the content starts at the left inset.
            (200, 156, 320, 44, 44),  // Scrolled: rows reach under both side insets.
            (548, 504, 276, 44, 0),  // At the end: the content stops at the right inset.
        ] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)])
    func fullWidthViewsSpanWhatTheRowsSpan(scrollX: CGFloat, minX: CGFloat, width: CGFloat, leftInset: CGFloat, rightInset: CGFloat) throws {
        let fixture = makeGrid(fullWidth: true)
        fixture.scroll(toShow: CGPoint(x: scrollX, y: 500))

        for kind in [SwiftGridElementKindSectionHeader, SwiftGridElementKindFooter] {
            let attributes = try #require(
                fixture.grid.collectionView.collectionViewLayout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: 0, section: 0))
                    as? SwiftGridLayoutAttributes)

            #expect(attributes.frame.minX == minX, "\(kind)")
            #expect(attributes.frame.width == width, "\(kind)")
            #expect(attributes.contentInsets == UIEdgeInsets(top: 0, left: leftInset, bottom: 0, right: rightInset), "\(kind)")
        }
    }

    /// Scrolled past the end of the columns, a full width view narrows, and
    /// its content insets never ask for more than its width.
    @Test(arguments: [(760, 20, 20, 0), (900, 0, 0, 0)] as [(CGFloat, CGFloat, CGFloat, CGFloat)])
    func fullWidthInsetsFitTheFrame(offsetX: CGFloat, width: CGFloat, leftInset: CGFloat, rightInset: CGFloat) throws {
        let fixture = makeGrid(fullWidth: true)
        fixture.grid.setContentOffset(CGPoint(x: offsetX, y: 500), animated: false)
        fixture.grid.layoutIfNeeded()

        for kind in [SwiftGridElementKindSectionHeader, SwiftGridElementKindFooter] {
            let attributes = try #require(
                fixture.layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: 0, section: 0)) as? SwiftGridLayoutAttributes)

            #expect(attributes.frame.width == width, "\(kind)")
            #expect(attributes.contentInsets == UIEdgeInsets(top: 0, left: leftInset, bottom: 0, right: rightInset), "\(kind)")
        }
    }

    /// A reusable view insets its content view as its attributes ask, leaving
    /// its background the full width.
    @Test func reusableViewInsetsItsContentView() {
        let view = SwiftGridReusableView(frame: CGRect(x: 0, y: 0, width: 320, height: 25))
        view.backgroundView = UIView()
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindFooter, with: IndexPath(item: 0, section: 0))
        attributes.frame = view.frame
        attributes.contentInsets = UIEdgeInsets(top: 0, left: 44, bottom: 0, right: 30)

        view.apply(attributes)
        view.layoutIfNeeded()

        #expect(view.contentView.frame == CGRect(x: 44, y: 0, width: 246, height: 25))
        #expect(view.backgroundView?.frame == view.bounds)
        #expect(view.contentInsets == UIEdgeInsets(top: 0, left: 44, bottom: 0, right: 30))

        // Reused for a view with no inset, it fills the view again.
        view.apply(SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindFooter, with: IndexPath(item: 0, section: 0)))
        view.layoutIfNeeded()

        #expect(view.contentView.frame == view.bounds)
        #expect(view.contentInsets == .zero)
    }

    /// Attributes that differ only in their content insets are not equal, so
    /// the collection view reapplies them when only the insets change.
    @Test func contentInsetsTakePartInEquality() throws {
        let path = IndexPath(item: 0, section: 0)
        let first = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindFooter, with: path)
        let second = try #require(first.copy() as? SwiftGridLayoutAttributes)

        #expect(first == second)

        second.contentInsets.left = 44

        #expect(first != second)
        #expect((second.copy() as? SwiftGridLayoutAttributes)?.contentInsets.left == 44)
    }

    // MARK: Scrolling to a cell

    /// The cell lands just below the top inset and whatever is pinned there.
    @Test func scrollingToACellClearsTheTopInset() {
        let fixture = makeGrid()
        fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 10, atColumn: 0, inSection: 0), atScrollPosition: .top, animated: false)
        fixture.grid.layoutIfNeeded()

        let pinned = fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight
        let visibleTop = fixture.contentOffset.y + Self.inset.top

        #expect(fixture.frame(ofItem: 10 * fixture.dataSource.columns).minY - visibleTop == pinned)
    }

    /// Near the end, the content stops at the bottom inset; short content stays
    /// below the top inset.
    @Test func scrollingToACellStaysWithinTheInsets() {
        let fixture = makeGrid()
        fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 39, atColumn: 0, inSection: 1), atScrollPosition: .top, animated: false)

        #expect(fixture.contentOffset.y == fixture.maxOffsetY)

        let short = makeGrid(rowCounts: [2])
        short.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 1, atColumn: 0, inSection: 0), atScrollPosition: .top, animated: false)

        #expect(short.contentOffset.y == -Self.inset.top)
    }

    /// Sideways, the cell lands at the left inset, and a column near the end
    /// stops the content at the right inset rather than scrolling past it.
    @Test(arguments: [(5, 480 - 44), (7, 780 + 44 - 320)] as [(Int, CGFloat)])
    func scrollingToAColumnStaysWithinTheSideInsets(column: Int, offsetX: CGFloat) {
        let fixture = makeGrid()
        fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 0, atColumn: column, inSection: 0), atScrollPosition: .left, animated: false)

        #expect(fixture.contentOffset.x == offsetX)
    }

    // MARK: Scroll positions

    /// The area left for scrolling cells: the visible area less the inset,
    /// the pinned grid header, section header and any frozen rows or columns
    /// above or before it, and the sticky grid footer below it.
    private func freeArea(_ fixture: Fixture, frozenWidth: CGFloat, frozenHeight: CGFloat) -> CGRect {
        let grid = fixture.grid.collectionView!
        let visible = CGRect(origin: grid.contentOffset, size: grid.bounds.size).inset(by: grid.adjustedContentInset)
        let top = fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight + frozenHeight

        return visible.inset(by: UIEdgeInsets(top: top, left: frozenWidth, bottom: fixture.delegate.gridFooterHeight, right: 0))
    }

    /// `.bottom` and `.right` put the cell's far edge at the far edge of the
    /// free area, and the centred positions centre it there, with or without
    /// an inset and frozen rows and columns. Centred, the offset can fall
    /// between pixels, and UIKit rounds it to the nearest one.
    @Test(arguments: [(UIEdgeInsets.zero, 0), (Self.inset, 0), (Self.inset, 1), (Self.inset, 2)] as [(UIEdgeInsets, Int)])
    func scrollPositionsPlaceTheCellInTheFreeArea(inset: UIEdgeInsets, frozen: Int) {
        let fixture = makeGrid(frozenColumns: frozen, frozenRows: frozen, inset: inset)
        let columns = fixture.dataSource.columns
        let target = IndexPath(forSGRow: 20, atColumn: 5, inSection: 0)
        let frozenWidth = (0..<frozen).reduce(CGFloat(0)) { $0 + fixture.delegate.columnWidth($1) }
        let frozenHeight = (0..<frozen).reduce(CGFloat(0)) { $0 + fixture.delegate.rowHeight($1) }

        for position: UICollectionView.ScrollPosition in [.bottom, .centeredVertically, .right, .centeredHorizontally] {
            fixture.grid.scrollToCellAtIndexPath(target, atScrollPosition: position, animated: false)
            fixture.grid.layoutIfNeeded()

            let cell = fixture.frame(ofItem: 20 * columns + 5)
            let free = freeArea(fixture, frozenWidth: frozenWidth, frozenHeight: frozenHeight)

            switch position {
            case .bottom: #expect(cell.maxY == free.maxY, "bottom")
            case .centeredVertically: #expect(abs(cell.midY - free.midY) < 0.5, "centeredVertically")
            case .right: #expect(cell.maxX == free.maxX, "right")
            default: #expect(abs(cell.midX - free.midX) < 0.5, "centeredHorizontally")
            }
        }
    }

    /// A frozen column or row is always on screen, so scrolling to it moves
    /// nothing past the start, whatever the position.
    @Test func scrollingToAFrozenCellStaysAtTheStart() {
        let fixture = makeGrid(frozenColumns: 1, frozenRows: 1)

        for position: UICollectionView.ScrollPosition in [.bottom, .centeredVertically, .right, .centeredHorizontally] {
            fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 0, atColumn: 0, inSection: 0), atScrollPosition: position, animated: false)

            #expect(fixture.contentOffset == CGPoint(x: -Self.inset.left, y: -Self.inset.top), "\(position)")
        }
    }

    // MARK: Reloading

    @Test func reloadingShortContentKeepsItBelowTheTopInset() {
        let fixture = makeGrid(rowCounts: [2])
        fixture.scroll(toShow: .zero)

        #expect(fixture.layout.collectionViewContentSize.height < 480 - inset.top - inset.bottom)
        fixture.grid.reloadData()
        #expect(fixture.contentOffset.y == -inset.top)
    }

    @Test(arguments: [true, false])
    func reloadingAtTheEndLeavesTheOffsetAlone(resetSize: Bool) {
        let fixture = makeGrid()
        let end = fixture.maxOffsetY
        fixture.grid.setContentOffset(CGPoint(x: 0, y: end), animated: false)

        fixture.grid.reloadData(resetSize)
        #expect(fixture.contentOffset.y == end)
    }

    @Test func reloadingFewerRowsEndsTheContentAboveTheBottomInset() {
        let fixture = makeGrid()
        fixture.grid.setContentOffset(CGPoint(x: 0, y: fixture.maxOffsetY), animated: false)

        fixture.dataSource.rowCounts = [40, 10]
        fixture.grid.reloadData()
        #expect(fixture.contentOffset.y == fixture.maxOffsetY)
    }
}
