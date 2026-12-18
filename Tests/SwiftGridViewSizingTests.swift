//
// SwiftGridViewSizingTests.swift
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

import SwiftUI
import Testing
import UIKit

@testable import SwiftGridView

/// Counts intrinsic size invalidations, which is how Auto Layout and SwiftUI
/// learn that a grid sized to its content needs measuring again.
private final class CountingGridView: SwiftGridView {
    var intrinsicSizeInvalidations = 0

    override func invalidateIntrinsicContentSize() {
        intrinsicSizeInvalidations += 1
        super.invalidateIntrinsicContentSize()
    }
}

@MainActor
@Suite struct SwiftGridViewSizingTests {

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var layout: UICollectionViewLayout { grid.collectionView.collectionViewLayout }

        func scroll(toY y: CGFloat) {
            grid.setContentOffset(CGPoint(x: 0, y: y), animated: false)
            grid.layoutIfNeeded()
        }

        /// Height of a section from its header to its footer, inclusive.
        func sectionHeight(_ section: Int) -> CGFloat {
            delegate.sectionHeaderHeight + delegate.sectionFooterHeight + (0..<dataSource.rowCounts[section]).reduce(0) { $0 + delegate.rowHeight($1) }
        }

        /// Content height at a zoom of 1.0, from the grid header to the grid footer.
        var expectedContentHeight: CGFloat {
            delegate.gridHeaderHeight + (0..<dataSource.rowCounts.count).reduce(0) { $0 + sectionHeight($1) } + delegate.gridFooterHeight
        }

        func frame(ofKind kind: String, column: Int = 0, section: Int = 0) -> CGRect {
            layout.layoutAttributesForSupplementaryView(ofKind: kind, at: IndexPath(item: column, section: section))!.frame
        }

        func frame(ofRow row: Int, column: Int = 0, section: Int = 0) -> CGRect {
            let item = row * dataSource.columns + column

            return layout.layoutAttributesForItem(at: IndexPath(item: item, section: section))!.frame
        }
    }

    private func makeGrid(
        _ grid: SwiftGridView = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480)),
        frozenRows: Int = 0, groupings: [[Int]] = []
    ) -> Fixture {
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.frozenRowsPerSection = frozenRows
        dataSource.columnGroupings = groupings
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

    // MARK: Sticky grid header and footer

    @Test func gridHeaderAndFooterAreStickyByDefault() {
        let fixture = makeGrid()
        fixture.scroll(toY: 500)

        #expect(fixture.grid.stickyGridHeader)
        #expect(fixture.grid.stickyGridFooter)
        #expect(fixture.frame(ofKind: SwiftGridElementKindHeader).minY == 500)
        let visibleBottom: CGFloat = 500 + 480
        #expect(fixture.frame(ofKind: SwiftGridElementKindFooter).maxY == visibleBottom)
    }

    @Test func nonStickyGridHeaderScrollsAway() {
        let fixture = makeGrid(groupings: [[2, 4]])
        fixture.grid.stickyGridHeader = false
        fixture.scroll(toY: 500)

        // Grouped columns put their header in the lower half, under the grouping.
        #expect(fixture.frame(ofKind: SwiftGridElementKindHeader).minY == 0)
        #expect(fixture.frame(ofKind: SwiftGridElementKindHeader, column: 3).minY == fixture.delegate.gridHeaderHeight / 2)
        #expect(fixture.frame(ofKind: SwiftGridElementKindGroupedHeader).minY == 0)
    }

    @Test func sectionHeadersPinToTheTopWhenTheGridHeaderScrollsAway() {
        let fixture = makeGrid()
        fixture.grid.stickyGridHeader = false
        fixture.scroll(toY: 500)

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).minY == 500)

        // Pinned at the grid header's height, as before, while it stays put.
        fixture.grid.stickyGridHeader = true
        fixture.grid.layoutIfNeeded()

        #expect(fixture.frame(ofKind: SwiftGridElementKindSectionHeader).minY == 500 + fixture.delegate.gridHeaderHeight)
    }

    @Test func frozenRowsPinToTheTopWhenTheGridHeaderScrollsAway() {
        let fixture = makeGrid(frozenRows: 1)
        fixture.grid.stickyGridHeader = false
        fixture.scroll(toY: 500)

        #expect(fixture.frame(ofRow: 0).minY == 500 + fixture.delegate.sectionHeaderHeight)
    }

    @Test func hitTestingFindsWhatANonStickyHeaderUncovers() {
        let fixture = makeGrid()
        fixture.scroll(toY: 500)
        let point = CGPoint(x: 10, y: 510)

        #expect(fixture.grid.indexPathForSupplementaryView(at: point)?.kind == SwiftGridElementKindHeader)

        fixture.grid.stickyGridHeader = false
        fixture.grid.layoutIfNeeded()

        #expect(fixture.grid.indexPathForSupplementaryView(at: point)?.kind == SwiftGridElementKindSectionHeader)
    }

    @Test(arguments: [true, false])
    func scrollingToACellClearsWhatIsPinnedAboveIt(stickyGridHeader: Bool) {
        let fixture = makeGrid()
        fixture.grid.stickyGridHeader = stickyGridHeader
        fixture.grid.scrollToCellAtIndexPath(IndexPath(forSGRow: 10, atColumn: 0, inSection: 0), atScrollPosition: .top, animated: false)
        fixture.grid.layoutIfNeeded()

        let pinned = (stickyGridHeader ? fixture.delegate.gridHeaderHeight : 0) + fixture.delegate.sectionHeaderHeight

        #expect(fixture.frame(ofRow: 10).minY - fixture.grid.collectionView.contentOffset.y == pinned)
    }

    @Test func nonStickyGridFooterSitsAtTheEndOfTheContent() {
        let fixture = makeGrid()
        fixture.grid.stickyGridFooter = false
        fixture.scroll(toY: 500)

        let footer = fixture.frame(ofKind: SwiftGridElementKindFooter)

        #expect(footer.maxY == fixture.expectedContentHeight)
        #expect(fixture.grid.indexPathForSupplementaryView(at: CGPoint(x: 10, y: 500 + 470))?.kind != SwiftGridElementKindFooter)
    }

    // MARK: Sizing to the content height

    @Test func gridHasNoIntrinsicHeightByDefault() {
        let fixture = makeGrid()

        #expect(!fixture.grid.sizesToFitContentHeight)
        #expect(fixture.grid.intrinsicContentSize.height == UIView.noIntrinsicMetric)
    }

    @Test func intrinsicHeightIsTheContentHeight() {
        let fixture = makeGrid()
        fixture.grid.sizesToFitContentHeight = true

        #expect(fixture.grid.intrinsicContentSize == CGSize(width: UIView.noIntrinsicMetric, height: fixture.expectedContentHeight))
        #expect(fixture.grid.sizeThatFits(CGSize(width: 200, height: 100)) == CGSize(width: 200, height: fixture.expectedContentHeight))
    }

    @Test func autoLayoutGrowsTheGridAsRowsAreAdded() {
        // In a window, as in an app: outside one, a changed intrinsic size does
        // not mark the superview as needing layout.
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 10_000))
        let container = UIView(frame: window.bounds)
        window.addSubview(container)
        window.isHidden = false
        let fixture = makeGrid()
        let grid = fixture.grid
        grid.sizesToFitContentHeight = true
        grid.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: container.topAnchor),
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])
        container.layoutIfNeeded()

        #expect(grid.frame.height == fixture.expectedContentHeight)

        fixture.dataSource.rowCounts = [40, 46]
        grid.reloadData()
        container.layoutIfNeeded()

        #expect(grid.frame.height == fixture.expectedContentHeight)
    }

    @Test(arguments: [[40, 46], [40, 40, 12]])
    func reloadingWithoutResettingTheZoomPicksUpNewRows(rowCounts: [Int]) {
        let fixture = makeGrid()
        fixture.grid.zoomScale = 1.5
        let width = fixture.layout.collectionViewContentSize.width

        fixture.dataSource.rowCounts = rowCounts
        fixture.grid.reloadData(false)

        #expect(fixture.grid.zoomScale == 1.5)
        #expect(fixture.layout.collectionViewContentSize == CGSize(width: width, height: fixture.expectedContentHeight))
    }

    /// Each change that moves the height invalidates the intrinsic size exactly
    /// once, and one that leaves it alone not at all: an invalidation makes the
    /// views around the grid lay out again, and a pinch zooms at gesture rate.
    @Test func onlyHeightChangesInvalidateTheIntrinsicSize() {
        let grid = CountingGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let fixture = makeGrid(grid)
        grid.sizesToFitContentHeight = true

        for (name, expected, change) in [
            ("reloadData(), same rows", 0, { grid.reloadData() }),
            (
                "reloadData(), rows added", 1,
                {
                    fixture.dataSource.rowCounts = [40, 42]; grid.reloadData()
                }
            ),
            ("reloadData(false), same rows", 0, { grid.reloadData(false) }),
            (
                "reloadData(false), rows added", 1,
                {
                    fixture.dataSource.rowCounts = [40, 44]; grid.reloadData(false)
                }
            ),
            ("invalidateLayout(), same sizes", 0, { grid.invalidateLayout() }),
            (
                "invalidateLayout(), taller header", 1,
                {
                    fixture.delegate.gridHeaderHeight = 60; grid.invalidateLayout()
                }
            ),
            ("zoomScale, horizontal axis", 0, { grid.zoomScale = 1.5 }),
            ("zoomAxis to vertical while zoomed", 1, { grid.zoomAxis = .vertical }),
            ("zoomScale, vertical axis", 1, { grid.zoomScale = 2.0 }),
        ] as [(String, Int, () -> Void)] {
            grid.intrinsicSizeInvalidations = 0
            change()

            #expect(grid.intrinsicSizeInvalidations == expected, "\(name)")
            #expect(grid.intrinsicContentSize.height == fixture.layout.collectionViewContentSize.height, "\(name)")
        }
    }

    @Test func swiftUIGridReportsTheContentHeight() throws {
        guard #available(iOS 16, *) else { return }

        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        let fixture = Fixture(grid: SwiftGridView(), dataSource: dataSource, delegate: delegate)
        let sized = UIHostingController(rootView: SwiftGrid(dataSource: dataSource, delegate: delegate) { $0.sizesToFitContentHeight = true })
        let unsized = UIHostingController(rootView: SwiftGrid(dataSource: dataSource, delegate: delegate))
        let proposal = CGSize(width: 320, height: 300)

        #expect(sized.sizeThatFits(in: proposal) == CGSize(width: 320, height: fixture.expectedContentHeight))
        #expect(unsized.sizeThatFits(in: proposal) == proposal)
    }
}
