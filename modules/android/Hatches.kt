package exact.app

import dev.exact.canvas.ExactApp
import dev.exact.canvas.ExactElement
import dev.exact.canvas.ExactHatches

/** Exact Browser's Android access hatches: WebView configuration and two-finger pinch to tabs. */
class Hatches : ExactHatches() {
    private val pinch = TabOverviewPinch()

    override fun app(app: ExactApp) {
        PageRegistry.setActivity(activity)
        pinch.attach(activity)
    }

    override fun element(element: ExactElement) {
        PageRegistry.setActivity(activity)
        pinch.attach(activity)
        when (element.hatch) {
            "page" -> {
                PageRegistry.sync(activity, element)
                pinch.update(element)
            }
            "open-tabs" -> pinch.button = element
            "pinch-stage" -> pinch.stageUpdated(element)
            "pinch-face" -> if (element.data("overview") == "flight") pinch.face = element
            "pinch-target" -> pinch.targetUpdated(element)
        }
    }

    override fun elementEnded(element: ExactElement) {
        if (element.hatch == "page") {
            PageRegistry.ended(element)
            if (pinch.page === element) pinch.detachPage()
        }
        if (pinch.button === element) pinch.button = null
        if (pinch.stage === element) pinch.stage = null
        if (pinch.face === element) pinch.face = null
        if (pinch.target === element) pinch.target = null
    }
}
