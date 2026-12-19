// SwiftGridSpan.swift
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

/// How a row of headers or footers is divided across the grid's columns.
public enum SwiftGridSpan: Sendable {

    /// One view per column, each as wide as its column. This is the default.
    case perColumn

    /// A single view across the columns on screen. It stays in place while the
    /// grid scrolls sideways, so it suits a title, a summary or an image that
    /// would read poorly cut up by columns. The data source is asked for it,
    /// and reports it, at column 0.
    ///
    /// Where the grid runs under a side inset, such as edge to edge on a phone
    /// in landscape, the view reaches under it just as the rows do, and its
    /// `contentView` is inset to keep clear of it. A view that lays out
    /// subviews of its own, such as one built in a nib, reads
    /// `SwiftGridReusableView.contentInsets` to do the same.
    case fullWidth

    /// A single view across every column, as wide as the grid's content. It
    /// scrolls sideways with the rows, so it suits a banner or a divider that
    /// belongs to the content rather than the screen. The data source is asked
    /// for it, and reports it, at column 0.
    ///
    /// Like the cells, it scrolls under a side inset rather than keeping clear
    /// of it, so its `contentInsets` are always zero.
    case allColumns

    /// Whether the row is a single view at column 0 rather than one per column.
    var isSingleView: Bool { self != .perColumn }
}
