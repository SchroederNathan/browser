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
    private let flightChrome = TabFlightChrome()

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
        if element.hatch == .pinchFrame { pinch.frameUpdated(element) }
        if element.hatch == .pinchSurface { pinch.surfaceUpdated(element) }
        if element.hatch == .flightFrame { flightChrome.frameUpdated(element) }
        if element.hatch == .flightSurface { flightChrome.surfaceUpdated(element) }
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
        if element.hatch == .pinchFrame { pinch.frameEnded(element) }
        if element.hatch == .pinchSurface { pinch.surfaceEnded(element) }
        if element.hatch == .flightFrame { flightChrome.frameEnded(element) }
        if element.hatch == .flightSurface { flightChrome.surfaceEnded(element) }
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
private final class FlightCardChrome {
    private final class DisplayLinkProxy: NSObject {
        weak var owner: FlightCardChrome?
        init(_ owner: FlightCardChrome) { self.owner = owner }
        @objc func tick(_ link: CADisplayLink) { owner?.step(link) }
    }

    private enum Mode {
        case bezier(startTime: CFTimeInterval, duration: CFTimeInterval, fromRadius: CGFloat, toRadius: CGFloat, fadeIn: Bool)
        case spring(startTime: CFTimeInterval, fromRadius: CGFloat, toRadius: CGFloat, fromOpacity: Float, toOpacity: Float)
    }

    private static let cardCornerRadius: CGFloat = 22
    private static let springOmega: Double = sqrt(420.0)

    weak var frameElement: ExactElement?
    weak var surfaceElement: ExactElement?
    private(set) var scaleK: CGFloat = 1
    private var currentRadius: CGFloat = 0
    private var currentShadowOpacity: Float = 0
    private var mode: Mode?
    private var displayLink: CADisplayLink?
    private var layoutRetryPending = false

    private let shadowContainer = CALayer()
    private let farLayer = CALayer()
    private let nearLayer = CALayer()
    private let ringLayer = CALayer()
    private var lastShadowSize = CGSize.zero
    private var lastShadowRadius: CGFloat = -1
    private var lastShadowScaleK: CGFloat = -1

    init() {
        farLayer.shadowColor = UIColor(white: 0, alpha: 0.08).cgColor
        farLayer.shadowOpacity = 1
        nearLayer.shadowColor = UIColor(white: 0, alpha: 0.10).cgColor
        nearLayer.shadowOpacity = 1
        ringLayer.shadowColor = UIColor(white: 0, alpha: 0.85).cgColor
        ringLayer.shadowOpacity = 1
        ringLayer.shadowOffset = .zero
        ringLayer.shadowRadius = 0
        shadowContainer.addSublayer(farLayer)
        shadowContainer.addSublayer(nearLayer)
        shadowContainer.addSublayer(ringLayer)
    }

    deinit {
        stop()
        shadowContainer.removeFromSuperlayer()
    }

    var targetRadius: CGFloat { Self.cardCornerRadius * scaleK }

    func frameUpdated(_ element: ExactElement) {
        frameElement = element
        if let raw = element.data[.scale], let parsed = Double(raw), parsed.isFinite, parsed > 0 {
            scaleK = CGFloat(parsed)
        }
        applyCurrent()
    }

    func surfaceUpdated(_ element: ExactElement) {
        surfaceElement = element
        applyCurrent()
    }

    func frameEnded(_ element: ExactElement) {
        guard frameElement === element else { return }
        stop()
        shadowContainer.removeFromSuperlayer()
        frameElement = nil
    }

    func surfaceEnded(_ element: ExactElement) {
        guard surfaceElement === element else { return }
        surfaceElement = nil
    }

    func set(radius: CGFloat, shadowOpacity: Float) {
        stop()
        currentRadius = max(0, radius)
        currentShadowOpacity = max(0, min(1, shadowOpacity))
        applyCurrent()
    }

    func animateBezier(duration: CFTimeInterval, fromRadius: CGFloat, toRadius: CGFloat, fadeIn: Bool) {
        stop()
        currentRadius = max(0, fromRadius)
        currentShadowOpacity = fadeIn ? 0 : 1
        mode = .bezier(startTime: CACurrentMediaTime(), duration: duration, fromRadius: currentRadius, toRadius: max(0, toRadius), fadeIn: fadeIn)
        applyCurrent()
        startLink()
    }

    func animateSpring(toRadius: CGFloat, toShadowOpacity: Float) {
        stop()
        mode = .spring(startTime: CACurrentMediaTime(), fromRadius: currentRadius, toRadius: max(0, toRadius), fromOpacity: currentShadowOpacity, toOpacity: max(0, min(1, toShadowOpacity)))
        startLink()
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        mode = nil
    }

    private func startLink() {
        let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.tick(_:)))
        if #available(iOS 15.0, *) {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        }
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func step(_ link: CADisplayLink) {
        guard let mode else { stop(); return }
        let now = CACurrentMediaTime()
        switch mode {
        case let .bezier(startTime, duration, fromRadius, toRadius, fadeIn):
            let t = max(0, min(1, (now - startTime) / max(0.001, duration)))
            let p = Self.smoothEaseOut(t)
            currentRadius = fromRadius + (toRadius - fromRadius) * CGFloat(p)
            if fadeIn {
                currentShadowOpacity = Float(min(1, p / 0.45))
            } else {
                let rem = 1 - p
                currentShadowOpacity = Float(min(1, rem / 0.25))
            }
            applyCurrent()
            if t >= 1 {
                currentRadius = toRadius
                currentShadowOpacity = fadeIn ? 1 : 0
                applyCurrent()
                stop()
            }
        case let .spring(startTime, fromRadius, toRadius, fromOpacity, toOpacity):
            let t = max(0, now - startTime)
            let w = Self.springOmega
            let decay = exp(-w * t) * (1 + w * t)
            let p = max(0, min(1, 1 - decay))
            currentRadius = fromRadius + (toRadius - fromRadius) * CGFloat(p)
            currentShadowOpacity = fromOpacity + (toOpacity - fromOpacity) * Float(p)
            applyCurrent()
            if t >= 0.42 || decay < 0.001 {
                currentRadius = toRadius
                currentShadowOpacity = toOpacity
                applyCurrent()
                stop()
            }
        }
    }

    func applyCurrent() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        if let surfaceView = surfaceElement?.view {
            surfaceView.layer.cornerCurve = .continuous
            surfaceView.layer.cornerRadius = currentRadius
            surfaceView.layer.masksToBounds = true
            if let clip = surfaceView.subviews.first, clip.clipsToBounds && clip.bounds == surfaceView.bounds {
                clip.layer.cornerCurve = .continuous
                clip.layer.cornerRadius = currentRadius
            }
        }

        guard let frameView = frameElement?.view else { return }
        frameView.layer.cornerCurve = .continuous
        frameView.layer.cornerRadius = currentRadius
        frameView.layer.masksToBounds = false

        if let subs = frameView.layer.sublayers {
            for sub in subs where sub !== shadowContainer && sub.delegate == nil {
                if !sub.isHidden { sub.isHidden = true }
            }
        }
        if shadowContainer.superlayer !== frameView.layer {
            frameView.layer.insertSublayer(shadowContainer, at: 0)
        } else if frameView.layer.sublayers?.first !== shadowContainer {
            shadowContainer.removeFromSuperlayer()
            frameView.layer.insertSublayer(shadowContainer, at: 0)
        }
        shadowContainer.opacity = currentShadowOpacity

        let box = frameView.bounds
        guard !box.isEmpty else {
            if !layoutRetryPending {
                layoutRetryPending = true
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.layoutRetryPending = false
                    self.applyCurrent()
                }
            }
            return
        }

        if shadowContainer.frame != box { shadowContainer.frame = box }
        if farLayer.frame != box { farLayer.frame = box }
        if nearLayer.frame != box { nearLayer.frame = box }
        if ringLayer.frame != box { ringLayer.frame = box }

        guard lastShadowSize != box.size || abs(lastShadowRadius - currentRadius) > 0.05 || abs(lastShadowScaleK - scaleK) > 0.001 else {
            return
        }
        lastShadowSize = box.size
        lastShadowRadius = currentRadius
        lastShadowScaleK = scaleK

        let k = scaleK
        let r = currentRadius

        farLayer.shadowOffset = CGSize(width: 0, height: 4 * k)
        farLayer.shadowRadius = 5 * k
        farLayer.shadowPath = Self.roundedPath(box, radius: r)

        let nearRect = box.insetBy(dx: 1 * k, dy: 1 * k)
        nearLayer.shadowOffset = CGSize(width: 0, height: 2 * k)
        nearLayer.shadowRadius = 2 * k
        nearLayer.shadowPath = Self.roundedPath(nearRect, radius: Self.spreadRadius(r, spread: -1 * k))

        let ringRect = box.insetBy(dx: -2 * k, dy: -2 * k)
        ringLayer.shadowPath = Self.roundedPath(ringRect, radius: Self.spreadRadius(r, spread: 2 * k))
    }

    private static func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
        guard rect.width > 0, rect.height > 0 else { return CGPath(rect: .zero, transform: nil) }
        let clamped = min(max(0, radius), min(rect.width, rect.height) / 2)
        if clamped <= 0.05 { return CGPath(rect: rect, transform: nil) }
        return UIBezierPath(roundedRect: rect, cornerRadius: clamped).cgPath
    }

    // CSS Backgrounds 3 §7.1.1 spread corner radius: square stays square and transitions smoothly.
    private static func spreadRadius(_ r: CGFloat, spread: CGFloat) -> CGFloat {
        guard r > 0 else { return 0 }
        if spread < 0 { return max(0, r + spread) }
        if r >= spread { return r + spread }
        let t = 1 - (r / spread)
        return r + spread * (1 - t * t * t)
    }

    // Exact cubic-bezier(0.22, 1, 0.36, 1) (`smooth-ease-out`), matching `flyTransition`.
    private static func smoothEaseOut(_ x: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        let x1 = 0.22, x2 = 0.36
        var lo = 0.0, hi = 1.0, u = x
        for _ in 0..<8 {
            let mu = 1 - u
            let cx = 3 * mu * mu * u * x1 + 3 * mu * u * u * x2 + u * u * u
            let dx = cx - x
            if abs(dx) < 1e-5 { break }
            let dcx = 3 * mu * mu * x1 + 6 * mu * u * (x2 - x1) + 3 * u * u * (1 - x2)
            if abs(dcx) > 1e-6 {
                let next = u - dx / dcx
                if next > lo && next < hi { u = next; continue }
            }
            if dx < 0 { lo = u } else { hi = u }
            u = (lo + hi) * 0.5
        }
        let mu = 1 - u
        return 3 * mu * mu * u + 3 * mu * u * u + u * u * u
    }
}

private final class TabFlightChrome {
    private let chrome = FlightCardChrome()
    private var lastFlight = ""

    func frameUpdated(_ element: ExactElement) {
        chrome.frameUpdated(element)
        let flight = element.data[.flight] ?? ""
        guard flight != lastFlight else { return }
        lastFlight = flight
        switch flight {
        case "cover", "drop":
            chrome.set(radius: 0, shadowOpacity: 0)
        case "down":
            chrome.animateBezier(duration: 0.36, fromRadius: 0, toRadius: chrome.targetRadius, fadeIn: true)
        case "lift":
            chrome.set(radius: chrome.targetRadius, shadowOpacity: 1)
        case "up":
            chrome.animateBezier(duration: 0.40, fromRadius: chrome.targetRadius, toRadius: 0, fadeIn: false)
        default:
            chrome.stop()
        }
    }

    func surfaceUpdated(_ element: ExactElement) {
        chrome.surfaceUpdated(element)
    }

    func frameEnded(_ element: ExactElement) {
        chrome.frameEnded(element)
        lastFlight = ""
    }

    func surfaceEnded(_ element: ExactElement) {
        chrome.surfaceEnded(element)
    }
}

private final class TabOverviewPinch: NSObject, UIGestureRecognizerDelegate {
    weak var button: ExactElement?
    weak var stage: ExactElement?
    weak var target: ExactElement?
    weak var face: ExactElement?
    weak var header: ExactElement?
    private let chrome = FlightCardChrome()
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

    func frameUpdated(_ element: ExactElement) {
        chrome.frameUpdated(element)
    }

    func surfaceUpdated(_ element: ExactElement) {
        chrome.surfaceUpdated(element)
    }

    func frameEnded(_ element: ExactElement) {
        chrome.frameEnded(element)
    }

    func surfaceEnded(_ element: ExactElement) {
        chrome.surfaceEnded(element)
    }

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
        chrome.set(radius: 0, shadowOpacity: 0)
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
                    chrome.set(radius: 0, shadowOpacity: 0)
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
                    let cardScale = 1 / max(1, chrome.scaleK)
                    let p = max(0, min(1, (1 - scale) / max(0.01, 1 - cardScale)))
                    chrome.set(radius: chrome.targetRadius * p, shadowOpacity: Float(min(1, p / 0.15)))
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
                chrome.animateSpring(toRadius: commit ? chrome.targetRadius : 0, toShadowOpacity: commit ? 1 : 0)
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
