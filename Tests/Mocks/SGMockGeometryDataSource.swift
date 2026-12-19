// SGMockGeometryDataSource.swift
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

import Foundation
import SwiftGridView
import UIKit

/// Datasource for geometry and hit-testing tests: a grid taller and wider than
/// its frame, with every header and footer kind and configurable frozen rows
/// and columns. Supplementary views dequeue plain `SwiftGridReusableView`s.
@MainActor
final class SGMockGeometryDataSource: SwiftGridViewDataSource {

    var rowCounts: [Int] = [40, 40]
    var columns: Int = 8
    var frozenColumns: Int = 0
    var frozenRowsPerSection: Int = 0
    var columnGroupings: [[Int]] = []
    var sectionHeaderSpans: [Int: SwiftGridSpan] = [:]
    var sectionFooterSpans: [Int: SwiftGridSpan] = [:]
    var gridFooterSpan: SwiftGridSpan = .perColumn

    /// Whether rows can move; frozen ones never do, whatever this says.
    var rowsCanMove = false
    /// Moves the grid reported, in order.
    private(set) var moves: [(from: IndexPath, to: IndexPath)] = []

    func dataGridView(_ dataGridView: SwiftGridView, canMoveRowAt indexPath: IndexPath) -> Bool {

        return self.rowsCanMove
    }

    func dataGridView(_ dataGridView: SwiftGridView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        self.moves.append((sourceIndexPath, destinationIndexPath))
    }

    /// Columns the grid asked for views of, by element kind and section.
    private(set) var requestedColumns: [String: [Int: Set<Int>]] = [:]

    private func record(_ kind: String, column: Int, section: Int = 0) {
        self.requestedColumns[kind, default: [:]][section, default: []].insert(column)
    }

    func dataGridView(_ dataGridView: SwiftGridView, spanOfHeaderInSection section: Int) -> SwiftGridSpan {

        return self.sectionHeaderSpans[section] ?? .perColumn
    }

    func dataGridView(_ dataGridView: SwiftGridView, spanOfFooterInSection section: Int) -> SwiftGridSpan {

        return self.sectionFooterSpans[section] ?? .perColumn
    }

    func spanOfGridFooterInDataGridView(_ dataGridView: SwiftGridView) -> SwiftGridSpan {

        return self.gridFooterSpan
    }

    func numberOfSectionsInDataGridView(_ dataGridView: SwiftGridView) -> Int {

        return self.rowCounts.count
    }

    func numberOfColumnsInDataGridView(_ dataGridView: SwiftGridView) -> Int {

        return self.columns
    }

    func dataGridView(_ dataGridView: SwiftGridView, numberOfRowsInSection section: Int) -> Int {

        return self.rowCounts[section]
    }

    func numberOfFrozenColumnsInDataGridView(_ dataGridView: SwiftGridView) -> Int {

        return self.frozenColumns
    }

    func dataGridView(_ dataGridView: SwiftGridView, numberOfFrozenRowsInSection section: Int) -> Int {

        return self.frozenRowsPerSection
    }

    func columnGroupingsForDataGridView(_ dataGridView: SwiftGridView) -> [[Int]] {

        return self.columnGroupings
    }

    func dataGridView(_ dataGridView: SwiftGridView, groupedHeaderViewFor columnGrouping: [Int], at index: Int) -> SwiftGridReusableView {

        return dataGridView.dequeueReusableSupplementaryViewOfKind(
            SwiftGridElementKindGroupedHeader, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier(), atColumn: index)
    }

    func dataGridView(_ dataGridView: SwiftGridView, cellAtIndexPath indexPath: IndexPath) -> SwiftGridCell {

        return dataGridView.dequeueReusableCellWithReuseIdentifier(SwiftGridTestCell.reuseIdentifier(), forIndexPath: indexPath)
    }

    func dataGridView(_ dataGridView: SwiftGridView, gridHeaderViewForColumn column: Int) -> SwiftGridReusableView {

        return dataGridView.dequeueReusableSupplementaryViewOfKind(
            SwiftGridElementKindHeader, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier(), atColumn: column)
    }

    func dataGridView(_ dataGridView: SwiftGridView, gridFooterViewForColumn column: Int) -> SwiftGridReusableView {
        self.record(SwiftGridElementKindFooter, column: column)

        return dataGridView.dequeueReusableSupplementaryViewOfKind(
            SwiftGridElementKindFooter, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier(), atColumn: column)
    }

    func dataGridView(_ dataGridView: SwiftGridView, sectionHeaderCellAtIndexPath indexPath: IndexPath) -> SwiftGridReusableView {
        self.record(SwiftGridElementKindSectionHeader, column: indexPath.sgColumn, section: indexPath.sgSection)

        return dataGridView.dequeueReusableSupplementaryViewOfKind(
            SwiftGridElementKindSectionHeader, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier(), forIndexPath: indexPath)
    }

    func dataGridView(_ dataGridView: SwiftGridView, sectionFooterCellAtIndexPath indexPath: IndexPath) -> SwiftGridReusableView {
        self.record(SwiftGridElementKindSectionFooter, column: indexPath.sgColumn, section: indexPath.sgSection)

        return dataGridView.dequeueReusableSupplementaryViewOfKind(
            SwiftGridElementKindSectionFooter, withReuseIdentifier: SwiftGridReusableView.reuseIdentifier(), forIndexPath: indexPath)
    }
}

/// Delegate companion to `SGMockGeometryDataSource`. Column widths and row
/// heights vary, so position lookups cannot lean on uniform sizes.
@MainActor
final class SGMockGeometryDelegate: SwiftGridViewDelegate {

    var gridHeaderHeight: CGFloat = 40
    var gridFooterHeight: CGFloat = 30
    var sectionHeaderHeight: CGFloat = 25
    var sectionFooterHeight: CGFloat = 20

    /// Redirects row move targets when set; otherwise the proposed one is used.
    var moveTarget: ((_ source: IndexPath, _ proposed: IndexPath) -> IndexPath)?
    /// Row move callbacks, in order: `"begin 0-2"` and `"end 0-2 0-5"`, as section-row.
    private(set) var rowMoveEvents: [String] = []

    private func describe(_ indexPath: IndexPath) -> String { "\(indexPath.sgSection)-\(indexPath.sgRow)" }

    func dataGridView(
        _ dataGridView: SwiftGridView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedIndexPath: IndexPath
    ) -> IndexPath {

        return self.moveTarget?(sourceIndexPath, proposedIndexPath) ?? proposedIndexPath
    }

    func dataGridView(_ dataGridView: SwiftGridView, didBeginMovingRowAt indexPath: IndexPath) {
        self.rowMoveEvents.append("begin \(self.describe(indexPath))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didEndMovingRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        self.rowMoveEvents.append("end \(self.describe(sourceIndexPath)) \(self.describe(destinationIndexPath))")
    }

    /// Every range the delegate heard of, in order.
    private(set) var rangeChanges: [SwiftGridSelectionRange?] = []
    /// Every cell the delegate heard was selected, in order.
    private(set) var selectedCells: [IndexPath] = []

    func dataGridView(_ dataGridView: SwiftGridView, didChangeSelectedRange range: SwiftGridSelectionRange?) {
        self.rangeChanges.append(range)
    }

    /// Every range the user finished selecting, in order.
    private(set) var finishedRanges: [SwiftGridSelectionRange] = []

    func dataGridView(_ dataGridView: SwiftGridView, didFinishSelectingRange range: SwiftGridSelectionRange) {
        self.finishedRanges.append(range)
    }

    func dataGridView(_ dataGridView: SwiftGridView, didSelectCellAtIndexPath indexPath: IndexPath) {
        self.selectedCells.append(indexPath)
    }

    /// When true, every context menu request gets `menuConfiguration`.
    var offersContextMenus = false
    let menuConfiguration = UIContextMenuConfiguration(identifier: "menu" as NSString, previewProvider: nil, actionProvider: nil)
    /// Context menu requests, in order: the element kind (`"cell"` for a cell),
    /// its index path and the point.
    private(set) var contextMenuRequests: [(kind: String, indexPath: IndexPath, point: CGPoint)] = []

    func dataGridView(_ dataGridView: SwiftGridView, contextMenuConfigurationForCellAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        self.contextMenuRequests.append(("cell", indexPath, point))

        return self.offersContextMenus ? self.menuConfiguration : nil
    }

    func dataGridView(
        _ dataGridView: SwiftGridView, contextMenuConfigurationForSupplementaryViewOfKind kind: String, at indexPath: IndexPath, point: CGPoint
    ) -> UIContextMenuConfiguration? {
        self.contextMenuRequests.append((kind, indexPath, point))

        return self.offersContextMenus ? self.menuConfiguration : nil
    }

    /// Widths repeated across the columns: 80, 100, 120, 80, 100, ... by default.
    var columnWidthPattern: [CGFloat] = [80, 100, 120]

    func columnWidth(_ column: Int) -> CGFloat {

        return self.columnWidthPattern[column % self.columnWidthPattern.count]
    }

    /// 40, 50, 60, 40, 50, ...
    func rowHeight(_ row: Int) -> CGFloat {

        return 40 + CGFloat(row % 3) * 10
    }

    func dataGridView(_ dataGridView: SwiftGridView, widthOfColumnAtIndex columnIndex: Int) -> CGFloat {

        return self.columnWidth(columnIndex)
    }

    func dataGridView(_ dataGridView: SwiftGridView, heightOfRowAtIndexPath indexPath: IndexPath) -> CGFloat {

        return self.rowHeight(indexPath.sgRow)
    }

    func heightForGridHeaderInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat {

        return self.gridHeaderHeight
    }

    func heightForGridFooterInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat {

        return self.gridFooterHeight
    }

    func dataGridView(_ dataGridView: SwiftGridView, heightOfHeaderInSection section: Int) -> CGFloat {

        return self.sectionHeaderHeight
    }

    func dataGridView(_ dataGridView: SwiftGridView, heightOfFooterInSection section: Int) -> CGFloat {

        return self.sectionFooterHeight
    }
}
