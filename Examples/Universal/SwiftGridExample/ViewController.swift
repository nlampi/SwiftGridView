// ViewController.swift
// Copyright (c) 2016 Nathan Lampi (http://nathanlampi.com/)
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

import SwiftGridView
import UIKit

class ViewController: UIViewController, SwiftGridViewDataSource, SwiftGridViewDelegate {

    @IBOutlet weak var dataGridContainerView: UIView!
    @IBOutlet weak var dataGridView: SwiftGridView!
    /// Data Grid IBOutlet

    var sectionCount: Int = 5
    var frozenColumns: Int = 1
    var reloadOverride: Bool = false
    var columnCount: Int = 10
    var rowCountIncrease: Int = 15
    let columnGroupings: [[Int]] = [[2, 4], [6, 9]]
    /// Columns are grouped by start and end column index.

    /// Base point size the cell and header text is drawn at before zooming.
    let baseFontSize: CGFloat = 17.0
    /// Current zoom scale, mirrored from the grid so newly dequeued cells can be
    /// drawn at the right size. The grid scales its own geometry but leaves cell
    /// content alone, so the font scaling below is the host's job.
    var zoomScale: CGFloat = 1.0

    private var zoomLabel: UILabel!
    private var axisControl: UISegmentedControl!
    private var pinningControl: UISegmentedControl!
    private var holdControl: UISegmentedControl!
    private var selectControl: UISegmentedControl!
    /// Offers actions on a range once the user has selected it, on iOS 16 and
    /// later.
    private var rangeEditMenu: UIInteraction?

    /// The rows of each section in the order shown, by their original number,
    /// once a row has been moved; a section absent here is in order.
    private var rowOrders: [Int: [Int]] = [:]

    /// The original number of the row shown at a position, which its label
    /// and colour follow as it moves.
    private func originalRow(_ row: Int, inSection section: Int) -> Int {

        return self.rowOrders[section]?[row] ?? row
    }

    /// A cell's text, numbering its row as it was before any rows were moved,
    /// so labels and copies agree.
    private func cellText(at indexPath: IndexPath) -> String {
        let row = self.originalRow(indexPath.sgRow, inSection: indexPath.sgSection)

        return "(\(indexPath.sgSection), \(indexPath.sgColumn), \(row))"
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        // Do any additional setup after loading the view, typically from a nib.
        // The datasource and delegate are wired in code: SwiftGridView's pure-Swift
        // protocols cannot be connected as Interface Builder outlets.
        self.dataGridView.dataSource = self

        if #available(iOS 16.0, *) {
            let editMenu = UIEditMenuInteraction(delegate: self)
            self.dataGridView.addInteraction(editMenu)
            self.rangeEditMenu = editMenu
        }
        self.dataGridView.delegate = self

        self.dataGridView.allowsSelection = true
        self.dataGridView.allowsMultipleSelection = true
        self.dataGridView.rowSelectionEnabled = true
        // In range mode, a tap on the frozen first column selects the whole
        // row, as a column header selects its column.
        self.dataGridView.selectsRowsFromFrozenColumns = true
        self.dataGridView.isDirectionalLockEnabled = false
        self.dataGridView.bounces = true
        self.dataGridView.stickySectionHeaders = true
        self.dataGridView.showsHorizontalScrollIndicator = true
        self.dataGridView.showsVerticalScrollIndicator = true
        self.dataGridView.alwaysBounceHorizontal = false
        self.dataGridView.alwaysBounceVertical = false

        // Pinch to zoom. Two finger tap resets the zoom to 1.0.
        self.dataGridView.pinchExpandEnabled = true
        self.dataGridView.zoomAxis = .both
        self.dataGridView.minimumZoomScale = 0.75
        self.dataGridView.maximumZoomScale = 2.0
        self.dataGridView.zoomSpeed = 0.5
        // Snap to quarter steps. Comment out for a continuous zoom.
        self.dataGridView.zoomStops = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

        // Register Basic Cell types
        self.dataGridView.register(BasicTextCell.self, forCellWithReuseIdentifier: BasicTextCell.reuseIdentifier())
        self.dataGridView.register(UINib(nibName: "BasicNibCell", bundle: nil), forCellWithReuseIdentifier: BasicNibCell.reuseIdentifier())

        // Register Basic View for Header supplementary views
        self.dataGridView.register(
            BasicTextReusableView.self, forSupplementaryViewOfKind: SwiftGridElementKindHeader, withReuseIdentifier: BasicTextReusableView.reuseIdentifier())
        self.dataGridView.register(
            BasicTextReusableView.self, forSupplementaryViewOfKind: SwiftGridElementKindGroupedHeader,
            withReuseIdentifier: BasicTextReusableView.reuseIdentifier())

        // Register Section header Views
        self.dataGridView.register(
            BasicTextReusableView.self, forSupplementaryViewOfKind: SwiftGridElementKindSectionHeader,
            withReuseIdentifier: BasicTextReusableView.reuseIdentifier())
        self.dataGridView.register(
            UINib(nibName: "BasicNibReusableView", bundle: nil), forSupplementaryViewOfKind: SwiftGridElementKindSectionHeader,
            withReuseIdentifier: BasicNibReusableView.reuseIdentifier())

        // Register Footer views
        self.dataGridView.register(
            BasicTextReusableView.self, forSupplementaryViewOfKind: SwiftGridElementKindSectionFooter,
            withReuseIdentifier: BasicTextReusableView.reuseIdentifier())
        self.dataGridView.register(
            BasicTextReusableView.self, forSupplementaryViewOfKind: SwiftGridElementKindFooter, withReuseIdentifier: BasicTextReusableView.reuseIdentifier())

        self.setupZoomControls()
    }

    // MARK: - Zoom Controls

    /// Overlays a zoom readout and an axis picker on top of the grid, so the
    /// zoom behavior can be exercised on device without a rebuild.
    private func setupZoomControls() {
        self.zoomLabel = UILabel()
        self.zoomLabel.translatesAutoresizingMaskIntoConstraints = false
        self.zoomLabel.textAlignment = .center
        self.zoomLabel.textColor = UIColor.white
        self.zoomLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .medium)
        self.zoomLabel.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        self.zoomLabel.layer.cornerRadius = 18
        self.zoomLabel.layer.masksToBounds = true
        self.zoomLabel.isHidden = true
        self.view.addSubview(self.zoomLabel)

        self.axisControl = UISegmentedControl(items: ["Horizontal", "Vertical", "Both"])
        self.axisControl.translatesAutoresizingMaskIntoConstraints = false
        self.axisControl.selectedSegmentIndex = 2
        self.axisControl.backgroundColor = UIColor.systemBackground
        self.axisControl.addTarget(self, action: #selector(didChangeZoomAxis(_:)), for: .valueChanged)

        // Names the picker, which is otherwise an unlabelled control floating
        // over the grid.
        let axisCaption = UILabel()
        axisCaption.translatesAutoresizingMaskIntoConstraints = false
        axisCaption.text = "Pinch to zoom \u{2014} axis"
        axisCaption.textAlignment = .center
        axisCaption.font = UIFont.preferredFont(forTextStyle: .caption1)
        axisCaption.textColor = UIColor.secondaryLabel

        // What stays pinned while scrolling vertically: the grid header, the
        // grid footer, both (the default) or neither.
        self.pinningControl = UISegmentedControl(items: ["Both", "Header", "Footer", "Neither"])
        self.pinningControl.translatesAutoresizingMaskIntoConstraints = false
        self.pinningControl.selectedSegmentIndex = 0
        self.pinningControl.backgroundColor = UIColor.systemBackground
        self.pinningControl.addTarget(self, action: #selector(didChangePinning(_:)), for: .valueChanged)

        let pinningCaption = UILabel()
        pinningCaption.translatesAutoresizingMaskIntoConstraints = false
        pinningCaption.text = "Pinned while scrolling"
        pinningCaption.textAlignment = .center
        pinningCaption.font = UIFont.preferredFont(forTextStyle: .caption1)
        pinningCaption.textColor = UIColor.secondaryLabel

        // What touch and hold does: show a context menu, or lift the row to
        // move it.
        self.holdControl = UISegmentedControl(items: ["Menus", "Move rows"])
        self.holdControl.translatesAutoresizingMaskIntoConstraints = false
        self.holdControl.selectedSegmentIndex = 0
        self.holdControl.backgroundColor = UIColor.systemBackground
        self.holdControl.addTarget(self, action: #selector(didChangeHold(_:)), for: .valueChanged)

        let holdCaption = UILabel()
        holdCaption.translatesAutoresizingMaskIntoConstraints = false
        holdCaption.text = "Touch and hold"
        holdCaption.textAlignment = .center
        holdCaption.font = UIFont.preferredFont(forTextStyle: .caption1)
        holdCaption.textColor = UIColor.secondaryLabel

        // How a tap selects: cells one by one, or a range stretched by its
        // handles.
        self.selectControl = UISegmentedControl(items: ["Cells", "Range"])
        self.selectControl.translatesAutoresizingMaskIntoConstraints = false
        self.selectControl.selectedSegmentIndex = 0
        self.selectControl.backgroundColor = UIColor.systemBackground
        self.selectControl.addTarget(self, action: #selector(didChangeSelect(_:)), for: .valueChanged)

        let selectCaption = UILabel()
        selectCaption.translatesAutoresizingMaskIntoConstraints = false
        selectCaption.text = "Select"
        selectCaption.textAlignment = .center
        selectCaption.font = UIFont.preferredFont(forTextStyle: .caption1)
        selectCaption.textColor = UIColor.secondaryLabel

        let axisStack = UIStackView(arrangedSubviews: [
            axisCaption, self.axisControl, pinningCaption, self.pinningControl, holdCaption, self.holdControl, selectCaption,
            self.selectControl,
        ])
        axisStack.translatesAutoresizingMaskIntoConstraints = false
        axisStack.axis = .vertical
        axisStack.spacing = 6

        // A backing panel keeps the caption legible wherever it lands over the
        // grid, and makes the pair read as one overlaid control.
        let axisPanel = UIView()
        axisPanel.translatesAutoresizingMaskIntoConstraints = false
        axisPanel.backgroundColor = UIColor.secondarySystemBackground
        axisPanel.layer.cornerRadius = 12
        axisPanel.layer.masksToBounds = true
        axisPanel.addSubview(axisStack)
        self.view.addSubview(axisPanel)

        NSLayoutConstraint.activate([
            self.zoomLabel.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
            self.zoomLabel.centerYAnchor.constraint(equalTo: self.view.centerYAnchor),
            self.zoomLabel.widthAnchor.constraint(equalToConstant: 140),
            self.zoomLabel.heightAnchor.constraint(equalToConstant: 36),

            axisStack.topAnchor.constraint(equalTo: axisPanel.topAnchor, constant: 8),
            axisStack.bottomAnchor.constraint(equalTo: axisPanel.bottomAnchor, constant: -8),
            axisStack.leadingAnchor.constraint(equalTo: axisPanel.leadingAnchor, constant: 10),
            axisStack.trailingAnchor.constraint(equalTo: axisPanel.trailingAnchor, constant: -10),

            axisPanel.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
            // Leaves the picker itself where it already sits, clear of the
            // home indicator.
            axisPanel.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -36),
        ])
    }

    @objc private func didChangePinning(_ sender: UISegmentedControl) {
        let index = sender.selectedSegmentIndex

        self.dataGridView.stickyGridHeader = index == 0 || index == 1
        self.dataGridView.stickyGridFooter = index == 0 || index == 2
    }

    @objc private func didChangeHold(_ sender: UISegmentedControl) {
        self.dataGridView.isReorderingRows = sender.selectedSegmentIndex == 1
    }

    @objc private func didChangeSelect(_ sender: UISegmentedControl) {
        self.dataGridView.selectionMode = sender.selectedSegmentIndex == 1 ? .range : .cells
    }

    @objc private func didChangeZoomAxis(_ sender: UISegmentedControl) {
        switch sender.selectedSegmentIndex {
        case 0:
            self.dataGridView.zoomAxis = .horizontal
        case 1:
            self.dataGridView.zoomAxis = .vertical
        default:
            self.dataGridView.zoomAxis = .both
        }

        // The effective content scale depends on the axis as well as the zoom
        // scale. Changing the axis leaves zoomScale untouched, so no zoom
        // callback arrives and the fonts have to be refreshed here.
        self.applyZoomedFontToVisibleViews()
    }

    /// Font size for the current zoom. Only the vertical axis changes the row
    /// height, so text is scaled with the zoom only when rows grow with it.
    private var zoomedFont: UIFont {
        let scale = self.dataGridView.zoomAxis.scalesVertically ? self.zoomScale : 1.0

        return UIFont.systemFont(ofSize: self.baseFontSize * scale)
    }

    /// Applies the current zoom font to a cell or supplementary view. Newly
    /// dequeued views need this too, not just the ones already on screen.
    private func applyZoomedFont(to view: UIView) {
        (view as? ZoomScalableText)?.zoomableLabel?.font = self.zoomedFont
    }

    private func applyZoomedFontToVisibleViews() {
        for cell in self.dataGridView.visibleCells {
            self.applyZoomedFont(to: cell)
        }

        for kind in [
            SwiftGridElementKindHeader, SwiftGridElementKindFooter, SwiftGridElementKindGroupedHeader,
            SwiftGridElementKindSectionHeader, SwiftGridElementKindSectionFooter,
        ] {
            for view in self.dataGridView.collectionView.visibleSupplementaryViews(ofKind: kind) {
                self.applyZoomedFont(to: view)
            }
        }
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }

    // MARK: - Row Highlight

    /// Briefly tints a rect given in the grid's content coordinates.
    private func flash(_ rect: CGRect) {
        let overlay = UIView(frame: rect)
        overlay.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.4)
        overlay.isUserInteractionEnabled = false
        overlay.layer.zPosition = CGFloat(Int16.max)
        self.dataGridView.collectionView.addSubview(overlay)

        UIView.animate(
            withDuration: 0.6, delay: 0.3, options: [],
            animations: {
                overlay.alpha = 0
            },
            completion: { _ in
                overlay.removeFromSuperview()
            })
    }

    @IBAction func didTapChangeData(_ sender: AnyObject) {
        reloadOverride = false
        sectionCount = Int(arc4random_uniform(5)) + 3
        frozenColumns = Int(arc4random_uniform(4))
        columnCount = Int(arc4random_uniform(30)) + 1
        rowCountIncrease = Int(arc4random_uniform(50))
        rowOrders = [:]

        self.dataGridView.reloadData()
    }

    @IBAction func didTapScrollButton(_ sender: AnyObject) {
        let indexPath = IndexPath(forSGRow: 0, atColumn: 0, inSection: 3)

        self.dataGridView.scrollToCellAtIndexPath(indexPath, atScrollPosition: [.top, .left], animated: true)
    }

    @IBAction func didTapReloadCells(_ sender: AnyObject) {
        self.reloadOverride = true

        // Reload Cells
        let indexPaths = [
            IndexPath(forSGRow: 0, atColumn: 0, inSection: 0),
            IndexPath(forSGRow: 0, atColumn: 2, inSection: 0),
            IndexPath(forSGRow: 1, atColumn: 1, inSection: 0),
            IndexPath(forSGRow: 1, atColumn: 3, inSection: 0),
        ]

        self.dataGridView.reloadCellsAtIndexPaths(
            indexPaths, animated: true,
            completion: { completed in
                self.reloadOverride = false
            })

        //        // Reload Headers
        //        indexPaths = [
        //            NSIndexPath(forsgRow: 0, atColumn: 1, inSection: 0),
        //            NSIndexPath(forsgRow: 0, atColumn: 3, inSection: 0)
        //        ]
        //        self.dataGridView.reloadSupplementaryViewsOfKind(SwiftGridElementKindHeader, atIndexPaths: indexPaths)
        //
        //        // Reload Section Headers
        //        indexPaths = [
        //            NSIndexPath(forsgRow: 0, atColumn: 1, inSection: 0),
        //            NSIndexPath(forsgRow: 0, atColumn: 3, inSection: 0)
        //        ]
        //        self.dataGridView.reloadSupplementaryViewsOfKind(SwiftGridElementKindSectionHeader, atIndexPaths: indexPaths)
        //
        //        // Reload Section Footers
        //        indexPaths = [
        //            NSIndexPath(forsgRow: 0, atColumn: 0, inSection: 0),
        //            NSIndexPath(forsgRow: 0, atColumn: 2, inSection: 0)
        //        ]
        //        self.dataGridView.reloadSupplementaryViewsOfKind(SwiftGridElementKindSectionFooter, atIndexPaths: indexPaths)
        //
        //
        //        // Reload Footers
        //        indexPaths = [
        //            NSIndexPath(forsgRow: 0, atColumn: 1, inSection: 0),
        //            NSIndexPath(forsgRow: 0, atColumn: 3, inSection: 0)
        //        ]
        //        self.dataGridView.reloadSupplementaryViewsOfKind(SwiftGridElementKindFooter, atIndexPaths: indexPaths)
    }

    // MARK: - SwiftGridViewDataSource

    func numberOfSectionsInDataGridView(_ dataGridView: SwiftGridView) -> Int {

        return sectionCount
    }

    func numberOfColumnsInDataGridView(_ dataGridView: SwiftGridView) -> Int {

        return columnCount
    }

    func dataGridView(_ dataGridView: SwiftGridView, numberOfRowsInSection section: Int) -> Int {

        return section + rowCountIncrease
    }

    func dataGridView(_ dataGridView: SwiftGridView, numberOfFrozenRowsInSection section: Int) -> Int {

        if section < 1 {

            return 2
        }

        return 0
    }

    // Sections 1, 4, 7 and so on show one header across the visible width;
    // sections 2, 5, 8 and so on one across every column that scrolls
    // sideways with them; the rest one per column. The grid footer is a
    // single summary view.
    func dataGridView(_ dataGridView: SwiftGridView, spanOfHeaderInSection section: Int) -> SwiftGridSpan {
        switch section % 3 {
        case 1: return .fullWidth
        case 2: return .allColumns
        default: return .perColumn
        }
    }

    func spanOfGridFooterInDataGridView(_ dataGridView: SwiftGridView) -> SwiftGridSpan {

        return .fullWidth
    }

    // Cells
    func dataGridView(_ dataGridView: SwiftGridView, cellAtIndexPath indexPath: IndexPath) -> SwiftGridCell {
        let cell: SwiftGridCell
        let row = self.originalRow(indexPath.sgRow, inSection: indexPath.sgSection)

        if (indexPath.sgColumn > 0) {
            let textCell: BasicTextCell =
                dataGridView.dequeueReusableCellWithReuseIdentifier(BasicTextCell.reuseIdentifier(), forIndexPath: indexPath) as! BasicTextCell

            if (reloadOverride) {
                textCell.backgroundView?.backgroundColor = UIColor.cyan
            } else {
                let r: CGFloat = (147 + CGFloat(indexPath.sgSection) * 10) / 255
                let g: CGFloat = (173 + CGFloat(row) * 2) / 255
                let b: CGFloat = (207 + CGFloat(indexPath.sgColumn) * 2) / 255

                textCell.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
            }

            textCell.textLabel.text = self.cellText(at: indexPath)

            self.applyZoomedFont(to: textCell)
            cell = textCell
        } else {
            let nibCell: BasicNibCell =
                dataGridView.dequeueReusableCellWithReuseIdentifier(BasicNibCell.reuseIdentifier(), forIndexPath: indexPath) as! BasicNibCell

            if (reloadOverride) {
                nibCell.backgroundView?.backgroundColor = UIColor.cyan
            } else {
                let r: CGFloat = (147 + CGFloat(indexPath.sgSection) * 10) / 255
                let g: CGFloat = (173 + CGFloat(row) * 2) / 255
                let b: CGFloat = (207 + CGFloat(indexPath.sgColumn) * 2) / 255

                nibCell.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
            }

            nibCell.textLabel.text = self.cellText(at: indexPath)

            self.applyZoomedFont(to: nibCell)
            cell = nibCell
        }

        // VoiceOver doesn't list a context menu among an element's actions, so
        // the menu's Copy is offered as an action too. VoiceOver reads the cell
        // as one element in range mode and its label otherwise, so both get it.
        let copy = UIAccessibilityCustomAction(name: "Copy") { [weak self, weak dataGridView] _ in
            guard let self, let dataGridView else {

                return false
            }

            if let range = dataGridView.selectedRange, !range.isSingleCell, range.contains(indexPath) {
                UIPasteboard.general.string = self.text(of: range)
            } else {
                UIPasteboard.general.string = self.cellText(at: indexPath)
            }

            return true
        }
        let label = (cell as? BasicTextCell)?.textLabel ?? (cell as? BasicNibCell)?.textLabel

        cell.accessibilityCustomActions = [copy]
        label?.accessibilityCustomActions = [copy]

        return cell
    }

    // Moving rows, with "Move rows" picked under Touch and hold. Frozen rows
    // stay put whatever this says.
    func dataGridView(_ dataGridView: SwiftGridView, canMoveRowAt indexPath: IndexPath) -> Bool {

        return true
    }

    func dataGridView(_ dataGridView: SwiftGridView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        let section = sourceIndexPath.sgSection
        var order = self.rowOrders[section] ?? Array(0..<self.dataGridView(dataGridView, numberOfRowsInSection: section))
        let row = order.remove(at: sourceIndexPath.sgRow)
        order.insert(row, at: destinationIndexPath.sgRow)
        self.rowOrders[section] = order
    }

    // Header / Footer Views
    func dataGridView(_ dataGridView: SwiftGridView, gridHeaderViewForColumn column: Int) -> SwiftGridReusableView {
        let view =
            dataGridView.dequeueReusableSupplementaryViewOfKind(
                SwiftGridElementKindHeader, withReuseIdentifier: BasicTextReusableView.reuseIdentifier(), atColumn: column) as! BasicTextReusableView

        if (reloadOverride) {
            view.backgroundView?.backgroundColor = UIColor.cyan
        } else {
            let r: CGFloat = (159 + CGFloat(column) * 3) / 255
            let g: CGFloat = (159 + CGFloat(column) * 3) / 255
            let b: CGFloat = (160 + CGFloat(column) * 3) / 255

            view.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
        }

        view.textLabel.text = "HCol: (\(column))"
        self.applyZoomedFont(to: view)

        return view
    }

    func dataGridView(_ dataGridView: SwiftGridView, groupedHeaderViewFor columnGrouping: [Int], at index: Int) -> SwiftGridReusableView {
        let view =
            dataGridView.dequeueReusableSupplementaryViewOfKind(
                SwiftGridElementKindGroupedHeader, withReuseIdentifier: BasicTextReusableView.reuseIdentifier(), atColumn: index) as! BasicTextReusableView

        if (reloadOverride) {
            view.backgroundView?.backgroundColor = UIColor.cyan
        } else {
            let r: CGFloat = (159 + CGFloat(columnGrouping[0]) * 3) / 255
            let g: CGFloat = (159 + CGFloat(columnGrouping[0]) * 3) / 255
            let b: CGFloat = (160 + CGFloat(columnGrouping[0]) * 3) / 255

            view.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
        }

        view.textLabel.textAlignment = .center
        view.textLabel.text = "Grouping [\(columnGrouping[0]), \(columnGrouping[1])]"
        self.applyZoomedFont(to: view)

        return view;
    }

    func dataGridView(_ dataGridView: SwiftGridView, gridFooterViewForColumn column: Int) -> SwiftGridReusableView {
        let view =
            dataGridView.dequeueReusableSupplementaryViewOfKind(
                SwiftGridElementKindFooter, withReuseIdentifier: BasicTextReusableView.reuseIdentifier(), atColumn: column) as! BasicTextReusableView

        if (reloadOverride) {
            view.backgroundView?.backgroundColor = UIColor.cyan
        } else {
            let r: CGFloat = (104 + CGFloat(column) * 3) / 255
            let g: CGFloat = (153 + CGFloat(column) * 3) / 255
            let b: CGFloat = (71 + CGFloat(column) * 3) / 255

            view.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
        }

        view.textLabel.text = "Grid footer: one view, full width"
        self.applyZoomedFont(to: view)

        return view
    }

    // Section Header / Footer Views
    func dataGridView(_ dataGridView: SwiftGridView, sectionHeaderCellAtIndexPath indexPath: IndexPath) -> SwiftGridReusableView {
        let view: SwiftGridReusableView

        let span = self.dataGridView(dataGridView, spanOfHeaderInSection: indexPath.sgSection)

        if span != .perColumn {
            let textView: BasicTextReusableView =
                dataGridView.dequeueReusableSupplementaryViewOfKind(
                    SwiftGridElementKindSectionHeader, withReuseIdentifier: BasicTextReusableView.reuseIdentifier(), forIndexPath: indexPath)
                as! BasicTextReusableView

            textView.backgroundView?.backgroundColor = reloadOverride ? UIColor.cyan : UIColor(red: 71 / 255, green: 101 / 255, blue: 198 / 255, alpha: 1.0)
            textView.textLabel.text =
                span == .fullWidth
                ? "Section \(indexPath.sgSection): one header across the visible width"
                : "Section \(indexPath.sgSection): one header across every column, scrolling with them"

            self.applyZoomedFont(to: textView)
            view = textView
        } else if (indexPath.sgColumn > 0) {
            let textView: BasicTextReusableView =
                dataGridView.dequeueReusableSupplementaryViewOfKind(
                    SwiftGridElementKindSectionHeader, withReuseIdentifier: BasicTextReusableView.reuseIdentifier(), forIndexPath: indexPath)
                as! BasicTextReusableView

            if (reloadOverride) {
                textView.backgroundView?.backgroundColor = UIColor.cyan
            } else {
                let r: CGFloat = (71 + CGFloat(indexPath.sgSection) * 3) / 255
                let g: CGFloat = (101 + CGFloat(indexPath.sgRow) * 3) / 255
                let b: CGFloat = (198 + CGFloat(indexPath.sgColumn) * 3) / 255

                textView.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
            }

            textView.textLabel.text = "(\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))"

            self.applyZoomedFont(to: textView)
            view = textView
        } else {
            let nibView: BasicNibReusableView =
                dataGridView.dequeueReusableSupplementaryViewOfKind(
                    SwiftGridElementKindSectionHeader, withReuseIdentifier: BasicNibReusableView.reuseIdentifier(), forIndexPath: indexPath)
                as! BasicNibReusableView

            if (reloadOverride) {
                nibView.backgroundView?.backgroundColor = UIColor.cyan
            } else {
                let r: CGFloat = (71 + CGFloat(indexPath.sgSection) * 3) / 255
                let g: CGFloat = (101 + CGFloat(indexPath.sgRow) * 3) / 255
                let b: CGFloat = (198 + CGFloat(indexPath.sgColumn) * 3) / 255

                nibView.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
            }

            nibView.textLabel.text = "(\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))"

            self.applyZoomedFont(to: nibView)
            view = nibView
        }

        return view
    }

    func dataGridView(_ dataGridView: SwiftGridView, sectionFooterCellAtIndexPath indexPath: IndexPath) -> SwiftGridReusableView {
        let view =
            dataGridView.dequeueReusableSupplementaryViewOfKind(
                SwiftGridElementKindSectionFooter, withReuseIdentifier: BasicTextReusableView.reuseIdentifier(), forIndexPath: indexPath)
            as! BasicTextReusableView

        if (reloadOverride) {
            view.backgroundView?.backgroundColor = UIColor.cyan
        } else {
            let r: CGFloat = (196 + CGFloat(indexPath.sgSection) * 3) / 255
            let g: CGFloat = (102 + CGFloat(indexPath.sgRow) * 3) / 255
            let b: CGFloat = (137 + CGFloat(indexPath.sgColumn) * 3) / 255

            view.backgroundView?.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
        }

        view.textLabel.text = "(\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))"
        self.applyZoomedFont(to: view)

        return view
    }

    // Grouped Headers
    func columnGroupingsForDataGridView(_ dataGridView: SwiftGridView) -> [[Int]] {

        return self.columnGroupings
    }

    // Frozen Columns
    func numberOfFrozenColumnsInDataGridView(_ dataGridView: SwiftGridView) -> Int {

        return frozenColumns
    }

    // MARK: - SwiftGridViewDelegate

    func dataGridView(_ dataGridView: SwiftGridView, didSelectHeaderAtIndexPath indexPath: IndexPath) {

        NSLog("Selected header indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectHeaderAtIndexPath indexPath: IndexPath) {

        NSLog("Deselected header indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didSelectGroupedHeader columnGrouping: [Int], at index: Int) {
        NSLog("Selected grouped header [\(columnGrouping[0]), \(columnGrouping[1])]")
    }
    func dataGridView(_ dataGridView: SwiftGridView, didDeselectGroupedHeader columnGrouping: [Int], at index: Int) {
        NSLog("Deselected grouped header [\(columnGrouping[0]), \(columnGrouping[1])]")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didSelectFooterAtIndexPath indexPath: IndexPath) {

        NSLog("Selected footer indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didDeselectFooterAtIndexPath indexPath: IndexPath) {

        NSLog("Deselected footer indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didSelectCellAtIndexPath indexPath: IndexPath) {

        NSLog("Selected indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    // Range selection, with "Range" picked under Select: tap a cell, then drag
    // the handles at its corners.
    func dataGridView(_ dataGridView: SwiftGridView, didChangeSelectedRange range: SwiftGridSelectionRange?) {
        guard let range else {
            NSLog("Cleared the selected range")

            return
        }

        NSLog(
            "Selected range: from \(range.topLeft) to \(range.bottomRight), columns \(range.columns), \(dataGridView.numberOfCells(in: range)) cells")
    }

    // Once the user lets go of a range of several cells, offer to copy it in an
    // edit menu over the range, as spreadsheets do.
    func dataGridView(_ dataGridView: SwiftGridView, didFinishSelectingRange range: SwiftGridSelectionRange) {
        // VoiceOver users stretch a range a cell at a time, each step a finished
        // selection: a menu after every one would take their focus.
        guard #available(iOS 16.0, *), !UIAccessibility.isVoiceOverRunning, !range.isSingleCell,
            let editMenu = self.rangeEditMenu as? UIEditMenuInteraction,
            let rect = dataGridView.rectForSelectedRange()
        else {

            return
        }

        let anchor = dataGridView.convert(rect, from: dataGridView.collectionView)
        editMenu.presentEditMenu(with: UIEditMenuConfiguration(identifier: nil, sourcePoint: CGPoint(x: anchor.midX, y: anchor.minY)))
    }

    /// The range's cells as text, a line per row and a tab between columns,
    /// through every section it reaches.
    private func text(of range: SwiftGridSelectionRange) -> String {

        return range.sections.flatMap { section in
            (self.dataGridView.rows(of: range, inSection: section).map(Array.init) ?? []).map { row in
                range.columns.map { self.cellText(at: IndexPath(forSGRow: row, atColumn: $0, inSection: section)) }.joined(separator: "\t")
            }
        }.joined(separator: "\n")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didDeselectCellAtIndexPath indexPath: IndexPath) {

        NSLog("Deselected indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didSelectSectionHeaderAtIndexPath indexPath: IndexPath) {

        NSLog("Selected section header indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didDeselectSectionHeaderAtIndexPath indexPath: IndexPath) {

        NSLog("Deselected section header indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didSelectSectionFooterAtIndexPath indexPath: IndexPath) {

        NSLog("Selected section footer indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, didDeselectSectionFooterAtIndexPath indexPath: IndexPath) {

        NSLog("Deselected section footer indexPath: (\(indexPath.sgSection), \(indexPath.sgColumn), \(indexPath.sgRow))")
    }

    func dataGridView(_ dataGridView: SwiftGridView, heightOfRowAtIndexPath indexPath: IndexPath) -> CGFloat {

        return 55
    }

    func dataGridView(_ dataGridView: SwiftGridView, widthOfColumnAtIndex columnIndex: Int) -> CGFloat {

        return 150 + 25 * CGFloat(columnIndex)
    }

    func heightForGridHeaderInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat {

        return 75.0
    }

    func heightForGridFooterInDataGridView(_ dataGridView: SwiftGridView) -> CGFloat {

        return 55.0
    }

    func dataGridView(_ dataGridView: SwiftGridView, heightOfHeaderInSection section: Int) -> CGFloat {

        return 75.0
    }

    func dataGridView(_ dataGridView: SwiftGridView, heightOfFooterInSection section: Int) -> CGFloat {

        return 75.0
    }

    // MARK: - SwiftGridViewDelegate Context Menus

    // Touch and hold, or right-click, a cell or a column header. The menu
    // leaves the selection as it is.

    func dataGridView(_ dataGridView: SwiftGridView, contextMenuConfigurationForCellAt indexPath: IndexPath, point: CGPoint)
        -> UIContextMenuConfiguration?
    {
        let text = self.cellText(at: indexPath)

        // A cell in the selected range offers actions on the whole range, and
        // the grid lifts the range in the preview.
        if let range = dataGridView.selectedRange, !range.isSingleCell, range.contains(indexPath) {
            let rangeText = self.text(of: range)
            let count = dataGridView.numberOfCells(in: range)

            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
                UIMenu(
                    title: "\(count) cells",
                    children: [
                        UIAction(title: "Copy", image: UIImage(systemName: "doc.on.doc")) { _ in
                            UIPasteboard.general.string = rangeText
                        },
                        UIAction(title: "Clear Selection", image: UIImage(systemName: "xmark.circle")) { _ in
                            dataGridView.selectedRange = nil
                        },
                    ])
            }
        }

        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            UIMenu(
                title: text,
                children: [
                    UIAction(title: "Copy", image: UIImage(systemName: "doc.on.doc")) { _ in
                        UIPasteboard.general.string = text
                    },
                    UIAction(title: "Select Row", image: UIImage(systemName: "checkmark.circle")) { _ in
                        dataGridView.selectRowAtIndexPath(indexPath, animated: true)
                    },
                    // rectForRow(at:) gives the row's frame wherever the grid is scrolled.
                    UIAction(title: "Highlight Row", image: UIImage(systemName: "highlighter")) { _ in
                        if let rowRect = dataGridView.rectForRow(at: indexPath) {
                            self?.flash(rowRect)
                        }
                    },
                ])
        }
    }

    func dataGridView(
        _ dataGridView: SwiftGridView, contextMenuConfigurationForSupplementaryViewOfKind kind: String, at indexPath: IndexPath, point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard kind == SwiftGridElementKindHeader else {

            return nil
        }

        let column = indexPath.sgColumn

        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            UIMenu(
                title: "Column \(column)",
                children: [
                    UIAction(title: "Centre Column", image: UIImage(systemName: "arrow.left.and.right")) { _ in
                        let firstCell = IndexPath(forSGRow: 0, atColumn: column, inSection: 0)
                        let offsetY = dataGridView.collectionView.contentOffset.y
                        dataGridView.scrollToCellAtIndexPath(firstCell, atScrollPosition: .centeredHorizontally, animated: false)
                        // Keep the vertical position: only the column moves.
                        dataGridView.setContentOffset(CGPoint(x: dataGridView.collectionView.contentOffset.x, y: offsetY), animated: false)
                    }
                ])
        }
    }

    // MARK: - SwiftGridViewDelegate Zoom

    func dataGridViewWillBeginZooming(_ dataGridView: SwiftGridView) {
        self.zoomLabel.isHidden = false
        self.view.bringSubviewToFront(self.zoomLabel)
    }

    func dataGridView(_ dataGridView: SwiftGridView, didChangeZoomScale zoomScale: CGFloat) {
        // Also reports the two finger tap reset, which is not a pinch and so
        // sends no begin/end pair.
        NSLog("Zoom changed to scale: \(zoomScale)")

        self.zoomScale = zoomScale
        self.zoomLabel.text = String(format: "Zoom: %.0f%%", zoomScale * 100)

        // The grid scales its own geometry; the content inside the cells is the
        // host's to scale.
        self.applyZoomedFontToVisibleViews()
    }

    func dataGridView(_ dataGridView: SwiftGridView, didEndZoomingAtScale scale: CGFloat) {
        NSLog("Zoom ended at scale: \(scale)")
        self.zoomLabel.isHidden = true
    }
}

// MARK: - Zoomable Text Content

/// Lets the zoom reach the label of every text bearing view the example vends,
/// whichever concrete type it happens to be.
protocol ZoomScalableText: AnyObject {
    var zoomableLabel: UILabel? { get }
}

extension BasicTextCell: ZoomScalableText {
    var zoomableLabel: UILabel? { self.textLabel }
}

extension BasicNibCell: ZoomScalableText {
    var zoomableLabel: UILabel? { self.textLabel }
}

extension BasicTextReusableView: ZoomScalableText {
    var zoomableLabel: UILabel? { self.textLabel }
}

extension BasicNibReusableView: ZoomScalableText {
    var zoomableLabel: UILabel? { self.textLabel }
}

@available(iOS 16.0, *)
extension ViewController: UIEditMenuInteractionDelegate {
    func editMenuInteraction(
        _ interaction: UIEditMenuInteraction, menuFor configuration: UIEditMenuConfiguration, suggestedActions: [UIMenuElement]
    ) -> UIMenu? {
        guard let range = self.dataGridView.selectedRange else {

            return nil
        }

        let rangeText = self.text(of: range)
        let count = self.dataGridView.numberOfCells(in: range)

        return UIMenu(children: [
            UIAction(title: "Copy \(count) Cells") { _ in
                UIPasteboard.general.string = rangeText
            }
        ])
    }
}
