//
// SwiftGridViewLayeringTests.swift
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

/// Elements are layered by kind: whatever pins on top draws over what scrolls
/// under it, whichever column each is in. The geometry grid is 320 x 480,
/// with a 40 point grid header and 25 point section headers.
@MainActor
@Suite struct SwiftGridViewLayeringTests {

    /// The grid holds its data source and delegate weakly, so they ride along.
    private struct Fixture {
        let grid: SwiftGridView
        let layout: UICollectionViewLayout
        let dataSource: SGMockGeometryDataSource
        let delegate: SGMockGeometryDelegate
    }

    private func makeGrid(span: SwiftGridSpan, frozenColumns: Int) -> Fixture {
        let grid = SwiftGridView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let dataSource = SGMockGeometryDataSource()
        let delegate = SGMockGeometryDelegate()
        dataSource.rowCounts = [6, 6, 6]
        dataSource.frozenColumns = frozenColumns
        dataSource.frozenRowsPerSection = 1
        dataSource.columnGroupings = [[1, 3]]
        dataSource.sectionHeaderSpans = [0: span, 1: span, 2: span]
        dataSource.sectionFooterSpans = [0: span, 1: span, 2: span]
        dataSource.gridFooterSpan = span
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

        return Fixture(grid: grid, layout: grid.collectionView.collectionViewLayout, dataSource: dataSource, delegate: delegate)
    }

    /// Top to bottom: the grid header, its grouped headers and the grid
    /// footer; section headers; section footers; cells in frozen columns;
    /// every other cell.
    private func layer(of attributes: UICollectionViewLayoutAttributes, frozenColumns: Int, columns: Int) -> Int {
        switch attributes.representedElementKind {
        case SwiftGridElementKindHeader, SwiftGridElementKindGroupedHeader, SwiftGridElementKindFooter: return 4
        case SwiftGridElementKindSectionHeader: return 3
        case SwiftGridElementKindSectionFooter: return 2
        default: return attributes.indexPath.item % columns < frozenColumns ? 1 : 0
        }
    }

    @Test(arguments: [SwiftGridSpan.perColumn, .fullWidth], [0, 1])
    func eachKindDrawsOverTheKindsBelowIt(span: SwiftGridSpan, frozenColumns: Int) {
        let fixture = makeGrid(span: span, frozenColumns: frozenColumns)
        let layout = fixture.layout
        let everything = CGRect(origin: .zero, size: layout.collectionViewContentSize)
        let attributes = layout.layoutAttributesForElements(in: everything) ?? []
        let layers = Dictionary(grouping: attributes) { layer(of: $0, frozenColumns: frozenColumns, columns: 8) }

        #expect(layers.count == (frozenColumns > 0 ? 5 : 4))

        for (lower, higher) in zip(layers.keys.sorted(), layers.keys.sorted().dropFirst()) {
            let lowerMax = layers[lower]!.map(\.zIndex).max()!
            let higherMin = layers[higher]!.map(\.zIndex).min()!

            #expect(lowerMax < higherMin, "layer \(lower) reaches \(lowerMax), layer \(higher) starts at \(higherMin)")
        }

    }

    /// The case reported: the next section pushes a full width section header
    /// up, partly under the sticky grid header, which must stay on top in
    /// every column. Grid header column 3 sits under a grouped header.
    @Test func aPushedSectionHeaderGoesUnderTheGridHeader() throws {
        let fixture = makeGrid(span: .fullWidth, frozenColumns: 1)
        let grid = fixture.grid
        let layout = fixture.layout
        var checked = 0

        for y in stride(from: CGFloat(0), through: layout.collectionViewContentSize.height - 480, by: 5) {
            grid.setContentOffset(CGPoint(x: 0, y: y), animated: false)
            grid.layoutIfNeeded()

            guard
                let sectionHeader = layout.layoutAttributesForSupplementaryView(ofKind: SwiftGridElementKindSectionHeader, at: IndexPath(item: 0, section: 0)),
                sectionHeader.frame.minY < y + 40
            else { continue }

            // A point over grid header column 3, inside the pushed-up section header.
            let point = CGPoint(x: 310, y: max(sectionHeader.frame.minY, y) + 1)
            guard sectionHeader.frame.contains(point) else { continue }

            // The grid header there, or the grouped header above it.
            let kind = grid.indexPathForSupplementaryView(at: point)?.kind
            #expect(kind == SwiftGridElementKindHeader || kind == SwiftGridElementKindGroupedHeader, "y \(y): \(String(describing: kind))")
            checked += 1
        }

        #expect(checked > 0)
    }
}
