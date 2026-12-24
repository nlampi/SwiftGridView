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

    // MARK: VoiceOver in Range Mode

    /// What the cell was told about being an accessibility element, if anything.
    private var assignedIsAccessibilityElement: Bool?

    /// The grid the cell is in, if any.
    private var gridView: SwiftGridView? {

        return sgEnclosingGridView
    }

    /// Whether the cell reads as one element because the grid is in range
    /// mode, rather than because it was told to.
    private var readsAsOneForRanges: Bool {

        return assignedIsAccessibilityElement == nil && gridView?.selectionMode == .range
    }

    /// In ``SwiftGridSelectionMode/range`` mode a cell reads as one element, so
    /// VoiceOver can say it is selected and offer the actions that stretch the
    /// range. Its label joins what its contents would read. Set this to keep the
    /// contents separate, or to make the cell one element in any mode.
    open override var isAccessibilityElement: Bool {
        get {

            return assignedIsAccessibilityElement ?? readsAsOneForRanges
        }
        set {
            assignedIsAccessibilityElement = newValue
            super.isAccessibilityElement = newValue
        }
    }

    open override var accessibilityLabel: String? {
        get {
            if let label = super.accessibilityLabel {

                return label
            }

            guard readsAsOneForRanges else {

                return nil
            }

            let parts = sgContentAccessibilityText()

            return parts.isEmpty ? nil : parts.joined(separator: ", ")
        }
        set {
            super.accessibilityLabel = newValue
        }
    }

    open override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            let own = super.accessibilityCustomActions ?? []

            guard isAccessibilityElement, let gridView else {

                return super.accessibilityCustomActions
            }

            let actions = own + gridView.rangeAccessibilityActions(for: self)

            return actions.isEmpty ? nil : actions
        }
        set {
            super.accessibilityCustomActions = newValue
        }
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
extension UIView {
    /// The labels and values of the elements in the view, in order, as
    /// VoiceOver would read them one by one.
    func sgContentAccessibilityText() -> [String] {

        return subviews.flatMap { subview -> [String] in
            guard !subview.isHidden, subview.alpha > 0 else {

                return []
            }

            guard subview.isAccessibilityElement else {

                return subview.sgContentAccessibilityText()
            }

            return [subview.accessibilityLabel, subview.accessibilityValue].compactMap { $0 }.filter { !$0.isEmpty }
        }
    }

    /// The grid the view is in, if any.
    var sgEnclosingGridView: SwiftGridView? {

        return sequence(first: superview, next: { $0?.superview }).lazy.compactMap { $0 as? SwiftGridView }.first
    }
}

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
