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
    /// dragging a handle stretches it into a rectangular range of cells within
    /// the section, reported by ``SwiftGridView/selectedRange``.
    case range
}

/**
 A rectangular range of cells in one section of a ``SwiftGridView``, from an
 anchor cell to an end cell.

 The anchor is where the range started; stretching the range moves its end
 while the anchor stays put. Either may be the top-left corner: ``rows`` and
 ``columns`` give the range in order. Both are Swift Grid index paths, made with
 `IndexPath(forSGRow:atColumn:inSection:)`.
 */
public struct SwiftGridSelectionRange: Hashable, Sendable {
    /// The cell the range started from.
    public var anchor: IndexPath
    /// The cell at the corner opposite the anchor.
    public var end: IndexPath

    /// A range from `anchor` to `end`, which must be in the same section.
    public init(anchor: IndexPath, end: IndexPath) {
        precondition(anchor.sgSection == end.sgSection, "A range stays within one section.")

        self.anchor = anchor
        self.end = end
    }

    /// A range of one cell.
    public init(cell: IndexPath) {
        self.init(anchor: cell, end: cell)
    }

    /// The section the range is in.
    public var section: Int {

        return anchor.sgSection
    }

    /// The rows the range covers, top to bottom.
    public var rows: ClosedRange<Int> {

        return min(anchor.sgRow, end.sgRow)...max(anchor.sgRow, end.sgRow)
    }

    /// The columns the range covers, left to right.
    public var columns: ClosedRange<Int> {

        return min(anchor.sgColumn, end.sgColumn)...max(anchor.sgColumn, end.sgColumn)
    }

    /// The range's top-left cell.
    public var topLeft: IndexPath {

        return IndexPath(forSGRow: rows.lowerBound, atColumn: columns.lowerBound, inSection: section)
    }

    /// The range's bottom-right cell.
    public var bottomRight: IndexPath {

        return IndexPath(forSGRow: rows.upperBound, atColumn: columns.upperBound, inSection: section)
    }

    /// The number of cells in the range.
    public var count: Int {

        return rows.count * columns.count
    }

    /// Whether the range covers a cell.
    public func contains(_ indexPath: IndexPath) -> Bool {

        return indexPath.sgSection == section && rows.contains(indexPath.sgRow) && columns.contains(indexPath.sgColumn)
    }

    /// The range's cells, row by row, left to right.
    public var indexPaths: [IndexPath] {

        return rows.flatMap { row in columns.map { IndexPath(forSGRow: row, atColumn: $0, inSection: section) } }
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
