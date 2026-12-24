// SwiftGridLayoutAttributes.swift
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

/// Layout attributes that also say how far a view's content should keep in
/// from its edges, for a full width header or footer that reaches under a side
/// inset (edge to edge on a phone in landscape). Views inside a collection
/// view see no safe area of their own, since the collection view takes the
/// inset into its content inset, so the layout passes it along here. For a
/// cell, they also give its share of the selected range.
final class SwiftGridLayoutAttributes: UICollectionViewLayoutAttributes {

    /// Left and right insets for the view's content view. Zero except for a
    /// full width view lying partly under a side inset. Not isolated, so the
    /// inherited, nonisolated `isEqual(_:)` can compare it; like the rest of a
    /// layout attributes object, it is only set before the object is handed on.
    nonisolated(unsafe) var contentInsets: UIEdgeInsets = .zero

    /// For a cell in the selected range, the edges that lie on the range's
    /// border; nil for any other cell or view.
    nonisolated(unsafe) var selectedRangeEdges: UIRectEdge?

    /// How the selected range and its handles are drawn, for a cell in the
    /// range or a handle.
    nonisolated(unsafe) var selectedRangeStyle: SwiftGridSelectionStyle?

    /// For a grid header or grouped header, whether the selected range covers
    /// every cell in its columns.
    nonisolated(unsafe) var isInSelectedRange = false

    override func copy(with zone: NSZone? = nil) -> Any {
        let copy = super.copy(with: zone)

        (copy as? SwiftGridLayoutAttributes)?.contentInsets = self.contentInsets
        (copy as? SwiftGridLayoutAttributes)?.selectedRangeEdges = self.selectedRangeEdges
        (copy as? SwiftGridLayoutAttributes)?.selectedRangeStyle = self.selectedRangeStyle
        (copy as? SwiftGridLayoutAttributes)?.isInSelectedRange = self.isInSelectedRange

        return copy
    }

    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? SwiftGridLayoutAttributes, other.contentInsets == self.contentInsets,
            other.selectedRangeEdges == self.selectedRangeEdges, other.selectedRangeStyle == self.selectedRangeStyle,
            other.isInSelectedRange == self.isInSelectedRange
        else {

            return false
        }

        return super.isEqual(object)
    }
}
