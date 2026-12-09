// Exact Browser's native module on Apple: its access hatches. Written by `exact hatch`; yours from here.
// A hatch is handed the platform object Exact built (a view, a window), configures it, and changes Contract
// state only by acting on authored nodes: click(), focus(), blur(), input(text). The app works without it
// (EXACT_HATCHES=off in a development build). `perf hatches`, `state` and `logs` show what each one did.
#if os(macOS)
import AppKit
#else
import UIKit
import WebKit
#endif

final class AppHatches: ExactModule {
    #if os(iOS)
    private let pinch = TabOverviewPinch()

    override func elementConfiguration(_ element: ExactElement, _ configuration: AnyObject) {
        if element.hatch == .page, let configuration = configuration as? WKWebViewConfiguration {
            configuration.defaultWebpagePreferences.preferredContentMode = pageContentMode(element)
        }
    }
    #endif

    override func element(_ element: ExactElement) {
        if element.hatch == .page { pageHatch(element) }
        #if os(iOS)
        if element.hatch == .openTabs { pinch.button = element }
        if element.hatch == .pinchStage { pinch.stageUpdated(element) }
        if element.hatch == .pinchFace, element.data[.overview] == "flight" { pinch.face = element }
        if element.hatch == .pinchHeader { pinch.headerUpdated(element) }
        if element.hatch == .pinchTarget { pinch.targetUpdated(element) }
        if element.hatch == .page { pinch.update(element) }
        if element.hatch == .closeAllBlur { closeAllBlurHatch(element) }
        #endif
        // exact:element (exact hatch adds a word's line above this one)
    }

    override func elementEnded(_ element: ExactElement) {
        if element.hatch == .page { pageHatchEnded(element) }
        #if os(iOS)
        if element.hatch == .closeAllBlur { closeAllBlurHatchEnded(element) }
        if pinch.page === element { pinch.detach() }
        if pinch.button === element { pinch.button = nil }
        if pinch.target === element { pinch.target = nil }
        if pinch.face === element { pinch.face = nil }
        if pinch.header === element { pinch.header = nil }
        #endif
        // exact:elementEnded
    }

    override func app(_ app: ExactApp) {
        // exact:app
    }

    override func appEnded(_ app: ExactApp) {
        // exact:appEnded
    }

    override func window(_ window: ExactWindow) {
        windowHatch(window)
        // exact:window
    }

    override func windowEnded(_ window: ExactWindow) {
        windowHatchEnded(window)
        // exact:windowEnded
    }
}

let exactModule: ExactModule.Type = AppHatches.self

#if os(iOS)
private final class TabOverviewPinch: NSObject, UIGestureRecognizerDelegate {
    weak var button: ExactElement?
    weak var stage: ExactElement?
    weak var target: ExactElement?
    weak var face: ExactElement?
    weak var header: ExactElement?
    private var picture: UIView?
    private var faceRect: CGRect?
    private var pageRect = CGRect.zero
    private var startCenter = CGPoint.zero
    private var pivot = CGPoint.zero
    private var startAngle: CGFloat = 0
    private var headerAlpha: CGFloat = 1
    private var settling = false
    private var awaitingReady = false
    private var awaitingCommit = false
    private var readyFallback: DispatchWorkItem?
    private var commitFallback: DispatchWorkItem?
    private(set) weak var page: ExactElement?
    private lazy var gesture: UIPinchGestureRecognizer = {
        let gesture = UIPinchGestureRecognizer(target: self, action: #selector(track(_:)))
        gesture.cancelsTouchesInView = false
        gesture.delegate = self
        return gesture
    }()

    func stageUpdated(_ element: ExactElement) {
        stage = element
        if awaitingCommit && element.data[.overview] != "pinching" {
            finishCleanup()
        }
    }

    func headerUpdated(_ element: ExactElement) {
        header = element
        // Keep alpha at 1 while parked offscreen so Exact pre-rasterizes the card title before a
        // pinch begins; only mirror the tracked alpha while a pinch is actively projecting it.
        if picture != nil && !settling {
            element.view?.alpha = headerAlpha
        }
    }

    func targetUpdated(_ element: ExactElement) {
        if element.data[.overview] == "first" {
            target = element
            if awaitingReady && element.data[.active] == "true" {
                commitHandoff()
            }
        } else if target === element {
            target = nil
        }
    }

    func update(_ element: ExactElement) {
        guard element.data[.overview] == "ready", let web = element.platform as? WKWebView else {
            if page === element { detach() }
            return
        }
        guard gesture.view !== web else { return }
        detach()
        page = element
        web.addGestureRecognizer(gesture)
        web.scrollView.pinchGestureRecognizer?.require(toFail: gesture)
        element.owns(recognizer: gesture, "Pinch inward to show tabs")
    }

    func detach() {
        let shouldReleaseContract = picture != nil && !awaitingCommit
        finishCleanup()
        gesture.view?.removeGestureRecognizer(gesture)
        page = nil
        if shouldReleaseContract { stage?.click() }
    }

    private func completeSettle(for settledPicture: UIView, commit: Bool) {
        guard picture === settledPicture else { return }
        if commit && target?.data[.active] != "true" {
            awaitingReady = true
            readyFallback?.cancel()
            let fallback = DispatchWorkItem { [weak self] in
                self?.commitHandoff()
            }
            readyFallback = fallback
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: fallback)
            return
        }
        commitHandoff()
    }

    private func commitHandoff() {
        readyFallback?.cancel()
        readyFallback = nil
        awaitingReady = false
        guard settling, !awaitingCommit else { return }
        awaitingCommit = true
        commitFallback?.cancel()
        let fallback = DispatchWorkItem { [weak self] in
            self?.finishCleanup()
        }
        commitFallback = fallback
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: fallback)
        stage?.click()
    }

    private func finishCleanup() {
        readyFallback?.cancel()
        readyFallback = nil
        commitFallback?.cancel()
        commitFallback = nil
        awaitingReady = false
        awaitingCommit = false
        resetProjection()
        headerAlpha = 1
        header?.view?.layer.removeAllAnimations()
        header?.view?.alpha = 1
        picture?.removeFromSuperview()
        picture = nil
        settling = false
    }

    private func resetProjection() {
        guard faceRect != nil else { return }
        stage?.view?.layer.removeAnimation(forKey: "tab-settle")
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage?.view?.layer.sublayerTransform = CATransform3DIdentity
        CATransaction.commit()
        faceRect = nil
    }

    private func project(in stage: UIView, center: CGPoint, width: CGFloat, angle: CGFloat, settle: Bool = false, completion: (() -> Void)? = nil) {
        guard let faceRect else { return }
        let anchor = CGPoint(x: stage.bounds.minX + stage.bounds.width * stage.layer.anchorPoint.x, y: stage.bounds.minY + stage.bounds.height * stage.layer.anchorPoint.y)
        let scale = width / faceRect.width
        let placement = CGAffineTransform(translationX: center.x - anchor.x, y: center.y - anchor.y)
            .rotated(by: angle).scaledBy(x: scale, y: scale)
            .translatedBy(x: anchor.x - faceRect.midX, y: anchor.y - faceRect.midY)
        let destination = CATransform3DMakeAffineTransform(placement)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if settle {
            let spring = CASpringAnimation(keyPath: "sublayerTransform")
            spring.mass = 1
            spring.stiffness = 420
            spring.damping = 41
            spring.duration = spring.settlingDuration
            spring.fromValue = NSValue(caTransform3D: stage.layer.sublayerTransform)
            spring.toValue = NSValue(caTransform3D: destination)
            CATransaction.setCompletionBlock(completion)
            stage.layer.add(spring, forKey: "tab-settle")
        }
        stage.layer.sublayerTransform = destination
        CATransaction.commit()
    }

    private func firstSlot(in layer: UIView) -> CGRect? {
        guard let view = target?.view, let window = layer.window, view.window === window else { return nil }
        var ancestor = view.superview
        while let container = ancestor {
            if let scroll = container as? UIScrollView {
                scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: -scroll.adjustedContentInset.top), animated: false)
                break
            }
            ancestor = container.superview
        }
        let rect = view.convert(view.bounds, to: layer)
        return rect.isEmpty || !rect.intersects(layer.bounds) ? nil : rect
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let scroll = (gesture.view as? WKWebView)?.scrollView else { return false }
        return picture == nil && stage?.view != nil && gesture.scale < 1 && scroll.zoomScale <= scroll.minimumZoomScale + 0.001
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    @objc private func track(_ pinch: UIPinchGestureRecognizer) {
        guard let layer = stage?.view, let web = pinch.view, !settling else { return }
        switch pinch.state {
        case .began, .changed:
            guard pinch.numberOfTouches == 2 else { return }
            let first = pinch.location(ofTouch: 0, in: layer)
            let second = pinch.location(ofTouch: 1, in: layer)
            let center = CGPoint(x: (first.x + second.x) / 2, y: (first.y + second.y) / 2)
            let angle = atan2(second.y - first.y, second.x - first.x)
            if pinch.state == .began {
                guard let snapshot = web.snapshotView(afterScreenUpdates: false) else { return }
                pageRect = web.convert(web.bounds, to: layer)
                snapshot.isUserInteractionEnabled = false
                if !UIAccessibility.isReduceMotionEnabled, let face = face?.view, face.window === layer.window, !face.bounds.isEmpty {
                    faceRect = face.convert(face.bounds, to: layer)
                    headerAlpha = 0
                    header?.view?.layer.removeAllAnimations()
                    header?.view?.alpha = 0
                    snapshot.bounds = web.bounds
                    snapshot.center = CGPoint(x: face.bounds.midX, y: face.bounds.midY)
                    snapshot.transform = CGAffineTransform(scaleX: face.bounds.width / web.bounds.width, y: face.bounds.height / web.bounds.height)
                    face.addSubview(snapshot)
                } else {
                    snapshot.frame = pageRect
                    layer.addSubview(snapshot)
                }
                picture = snapshot
                startCenter = CGPoint(x: pageRect.midX, y: pageRect.midY)
                pivot = center
                startAngle = angle
                stage?.click()
            }
            guard let picture else { return }
            let scale = min(1, max(0.15, pinch.scale))
            if UIAccessibility.isReduceMotionEnabled {
                picture.alpha = scale
            } else {
                let transform = CGAffineTransform(rotationAngle: angle - startAngle).scaledBy(x: scale, y: scale)
                let offset = CGPoint(x: startCenter.x - pivot.x, y: startCenter.y - pivot.y).applying(transform)
                let tracked = CGPoint(x: center.x + offset.x, y: center.y + offset.y)
                if faceRect != nil {
                    project(in: layer, center: tracked, width: pageRect.width * scale, angle: angle - startAngle)
                    headerAlpha = max(0, min(1, (0.86 - scale) / 0.31))
                    header?.view?.alpha = headerAlpha
                } else {
                    picture.center = tracked
                    picture.transform = transform
                }
            }
        case .ended, .cancelled, .failed:
            guard let picture else { return }
            settling = true
            let commit = pinch.state == .ended && pinch.scale <= 0.75 && button?.isLive == true
            let card = commit ? firstSlot(in: layer) : nil
            if commit { button?.click() }
            let finish: () -> Void = { [weak self] in
                self?.completeSettle(for: picture, commit: commit)
            }
            if faceRect != nil {
                let destination = card ?? pageRect
                if let headerView = header?.view {
                    headerView.layer.removeAllAnimations()
                    let targetAlpha: CGFloat = commit ? 1 : 0
                    UIView.animate(withDuration: commit ? 0.22 : 0.14, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                        headerView.alpha = targetAlpha
                    }
                }
                project(in: layer, center: CGPoint(x: destination.midX, y: destination.midY), width: destination.width, angle: 0, settle: true, completion: finish)
                return
            }
            UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0.12 : 0.25, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                if commit, let card, !card.isEmpty, !UIAccessibility.isReduceMotionEnabled {
                    picture.center = CGPoint(x: card.midX, y: card.midY)
                    picture.transform = CGAffineTransform(scaleX: card.width / picture.bounds.width, y: card.height / picture.bounds.height)
                } else if commit {
                    picture.alpha = 0
                } else {
                    picture.center = self.startCenter
                    picture.transform = .identity
                    picture.alpha = 1
                }
            } completion: { _ in finish() }
        default: break
        }
    }
}
#endif
