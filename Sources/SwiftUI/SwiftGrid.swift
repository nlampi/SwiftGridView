// SwiftGrid.swift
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

import SwiftUI
import UIKit

// MARK: - SwiftGrid

/**
 `SwiftGrid` is the SwiftUI entry point for the data grid, wrapping a `SwiftGridView` in a `UIViewRepresentable`.

 The grid remains datasource/delegate driven: provide an object conforming to `SwiftGridViewDataSource`
 (and optionally `SwiftGridViewDelegate`), the same way you would in UIKit. `SwiftGrid` retains both for the
 lifetime of the view, since `SwiftGridView` holds them weakly.

 Use `configure` to register cell and reusable view types on the underlying grid before first display.
 Change `reloadToken` to any new value to request a full `reloadData()` on the next SwiftUI update.

 ```swift
 SwiftGrid(dataSource: model, delegate: model, reloadToken: model.version) { gridView in
     gridView.register(MyCell.self, forCellWithReuseIdentifier: MyCell.reuseIdentifier())
 }
 ```

 Use `update` to drive grid properties from SwiftUI state. It runs on every SwiftUI update, after any
 reload, so the settings it applies survive a `reloadData()`.

 ```swift
 SwiftGrid(dataSource: model, delegate: model) { gridView in
     gridView.register(MyCell.self, forCellWithReuseIdentifier: MyCell.reuseIdentifier())
 } update: { gridView in
     gridView.pinchExpandEnabled = true
     gridView.zoomAxis = zoomAxis  // some @State the user can change
 }
 ```

 `configure` precedes `update` in the initializer so that a lone trailing closure still means `configure`.

 A changed `reloadToken` reloads from inside the SwiftUI update, and a reload reports the zoom reset it
 performs through `dataGridView(_:didChangeZoomScale:)`. That callback therefore arrives mid update: a
 delegate that publishes from it would be mutating observable state while SwiftUI is rendering. Keep such
 a delegate's zoom handling to plain stored properties and views it updates directly, or defer the publish
 to the next runloop turn.

 Assign properties in `update`; do not perform actions. SwiftUI updates a view many times, for state
 changes that have nothing to do with the grid, and anything that accumulates or interrupts repeats every
 time: `reloadData()` would discard the scroll position and zoom on each pass, changing the selection
 would fight the user, and adding a gesture recognizer would add another one. Plain assignments such as
 `zoomAxis` are safe to repeat because writing the same value again does nothing.

 To show every row and scroll horizontally only, turn on `sizesToFitContentHeight` in `configure`. The grid then
 reports its content height as its ideal height, and SwiftUI sizes it to match, growing as rows are added. It
 still fills the width it is offered.

 ```swift
 ScrollView {
     SwiftGrid(dataSource: model, delegate: model, reloadToken: model.version) { gridView in
         gridView.register(MyCell.self, forCellWithReuseIdentifier: MyCell.reuseIdentifier())
         gridView.sizesToFitContentHeight = true
     }
 }
 ```

 Take care with properties the user also drives by gesture. Writing `zoomScale` from state on every update
 fights a pinch unless that state is kept current from `dataGridView(_:didChangeZoomScale:)`, since the
 stale value is reapplied on the next update.
 */
public struct SwiftGrid: UIViewRepresentable {

    private let dataSource: SwiftGridViewDataSource
    private let delegate: SwiftGridViewDelegate?
    private let reloadToken: AnyHashable?
    private let configure: ((SwiftGridView) -> Void)?
    private let update: ((SwiftGridView) -> Void)?

    /**
     Creates a SwiftUI data grid.

     - Parameter dataSource: Object providing grid content. Retained for the lifetime of the view.
     - Parameter delegate: Object providing sizing and receiving interaction callbacks. Retained for the lifetime of the view.
     - Parameter reloadToken: Optional change marker. When a SwiftUI update sees a different value than the previous one, the grid calls `reloadData()`.
     - Parameter configure: Called once after the underlying `SwiftGridView` is created. Register cells and reusable views here.
     - Parameter update: Called on every SwiftUI update, after any reload. Assign grid properties driven by SwiftUI state here; see the type documentation for what does not belong in it.
     */
    public init(
        dataSource: SwiftGridViewDataSource,
        delegate: SwiftGridViewDelegate? = nil,
        reloadToken: AnyHashable? = nil,
        configure: ((SwiftGridView) -> Void)? = nil,
        update: ((SwiftGridView) -> Void)? = nil
    ) {
        self.dataSource = dataSource
        self.delegate = delegate
        self.reloadToken = reloadToken
        self.configure = configure
        self.update = update
    }

    public func makeCoordinator() -> Coordinator {
        return Coordinator(dataSource: dataSource, delegate: delegate, reloadToken: reloadToken)
    }

    public func makeUIView(context: Context) -> SwiftGridView {
        let gridView = SwiftGridView()
        gridView.dataSource = context.coordinator.dataSource
        gridView.delegate = context.coordinator.delegate

        configure?(gridView)

        return gridView
    }

    public func updateUIView(_ gridView: SwiftGridView, context: Context) {
        if context.coordinator.reloadToken != reloadToken {
            context.coordinator.reloadToken = reloadToken
            gridView.reloadData()
        }

        // After the reload: reloadData resets grid state, including the zoom, so
        // applying here keeps what the caller asked for as the final word.
        update?(gridView)
    }

    /// Retains the datasource and delegate on behalf of the grid, which references them weakly.
    @MainActor
    public final class Coordinator {
        let dataSource: SwiftGridViewDataSource
        let delegate: SwiftGridViewDelegate?
        var reloadToken: AnyHashable?

        init(dataSource: SwiftGridViewDataSource, delegate: SwiftGridViewDelegate?, reloadToken: AnyHashable?) {
            self.dataSource = dataSource
            self.delegate = delegate
            self.reloadToken = reloadToken
        }
    }
}
