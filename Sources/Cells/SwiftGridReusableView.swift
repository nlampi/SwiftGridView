// SwiftGridReusableView.swift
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

// MARK: - SwiftGridReusableViewDelegate

/**
 The `SwiftGridReusableViewDelegate` is used for passing selection and highlighting events through to the data grid.
 */
@MainActor
public protocol SwiftGridReusableViewDelegate: AnyObject {
    /**
     Called when the reusable view is selected.

     - Parameter reusableView: The reusable view instance.
     - Parameter indexPath: The swift grid view index path of the passed reusable view.
     */
    func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didSelectViewAtIndexPath indexPath: IndexPath)

    /**
     Called when the reusable view is deselected.

     - Parameter reusableView: The reusable view instance.
     - Parameter indexPath: The swift grid view index path of the passed reusable view.
     */
    func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didDeselectViewAtIndexPath indexPath: IndexPath)

    /**
     Called when the reusable view is highlighted.

     - Parameter reusableView: The reusable view instance.
     - Parameter indexPath: The swift grid view index path of the passed reusable view.
     */
    func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didHighlightViewAtIndexPath indexPath: IndexPath)

    /**
     Called when the reusable view is unhighlighted.

     - Parameter reusableView: The reusable view instance.
     - Parameter indexPath: The swift grid view index path of the passed reusable view.
     */
    func swiftGridReusableView(_ reusableView: SwiftGridReusableView, didUnhighlightViewAtIndexPath indexPath: IndexPath)
}

/**
 `SwiftGridReusableView` is the primary reusable view used for headers and footers in the `SwiftGridView`
 */
open class SwiftGridReusableView: UICollectionReusableView {

    // MARK: - Properties

    internal weak var delegate: SwiftGridReusableViewDelegate?
    internal var elementKind: String = ""
    internal var indexPath: IndexPath = IndexPath.init()  // TODO: Is there a better way to handle this?
    /// The keys held when the last tap on the view ended, such as shift with a
    /// pointer.
    internal var sgLastModifierFlags: UIKeyModifierFlags = []

    /// Views become highlighted when the user touches them.
    open var highlighted: Bool = false {
        didSet {
            self.selectedBackgroundView?.isHidden = !highlighted
        }
    }

    // The selected state is toggled when the user lifts up from a highlighted view.
    open var selected: Bool = false {
        didSet {
            self.selectedBackgroundView?.isHidden = !selected
        }
    }

    /// Add custom subviews to the reusable view's content view. For a full
    /// width header or footer reaching under a side inset, such as edge to edge
    /// on a phone in landscape, it is inset to keep clear of it; the background
    /// views still fill the whole view. Subviews added to the view itself, as
    /// a nib adds them, are not inset: use ``contentInsets`` to keep them clear.
    open var contentView: UIView = UIView()

    /// How far the content keeps in from each side: for a full width header
    /// or footer, the part of the view under a side inset, such as the Dynamic
    /// Island on a phone in landscape. Zero for every other view, all columns
    /// ones included, which scroll under a side inset as the cells do.
    ///
    /// ``contentView`` is inset by this automatically. A view that lays out
    /// subviews of its own, such as one built in a nib, can read it in an
    /// override of `apply(_:)`, after calling super, and keep its content clear.
    public private(set) var contentInsets: UIEdgeInsets = .zero

    /// For a grid header or grouped header in ``SwiftGridSelectionMode/range``
    /// mode, whether the selected range covers every cell in its columns, in
    /// every section. VoiceOver then reads it as selected. The grid doesn't
    /// change how it looks: read this in an override of `apply(_:)`, after
    /// calling super, to style it. False for every other view.
    public private(set) var isInSelectedRange: Bool = false

    fileprivate var contentViewLeading: NSLayoutConstraint?
    fileprivate var contentViewTrailing: NSLayoutConstraint?

    /// The background view is a subview behind all other views.
    @IBOutlet open var backgroundView: UIView? {
        willSet {
            self.backgroundView?.removeFromSuperview()
            self.backgroundView = nil
        }
        didSet {
            self.backgroundView!.translatesAutoresizingMaskIntoConstraints = false

            if (self.selectedBackgroundView != nil) {  // TODO: Simplify this logic?
                self.insertSubview(self.backgroundView!, belowSubview: self.selectedBackgroundView!)
            } else {
                self.insertSubview(self.backgroundView!, belowSubview: self.contentView)
                self.sendSubviewToBack(self.backgroundView!)
            }

            let views = ["bV": self.backgroundView!]
            self.addConstraints(
                NSLayoutConstraint.constraints(
                    withVisualFormat: "H:|[bV]|",
                    options: NSLayoutConstraint.FormatOptions.directionLeftToRight, metrics: nil, views: views))
            self.addConstraints(
                NSLayoutConstraint.constraints(
                    withVisualFormat: "V:|[bV]|",
                    options: NSLayoutConstraint.FormatOptions.directionLeftToRight, metrics: nil, views: views))
        }
    }

    /// The selectedBackgroundView will be placed above the background view and displayed on view selection.
    @IBOutlet open var selectedBackgroundView: UIView? {
        willSet {
            self.selectedBackgroundView?.removeFromSuperview()
            self.selectedBackgroundView = nil
        }
        didSet {
            self.selectedBackgroundView!.isHidden = true

            self.selectedBackgroundView!.translatesAutoresizingMaskIntoConstraints = false
            self.insertSubview(self.selectedBackgroundView!, belowSubview: self.contentView)
            self.sendSubviewToBack(self.selectedBackgroundView!)

            if self.backgroundView != nil {
                self.sendSubviewToBack(self.backgroundView!)
            }

            let views = ["sbV": self.selectedBackgroundView!]
            self.addConstraints(
                NSLayoutConstraint.constraints(
                    withVisualFormat: "H:|[sbV]|",
                    options: NSLayoutConstraint.FormatOptions.directionLeftToRight, metrics: nil, views: views))
            self.addConstraints(
                NSLayoutConstraint.constraints(
                    withVisualFormat: "V:|[sbV]|",
                    options: NSLayoutConstraint.FormatOptions.directionLeftToRight, metrics: nil, views: views))
        }
    }

    // MARK: - Init

    required public init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)

        self.setupDefaults()
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)

        self.setupDefaults()
    }

    fileprivate func setupDefaults() {
        self.backgroundColor = UIColor.clear

        self.contentView.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(self.contentView)

        let views = ["cV": self.contentView]
        let leading = self.contentView.leftAnchor.constraint(equalTo: self.leftAnchor)
        let trailing = self.rightAnchor.constraint(equalTo: self.contentView.rightAnchor)
        NSLayoutConstraint.activate([leading, trailing])
        self.contentViewLeading = leading
        self.contentViewTrailing = trailing
        self.addConstraints(
            NSLayoutConstraint.constraints(
                withVisualFormat: "V:|[cV]|",
                options: NSLayoutConstraint.FormatOptions.directionLeftToRight, metrics: nil, views: views))
    }

    // MARK: - Public Methods

    /**
     Returns the reuse identifier string to be used for the cell. Override to provide a custom identifier.

     - Returns: String identifier for the cell.
     */
    open class func reuseIdentifier() -> String {

        return "SwiftGridReusableViewReuseId"
    }

    // MARK: - Gesture Recognizer

    override open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.toggleHighlighted(true)
    }

    override open func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.toggleHighlighted(false)
    }

    override open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.sgLastModifierFlags = event?.modifierFlags ?? []
        self.toggleHighlighted(false)
        self.toggleSelected(!self.selected)
    }

    fileprivate func toggleHighlighted(_ highlighted: Bool) {
        self.highlighted = highlighted

        if (highlighted) {
            self.delegate?.swiftGridReusableView(self, didHighlightViewAtIndexPath: self.indexPath)
        } else {
            self.delegate?.swiftGridReusableView(self, didUnhighlightViewAtIndexPath: self.indexPath)
        }
    }

    fileprivate func toggleSelected(_ selected: Bool) {
        self.selected = selected

        if (selected) {
            self.delegate?.swiftGridReusableView(self, didSelectViewAtIndexPath: self.indexPath)
        } else {
            self.delegate?.swiftGridReusableView(self, didDeselectViewAtIndexPath: self.indexPath)
        }
    }

    // MARK: - Cell Reuse

    /// Sets ``contentInsets`` from the layout and insets the content view by
    /// it. Subclasses that override it must call super.
    open override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)

        let gridAttributes = layoutAttributes as? SwiftGridLayoutAttributes
        let insets = gridAttributes?.contentInsets ?? .zero
        self.contentInsets = insets
        self.isInSelectedRange = gridAttributes?.isInSelectedRange ?? false

        if self.contentViewLeading?.constant != insets.left || self.contentViewTrailing?.constant != insets.right {
            self.contentViewLeading?.constant = insets.left
            self.contentViewTrailing?.constant = insets.right
        }
    }

    /// Called before instance is returned from the reuse queue.
    /// Subclasses must call super.
    open override func prepareForReuse() {
        super.prepareForReuse()

        self.selectedBackgroundView?.isHidden = true
        self.indexPath = IndexPath.init()
        self.selected = false
        self.highlighted = false
    }

    // MARK: - VoiceOver in Range Mode

    /// What the view was told about being an accessibility element, if anything.
    private var assignedIsAccessibilityElement: Bool?

    /// Whether the view reads as one element because it is a grid header in a
    /// grid in range mode, rather than because it was told to.
    private var readsAsOneForRanges: Bool {
        guard assignedIsAccessibilityElement == nil,
            self.elementKind == SwiftGridElementKindHeader || self.elementKind == SwiftGridElementKindGroupedHeader
        else {

            return false
        }

        return sgEnclosingGridView?.selectionMode == .range
    }

    /// In ``SwiftGridSelectionMode/range`` mode a grid header reads as one
    /// element, as cells do, so VoiceOver can say when its columns are
    /// selected; its label joins what its contents would read. Set this to
    /// keep the contents separate, or to make the view one element in any mode.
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

    open override var accessibilityTraits: UIAccessibilityTraits {
        get {

            return isInSelectedRange ? super.accessibilityTraits.union(.selected) : super.accessibilityTraits
        }
        set {
            super.accessibilityTraits = newValue
        }
    }
}
