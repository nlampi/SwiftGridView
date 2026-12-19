// SwiftGridCell.swift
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
 `SwiftGridCell` is the base cell type used by the `SwiftGridView` class. This class inherits from `UICollectionViewCell`.

 In ``SwiftGridSelectionMode/range`` mode the cell draws its share of the selected range above its content: a tint in
 the grid's `tintColor`, and a border on the edges that lie on the range's border. A subclass that overrides
 `apply(_:)` must call `super` for it to show. ``SwiftGridView/selectedRangeStyle`` sets its colors and border.
 */
open class SwiftGridCell: UICollectionViewCell {
    public override init(frame: CGRect) {
        super.init(frame: frame)

        self.backgroundColor = UIColor.clear
    }

    public required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)

        self.backgroundColor = UIColor.clear
    }

    /// Whether the cell is in the grid's selected range.
    public private(set) var isInSelectedRange: Bool = false

    /// Draws the selected range over the content, out of the way of touches.
    /// Made once the cell is first in a range.
    private(set) var rangeView: SwiftGridRangeView?

    open override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)

        let gridAttributes = layoutAttributes as? SwiftGridLayoutAttributes

        guard let edges = gridAttributes?.selectedRangeEdges else {
            isInSelectedRange = false
            rangeView?.isHidden = true

            return
        }

        let view =
            rangeView
            ?? {
                let view = SwiftGridRangeView(frame: bounds)
                view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                addSubview(view)
                rangeView = view

                return view
            }()

        isInSelectedRange = true
        view.style = gridAttributes?.selectedRangeStyle ?? SwiftGridSelectionStyle()
        view.edges = edges
        view.isHidden = false
        bringSubviewToFront(view)
    }

    open override var accessibilityTraits: UIAccessibilityTraits {
        get {

            return isInSelectedRange ? super.accessibilityTraits.union(.selected) : super.accessibilityTraits
        }
        set {
            super.accessibilityTraits = newValue
        }
    }

    /**
     Returns the reuse identifier string to be used for the cell. Override to provide a custom identifier.

     - Returns: String identifier for the cell.
    */
    open class func reuseIdentifier() -> String {

        return "SwiftGridCellReuseId"
    }
}

/// A cell's share of the selected range: a tint, and a border on the edges
/// that lie on the range's border.
final class SwiftGridRangeView: UIView {
    var style = SwiftGridSelectionStyle() {
        didSet {
            guard style != oldValue else {

                return
            }

            applyColors()
            setNeedsLayout()
        }
    }

    var edges: UIRectEdge = [] {
        didSet {
            guard edges != oldValue else {

                return
            }

            setNeedsLayout()
        }
    }

    /// Top, left, bottom and right, in the order of `edgeOrder`.
    private let borders: [UIView] = (0..<4).map { _ in UIView() }
    private static let edgeOrder: [UIRectEdge] = [.top, .left, .bottom, .right]

    override init(frame: CGRect) {
        super.init(frame: frame)

        isUserInteractionEnabled = false
        borders.forEach(addSubview)
        applyColors()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()

        applyColors()
    }

    private func applyColors() {
        backgroundColor = style.fillColor ?? tintColor.withAlphaComponent(0.12)
        borders.forEach { $0.backgroundColor = style.borderColor ?? tintColor }
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let width = style.borderWidth
        let frames = [
            CGRect(x: 0, y: 0, width: bounds.width, height: width),
            CGRect(x: 0, y: 0, width: width, height: bounds.height),
            CGRect(x: 0, y: bounds.height - width, width: bounds.width, height: width),
            CGRect(x: bounds.width - width, y: 0, width: width, height: bounds.height),
        ]

        for (index, border) in borders.enumerated() {
            border.frame = frames[index]
            border.isHidden = width <= 0 || !edges.contains(Self.edgeOrder[index])
        }
    }
}
