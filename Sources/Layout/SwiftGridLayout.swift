// SwiftGridLayout.swift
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
import UIKit

/**
 `SwiftGridLayout` is the layout used by the `SwiftGridView` to properly layout the UICollectionView as a data grid.
 */
class SwiftGridLayout: UICollectionViewLayout {

    // MARK: - Private vars

    fileprivate weak var _delegate: SwiftGridLayoutDelegate?
    fileprivate var layoutDelegate: SwiftGridLayoutDelegate {
        get {
            if _delegate == nil {
                _delegate = self.collectionView!.delegate as? SwiftGridLayoutDelegate
            }

            return _delegate!
        }
    }

    fileprivate var _sgLayoutSize: CGSize = CGSize.zero
    fileprivate var sgLayoutSize: CGSize {
        get {
            if (_sgLayoutSize.equalTo(CGSize.zero)) {
                let totalWidth: CGFloat = self.layoutDelegate.collectionView(self.collectionView!, totalColumnWidthForLayout: self)

                // The section offsets start below the grid header and end after
                // the last section, so only the footer is left to add.
                let totalHeight = self.sectionOffsets.last! + self.supplementaryHeight(ofKind: SwiftGridElementKindFooter, at: IndexPath())
                _sgLayoutSize = CGSize(width: totalWidth, height: totalHeight)
            }

            return _sgLayoutSize
        }
    }

    fileprivate var _columnGroupings: [[Int]]?
    fileprivate var columnGroupings: [[Int]] {
        get {
            if (_columnGroupings == nil) {
                _columnGroupings = self.layoutDelegate.collectionView(self.collectionView!, groupedColumnsForLayout: self)
            }

            return _columnGroupings!
        }
    }
    fileprivate var _groupedColumns: [Int]?
    fileprivate var groupedColumns: [Int] {
        get {
            if (_groupedColumns == nil) {
                _groupedColumns = [Int]()

                // TODO: Exception handling?
                for grouping in self.columnGroupings {
                    if grouping.count != 2 {
                        continue  // Invalid grouping.
                    }

                    if grouping[0] > grouping[1] {
                        continue  // Grouping index is wrong order
                    }

                    for i in grouping[0]...grouping[1] {
                        _groupedColumns?.append(i)
                    }
                }
            }

            return _groupedColumns!
        }
    }

    fileprivate var _frozenColumnsCount: Int = -1
    fileprivate var frozenColumnsCount: Int {
        get {
            if (_frozenColumnsCount < 0) {
                _frozenColumnsCount = self.layoutDelegate.collectionView(self.collectionView!, numberOfFrozenColumnsForLayout: self)
            }

            return _frozenColumnsCount
        }
    }

    fileprivate var _frozenRowCounts: [Int] = [Int]()
    fileprivate var frozenRowCounts: [Int] {
        get {
            if (_frozenRowCounts.count == 0) {
                for sectionIndex: NSInteger in 0..<self.collectionView!.numberOfSections {
                    _frozenRowCounts.append(self.layoutDelegate.collectionView(self.collectionView!, layout: self, numberOfFrozenRowsInSection: sectionIndex))
                }
            }

            return _frozenRowCounts
        }
    }

    fileprivate var _spans: [String: [Int: SwiftGridSpan]] = [:]
    /// How a section header, section footer or (in section 0) grid footer row
    /// is divided across the columns.
    func span(ofKind kind: String, inSection section: Int) -> SwiftGridSpan {
        if let cached = _spans[kind]?[section] {

            return cached
        }

        let span = self.layoutDelegate.collectionView(self.collectionView!, layout: self, spanOfSupplementaryViewOfKind: kind, inSection: section)
        _spans[kind, default: [:]][section] = span

        return span
    }

    /// Number of views in a row of headers or footers: one per column, or a
    /// single view at column 0 when the row spans the full width or all
    /// columns.
    func numberOfViews(ofKind kind: String, inSection section: Int) -> Int {

        return self.span(ofKind: kind, inSection: section).isSingleView ? 1 : self.numberOfColumns()
    }

    // MARK: - Geometry Cache

    // Running totals of zoom-modified sizes. They make every natural position a
    // lookup rather than a sum, and let a position be found by binary search.
    // All of them are dropped by `resetCachedParameters`.

    fileprivate var _columnOffsets: [CGFloat]?
    /// Natural x of each column, with the total width as the last entry.
    fileprivate var columnOffsets: [CGFloat] {
        if let cached = _columnOffsets {

            return cached
        }

        let count = self.numberOfColumns()
        var offsets: [CGFloat] = [0]
        offsets.reserveCapacity(count + 1)

        for column in 0..<count {
            offsets.append(offsets[column] + self.zoomModifiedWidth(self.columnWidth(column)))
        }

        _columnOffsets = offsets

        return offsets
    }

    fileprivate var _rowOffsets: [Int: [CGFloat]] = [:]
    /// Y of each row relative to the section's first row, with the total height
    /// of the section's rows as the last entry.
    fileprivate func rowOffsets(inSection section: Int) -> [CGFloat] {
        if let cached = _rowOffsets[section] {

            return cached
        }

        let count = self.numberOfRowsInSection(section)
        let sectionPath = IndexPath(item: 0, section: section)
        var offsets: [CGFloat] = [0]
        offsets.reserveCapacity(count + 1)

        for row in 0..<count {
            offsets.append(offsets[row] + self.rowHeight(forRow: row, at: sectionPath))
        }

        _rowOffsets[section] = offsets

        return offsets
    }

    fileprivate var _sectionOffsets: [CGFloat]?
    /// Natural y of the top of each section (its section header), after the grid
    /// header, with the end of the last section as the last entry.
    fileprivate var sectionOffsets: [CGFloat] {
        if let cached = _sectionOffsets {

            return cached
        }

        let count = self.collectionView!.numberOfSections
        var offsets: [CGFloat] = [self.supplementaryHeight(ofKind: SwiftGridElementKindHeader, at: IndexPath())]
        offsets.reserveCapacity(count + 1)

        for section in 0..<count {
            let sectionPath = IndexPath(item: 0, section: section)
            let height =
                self.supplementaryViewSize(ofKind: SwiftGridElementKindSectionHeader, at: sectionPath).height
                + self.rowOffsets(inSection: section).last!
                + self.supplementaryViewSize(ofKind: SwiftGridElementKindSectionFooter, at: sectionPath).height
            offsets.append(offsets[section] + height)
        }

        _sectionOffsets = offsets

        return offsets
    }

    // MARK: - Public Variables

    var stickySectionHeaders: Bool = true
    var stickyGridHeader: Bool = true
    var stickyGridFooter: Bool = true

    /// Called once the cached content size has been rebuilt at the current zoom,
    /// when the layout is consistent and safe to read back.
    var contentSizeMayHaveChanged: (() -> Void)?

    /// Axis (or axes) affected by `zoomScale`.
    var zoomAxis: SwiftGridZoomAxis = .horizontal {
        didSet {
            if oldValue != zoomAxis && _zoomScale != 1.0 {
                // Re-apply the current zoom against the new axis. The height has
                // to be rebuilt whichever way the axis moved, so this cannot go
                // through the zoomScale setter.
                self.recalculateLayoutSize(recomputingHeight: true)
            }
        }
    }

    fileprivate var _zoomScale: CGFloat = 1.0
    var zoomScale: CGFloat {
        get {

            return _zoomScale
        }
        set(zoomScale) {
            _zoomScale = zoomScale

            self.recalculateLayoutSize(recomputingHeight: self.zoomAxis.scalesVertically)
        }
    }

    /// The selected range, drawn by the cells it covers, with a handle at its
    /// top-left and bottom-right corners.
    var selectedRange: SwiftGridSelectionRange? {
        didSet {
            guard selectedRange != oldValue else {

                return
            }

            self.invalidateLayout()
        }
    }

    /// How the selected range and its handles are drawn.
    var selectedRangeStyle = SwiftGridSelectionStyle() {
        didSet {
            guard selectedRangeStyle != oldValue, selectedRange != nil else {

                return
            }

            self.invalidateLayout()
        }
    }

    // MARK: - Public Methods

    /**
     Rebuilds the cached content size at the current zoom scale and invalidates
     the layout, without discarding the zoom.

     - Parameter recomputingHeight: Whether to rebuild the height from the
       delegate. That walks every row of every section, so it is skipped when
       nothing can have changed a height: a zoom on a purely horizontal axis
       repeats at gesture rate and only ever scales widths.
     */
    func recalculateLayoutSize(recomputingHeight: Bool = true) {
        self.resetCachedParameters(false)

        let totalHeight: CGFloat

        if recomputingHeight || _sgLayoutSize.equalTo(CGSize.zero) {
            // Discard the cached size rather than carry it over: with a vertical
            // axis the height is built from zoom-modified heights.
            _sgLayoutSize = CGSize.zero
            totalHeight = self.sgLayoutSize.height
        } else {
            totalHeight = _sgLayoutSize.height
        }

        let widthScale: CGFloat = self.zoomAxis.scalesHorizontally ? _zoomScale : 1.0
        let totalWidth: CGFloat = self.layoutDelegate.collectionView(self.collectionView!, totalColumnWidthForLayout: self) * widthScale
        _sgLayoutSize = CGSize(width: totalWidth, height: totalHeight)

        self.invalidateLayout()
        self.contentSizeMayHaveChanged?()
    }

    func resetCachedParameters(_ resetSize: Bool = true) {  // Rename?
        if (resetSize) {
            _zoomScale = 1.0
            _sgLayoutSize = CGSize.zero
        }

        _columnGroupings = nil
        _groupedColumns = nil
        _frozenColumnsCount = -1
        _frozenRowCounts = [Int]()
        _spans = [:]
        _columnOffsets = nil
        _rowOffsets = [:]
        _displayedRowOffsets = nil
        _sectionOffsets = nil
    }

    // MARK: - Layout

    override func prepare() {
        super.prepare()

        // Do Something?

    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {

        return true
    }

    // MARK: - Collection View Layout Overrides

    override class var layoutAttributesClass: AnyClass {

        return SwiftGridLayoutAttributes.self
    }

    override var collectionViewContentSize: CGSize {

        return self.sgLayoutSize
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        var attributesArray: Array<UICollectionViewLayoutAttributes> = []
        let sizeMax = CGSize(width: rect.origin.x + rect.size.width, height: rect.origin.y + rect.size.height)
        let columnCount = self.numberOfColumns()
        let frozenColumns = self.frozenColumnsCount

        // Frozen columns are pinned at the scroll position, so one lying beyond
        // the rect says nothing about the columns after it: only an unfrozen
        // column can end a scan along a row.
        func isPastRect(_ attributes: UICollectionViewLayoutAttributes, column: Int) -> Bool {

            return column >= frozenColumns && attributes.frame.origin.x > sizeMax.width
        }

        // Add in Grid Headers
        // Skip headers when height is 0
        let zeroPath = IndexPath(item: 0, section: 0)

        if (self.supplementaryViewSize(
            ofKind: SwiftGridElementKindHeader, at: zeroPath
        ).height > 0) {
            for attributeIndex: Int in 0..<columnCount {
                let layoutAttributes = self.layoutAttributesForSupplementaryView(
                    ofKind: SwiftGridElementKindHeader, at: IndexPath(item: attributeIndex, section: 0))!

                if (rect.intersects(layoutAttributes.frame)) {
                    attributesArray.append(layoutAttributes)
                } else if isPastRect(layoutAttributes, column: attributeIndex) {
                    // All future values are not visible.
                    break
                }
            }

            // Add in Grouped Headers. A grouping that starts in a frozen column
            // is pinned, so groupings are not in x order: check every one.
            for attributeIndex: Int in 0..<self.columnGroupings.count {
                let layoutAttributes = self.layoutAttributesForSupplementaryView(
                    ofKind: SwiftGridElementKindGroupedHeader, at: IndexPath(item: attributeIndex, section: 0))!

                if (rect.intersects(layoutAttributes.frame)) {
                    attributesArray.append(layoutAttributes)
                }
            }
        }

        let sectionOffsets = self.sectionOffsets

        for sectionIndex: Int in 0..<self.collectionView!.numberOfSections {
            // Everything in a section, sticky section headers and frozen rows
            // included, stays within the section's own band.
            if sectionOffsets[sectionIndex + 1] <= rect.minY || sectionOffsets[sectionIndex] >= rect.maxY {
                continue
            }

            let rowCount = self.numberOfRowsInSection(sectionIndex)

            // Add section headers
            // Skip section headers when height is 0
            let sectionPath = IndexPath(item: 0, section: sectionIndex)
            let sectionHeaderHeight = self.supplementaryViewSize(ofKind: SwiftGridElementKindSectionHeader, at: sectionPath).height
            if (sectionHeaderHeight > 0) {
                for attributeIndex: Int in 0..<self.numberOfViews(ofKind: SwiftGridElementKindSectionHeader, inSection: sectionIndex) {
                    let layoutAttributes = self.layoutAttributesForSupplementaryView(
                        ofKind: SwiftGridElementKindSectionHeader, at: IndexPath(item: attributeIndex, section: sectionIndex))!

                    if (rect.intersects(layoutAttributes.frame)) {
                        attributesArray.append(layoutAttributes)
                    } else if isPastRect(layoutAttributes, column: attributeIndex) {
                        // All future values are not visible.
                        break
                    }
                }
            }

            // Add frozen row cells
            let frozenRowCount: Int = min(self.frozenRowCounts[sectionIndex], rowCount)

            self.appendItemAttributes(inSection: sectionIndex, rows: 0..<frozenRowCount, in: rect, isPastRect: isPastRect, to: &attributesArray)

            // Add row cells, starting from the first unfrozen position that
            // reaches into the rect, in the order the rows are drawn: a row
            // being moved is drawn away from its own place.
            let rowsTop = sectionOffsets[sectionIndex] + sectionHeaderHeight
            let startPosition = max(self.firstRow(endingBelow: rect.minY - rowsTop, inSection: sectionIndex), frozenRowCount)
            let rows = (startPosition..<rowCount).lazy.map { self.row(displayedAt: $0, inSection: sectionIndex) }

            self.appendItemAttributes(inSection: sectionIndex, rows: rows, in: rect, isPastRect: isPastRect, to: &attributesArray)

            // Add the selected range's handles, those whose corner shows
            if !self.isFindingRangeHandles, let selectedRange {
                for handle in 0..<2 where (handle == 0 ? selectedRange.topLeft : selectedRange.bottomRight).sgSection == sectionIndex {
                    let layoutAttributes = self.layoutAttributesForRangeHandle(at: IndexPath(item: handle, section: sectionIndex))

                    if !layoutAttributes.isHidden, rect.intersects(layoutAttributes.frame) {
                        attributesArray.append(layoutAttributes)
                    }
                }
            }

            // Add section footers
            // Skip section footers when height is 0
            if (self.supplementaryViewSize(
                ofKind: SwiftGridElementKindSectionFooter, at: sectionPath
            ).height > 0) {
                for attributeIndex: Int in 0..<self.numberOfViews(ofKind: SwiftGridElementKindSectionFooter, inSection: sectionIndex) {
                    let layoutAttributes = self.layoutAttributesForSupplementaryView(
                        ofKind: SwiftGridElementKindSectionFooter, at: IndexPath(item: attributeIndex, section: sectionIndex))!

                    if (rect.intersects(layoutAttributes.frame)) {
                        attributesArray.append(layoutAttributes)
                    } else if isPastRect(layoutAttributes, column: attributeIndex) || layoutAttributes.frame.origin.y > sizeMax.height {
                        // All future values are not visible.
                        break
                    }
                }
            }
        }

        // Add in Grid Footers
        // Skip footers when height is 0
        if (self.supplementaryViewSize(
            ofKind: SwiftGridElementKindFooter, at: zeroPath
        ).height > 0) {
            for attributeIndex: Int in 0..<self.numberOfViews(ofKind: SwiftGridElementKindFooter, inSection: 0) {
                let layoutAttributes = self.layoutAttributesForSupplementaryView(
                    ofKind: SwiftGridElementKindFooter, at: IndexPath(item: attributeIndex, section: 0))!

                if (rect.intersects(layoutAttributes.frame)) {
                    attributesArray.append(layoutAttributes)
                } else if isPastRect(layoutAttributes, column: attributeIndex) {
                    // All future values are not visible.
                    break
                }
            }
        }

        return attributesArray
    }

    /// Appends the attributes of the cells in `rows`, top to bottom, that
    /// intersect `rect`, skipping the rest of a row once it passes the rect and
    /// stopping once a row starts below it.
    fileprivate func appendItemAttributes<Rows: Sequence>(
        inSection section: Int, rows: Rows, in rect: CGRect, isPastRect: (UICollectionViewLayoutAttributes, Int) -> Bool,
        to attributesArray: inout [UICollectionViewLayoutAttributes]
    ) where Rows.Element == Int {
        let columnCount = self.numberOfColumns()

        for row in rows {
            for column in 0..<columnCount {
                let layoutAttributes = self.layoutAttributesForItem(at: IndexPath(item: row * columnCount + column, section: section))!

                if (rect.intersects(layoutAttributes.frame)) {
                    attributesArray.append(layoutAttributes)
                } else if layoutAttributes.frame.origin.y > rect.maxY {
                    // All future values are not visible.
                    return
                } else if isPastRect(layoutAttributes, column) {
                    // Skip to next row.
                    break
                }
            }
        }
    }

    func rectForItem(at indexPath: IndexPath, atScrollPosition scrollPosition: UICollectionView.ScrollPosition) -> CGRect {
        let currentColumn: Int = indexPath.item % self.numberOfColumns()
        let cellSize: CGSize = self.itemSize(at: indexPath)
        let xOffset: CGFloat = self.horizontalOffset(for: indexPath, atColumn: currentColumn, atScrollPosition: scrollPosition)
        let yOffset: CGFloat = self.verticalOffset(for: indexPath, atScrollPosition: scrollPosition)

        return CGRect(x: xOffset, y: yOffset, width: self.zoomModifiedWidth(cellSize.width), height: cellSize.height)
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        let attributes = SwiftGridLayoutAttributes(forCellWith: indexPath)

        let currentColumn: Int = indexPath.item % self.numberOfColumns()
        let rowNumber: Int = indexPath.item / self.numberOfColumns()
        let cellSize: CGSize = self.itemSize(at: indexPath)
        let xOffset: CGFloat = self.horizontalOffsetAtIndexPath(indexPath, atColumn: currentColumn)
        let yOffset: CGFloat = self.verticalOffsetAtIndexPath(indexPath)

        attributes.frame = CGRect(x: xOffset, y: yOffset, width: self.zoomModifiedWidth(cellSize.width), height: cellSize.height)

        attributes.zIndex = self.cellZIndex(row: rowNumber, column: currentColumn, inSection: indexPath.section)

        let cell = IndexPath(forSGRow: rowNumber, atColumn: currentColumn, inSection: indexPath.section)

        if let selectedRange, selectedRange.contains(cell) {
            // Across sections the border is open where a section ends, and
            // closes only at the range's first and last rows.
            let top = selectedRange.topLeft
            let bottom = selectedRange.bottomRight
            var edges: UIRectEdge = []
            if indexPath.section == top.sgSection, rowNumber == top.sgRow { edges.insert(.top) }
            if indexPath.section == bottom.sgSection, rowNumber == bottom.sgRow { edges.insert(.bottom) }
            if currentColumn == selectedRange.columns.lowerBound { edges.insert(.left) }
            if currentColumn == selectedRange.columns.upperBound { edges.insert(.right) }
            attributes.selectedRangeEdges = edges
            attributes.selectedRangeStyle = selectedRangeStyle
        }

        // A row being moved leaves a gap where it is headed; a snapshot of it
        // follows the touch.
        if let rowMove, rowMove.section == indexPath.section, rowMove.row == rowNumber {
            attributes.isHidden = true
        }

        return attributes
    }

    override func layoutAttributesForSupplementaryView(ofKind elementKind: String, at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        var attributes: UICollectionViewLayoutAttributes

        switch (elementKind) {
        case SwiftGridElementKindSectionHeader:
            attributes = self.layoutAttributesForSectionHeaderAtIndexPath(indexPath)
            break
        case SwiftGridElementKindSectionFooter:
            attributes = self.layoutAttributesForSectionFooterAtIndexPath(indexPath)
            break
        case SwiftGridElementKindHeader:
            attributes = self.layoutAttributesForHeaderAtIndexPath(indexPath)
            break
        case SwiftGridElementKindGroupedHeader:
            attributes = self.layoutAttributesForGroupedHeaderAtIndexPath(indexPath)
            break
        case SwiftGridElementKindFooter:
            attributes = self.layoutAttributesForFooterAtIndexPath(indexPath)
            break
        case SwiftGridElementKindRangeHandle:
            attributes = self.layoutAttributesForRangeHandle(at: indexPath)
            break
        default:
            attributes = UICollectionViewLayoutAttributes(forSupplementaryViewOfKind: elementKind, with: indexPath)
            break
        }

        return attributes
    }

    // MARK - Private Methods

    func layoutAttributesForHeaderAtIndexPath(_ indexPath: IndexPath) -> UICollectionViewLayoutAttributes! {
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindHeader, with: indexPath)
        let xOffset: CGFloat = self.horizontalOffsetAtIndexPath(indexPath, atColumn: indexPath.item)
        var yOffset: CGFloat = self.gridHeaderOffset
        var viewSize: CGSize = self.supplementaryViewSize(ofKind: SwiftGridElementKindHeader, at: indexPath)

        // FIXME: Sticky header

        if self.groupedColumns.contains(indexPath.item) {
            // Grouped Column
            viewSize.height = viewSize.height / 2
            yOffset += viewSize.height
        }

        attributes.frame = CGRect(x: xOffset, y: yOffset, width: self.zoomModifiedWidth(viewSize.width), height: viewSize.height)
        attributes.zIndex = Self.zIndex(in: .gridHeadersAndFooters, column: indexPath.item)
        attributes.isInSelectedRange = self.selectedRangeCoversColumns(indexPath.item...indexPath.item)

        return attributes
    }

    func layoutAttributesForGroupedHeaderAtIndexPath(_ indexPath: IndexPath) -> UICollectionViewLayoutAttributes! {
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindGroupedHeader, with: indexPath)
        let grouping = self.columnGroupings[indexPath.item]
        let columnOffsets = self.columnOffsets
        let firstColumn = min(max(grouping[0], 0), columnOffsets.count - 1)
        let lastColumn = min(max(grouping[1], firstColumn), columnOffsets.count - 2)
        let xOffset: CGFloat = self.horizontalOffsetAtIndexPath(indexPath, atColumn: firstColumn)
        let yOffset: CGFloat = self.gridHeaderOffset
        let height = self.supplementaryViewSize(ofKind: SwiftGridElementKindGroupedHeader, at: indexPath).height / 2

        // The grouping's edges are its columns' own edges, so it spans exactly
        // the headers beneath it. Totalling the widths and rounding the zoomed
        // sum separately would leave it a point short of them at some zooms.
        let groupingEnd = columnOffsets[lastColumn + 1]
        var width: CGFloat = groupingEnd - columnOffsets[firstColumn]

        // A grouping that starts in a frozen column is pinned with it. Its right
        // edge stays on its last column, shrinking as the grid scrolls, but
        // never short of the frozen columns it covers.
        let frozenColumns = self.frozenColumnsCount

        if frozenColumns > firstColumn && frozenColumns <= lastColumn {
            let frozenEnd =
                self.horizontalOffsetAtIndexPath(indexPath, atColumn: frozenColumns - 1) + columnOffsets[frozenColumns] - columnOffsets[frozenColumns - 1]

            width = max(min(xOffset + width, groupingEnd), frozenEnd) - xOffset
        }

        // FIXME: Sticky header

        attributes.frame = CGRect(x: xOffset, y: yOffset, width: width, height: height)
        attributes.zIndex = Self.zIndex(in: .gridHeadersAndFooters, column: self.columnGroupings[indexPath.item][0])
        attributes.isInSelectedRange = self.selectedRangeCoversColumns(firstColumn...lastColumn)

        return attributes
    }

    func layoutAttributesForFooterAtIndexPath(_ indexPath: IndexPath) -> UICollectionViewLayoutAttributes! {
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindFooter, with: indexPath)
        var yOffset: CGFloat = self.sgLayoutSize.height  // At the end of the content
        let viewSize: CGSize = self.supplementaryViewSize(ofKind: SwiftGridElementKindFooter, at: indexPath)

        if self.stickyGridFooter {
            // At the bottom of the visible area, or of the content if that ends sooner.
            let visibleRect = self.unobscuredVisibleRect
            yOffset = min(visibleRect.height, self.sgLayoutSize.height) + visibleRect.minY
        }

        // FIXME: Seems to be off by a pixel at times
        yOffset -= self.supplementaryHeight(ofKind: SwiftGridElementKindFooter, at: indexPath)

        let horizontal = self.horizontalFrame(ofKind: SwiftGridElementKindFooter, inSection: 0, at: indexPath, width: viewSize.width)

        attributes.frame = CGRect(x: horizontal.x, y: yOffset, width: horizontal.width, height: viewSize.height)
        attributes.contentInsets = self.contentInsets(ofKind: SwiftGridElementKindFooter, inSection: 0, frame: attributes.frame)
        attributes.zIndex = Self.zIndex(in: .gridHeadersAndFooters, column: indexPath.item)

        return attributes
    }

    func layoutAttributesForSectionHeaderAtIndexPath(_ indexPath: IndexPath) -> UICollectionViewLayoutAttributes! {
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindSectionHeader, with: indexPath)
        var yOffset: CGFloat = 0.0
        let viewSize: CGSize = self.supplementaryViewSize(ofKind: SwiftGridElementKindSectionHeader, at: indexPath)

        // Add in header height
        let headerHeight = self.supplementaryHeight(ofKind: SwiftGridElementKindHeader, at: indexPath)
        yOffset += headerHeight

        for sectionIndex: Int in 0..<indexPath.section {
            let sectionPath = IndexPath(item: 0, section: sectionIndex)
            yOffset += self.heightOfSectionAtIndexPath(sectionPath)
        }

        let contentOffset = self.unobscuredVisibleRect.minY + self.pinnedGridHeaderHeight
        if (self.stickySectionHeaders && contentOffset > yOffset) {
            let sectionHeight = self.heightOfSectionAtIndexPath(indexPath)

            if (yOffset + sectionHeight - viewSize.height > contentOffset) {
                yOffset = contentOffset
            } else {
                yOffset += sectionHeight - viewSize.height
            }
        }

        let horizontal = self.horizontalFrame(ofKind: SwiftGridElementKindSectionHeader, inSection: indexPath.section, at: indexPath, width: viewSize.width)

        attributes.frame = CGRect(x: horizontal.x, y: yOffset, width: horizontal.width, height: viewSize.height)
        attributes.contentInsets = self.contentInsets(ofKind: SwiftGridElementKindSectionHeader, inSection: indexPath.section, frame: attributes.frame)
        attributes.zIndex = Self.zIndex(in: .sectionHeaders, column: indexPath.item)

        return attributes
    }

    func layoutAttributesForSectionFooterAtIndexPath(_ indexPath: IndexPath) -> UICollectionViewLayoutAttributes! {
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindSectionFooter, with: indexPath)
        var yOffset: CGFloat = 0.0
        let viewSize: CGSize = self.supplementaryViewSize(ofKind: SwiftGridElementKindSectionFooter, at: indexPath)

        // Add in header height
        yOffset += self.supplementaryHeight(ofKind: SwiftGridElementKindHeader, at: indexPath)

        for sectionIndex: Int in 0...indexPath.section {
            let sectionPath = IndexPath(item: 0, section: sectionIndex)
            yOffset += self.heightOfSectionAtIndexPath(sectionPath)
        }

        // Subtract footer height
        yOffset -= self.supplementaryHeight(ofKind: SwiftGridElementKindSectionFooter, at: indexPath)

        let horizontal = self.horizontalFrame(ofKind: SwiftGridElementKindSectionFooter, inSection: indexPath.section, at: indexPath, width: viewSize.width)

        attributes.frame = CGRect(x: horizontal.x, y: yOffset, width: horizontal.width, height: viewSize.height)
        attributes.contentInsets = self.contentInsets(ofKind: SwiftGridElementKindSectionFooter, inSection: indexPath.section, frame: attributes.frame)
        attributes.zIndex = Self.zIndex(in: .sectionFooters, column: indexPath.item)

        return attributes
    }

    // MARK: - Private Methods

    /// x and width of a view in a row of headers or footers: those of its
    /// column; when the row spans all columns, those of the whole content, so
    /// the view scrolls sideways with the rows; or, when the row spans the
    /// full width, those of the columns that are on screen. A full width view
    /// stays put while the grid scrolls sideways and covers just what the rows
    /// around it cover: the visible bounds, side insets included, clipped to
    /// the columns. Views inside a collection view see no safe area of their
    /// own, so `contentInsets(ofKind:inSection:frame:)` gives the part under
    /// each side inset, for its content view to keep clear of.
    func horizontalFrame(ofKind kind: String, inSection section: Int, at indexPath: IndexPath, width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        switch self.span(ofKind: kind, inSection: section) {
        case .perColumn:

            return (self.horizontalOffsetAtIndexPath(indexPath, atColumn: indexPath.item), self.zoomModifiedWidth(width))
        case .allColumns:

            return (0, self.sgLayoutSize.width)
        case .fullWidth:
            break
        }

        let bounds = self.collectionView!.bounds
        let minX = max(bounds.minX, 0)
        let maxX = min(bounds.maxX, self.sgLayoutSize.width)

        return (minX, max(maxX - minX, 0))
    }

    /// How far a full width view's content keeps in from its edges: the part of
    /// its frame under a side inset. Zero for every other view. Together they
    /// never exceed the frame's width, which narrows when the grid is scrolled
    /// past the end of its columns.
    func contentInsets(ofKind kind: String, inSection section: Int, frame: CGRect) -> UIEdgeInsets {
        guard self.span(ofKind: kind, inSection: section) == .fullWidth else {

            return .zero
        }

        let visibleRect = self.unobscuredVisibleRect
        let left = min(max(visibleRect.minX - frame.minX, 0), frame.width)
        let right = min(max(frame.maxX - visibleRect.maxX, 0), frame.width - left)

        return UIEdgeInsets(top: 0, left: left, bottom: 0, right: right)
    }

    /// The visible area, in content coordinates, less the collection view's
    /// adjusted content inset: what a navigation bar, a toolbar or the safe
    /// area leave clear. Pinned elements keep to it. With no inset it is the
    /// collection view's bounds.
    var unobscuredVisibleRect: CGRect {
        let collectionView = self.collectionView!

        return collectionView.bounds.inset(by: collectionView.adjustedContentInset)
    }

    func numberOfColumns() -> Int {

        return self.layoutDelegate.collectionView(self.collectionView!, numberOfColumnsForLayout: self)
    }

    func numberOfRowsInSection(_ sectionIndex: Int) -> Int {

        return self.layoutDelegate.collectionView(self.collectionView!, layout: self, numberOfRowsInSection: sectionIndex)
    }

    func columnWidth(_ column: Int) -> CGFloat {

        return self.layoutDelegate.collectionView(self.collectionView!, layout: self, widthOfColumnAtIndex: column)
    }

    /// x the left of the visible area should scroll to for the column to sit
    /// at `scrollPosition` in the width the frozen columns leave free.
    func horizontalOffset(for indexPath: IndexPath, atColumn column: Int, atScrollPosition scrollPosition: UICollectionView.ScrollPosition) -> CGFloat {
        // A frozen column is on screen wherever the grid is scrolled sideways,
        // so the offset stays where it is.
        guard column >= self.frozenColumnsCount else {

            return self.unobscuredVisibleRect.minX
        }

        let columnOffsets = self.columnOffsets
        let frozenWidth = columnOffsets[self.frozenColumnsCount] - columnOffsets[0]
        // With the column just right of the frozen ones, which cover the rest.
        let leading = columnOffsets[column] - frozenWidth
        let width = columnOffsets[column + 1] - columnOffsets[column]
        let slack = self.unobscuredVisibleRect.width - frozenWidth - width

        if scrollPosition.contains(.right) {

            return leading - slack
        } else if scrollPosition.contains(.centeredHorizontally) {

            return leading - slack / 2
        }

        return leading
    }

    func horizontalOffsetAtIndexPath(_ indexPath: IndexPath, atColumn column: Int) -> CGFloat {
        var offset: CGFloat = self.horizontalOffsetForColumnAtIndex(column)

        // Frozen Columns
        if (column < self.frozenColumnsCount) {
            let visibleMinX = self.unobscuredVisibleRect.minX

            if (visibleMinX > 0) {
                offset += visibleMinX
            }
        }

        return offset
    }

    /// Natural x of a column, ignoring frozen column pinning.
    func horizontalOffsetForColumnAtIndex(_ column: Int) -> CGFloat {
        let columnOffsets = self.columnOffsets

        return columnOffsets[min(max(column, 0), columnOffsets.count - 1)]
    }

    func verticalOffset(for indexPath: IndexPath, atScrollPosition scrollPosition: UICollectionView.ScrollPosition) -> CGFloat {
        let rowNumber: Int = indexPath.item / self.numberOfColumns()
        let sectionOffsets = self.sectionOffsets

        // Add in previous section heights, leaving room for a grid header that
        // stays pinned over the top of the visible area, and for the section
        // header when it is sticky; otherwise it scrolls off above the row
        let sectionHeaderHeight = self.supplementaryHeight(ofKind: SwiftGridElementKindSectionHeader, at: indexPath)
        var offset: CGFloat = sectionOffsets[indexPath.section] - self.pinnedGridHeaderHeight
        if !self.stickySectionHeaders {
            offset += sectionHeaderHeight
        }

        // Add in current section row heights, up to where the row is drawn: a
        // row moving in the section shifts the rows it passes.
        offset += self.displayedRowTop(rowNumber, inSection: indexPath.section)

        // Frozen Rows
        if self.frozenRowCounts[indexPath.section] > 0 {
            let sumRowNumber = min(rowNumber, self.frozenRowCounts[indexPath.section])
            // If the section has frozen rows, subtract from the offset to make sure the row is visible.
            offset -= self.rowHeightSumToRow(sumRowNumber, atIndexPath: indexPath)
        }

        let pinnedBelow = self.stickyGridFooter ? self.supplementaryHeight(ofKind: SwiftGridElementKindFooter, at: IndexPath(item: 0, section: 0)) : 0

        // A frozen row pinned on screen stays where it is. One whose section is
        // off screen is not pinned yet, so the grid goes to the section's top.
        // Half a point of slack keeps a row a rounding error off from counting
        // as hidden.
        guard rowNumber >= self.frozenRowCounts[indexPath.section] else {
            let visibleRect = self.unobscuredVisibleRect
            let rowTop = self.verticalOffsetAtIndexPath(indexPath)
            let rowBottom = rowTop + self.rowHeight(forRow: rowNumber, at: indexPath)
            let showing = rowTop >= visibleRect.minY - 0.5 && rowBottom <= visibleRect.maxY - pinnedBelow + 0.5

            return showing ? visibleRect.minY : offset
        }

        // The rest sit at `scrollPosition` in the height left between what is
        // pinned above and the footer. A row taller than that keeps the
        // alignment and runs past the other edge, as in UICollectionView.
        let rowY = sectionOffsets[indexPath.section] + sectionHeaderHeight + self.displayedRowTop(rowNumber, inSection: indexPath.section)
        let pinnedAbove = rowY - offset
        let slack = self.unobscuredVisibleRect.height - pinnedAbove - pinnedBelow - self.rowHeight(forRow: rowNumber, at: indexPath)

        if scrollPosition.contains(.bottom) {

            return offset - slack
        } else if scrollPosition.contains(.centeredVertically) {

            return offset - slack / 2
        }

        return offset
    }

    /// y of the grid header: pinned to the top of the visible area when sticky,
    /// otherwise at the top of the content.
    var gridHeaderOffset: CGFloat {

        return self.stickyGridHeader ? max(self.unobscuredVisibleRect.minY, 0) : 0
    }

    /// Height of the grid header pinned over the top of the visible area, under
    /// which sticky section headers and frozen rows pin. None when it scrolls away.
    var pinnedGridHeaderHeight: CGFloat {

        return self.stickyGridHeader ? self.supplementaryHeight(ofKind: SwiftGridElementKindHeader, at: IndexPath(item: 0, section: 0)) : 0
    }

    /// The height of the grid footer while it is pinned to the bottom, or zero.
    var pinnedGridFooterHeight: CGFloat {

        return self.stickyGridFooter ? self.supplementaryHeight(ofKind: SwiftGridElementKindFooter, at: IndexPath(item: 0, section: 0)) : 0
    }

    func verticalOffsetAtIndexPath(_ indexPath: IndexPath) -> CGFloat {
        let rowNumber: Int = indexPath.item / self.numberOfColumns()
        let sectionHeaderHeight = self.supplementaryHeight(ofKind: SwiftGridElementKindSectionHeader, at: indexPath)
        let rowOffset = self.displayedRowTop(rowNumber, inSection: indexPath.section)
        var offset: CGFloat = self.sectionOffsets[indexPath.section] + sectionHeaderHeight + rowOffset

        // Frozen Rows
        let frozenRowCount = min(self.frozenRowCounts[indexPath.section], self.numberOfRowsInSection(indexPath.section))

        if rowNumber < frozenRowCount {
            /// If sticky headers are disabled, don't offset for their height
            let sectionHeaderOffset = self.stickySectionHeaders ? sectionHeaderHeight : 0.0
            let contentOffset = self.unobscuredVisibleRect.minY + self.pinnedGridHeaderHeight + sectionHeaderOffset + rowOffset

            if (contentOffset > offset) {
                // Pinned rows stop where the block of frozen rows meets the
                // section footer, so they never leave their section.
                let sectionFooterHeight = self.supplementaryHeight(ofKind: SwiftGridElementKindSectionFooter, at: indexPath)
                let frozenRowsBelow = self.rowHeightSumToRow(frozenRowCount, atIndexPath: indexPath) - rowOffset
                let maxFrozenRowHeight = self.sectionOffsets[indexPath.section + 1] - sectionFooterHeight - frozenRowsBelow

                offset = min(contentOffset, maxFrozenRowHeight)
            }
        }

        return offset
    }

    /// The first position in a section whose bottom lies below `offset`,
    /// measured from the top of the section's first row. Positions are rows in
    /// the order they are drawn, which differs from the rows' own order only
    /// while one is being moved. Returns the row count when every row ends at
    /// or above `offset`.
    func firstRow(endingBelow offset: CGFloat, inSection section: Int) -> Int {
        let rowOffsets = self.displayedRowOffsets(inSection: section)

        if offset < 0 {

            return 0
        }

        return SwiftGridLayout.segmentIndex(containing: offset, in: rowOffsets) ?? (rowOffsets.count - 1)
    }

    /**
     The segment of a list of running totals containing a value.

     - Parameter value: The value to find.
     - Parameter offsets: Running totals in ascending order, starting with the
       start of the first segment and ending with the end of the last.
     - Returns: The index `i` for which `offsets[i] <= value < offsets[i + 1]`,
       skipping empty segments, or nil when the value lies outside them all.
     */
    static func segmentIndex(containing value: CGFloat, in offsets: [CGFloat]) -> Int? {
        guard offsets.count > 1, value >= offsets[0], value < offsets[offsets.count - 1] else {

            return nil
        }

        // Invariant: offsets[low] <= value < offsets[high].
        var low = 0
        var high = offsets.count - 1

        while high - low > 1 {
            let mid = (low + high) / 2

            if offsets[mid] <= value {
                low = mid
            } else {
                high = mid
            }
        }

        return low
    }

    func heightOfSectionAtIndexPath(_ indexPath: IndexPath) -> CGFloat {
        let sectionOffsets = self.sectionOffsets

        return sectionOffsets[indexPath.section + 1] - sectionOffsets[indexPath.section]
    }

    /// Total height of a section's rows before `maxRow`, which is clamped to the
    /// section's row count.
    func rowHeightSumToRow(_ maxRow: Int, atIndexPath indexPath: IndexPath) -> CGFloat {
        let rowOffsets = self.rowOffsets(inSection: indexPath.section)

        return rowOffsets[min(max(maxRow, 0), rowOffsets.count - 1)]
    }

    // MARK: - Row Moves

    /// A row being dragged to a new place in its section. It is drawn hidden at
    /// `destination`, and the rows between shift by one to make room. Rows are
    /// numbered as the data source numbers them; frozen rows never move.
    struct RowMove: Equatable {
        let section: Int
        let row: Int
        var destination: Int
    }

    /// The row being moved, if any. Setting it invalidates the layout, so the
    /// rows animate to their new places inside a batch update.
    var rowMove: RowMove? {
        didSet {
            guard rowMove != oldValue else {

                return
            }

            _displayedRowOffsets = nil
            self.invalidateLayout()
        }
    }

    /// The position a row is drawn at: its own, unless a row moving in its
    /// section has pushed it up or down by one, or it is that row.
    func displayedRow(_ row: Int, inSection section: Int) -> Int {
        guard let rowMove, rowMove.section == section else {

            return row
        }

        if row == rowMove.row {

            return rowMove.destination
        } else if rowMove.row < row && row <= rowMove.destination {

            return row - 1
        } else if rowMove.destination <= row && row < rowMove.row {

            return row + 1
        }

        return row
    }

    /// The row drawn at a position: the inverse of `displayedRow(_:inSection:)`.
    func row(displayedAt position: Int, inSection section: Int) -> Int {
        guard let rowMove, rowMove.section == section else {

            return position
        }

        if position == rowMove.destination {

            return rowMove.row
        } else if rowMove.row <= position && position < rowMove.destination {

            return position + 1
        } else if rowMove.destination < position && position <= rowMove.row {

            return position - 1
        }

        return position
    }

    fileprivate var _displayedRowOffsets: [CGFloat]?
    /// Like `rowOffsets(inSection:)`, indexed by the position a row is drawn
    /// at. The same array unless a row is moving in the section.
    func displayedRowOffsets(inSection section: Int) -> [CGFloat] {
        let natural = self.rowOffsets(inSection: section)

        guard let rowMove, rowMove.section == section else {

            return natural
        }

        if let cached = _displayedRowOffsets {

            return cached
        }

        var offsets: [CGFloat] = [0]
        offsets.reserveCapacity(natural.count)

        for position in 0..<(natural.count - 1) {
            let row = self.row(displayedAt: position, inSection: section)
            offsets.append(offsets[position] + natural[row + 1] - natural[row])
        }

        _displayedRowOffsets = offsets

        return offsets
    }

    /// The top of a row where it is drawn, from the top of its section's first
    /// row. Its natural place unless a row is moving in the section.
    func displayedRowTop(_ row: Int, inSection section: Int) -> CGFloat {
        let offsets = self.displayedRowOffsets(inSection: section)

        return offsets[min(max(self.displayedRow(row, inSection: section), 0), offsets.count - 1)]
    }

    /// The number of frozen rows a section shows: those pinned at its top.
    func frozenRowCount(inSection section: Int) -> Int {

        return min(self.frozenRowCounts[section], self.numberOfRowsInSection(section))
    }

    /// The top of a section's first row, before any pinning.
    func rowsTop(inSection section: Int) -> CGFloat {

        return self.sectionOffsets[section] + self.supplementaryHeight(ofKind: SwiftGridElementKindSectionHeader, at: IndexPath(item: 0, section: section))
    }

    /// The height of a row, at the current zoom.
    func heightOfRow(_ row: Int, inSection section: Int) -> CGFloat {
        let offsets = self.rowOffsets(inSection: section)

        return offsets[row + 1] - offsets[row]
    }

    // MARK: - Range Handles

    /// The width of the frozen columns, pinned at the left of the visible area.
    var frozenColumnsWidth: CGFloat {
        let offsets = self.columnOffsets

        return offsets[min(self.frozenColumnsCount, offsets.count - 1)]
    }

    /**
     The cell in a section drawn nearest a point: the cell drawn there if it is
     in the section, otherwise the one whose row and column are nearest it, so a
     point beyond the section's rows lands on its first or last row.

     - Parameter point: A point in the collection view's content coordinates.
     - Returns: The cell's collection view index path, or nil if the section
       has no cells.
     */
    func cellIndexPath(nearest point: CGPoint, inSection section: Int) -> IndexPath? {
        let rowCount = self.numberOfRowsInSection(section)
        let columnCount = self.numberOfColumns()

        guard rowCount > 0, columnCount > 0 else {

            return nil
        }

        if let attributes = self.topmostAttributes(at: point), attributes.representedElementCategory == .cell,
            attributes.indexPath.section == section
        {

            return attributes.indexPath
        }

        // The last row starting above the point, in the order rows are drawn.
        let offsets = self.displayedRowOffsets(inSection: section)
        let y = point.y - self.rowsTop(inSection: section)
        let position = min(max((offsets.lastIndex { $0 <= y } ?? 0), 0), rowCount - 1)
        let row = self.row(displayedAt: position, inSection: section)

        // The first column drawn under the point, frozen ones over the rest,
        // or else the nearest.
        var column = 0
        var distance = CGFloat.greatestFiniteMagnitude

        for candidate in 0..<columnCount {
            let frame = self.layoutAttributesForItem(at: IndexPath(item: row * columnCount + candidate, section: section))?.frame ?? .zero
            let candidateDistance = point.x < frame.minX ? frame.minX - point.x : max(point.x - frame.maxX, 0)

            if candidateDistance == 0 {
                column = candidate

                break
            } else if candidateDistance < distance {
                column = candidate
                distance = candidateDistance
            }
        }

        return IndexPath(item: row * columnCount + column, section: section)
    }

    /**
     The cell drawn nearest a point in any section: in the section whose rows,
     with its header and footer, reach the point, or the nearest section with
     cells, so a point over a section header lands on that section's first row.

     - Parameter point: A point in the collection view's content coordinates.
     - Returns: The cell's collection view index path, or nil if no section
       has cells.
     */
    func cellIndexPath(nearest point: CGPoint) -> IndexPath? {
        if let attributes = self.topmostAttributes(at: point), attributes.representedElementCategory == .cell {

            return attributes.indexPath
        }

        let sectionCount = self.collectionView!.numberOfSections
        let offsets = self.sectionOffsets
        let containing = min(max((0..<sectionCount).last { offsets[$0] <= point.y } ?? 0, 0), max(sectionCount - 1, 0))
        // The section reaching the point, or else the nearest with cells,
        // looking down first and then up.
        let candidates = [containing] + (containing + 1..<sectionCount) + (0..<containing).reversed()
        let section = candidates.first { self.numberOfRowsInSection($0) > 0 && self.numberOfColumns() > 0 }

        return section.flatMap { self.cellIndexPath(nearest: point, inSection: $0) }
    }

    /// The first and last cells of the grid in Swift Grid index paths, in
    /// column 0: the first row of the first section with cells, and the last
    /// row of the last.
    var firstAndLastRows: (first: IndexPath, last: IndexPath)? {
        let sectionCount = self.collectionView?.numberOfSections ?? 0

        guard self.numberOfColumns() > 0, let first = (0..<sectionCount).first(where: { self.numberOfRowsInSection($0) > 0 }),
            let last = (0..<sectionCount).last(where: { self.numberOfRowsInSection($0) > 0 })
        else {

            return nil
        }

        return (IndexPath(forSGRow: 0, atColumn: 0, inSection: first), IndexPath(forSGRow: self.numberOfRowsInSection(last) - 1, atColumn: 0, inSection: last))
    }

    /// Whether the selected range covers every cell in the columns: all their
    /// rows, in every section.
    func selectedRangeCoversColumns(_ columns: ClosedRange<Int>) -> Bool {
        guard let selectedRange, selectedRange.columns.lowerBound <= columns.lowerBound, selectedRange.columns.upperBound >= columns.upperBound,
            let rows = self.firstAndLastRows
        else {

            return false
        }

        let top = selectedRange.topLeft
        let bottom = selectedRange.bottomRight

        return (top.sgSection, top.sgRow) <= (rows.first.sgSection, rows.first.sgRow)
            && (bottom.sgSection, bottom.sgRow) >= (rows.last.sgSection, rows.last.sgRow)
    }

    /// The side of a range handle's square, centred on its corner: room for
    /// its dot and shadow.
    var rangeHandleSize: CGFloat {

        return max(24, self.selectedRangeStyle.handleDiameter + 12)
    }

    /// How far a handle's centre keeps inside the visible area, so the whole
    /// of its dot shows at the grid's edges.
    var rangeHandleInset: CGFloat {

        return self.selectedRangeStyle.handleDiameter / 2 + 2
    }

    /// Set while a handle checks what is drawn over its corner, which must not
    /// look for handles in turn.
    fileprivate var isFindingRangeHandles = false

    /// The handle at the range's top-left corner (item 0) or bottom-right
    /// corner (item 1). It shows, whole and above everything, while its corner
    /// cell's corner is in view; once something pinned covers that corner, or
    /// it scrolls away, the handle hides. At the edges of the visible area it
    /// is pulled in just far enough to show whole.
    func layoutAttributesForRangeHandle(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes {
        let attributes = SwiftGridLayoutAttributes(forSupplementaryViewOfKind: SwiftGridElementKindRangeHandle, with: indexPath)

        guard let selectedRange, (indexPath.item == 0 ? selectedRange.topLeft : selectedRange.bottomRight).sgSection == indexPath.section else {
            attributes.isHidden = true

            return attributes
        }

        let corner = indexPath.item == 0 ? selectedRange.topLeft : selectedRange.bottomRight
        let columnCount = self.numberOfColumns()
        let itemPath = IndexPath(item: corner.sgRow * columnCount + corner.sgColumn, section: corner.sgSection)
        let cellFrame = self.layoutAttributesForItem(at: itemPath)?.frame ?? .zero
        var center = indexPath.item == 0 ? cellFrame.origin : CGPoint(x: cellFrame.maxX, y: cellFrame.maxY)
        let size = self.rangeHandleSize

        // The corner shows if the cell is what is drawn just inside it.
        let inward = indexPath.item == 0 ? CGPoint(x: center.x + 1, y: center.y + 1) : CGPoint(x: center.x - 1, y: center.y - 1)
        let visibleRect = self.unobscuredVisibleRect
        self.isFindingRangeHandles = true
        let topmost = self.topmostAttributes(at: inward)
        self.isFindingRangeHandles = false
        let cornerShows = visibleRect.contains(inward) && topmost?.representedElementCategory == .cell && topmost?.indexPath == itemPath

        let inset = self.rangeHandleInset
        center.x = min(max(center.x, visibleRect.minX + inset), max(visibleRect.maxX - inset, visibleRect.minX + inset))
        center.y = min(max(center.y, visibleRect.minY + inset), max(visibleRect.maxY - inset, visibleRect.minY + inset))

        attributes.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        attributes.zIndex = Self.zIndex(in: .rangeHandles, column: 0)
        attributes.isHidden = !cornerShows
        attributes.selectedRangeStyle = selectedRangeStyle

        return attributes
    }

    // MARK: - Layering

    /// A cell's `zIndex`. Frozen columns sit in their own band, frozen rows
    /// over the rest of their column; other cells stay below every band, frozen
    /// rows over the rows that scroll under them.
    func cellZIndex(row: Int, column: Int, inSection section: Int) -> Int {
        let frozenRow = row < self.frozenRowCounts[section]

        if column < self.frozenColumnsCount {

            return Self.zIndex(in: .frozenColumnCells, column: 2 * column + (frozenRow ? 0 : 1))
        }

        return section + (frozenRow ? 1 : 0)
    }

    /// Bands of `zIndex`, top first. Whatever pins on top draws over what
    /// scrolls under it whichever columns the two are in: a pushed-up section
    /// header goes under the sticky grid header, and a full width view, which
    /// reports column 0, stays in its own band. Within a band, lower columns
    /// draw over higher ones, so frozen columns cover what scrolls under them.
    /// Cells outside frozen columns sit below every band, at their section's
    /// index. The selected range's handles go over everything.
    enum Layer: Int {
        case rangeHandles, gridHeadersAndFooters, sectionHeaders, sectionFooters, frozenColumnCells
    }

    /// Room for this many columns in a band.
    static let zIndexBandSize = 1 << 24

    static func zIndex(in layer: Layer, column: Int) -> Int {

        return Int.max - layer.rawValue * zIndexBandSize - min(max(column, 0), zIndexBandSize - 1)
    }

    // MARK: - Hit Testing

    /**
     The element drawn on top at a point, frozen rows, frozen columns and sticky
     headers and footers included.

     - Parameter point: A point in the collection view's content coordinates.
     - Returns: The attributes of the topmost cell or supplementary view whose
       frame contains the point, or nil if there is none.
     */
    func topmostAttributes(at point: CGPoint) -> UICollectionViewLayoutAttributes? {
        let probe = CGRect(x: point.x, y: point.y, width: 1, height: 1)

        return (self.layoutAttributesForElements(in: probe) ?? [])
            .filter { $0.frame.contains(point) && $0.representedElementKind != SwiftGridElementKindRangeHandle }
            .max { $0.zIndex < $1.zIndex }
    }

    /// Applies the zoom scale to a width, which only scales when the zoom axis
    /// includes the horizontal.
    func zoomModifiedWidth(_ value: CGFloat) -> CGFloat {
        guard self.zoomAxis.scalesHorizontally else {

            return value
        }

        return round(value * self.zoomScale)
    }

    /// Applies the zoom scale to a height, which only scales when the zoom axis
    /// includes the vertical.
    func zoomModifiedHeight(_ value: CGFloat) -> CGFloat {
        guard self.zoomAxis.scalesVertically else {

            return value
        }

        return round(value * self.zoomScale)
    }

    // MARK: - Zoom Modified Delegate Sizing

    // Every height the layout consumes is read through these, so the content
    // size, the cached offsets and the individual attributes all scale together.

    fileprivate func rowHeight(forRow row: Int, at indexPath: IndexPath) -> CGFloat {

        return self.zoomModifiedHeight(self.layoutDelegate.collectionView(self.collectionView!, layout: self, heightFor: row, at: indexPath))
    }

    fileprivate func supplementaryHeight(ofKind kind: String, at indexPath: IndexPath) -> CGFloat {

        return self.zoomModifiedHeight(
            self.layoutDelegate.collectionView(self.collectionView!, layout: self, heightForSupplementaryViewOfKind: kind, atIndexPath: indexPath))
    }

    fileprivate func itemSize(at indexPath: IndexPath) -> CGSize {
        let size = self.layoutDelegate.collectionView(self.collectionView!, layout: self, sizeForItemAtIndexPath: indexPath)

        return CGSize(width: size.width, height: self.zoomModifiedHeight(size.height))
    }

    fileprivate func supplementaryViewSize(ofKind kind: String, at indexPath: IndexPath) -> CGSize {
        let size = self.layoutDelegate.collectionView(self.collectionView!, layout: self, sizeForSupplementaryViewOfKind: kind, atIndexPath: indexPath)

        return CGSize(width: size.width, height: self.zoomModifiedHeight(size.height))
    }
}
