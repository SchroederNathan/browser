package exact.app

import dev.exact.canvas.ExactModule
import dev.exact.canvas.ExactReply
import org.json.JSONObject

/**
 * Exact Browser's Android native data module: live WebView tab screenshots, native Find on Page,
 * page inset sync, and reload/history fallback for unpartitioned Android WebViews.
 */
class Module : ExactModule() {
    override fun later(request: JSONObject, reply: ExactReply) {
        PageRegistry.setActivity(context.activity)
        val frameId = request.optString("frameId", "")
        when (request.optString("op", "")) {
            "captureTab" -> {
                val path = request.optString("path", "")
                PageRegistry.captureTab(context.application, context.agent, frameId, path, reply)
            }
            "find" -> {
                val query = request.optString("query", "")
                PageRegistry.find(frameId, query, reply)
            }
            "findNext" -> {
                val forward = request.optBoolean("forward", true)
                PageRegistry.findNext(frameId, forward, reply)
            }
            "findClear" -> {
                PageRegistry.findClear(frameId)
                reply.send(JSONObject().put("ok", true))
            }
            "reload" -> {
                val ok = PageRegistry.reload(frameId)
                reply.send(JSONObject().put("ok", ok))
            }
            "history" -> {
                val delta = request.optInt("delta", 0)
                val ok = PageRegistry.traverseHistory(frameId, delta)
                reply.send(JSONObject().put("ok", ok))
            }
            "syncInsets" -> {
                PageRegistry.syncInsets(frameId)
                reply.send(JSONObject().put("ok", true))
            }
            "pageLoaded" -> {
                reply.send(PageRegistry.pageLoaded(frameId))
            }
            else -> reply.send(JSONObject().put("ok", false))
        }
    }
}
