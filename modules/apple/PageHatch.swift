// The `page` hatch on Apple: a tab's `iframe` hands this code its WKWebView.
//
// A page fills the screen, under the status bar and the browser's bar. Exact pins a frame's
// insets to zero, which suits a frame inside a page of the app. A browser's page needs more:
//
// - Its content starts below the status bar and scrolls under it, as in Safari.
// - The bar covers the bottom of the page. The page's own layout must end above the bar, so a
//   fixed banner or a sticky footer shows above it, while the page still scrolls under the bar.
//
// @ref LLP 0001#page-insets
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import WebKit

#if os(iOS)
func pageContentMode(_ element: ExactElement) -> WKWebpagePreferences.ContentMode {
    element.data[.desktop] == "true" ? .desktop : .mobile
}
#endif

/// Built (`element.isNew`) and changed (a data word moved): configure the web view Exact made.
func pageHatch(_ element: ExactElement) {
    #if os(iOS)
    guard let web = element.platform as? WKWebView else { return }
    let state = (objc_getAssociatedObject(web, &pageStateKey) as? PageHatchState) ?? {
        let created = PageHatchState()
        objc_setAssociatedObject(web, &pageStateKey, created, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return created
    }()

    let mode = pageContentMode(element)
    if state.mode != mode {
        state.mode = mode
        if let preferences = web.configuration.defaultWebpagePreferences, preferences.preferredContentMode != mode {
            preferences.preferredContentMode = mode
            web.reload()
        }
    }

    if element.isNew {
        // The safe area becomes the scroll view's inset.
        web.scrollView.contentInsetAdjustmentBehavior = .always
        // Behind the page, under the status bar, WebKit shows the page's own colour.
        web.underPageBackgroundColor = nil
        keepPageUnderBar(web)
    }

    // The Contract gives the screen's facts as data words, in points: `data-top` and `data-home`
    // are the safe area's top and bottom, and `data-bar` is how far the bar's top is from the
    // bottom of the screen. Skip redundant UIKit/WebKit inset writes when only unrelated words
    // (such as `data-overview` on sheet open/close) changed.
    func points(_ word: String?) -> CGFloat { CGFloat(Double(word ?? "") ?? 0) }
    let top = points(element.data[.top]), home = points(element.data[.home]), bar = points(element.data[.bar])
    if element.isNew || state.top != top || state.home != home || state.bar != bar {
        state.top = top
        state.home = home
        state.bar = bar
        let scroll = web.scrollView
        // The page scrolls until its last line is above the bar. The safe area is already inset.
        let extra = max(0, bar - home)
        if scroll.contentInset.bottom != extra {
            scroll.contentInset.bottom = extra
        }
        if scroll.verticalScrollIndicatorInsets.bottom != extra {
            scroll.verticalScrollIndicatorInsets.bottom = extra
        }
        if #available(iOS 26.0, *) {
            // The layout viewport is between the status bar and the bar: WebKit keeps fixed and
            // sticky content inside it, and the page still scrolls under both.
            let obscured = UIEdgeInsets(top: top, left: 0, bottom: bar, right: 0)
            if web.obscuredContentInsets != obscured {
                web.obscuredContentInsets = obscured
            }
        }
    }

    let request = Int(element.data[.find] ?? "") ?? 0
    if request != state.findRequest {
        let previous = state.findRequest
        state.findRequest = request
        if !element.isNew, previous != nil, request > 0 {
            web.isFindInteractionEnabled = true
            web.findInteraction?.presentFindNavigator(showingReplace: false)
        }
    }
    if element.isNew { element.diagnostics.log("page insets follow the safe area and the bar") }
    #endif
}

/// The node is leaving, its view still there: the watch on its scroll view ends.
func pageHatchEnded(_ element: ExactElement) {
    #if os(iOS)
    guard let web = element.platform as? WKWebView else { return }
    objc_setAssociatedObject(web, &stripWatchKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    objc_setAssociatedObject(web, &pageStateKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    #endif
}

#if os(iOS)
private var stripWatchKey: UInt8 = 0
private var pageStateKey: UInt8 = 0
private let colorExtensionViewClass: AnyClass? = NSClassFromString("WKColorExtensionView")

private final class PageHatchState {
    var mode: WKWebpagePreferences.ContentMode?
    var top: CGFloat = .nan
    var home: CGFloat = .nan
    var bar: CGFloat = .nan
    var findRequest: Int?
}

private final class StripWatcher {
    private var observation: NSKeyValueObservation?
    private var pending = false
    private weak var web: WKWebView?

    init(_ web: WKWebView) {
        self.web = web
        self.observation = web.scrollView.layer.observe(\.sublayers) { [weak self] _, _ in
            guard let self, !self.pending else { return }
            self.pending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.pending = false
                self.clear()
            }
        }
        clear()
    }

    func clear() {
        guard let web else { return }
        let midY = web.bounds.midY
        for view in web.scrollView.subviews {
            guard view.layer.mask == nil else { continue }
            let isStrip: Bool
            if let cls = colorExtensionViewClass {
                isStrip = view.isKind(of: cls)
            } else {
                isStrip = String(describing: type(of: view)) == "WKColorExtensionView"
            }
            if isStrip, view.convert(view.bounds, to: web).midY > midY {
                view.layer.mask = CALayer()
            }
        }
    }
}

/// When a page has a fixed bar along its bottom edge, WebKit paints that bar's colour over the
/// whole covered strip below it (a `WKColorExtensionView` in the scroll view), so the page does
/// not show under the browser's bar. WebKit has no public switch for it. The strip's view gets an
/// empty mask when WebKit adds it. The one at the top edge, under the status bar, is left.
private func keepPageUnderBar(_ web: WKWebView) {
    if let existing = objc_getAssociatedObject(web, &stripWatchKey) as? StripWatcher {
        existing.clear()
        return
    }
    let watcher = StripWatcher(web)
    objc_setAssociatedObject(web, &stripWatchKey, watcher, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
}
#endif
