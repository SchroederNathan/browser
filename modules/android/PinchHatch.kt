package exact.app

import android.animation.ValueAnimator
import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Outline
import android.graphics.RectF
import android.view.Choreographer
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.view.Window
import android.widget.FrameLayout
import android.widget.ImageView
import dev.exact.canvas.ExactElement
import java.lang.ref.WeakReference
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Two-finger inward pinch on a page at minimum zoom lifts a live snapshot of the page over the
 * real tab grid, tracking scale, translation and rotation 1:1 with the fingers and settling with
 * a critically-damped spring (stiffness 420, damping 41, matching iOS TabOverviewPinch).
 */
internal class TabOverviewPinch {
    var button: ExactElement? = null
    var stage: ExactElement? = null
    var target: ExactElement? = null
    var face: ExactElement? = null
    var page: ExactElement? = null
        private set

    private var activityRef: WeakReference<Activity>? = null
    private var wrappedWindow: WeakReference<Window>? = null
    private var originalCallback: Window.Callback? = null

    private var overlay: FrameLayout? = null
    private var snapshotView: ImageView? = null
    private var snapshotBitmap: Bitmap? = null

    private var tracking = false
    private var active = false
    private var settling = false
    private var awaitingReady = false
    private var awaitingCommit = false
    private var readyFallback: Runnable? = null
    private var commitFallback: Runnable? = null
    private var startSpan = 1f
    private var startCenterX = 0f
    private var startCenterY = 0f
    private var startAngle = 0f
    private var currentScale = 1f
    private var currentTx = 0f
    private var currentTy = 0f
    private var currentRotDeg = 0f
    private var pageTopPx = 0f
    private var pageWidthPx = 1f
    private var pageHeightPx = 1f
    private var springCallback: Choreographer.FrameCallback? = null

    fun attach(activity: Activity?) {
        if (activity == null) return
        val prev = activityRef?.get()
        if (prev === activity && wrappedWindow?.get() === activity.window) return
        detachWindow()
        activityRef = WeakReference(activity)
        val window = activity.window ?: return
        val base = window.callback ?: return
        originalCallback = base
        wrappedWindow = WeakReference(window)
        window.callback = ProxyCallback(base) { event -> handleTouch(event) }
    }

    fun stageUpdated(element: ExactElement) {
        stage = element
        if (awaitingCommit && element.data("overview") != "pinching") {
            cleanup()
        }
    }

    fun targetUpdated(element: ExactElement) {
        if (element.data("overview") == "first") {
            target = element
            if (awaitingReady && element.data("active") == "true") {
                commitHandoff()
            }
        } else if (target === element) {
            target = null
        }
    }

    fun update(element: ExactElement) {
        if (element.data("overview") == "ready") {
            page = element
        } else if (page === element) {
            page = null
            if (!settling) abort()
            else if (awaitingCommit) cleanup()
        }
    }

    fun detachPage() {
        page = null
        abort()
    }

    private fun detachWindow() {
        val window = wrappedWindow?.get()
        val base = originalCallback
        if (window != null && base != null && window.callback is ProxyCallback) {
            window.callback = base
        }
        wrappedWindow = null
        originalCallback = null
    }

    private fun isReducedMotion(): Boolean = !ValueAnimator.areAnimatorsEnabled()

    @Suppress("DEPRECATION")
    private fun handleTouch(event: MotionEvent): Boolean {
        val pageEl = page ?: return false
        val activity = activityRef?.get() ?: return false
        if (settling) return active

        when (event.actionMasked) {
            MotionEvent.ACTION_POINTER_DOWN -> {
                if (event.pointerCount == 2 && !active) {
                    val web = PageRegistry.webView(pageEl.id) ?: return false
                    val density = activity.resources.displayMetrics.density
                    // Only arm when page is at minimum zoom so zoomed pages pinch-zoom normally.
                    if (web.scale > density + 0.08f) return false
                    val x0 = event.getX(0); val y0 = event.getY(0)
                    val x1 = event.getX(1); val y1 = event.getY(1)
                    val span = hypot(x1 - x0, y1 - y0)
                    if (span < 40f) return false
                    tracking = true
                    startSpan = span
                    startCenterX = (x0 + x1) * 0.5f
                    startCenterY = (y0 + y1) * 0.5f
                    startAngle = atan2(y1 - y0, x1 - x0)
                }
                return active
            }
            MotionEvent.ACTION_MOVE -> {
                if (!tracking && !active) return false
                if (event.pointerCount < 2) {
                    if (active) finish(cancelled = false)
                    tracking = false
                    return active
                }
                val x0 = event.getX(0); val y0 = event.getY(0)
                val x1 = event.getX(1); val y1 = event.getY(1)
                val span = hypot(x1 - x0, y1 - y0)
                val cx = (x0 + x1) * 0.5f
                val cy = (y0 + y1) * 0.5f
                val angle = atan2(y1 - y0, x1 - x0)
                val ratio = (span / max(startSpan, 1f)).coerceIn(0.15f, 1.0f)

                if (!active) {
                    if (ratio >= 0.94f) return false
                    if (!beginPinch(activity, pageEl)) {
                        tracking = false
                        return false
                    }
                    // Cancel the underlying WebView gesture cleanly so it doesn't scroll/zoom.
                    val cancel = MotionEvent.obtain(event)
                    cancel.action = MotionEvent.ACTION_CANCEL
                    originalCallback?.dispatchTouchEvent(cancel)
                    cancel.recycle()
                }

                currentScale = ratio
                if (isReducedMotion()) {
                    snapshotView?.alpha = ratio
                } else {
                    val dAngle = angle - startAngle
                    val rotDeg = Math.toDegrees(dAngle.toDouble()).toFloat()
                    val view = snapshotView
                    val ox = pageWidthPx * 0.5f - startCenterX
                    val oy = (pageTopPx + pageHeightPx * 0.5f) - startCenterY
                    val cosA = kotlin.math.cos(dAngle)
                    val sinA = kotlin.math.sin(dAngle)
                    val rx = (ox * cosA - oy * sinA) * ratio
                    val ry = (ox * sinA + oy * cosA) * ratio
                    currentTx = (cx + rx) - pageWidthPx * 0.5f
                    currentTy = (cy + ry) - (pageTopPx + pageHeightPx * 0.5f)
                    currentRotDeg = rotDeg
                    view?.apply {
                        translationX = currentTx
                        translationY = currentTy
                        scaleX = currentScale
                        scaleY = currentScale
                        rotation = currentRotDeg
                        invalidateOutline()
                    }
                }
                return true
            }
            MotionEvent.ACTION_POINTER_UP -> {
                if (active && event.pointerCount <= 2) {
                    finish(cancelled = false)
                    tracking = false
                    return true
                }
                if (event.pointerCount <= 2) tracking = false
                return active
            }
            MotionEvent.ACTION_UP -> {
                tracking = false
                if (active) {
                    finish(cancelled = false)
                    return true
                }
                return false
            }
            MotionEvent.ACTION_CANCEL -> {
                tracking = false
                if (active) {
                    finish(cancelled = true)
                    return true
                }
                return false
            }
            else -> return active
        }
    }

    private fun beginPinch(activity: Activity, pageEl: ExactElement): Boolean {
        val web = PageRegistry.webView(pageEl.id) ?: return false
        val decor = activity.window?.decorView as? ViewGroup ?: return false
        if (web.width <= 0 || web.height <= 0) return false

        val density = activity.resources.displayMetrics.density
        val bmpScale = min(1f, 720f / web.width.toFloat())
        val bmpW = (web.width * bmpScale).roundToInt().coerceAtLeast(1)
        val bmpH = (web.height * bmpScale).roundToInt().coerceAtLeast(1)
        val bitmap = try {
            Bitmap.createBitmap(bmpW, bmpH, Bitmap.Config.ARGB_8888)
        } catch (_: OutOfMemoryError) {
            return false
        }
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.WHITE)
        canvas.scale(bmpScale, bmpScale)
        canvas.translate(-web.scrollX.toFloat(), -web.scrollY.toFloat())
        web.draw(canvas)

        val container = FrameLayout(activity).apply {
            isClickable = false
            isFocusable = false
            clipChildren = false
        }
        val radiusPx = 22f * density
        val img = ImageView(activity).apply {
            setImageBitmap(bitmap)
            scaleType = ImageView.ScaleType.FIT_XY
            clipToOutline = true
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    val s = currentScale.coerceIn(0.15f, 1f)
                    val cardScale = (target?.frame?.width()?.let { (it * density) / pageWidthPx.coerceAtLeast(1f) } ?: 0.45f).coerceIn(0.15f, 0.95f)
                    val p = ((1f - s) / (1f - cardScale)).coerceIn(0f, 1f)
                    val corner = (radiusPx * p) / s.coerceAtLeast(cardScale)
                    outline.setRoundRect(0, 0, view.width, view.height, corner)
                }
            }
        }
        val topPx = ((pageEl.data("top")?.toFloatOrNull() ?: 0f) * density).roundToInt().coerceAtLeast(0)
        val viewW = web.width.coerceAtLeast(1)
        val viewH = web.height.coerceAtLeast(1)
        val lp = FrameLayout.LayoutParams(viewW, viewH).apply {
            topMargin = topPx
        }
        container.addView(img, lp)
        decor.addView(container, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

        overlay = container
        snapshotView = img
        snapshotBitmap = bitmap
        pageTopPx = topPx.toFloat()
        pageWidthPx = viewW.toFloat()
        pageHeightPx = viewH.toFloat()
        active = true
        currentScale = 1f
        currentTx = 0f
        currentTy = 0f
        currentRotDeg = 0f
        stage?.click()
        return true
    }

    private fun finish(cancelled: Boolean) {
        if (!active || settling) return
        settling = true
        val activity = activityRef?.get()
        val commit = !cancelled && currentScale <= 0.75f && button?.isLive == true
        if (commit) button?.click()

        val view = snapshotView
        val container = overlay
        if (view == null || container == null || activity == null) {
            cleanup()
            return
        }

        if (isReducedMotion()) {
            val endAlpha = if (commit) 0f else 1f
            view.animate().alpha(endAlpha).setDuration(120L).withEndAction {
                stage?.click()
                cleanup()
            }.start()
            return
        }

        val density = activity.resources.displayMetrics.density
        val rootW = pageWidthPx.coerceAtLeast(1f)
        val rootCenterY = pageTopPx + pageHeightPx * 0.5f
        var targetTx = 0f
        var targetTy = 0f
        var targetScale = 1f
        if (commit) {
            val slot = target?.frame
            if (slot != null && slot.width() > 1f && slot.height() > 1f) {
                val sx = slot.left * density
                val sy = slot.top * density
                val sw = slot.width() * density
                val sh = slot.height() * density
                targetScale = (sw / rootW).coerceIn(0.15f, 1f)
                targetTx = (sx + sw * 0.5f) - rootW * 0.5f
                targetTy = (sy + sh * 0.5f) - rootCenterY
            } else {
                targetScale = 0.45f
            }
        }

        // Critically-damped spring matching iOS CASpringAnimation(mass=1, stiffness=420, damping=41).
        val omega = sqrt(420.0)
        val fromTx = currentTx; val fromTy = currentTy
        val fromScale = currentScale; val fromRot = currentRotDeg
        val startNs = System.nanoTime()

        val choreo = Choreographer.getInstance()
        val frameCb = object : Choreographer.FrameCallback {
            override fun doFrame(frameTimeNanos: Long) {
                val t = ((frameTimeNanos - startNs) / 1_000_000_000.0).coerceAtLeast(0.0)
                val decay = exp(-omega * t) * (1.0 + omega * t)
                val progress = (1.0 - decay).toFloat().coerceIn(0f, 1f)
                currentTx = fromTx + (targetTx - fromTx) * progress
                currentTy = fromTy + (targetTy - fromTy) * progress
                currentScale = fromScale + (targetScale - fromScale) * progress
                currentRotDeg = fromRot * (1f - progress)
                view.translationX = currentTx
                view.translationY = currentTy
                view.scaleX = currentScale
                view.scaleY = currentScale
                view.rotation = currentRotDeg
                view.invalidateOutline()

                val settled = t >= 0.36 || (
                    abs(currentTx - targetTx) < 0.5f &&
                    abs(currentTy - targetTy) < 0.5f &&
                    abs(currentScale - targetScale) < 0.002f &&
                    abs(currentRotDeg) < 0.1f
                )
                if (settled) {
                    springCallback = null
                    completeSettle(commit)
                } else {
                    choreo.postFrameCallback(this)
                }
            }
        }
        springCallback = frameCb
        choreo.postFrameCallback(frameCb)
    }

    private fun completeSettle(commit: Boolean) {
        if (!settling) return
        val host = overlay
        if (commit && target?.data("active") != "true" && host != null) {
            awaitingReady = true
            readyFallback?.let { host.removeCallbacks(it) }
            val fallback = Runnable { commitHandoff() }
            readyFallback = fallback
            host.postDelayed(fallback, 180L)
            return
        }
        commitHandoff()
    }

    private fun commitHandoff() {
        val host = overlay
        readyFallback?.let { host?.removeCallbacks(it) }
        readyFallback = null
        awaitingReady = false
        if (!settling || awaitingCommit) return
        awaitingCommit = true
        commitFallback?.let { host?.removeCallbacks(it) }
        val fallback = Runnable { cleanup() }
        commitFallback = fallback
        host?.postDelayed(fallback, 150L)
        stage?.click()
        if (host == null) cleanup()
    }

    private fun abort() {
        val wasActive = active && !awaitingCommit
        cleanup()
        if (wasActive) stage?.click()
    }

    private fun cleanup() {
        springCallback?.let { Choreographer.getInstance().removeFrameCallback(it) }
        springCallback = null
        readyFallback?.let { overlay?.removeCallbacks(it) }
        readyFallback = null
        commitFallback?.let { overlay?.removeCallbacks(it) }
        commitFallback = null
        awaitingReady = false
        awaitingCommit = false
        (overlay?.parent as? ViewGroup)?.removeView(overlay)
        overlay = null
        snapshotView = null
        snapshotBitmap?.recycle()
        snapshotBitmap = null
        active = false
        tracking = false
        settling = false
    }

    private class ProxyCallback(
        private val base: Window.Callback,
        private val onTouch: (MotionEvent) -> Boolean,
    ) : Window.Callback by base {
        override fun dispatchTouchEvent(event: MotionEvent): Boolean =
            onTouch(event) || base.dispatchTouchEvent(event)
    }
}
