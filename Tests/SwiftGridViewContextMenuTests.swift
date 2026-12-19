//
// SwiftGridViewContextMenuTests.swift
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

/// Context menus come from one interaction on the collection view, which finds
/// the cell, header or footer under the touch. The geometry grid is 320 x 480,
/// with a 40 point grid header, 25 point section headers and a 30 point grid
/// footer pinned at the bottom.
@MainActor
@Suite struct SwiftGridViewContextMenuTests {

    @MainActor private struct Fixture {
        let grid: SwiftGridView
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate

        var interaction: UIContextMenuInteraction {
            grid.collectionView.interactions.compactMap { $0 as? UIContextMenuInteraction }.first!
        }

        /// What the grid offers for a long press at `point`, in content coordinates.
        func menu(at point: CGPoint) -> UIContextMenuConfiguration? {
            grid.contextMenuInteraction(interaction, configurationForMenuAtLocation: point)
        }

        func center(ofCell indexPath: IndexPath) -> CGPoint {
            let frame = grid.rectForCell(at: indexPath)!

            return CGPoint(x: frame.midX, y: frame.midY)
        }

        func scroll(to offset: CGPoint) {
            grid.setContentOffset(offset, animated: false)
            grid.layoutIfNeeded()
        }
    }

    private func makeGrid(offersMenus: Bool = true, columnGroupings: [[Int]] = []) -> Fixture {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.columnGroupings = columnGroupings
        delegate.offersContextMenus = offersMenus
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

    @Test func theGridInstallsAContextMenuInteraction() {
        let fixture = makeGrid()

        #expect(fixture.grid.collectionView.interactions.contains { $0 is UIContextMenuInteraction })
    }

    /// The delegate is asked about the cell under the point, with the grid's
    /// own index path and the point, and its configuration is used.
    @Test func aCellMenuComesFromTheDelegate() {
        let fixture = makeGrid()
        let cell = IndexPath(forSGRow: 3, atColumn: 2, inSection: 0)
        let point = fixture.center(ofCell: cell)

        let menu = fixture.menu(at: point)

        #expect(menu === fixture.delegate.menuConfiguration)
        #expect(fixture.delegate.contextMenuRequests.count == 1)
        #expect(fixture.delegate.contextMenuRequests.first?.kind == "cell")
        #expect(fixture.delegate.contextMenuRequests.first?.indexPath == cell)
        #expect(fixture.delegate.contextMenuRequests.first?.point == point)
    }

    /// Headers and footers are found where they are drawn, pinned ones
    /// included, and reported by kind with the index path the data source
    /// was given for them.
    @Test func headerAndFooterMenusComeFromTheDelegate() {
        let fixture = makeGrid()
        fixture.scroll(to: CGPoint(x: 100, y: 600))
        let top = fixture.grid.collectionView.contentOffset.y

        // The grid header pins at the top, the section header under it and the
        // grid footer at the bottom.
        let probes: [(CGPoint, String)] = [
            (CGPoint(x: 150, y: top + 20), SwiftGridElementKindHeader),
            (CGPoint(x: 150, y: top + 50), SwiftGridElementKindSectionHeader),
            (CGPoint(x: 150, y: top + 470), SwiftGridElementKindFooter),
        ]

        for (point, kind) in probes {
            #expect(fixture.menu(at: point) === fixture.delegate.menuConfiguration, "\(kind)")
            #expect(fixture.delegate.contextMenuRequests.last?.kind == kind)
            #expect(fixture.delegate.contextMenuRequests.last?.point == point)
            #expect(fixture.delegate.contextMenuRequests.last?.indexPath == fixture.grid.indexPathForSupplementaryView(at: point)?.indexPath, "\(kind)")
        }
    }

    @Test func groupedHeadersGetMenusToo() {
        let fixture = makeGrid(columnGroupings: [[1, 3]])

        // Grouped headers sit in the top half of the grid header row, over columns 1 to 3.
        #expect(fixture.menu(at: CGPoint(x: 150, y: 5)) === fixture.delegate.menuConfiguration)
        #expect(fixture.delegate.contextMenuRequests.last?.kind == SwiftGridElementKindGroupedHeader)
    }

    /// The delegate's default, nil, means no menu.
    @Test func noMenuWhenTheDelegateOffersNone() {
        let fixture = makeGrid(offersMenus: false)

        #expect(fixture.menu(at: fixture.center(ofCell: IndexPath(forSGRow: 3, atColumn: 2, inSection: 0))) == nil)
        #expect(fixture.delegate.contextMenuRequests.count == 1)
    }

    /// Where nothing is drawn, the delegate is not asked.
    @Test func noMenuWhereThereIsNothing() {
        let fixture = makeGrid()

        #expect(fixture.menu(at: CGPoint(x: 5000, y: 5000)) == nil)
        #expect(fixture.delegate.contextMenuRequests.isEmpty)
    }

    /// The menu lifts the cell or view under the touch, not the whole grid.
    /// Uses the iOS 16 preview methods; iOS 15 asks through the older ones,
    /// which return the same preview.
    @available(iOS 16.0, *)
    @Test func thePreviewIsTheViewUnderTheTouch() throws {
        let fixture = makeGrid()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(fixture.grid)
        window.isHidden = false
        defer { window.isHidden = true }
        fixture.grid.layoutIfNeeded()

        let cell = IndexPath(forSGRow: 3, atColumn: 2, inSection: 0)
        let configuration = try #require(fixture.menu(at: fixture.center(ofCell: cell)))
        let preview = fixture.grid.contextMenuInteraction(
            fixture.interaction, configuration: configuration, highlightPreviewForItemWithIdentifier: "menu" as NSString)
        let cellView = fixture.grid.collectionView.cellForItem(at: IndexPath(item: 3 * fixture.dataSource.columns + 2, section: 0))

        #expect(preview?.view != nil)
        #expect(preview?.view === cellView)

        let header = try #require(fixture.menu(at: CGPoint(x: 150, y: 20)))
        let headerPreview = fixture.grid.contextMenuInteraction(
            fixture.interaction, configuration: header, highlightPreviewForItemWithIdentifier: "menu" as NSString)

        #expect(headerPreview?.view is SwiftGridReusableView)
        #expect(
            fixture.grid.contextMenuInteraction(fixture.interaction, configuration: header, dismissalPreviewForItemWithIdentifier: "menu" as NSString)?.view
                === headerPreview?.view)
    }

    /// If the cell has scrolled off by the time the menu closes, there is no
    /// view on screen to return to: no preview, so the system uses its
    /// default. UIKit can keep a scrolled-off cell prepared, still in the
    /// window, so being in a window is not enough.
    @available(iOS 16.0, *)
    @Test func noPreviewOnceTheCellHasGone() throws {
        let fixture = makeGrid()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(fixture.grid)
        window.isHidden = false
        defer { window.isHidden = true }
        fixture.grid.layoutIfNeeded()

        let configuration = try #require(fixture.menu(at: fixture.center(ofCell: IndexPath(forSGRow: 3, atColumn: 2, inSection: 0))))
        fixture.scroll(to: CGPoint(x: 0, y: 1500))
        fixture.grid.collectionView.layoutIfNeeded()

        #expect(
            fixture.grid.contextMenuInteraction(fixture.interaction, configuration: configuration, dismissalPreviewForItemWithIdentifier: "menu" as NSString)
                == nil)
    }
}
