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
        frozenColumns: Int = 0, frozenRows: Int = 0, span: SwiftGridSpan = .perColumn, rowCounts: [Int] = [40, 40], inset: UIEdgeInsets = Self.inset
    ) -> Fixture {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.frozenColumns = frozenColumns
        dataSource.frozenRowsPerSection = frozenRows
        dataSource.rowCounts = rowCounts
        if span != .perColumn {
            dataSource.sectionHeaderSpans = [0: span]
            dataSource.sectionFooterSpans = [0: span]
            dataSource.gridFooterSpan = span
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
        let fixture = makeGrid(frozenColumns: 1, frozenRows: 1, span: .fullWidth)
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
        let fixture = makeGrid(span: .fullWidth)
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
        let fixture = makeGrid(span: .fullWidth)
        fixture.grid.setContentOffset(CGPoint(x: offsetX, y: 500), animated: false)
        fixture.grid.layoutIfNeeded()

        for kind in [SwiftGridElementKindSectionHeader, SwiftGridElementKindFooter] {
            let attributes = try #require(
                fixture.layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: 0, section: 0)) as? SwiftGridLayoutAttributes)

            #expect(attributes.frame.width == width, "\(kind)")
            #expect(attributes.contentInsets == UIEdgeInsets(top: 0, left: leftInset, bottom: 0, right: rightInset), "\(kind)")
        }
    }

    /// An all columns view scrolls under the side insets with the rows, so it
    /// covers every column and keeps no content inset.
    @Test(arguments: [0, 200, 548] as [CGFloat])
    func allColumnsViewsScrollUnderTheInsets(scrollX: CGFloat) throws {
        let fixture = makeGrid(span: .allColumns)
        fixture.scroll(toShow: CGPoint(x: scrollX, y: 500))

        for kind in [SwiftGridElementKindSectionHeader, SwiftGridElementKindFooter] {
            let attributes = try #require(
                fixture.layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: 0, section: 0)) as? SwiftGridLayoutAttributes)

            #expect(attributes.frame.minX == 0, "\(kind)")
            #expect(attributes.frame.width == fixture.layout.collectionViewContentSize.width, "\(kind)")
            #expect(attributes.contentInsets == .zero, "\(kind)")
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

    /// A grid set up for a scroll position test.
    struct ScrollCase: Sendable, CustomTestStringConvertible {
        var inset = SwiftGridViewContentInsetTests.inset
        var frozen = 0
        var stickySectionHeaders = true
        var stickyGridFooter = true
        var zoom: CGFloat = 1
        /// Short enough, the cell is taller than the area left free.
        var height: CGFloat = 480
        var testDescription: String
    }

    nonisolated static let scrollCases: [ScrollCase] = [
        ScrollCase(inset: .zero, testDescription: "no inset"),
        ScrollCase(testDescription: "inset"),
        ScrollCase(frozen: 1, testDescription: "1 frozen"),
        ScrollCase(frozen: 2, testDescription: "2 frozen"),
        ScrollCase(stickySectionHeaders: false, testDescription: "section headers not sticky"),
        ScrollCase(stickyGridFooter: false, testDescription: "grid footer not sticky"),
        ScrollCase(frozen: 1, zoom: 1.5, testDescription: "zoomed"),
        ScrollCase(frozen: 2, zoom: 1.5, testDescription: "zoomed, 2 frozen"),
        ScrollCase(height: 200, testDescription: "cell taller than the free area"),
    ]

    private func makeGrid(_ scrollCase: ScrollCase) -> Fixture {
        let fixture = makeGrid(frozenColumns: scrollCase.frozen, frozenRows: scrollCase.frozen, inset: scrollCase.inset)
        let grid = fixture.grid
        grid.frame.size.height = scrollCase.height
        grid.stickySectionHeaders = scrollCase.stickySectionHeaders
        grid.stickyGridFooter = scrollCase.stickyGridFooter
        grid.zoomAxis = .both
        grid.zoomScale = scrollCase.zoom
        grid.reloadData()
        grid.layoutIfNeeded()

        return fixture
    }

    /// The area left for scrolling cells: the visible area less the inset,
    /// what is pinned above it (the grid header, a sticky section header and
    /// any frozen rows), the frozen columns before it, and the sticky grid
    /// footer below it. Sizes come from the layout, so zoom is included.
    private func freeArea(_ fixture: Fixture, frozen: Int) -> CGRect {
        let grid = fixture.grid
        let collectionView = grid.collectionView!
        let columns = fixture.dataSource.columns
        let visible = CGRect(origin: collectionView.contentOffset, size: collectionView.bounds.size).inset(by: collectionView.adjustedContentInset)
        let frozenHeight = (0..<frozen).reduce(CGFloat(0)) { $0 + fixture.frame(ofItem: $1 * columns).height }
        let frozenWidth = (0..<frozen).reduce(CGFloat(0)) { $0 + fixture.frame(ofItem: $1).width }
        let sectionHeader = grid.stickySectionHeaders ? fixture.frame(ofKind: SwiftGridElementKindSectionHeader).height : 0
        let footer = grid.stickyGridFooter ? fixture.frame(ofKind: SwiftGridElementKindFooter).height : 0
        let top = fixture.frame(ofKind: SwiftGridElementKindHeader).height + sectionHeader + frozenHeight

        return visible.inset(by: UIEdgeInsets(top: top, left: frozenWidth, bottom: footer, right: 0))
    }

    /// `.top` and `.left` put the cell's near edge at the near edge of the
    /// free area, `.bottom` and `.right` its far edge at the far edge, and the
    /// centred positions centre it there; a cell taller than the free area
    /// keeps that alignment and runs past the other edge, as `UICollectionView`
    /// does. Centred, the offset can fall between pixels, and UIKit rounds it
    /// to the nearest one.
    @Test(arguments: scrollCases)
    func scrollPositionsPlaceTheCellInTheFreeArea(_ scrollCase: ScrollCase) {
        let fixture = makeGrid(scrollCase)
        // Column 3 can reach every position: later ones hit the end of the content.
        let target = IndexPath(forSGRow: 20, atColumn: 3, inSection: 0)

        for position: UICollectionView.ScrollPosition in [.top, .bottom, .centeredVertically, .left, .right, .centeredHorizontally] {
            fixture.grid.scrollToCellAtIndexPath(target, atScrollPosition: position, animated: false)
            fixture.grid.layoutIfNeeded()

            let cell = fixture.frame(ofItem: 20 * fixture.dataSource.columns + 3)
            let free = freeArea(fixture, frozen: scrollCase.frozen)

            switch position {
            case .top: #expect(abs(cell.minY - free.minY) < 0.5, "top")
            case .bottom: #expect(abs(cell.maxY - free.maxY) < 0.5, "bottom")
            case .centeredVertically: #expect(abs(cell.midY - free.midY) < 0.5, "centeredVertically")
            case .left: #expect(abs(cell.minX - free.minX) < 0.5, "left")
            case .right: #expect(abs(cell.maxX - free.maxX) < 0.5, "right")
            default: #expect(abs(cell.midX - free.midX) < 0.5, "centeredHorizontally")
            }
        }
    }

    /// A frozen column is on screen wherever the grid is scrolled sideways,
    /// so scrolling to one leaves the horizontal offset where it is.
    @Test func scrollingToAFrozenColumnLeavesTheGridWhereItIs() {
        let fixture = makeGrid(frozenColumns: 1)
        fixture.scroll(toShow: CGPoint(x: 200, y: 500))
        let offsetX = fixture.contentOffset.x

        for position: UICollectionView.ScrollPosition in [.left, .right, .centeredHorizontally, .bottom] {
            fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 30, atColumn: 0, inSection: 0), atScrollPosition: position, animated: false)

            #expect(fixture.contentOffset.x == offsetX, "\(position)")
        }
    }

    /// A frozen row already pinned on screen stays where it is.
    @Test func scrollingToAShowingFrozenRowLeavesTheGridWhereItIs() {
        let fixture = makeGrid(frozenRows: 1)
        fixture.scroll(toShow: CGPoint(x: 0, y: 500))
        let offsetY = fixture.contentOffset.y

        for position: UICollectionView.ScrollPosition in [.top, .bottom, .centeredVertically] {
            fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 0, atColumn: 5, inSection: 0), atScrollPosition: position, animated: false)

            #expect(fixture.contentOffset.y == offsetY, "\(position)")
        }
    }

    /// A frozen row in a section that is off screen is only pinned once its
    /// section shows, so scrolling to it goes to the top of that section.
    @Test func scrollingToAHiddenFrozenRowGoesToItsSection() {
        for position: UICollectionView.ScrollPosition in [.top, .bottom, .centeredVertically] {
            let fixture = makeGrid(frozenRows: 1)
            fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 0, atColumn: 0, inSection: 1), atScrollPosition: position, animated: false)
            fixture.grid.layoutIfNeeded()

            let visibleTop = fixture.contentOffset.y + Self.inset.top
            let pinned = fixture.delegate.gridHeaderHeight + fixture.delegate.sectionHeaderHeight

            #expect(fixture.frame(ofItem: 0, section: 1).minY - visibleTop == pinned, "\(position)")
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
