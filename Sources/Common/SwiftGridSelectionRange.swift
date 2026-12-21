// SwiftGridSelectionRange.swift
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

import UIKit

/// How the user selects cells in a ``SwiftGridView``.
public enum SwiftGridSelectionMode: Sendable {
    /// Cells are selected one by one, or a row at a time with
    /// ``SwiftGridView/rowSelectionEnabled``. The default.
    case cells
    /// A tap selects a cell and shows handles at the corners of the selection;
    /// dragging a handle stretches it into a rectangular range of cells, across
    /// sections if need be, reported by ``SwiftGridView/selectedRange``.
    case range
}

/**
 A rectangular range of cells in a ``SwiftGridView``, from an anchor cell to an end cell.

 The anchor is where the range started; stretching the range moves its end while the anchor stays put. Either may be
 the top-left corner: ``topLeft``, ``bottomRight``, ``sections`` and ``columns`` give the range in order. Both are
 Swift Grid index paths, made with `IndexPath(forSGRow:atColumn:inSection:)`.

 The two corners may be in different sections. The range then covers the cells whose section and row lie between
 its top and bottom corners, in its columns, taking sections in order and rows in order within each: from the top
 corner's row to the end of its section, every row of the sections between, and the bottom section's rows up to the
 bottom corner. Section headers and footers between them aren't part of it. How many cells that is depends on the
 rows in each section, which the grid knows: ask it with ``SwiftGridView/numberOfCells(in:)``,
 ``SwiftGridView/indexPaths(in:)`` and ``SwiftGridView/rows(of:inSection:)``.
 */
public struct SwiftGridSelectionRange: Hashable, Sendable {
    /// The cell the range started from.
    public let anchor: IndexPath

    /// The cell at the corner opposite the anchor.
    public let end: IndexPath

    /// A range from `anchor` to `end`, in the same section or different ones.
    public init(anchor: IndexPath, end: IndexPath) {
        self.anchor = anchor
        self.end = end
    }

    /// A range of one cell.
    public init(cell: IndexPath) {
        self.init(anchor: cell, end: cell)
    }

    /// Whether the anchor's row comes after the end's, taking sections first.
    private var anchorIsBelowEnd: Bool {

        return (anchor.sgSection, anchor.sgRow) > (end.sgSection, end.sgRow)
    }

    /// The sections the range reaches, top to bottom.
    public var sections: ClosedRange<Int> {

        return min(anchor.sgSection, end.sgSection)...max(anchor.sgSection, end.sgSection)
    }

    /// The columns the range covers, left to right.
    public var columns: ClosedRange<Int> {

        return min(anchor.sgColumn, end.sgColumn)...max(anchor.sgColumn, end.sgColumn)
    }

    /// The range's top-left cell: in its first row, in the top section.
    public var topLeft: IndexPath {
        let top = anchorIsBelowEnd ? end : anchor

        return IndexPath(forSGRow: top.sgRow, atColumn: columns.lowerBound, inSection: top.sgSection)
    }

    /// The range's bottom-right cell: in its last row, in the bottom section.
    public var bottomRight: IndexPath {
        let bottom = anchorIsBelowEnd ? anchor : end

        return IndexPath(forSGRow: bottom.sgRow, atColumn: columns.upperBound, inSection: bottom.sgSection)
    }

    /// Whether the range is a single cell.
    public var isSingleCell: Bool {

        return anchor == end
    }

    /// Whether the range covers a cell.
    public func contains(_ indexPath: IndexPath) -> Bool {
        let position = (indexPath.sgSection, indexPath.sgRow)
        let top = topLeft
        let bottom = bottomRight

        return columns.contains(indexPath.sgColumn) && position >= (top.sgSection, top.sgRow) && position <= (bottom.sgSection, bottom.sgRow)
    }

    // MARK: Within One Section

    /// The section the range is in, for a range within one section; across
    /// sections, the top one.
    @available(*, deprecated, message: "A range can span sections: use sections.")
    public var section: Int {

        return topLeft.sgSection
    }

    /// The rows the range covers, top to bottom, for a range within one
    /// section. Across sections these numbers mix two sections' rows.
    @available(*, deprecated, message: "A range can span sections: use SwiftGridView.rows(of:inSection:).")
    public var rows: ClosedRange<Int> {

        return min(anchor.sgRow, end.sgRow)...max(anchor.sgRow, end.sgRow)
    }

    /// The number of cells in the range, for a range within one section.
    @available(*, deprecated, message: "A range can span sections: use SwiftGridView.numberOfCells(in:).")
    public var count: Int {

        return (min(anchor.sgRow, end.sgRow)...max(anchor.sgRow, end.sgRow)).count * columns.count
    }

    /// The range's cells, row by row, left to right, for a range within one
    /// section.
    @available(*, deprecated, message: "A range can span sections: use SwiftGridView.indexPaths(in:).")
    public var indexPaths: [IndexPath] {
        let section = topLeft.sgSection

        return (min(anchor.sgRow, end.sgRow)...max(anchor.sgRow, end.sgRow)).flatMap { row in
            columns.map { IndexPath(forSGRow: row, atColumn: $0, inSection: section) }
        }
    }
}

/**
 How a ``SwiftGridView`` draws its selected range and the handles at its corners, set with
 ``SwiftGridView/selectedRangeStyle``. A color left nil follows the grid's `tintColor`.

 ```swift
 dataGridView.selectedRangeStyle = SwiftGridSelectionStyle(
     fillColor: UIColor.systemYellow.withAlphaComponent(0.2), borderColor: .systemOrange, borderWidth: 3)
 ```
 */
public struct SwiftGridSelectionStyle: Equatable, Sendable {
    /// The tint over each cell in the range. Nil for the grid's `tintColor` at
    /// 12% opacity.
    public var fillColor: UIColor?
    /// The border around the range. Nil for the grid's `tintColor`.
    public var borderColor: UIColor?
    /// The border's width, drawn inside the range's outer cells. 0 for none.
    public var borderWidth: CGFloat
    /// The handles' dot. Nil for the grid's `tintColor`.
    public var handleColor: UIColor?
    /// The ring around each handle's dot.
    public var handleRingColor: UIColor
    /// The diameter of each handle's dot, ring included.
    public var handleDiameter: CGFloat

    public init(
        fillColor: UIColor? = nil, borderColor: UIColor? = nil, borderWidth: CGFloat = 2, handleColor: UIColor? = nil,
        handleRingColor: UIColor = .white, handleDiameter: CGFloat = 12
    ) {
        self.fillColor = fillColor
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.handleColor = handleColor
        self.handleRingColor = handleRingColor
        self.handleDiameter = handleDiameter
    }
}
