// The `close-all-blur` hatch on Apple: animates a native `UIVisualEffectView` blur behind the
// Close All alert's wash so the tab grid blurs smoothly on the GPU compositor as it fades away,
// without CPU `CALayer.render` snapshots or UIKit's alpha-popping on `UIVisualEffectView`.
// @ref LLP 0001#close-all
#if os(iOS)
import UIKit

private var closeAllBlurKey: UInt8 = 0

private final class CloseAllBlurState {
    let blurView: UIVisualEffectView
    var animator: UIViewPropertyAnimator?
    var targetOn = false

    init(_ blurView: UIVisualEffectView) {
        self.blurView = blurView
    }

    func stop() {
        guard let animator else { return }
        if animator.state == .active {
            animator.stopAnimation(true)
        }
        self.animator = nil
    }
}

func closeAllBlurHatch(_ element: ExactElement) {
    guard let host = element.view else { return }
    let state = (objc_getAssociatedObject(host, &closeAllBlurKey) as? CloseAllBlurState) ?? {
        let blurView = UIVisualEffectView(effect: nil)
        blurView.frame = host.bounds
        blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blurView.isUserInteractionEnabled = false
        host.insertSubview(blurView, at: 0)
        let created = CloseAllBlurState(blurView)
        objc_setAssociatedObject(host, &closeAllBlurKey, created, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return created
    }()

    let wantOn = element.data[.blur] == "in"
    guard state.targetOn != wantOn else { return }
    state.targetOn = wantOn

    if UIAccessibility.isReduceMotionEnabled {
        state.stop()
        state.blurView.effect = wantOn ? UIBlurEffect(style: .systemThinMaterialLight) : nil
        return
    }

    if let running = state.animator, running.state == .active {
        running.pauseAnimation()
        running.isReversed = !running.isReversed
        let timing: UITimingCurveProvider = wantOn
            ? UICubicTimingParameters(controlPoint1: CGPoint(x: 0.22, y: 1), controlPoint2: CGPoint(x: 0.36, y: 1))
            : UICubicTimingParameters(controlPoint1: CGPoint(x: 0, y: 0), controlPoint2: CGPoint(x: 0.2, y: 1))
        running.continueAnimation(withTimingParameters: timing, durationFactor: 0.85)
        return
    }

    state.stop()
    let timing: UITimingCurveProvider = wantOn
        ? UICubicTimingParameters(controlPoint1: CGPoint(x: 0.22, y: 1), controlPoint2: CGPoint(x: 0.36, y: 1))
        : UICubicTimingParameters(controlPoint1: CGPoint(x: 0, y: 0), controlPoint2: CGPoint(x: 0.2, y: 1))
    let duration: TimeInterval = wantOn ? 0.28 : 0.18
    let animator = UIViewPropertyAnimator(duration: duration, timingParameters: timing)
    let blurView = state.blurView
    animator.addAnimations { [weak blurView] in
        blurView?.effect = wantOn ? UIBlurEffect(style: .systemThinMaterialLight) : nil
    }
    animator.addCompletion { [weak state, weak animator] _ in
        guard let state, let animator, state.animator === animator else { return }
        state.animator = nil
    }
    state.animator = animator
    animator.startAnimation()
}

func closeAllBlurHatchEnded(_ element: ExactElement) {
    guard let host = element.view else { return }
    if let state = objc_getAssociatedObject(host, &closeAllBlurKey) as? CloseAllBlurState {
        state.stop()
        state.blurView.removeFromSuperview()
    }
    objc_setAssociatedObject(host, &closeAllBlurKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
}
#endif
