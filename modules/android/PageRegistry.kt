package exact.app

import android.app.Activity
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import dev.exact.canvas.ExactElement
import dev.exact.canvas.ExactReply
import dev.exact.canvas.Natives
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.lang.ref.WeakReference
import java.util.WeakHashMap
import java.util.concurrent.Executors
import kotlin.math.min
import kotlin.math.roundToInt

internal class PageState {
    var defaultUserAgent: String? = null
    var desktopMode: Boolean = false
    var active: Boolean? = null
    var covered: Boolean? = null
    var topDp: Float = Float.NaN
    var homeDp: Float = Float.NaN
    var barDp: Float = Float.NaN
    var findListenerInstalled: Boolean = false
    var findQuery: String = ""
    var lastActive: Int = 0
    var lastTotal: Int = 0
    var pendingFind: ExactReply? = null
    var pendingFindTimeout: Runnable? = null
}

/**
 * Tracks live Android WebViews mounted for `hatch="page"` elements and provides
 * desktop UA switching, bottom scroll clearance, Find on Page, and off-thread PNG capture.
 */
internal object PageRegistry {
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor { r ->
        Thread(r, "exact-browser-capture").apply { isDaemon = true }
    }
    private val byFrame = LinkedHashMap<String, WeakReference<WebView>>()
    private val states = WeakHashMap<WebView, PageState>()
    private var lastActivity: WeakReference<Activity>? = null

    fun setActivity(activity: Activity?) {
        lastActivity = activity?.let { WeakReference(it) }
    }

    fun webView(frameId: String): WebView? {
        val existing = byFrame[frameId]?.get()
        if (existing != null && existing.parent != null) return existing
        val activity = lastActivity?.get() ?: return existing
        return bind(activity, frameId, null, null, null)
    }

    fun sync(activity: Activity?, element: ExactElement) {
        if (activity != null) setActivity(activity)
        val act = activity ?: lastActivity?.get() ?: return
        val frameId = element.id
        if (frameId.isEmpty()) return
        val expectedUrl = element.data("url")
        val expectedSrc = element.data("src")
        val isActive = element.data("active")?.let { it == "true" }
        val web = bind(act, frameId, expectedUrl, expectedSrc, isActive)
        if (web == null) {
            act.window?.decorView?.post {
                if (element.isLive) {
                    bind(act, frameId, element.data("url"), element.data("src"), element.data("active")?.let { it == "true" })
                        ?.let { apply(it, element) }
                }
            }
            return
        }
        apply(web, element)
    }

    fun ended(element: ExactElement) {
        val removed = byFrame.remove(element.id)?.get()
        if (removed != null) {
            if (removed.tag == element.id) removed.tag = null
            states.remove(removed)?.let { cancelPendingFind(it) }
        }
    }

    private fun normalizeUrl(raw: String?): String =
        (raw ?: "").trim().trimEnd('/')

    private fun urlMatches(web: WebView, expected: String?): Boolean {
        val want = normalizeUrl(expected)
        if (want.isEmpty()) return false
        return normalizeUrl(web.url) == want || normalizeUrl(web.originalUrl) == want
    }

    private fun bind(
        activity: Activity,
        frameId: String,
        expectedUrl: String?,
        expectedSrc: String?,
        isActive: Boolean?,
    ): WebView? {
        val existing = byFrame[frameId]?.get()
        if (existing != null && existing.parent != null) return existing
        val natives = findNatives(activity.window?.decorView) ?: return null
        val claimed = HashSet<WebView>()
        val deadKeys = ArrayList<String>()
        for ((k, ref) in byFrame) {
            val v = ref.get()
            if (v == null || v.parent == null) deadKeys.add(k)
            else claimed.add(v)
        }
        for (k in deadKeys) byFrame.remove(k)

        val candidates = ArrayList<WebView>()
        for (i in 0 until natives.childCount) {
            val child = natives.getChildAt(i)
            if (child is WebView) {
                if (child.tag == frameId) {
                    byFrame[frameId] = WeakReference(child)
                    return child
                }
                if (child !in claimed) candidates.add(child)
            }
        }
        if (candidates.isEmpty()) return null

        val chosen =
            candidates.firstOrNull { urlMatches(it, expectedUrl) }
                ?: candidates.firstOrNull { urlMatches(it, expectedSrc) }
                ?: when (isActive) {
                    true -> candidates.firstOrNull { it.translationX >= -10f }
                    false -> candidates.firstOrNull { it.translationX < -10f }
                    null -> null
                }
                ?: candidates.first()

        chosen.tag = frameId
        byFrame[frameId] = WeakReference(chosen)
        return chosen
    }

    private fun findNatives(view: View?): Natives? {
        if (view is Natives) return view
        if (view is ViewGroup) {
            for (i in 0 until view.childCount) {
                val found = findNatives(view.getChildAt(i))
                if (found != null) return found
            }
        }
        return null
    }

    private fun stateOf(web: WebView): PageState =
        states.getOrPut(web) { PageState() }

    private fun apply(web: WebView, element: ExactElement) {
        val state = stateOf(web)
        if (state.defaultUserAgent == null) {
            state.defaultUserAgent = web.settings.userAgentString
        }
        val desktop = element.data("desktop") == "true"
        if (state.desktopMode != desktop) {
            state.desktopMode = desktop
            val baseUa = state.defaultUserAgent ?: web.settings.userAgentString
            web.settings.userAgentString = if (desktop) desktopUserAgent(baseUa) else baseUa
            web.settings.useWideViewPort = true
            web.settings.loadWithOverviewMode = desktop
            web.reload()
        }

        val isActive = element.data("active") != "false"
        val isCovered = element.data("covered") == "true"
        val activeChanged = state.active != isActive
        if (element.isNew || activeChanged || state.covered != isCovered) {
            state.active = isActive
            state.covered = isCovered
            if (activeChanged && isActive) {
                if (web.visibility != View.VISIBLE) web.visibility = View.VISIBLE
                web.post { web.invalidate() }
            }
            val interactive = isActive && !isCovered
            web.importantForAccessibility =
                if (interactive) View.IMPORTANT_FOR_ACCESSIBILITY_YES
                else View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            web.isFocusable = interactive
            web.isFocusableInTouchMode = interactive
            if (!interactive && web.hasFocus()) web.clearFocus()
        }

        val top = element.data("top")?.toFloatOrNull() ?: 0f
        val home = element.data("home")?.toFloatOrNull() ?: 0f
        val bar = element.data("bar")?.toFloatOrNull() ?: 0f
        if (element.isNew || state.topDp != top || state.homeDp != home || state.barDp != bar) {
            state.topDp = top
            state.homeDp = home
            state.barDp = bar
            injectInsets(web, bar)
        }
    }

    fun syncInsets(frameId: String) {
        val web = webView(frameId) ?: return
        val state = stateOf(web)
        val bar = if (state.barDp.isFinite()) state.barDp else 0f
        injectInsets(web, bar)
    }

    fun pageLoaded(frameId: String): JSONObject {
        val web = webView(frameId) ?: return JSONObject()
            .put("ok", false)
            .put("url", "")
            .put("title", "")
            .put("canGoBack", false)
            .put("canGoForward", false)
        val state = stateOf(web)
        val bar = if (state.barDp.isFinite()) state.barDp else 0f
        injectInsets(web, bar)
        web.post { web.invalidate() }
        main.postDelayed({ web.invalidate() }, 200L)
        main.postDelayed({ web.invalidate() }, 700L)
        return JSONObject()
            .put("ok", true)
            .put("url", web.url ?: "")
            .put("title", web.title ?: "")
            .put("canGoBack", web.canGoBack())
            .put("canGoForward", web.canGoForward())
    }

    private fun injectInsets(web: WebView, barDp: Float) {
        val bar = barDp.coerceAtLeast(0f).roundToInt()
        val js = """
            (function(){
              var id='__exact_android_insets';
              var el=document.getElementById(id);
              if(!el){el=document.createElement('style');el.id=id;(document.head||document.documentElement).appendChild(el);}
              el.textContent='html{scroll-padding-bottom:${bar}px;}body{padding-bottom:${bar}px;}';
            })();
        """.trimIndent()
        web.evaluateJavascript(js, null)
    }

    private fun desktopUserAgent(mobileUa: String): String {
        val linux = mobileUa
            .replace(Regex("\\(Linux;\\s*Android[^)]*\\)"), "(X11; Linux x86_64)")
            .replace(Regex(";\\s*wv\\)"), ")")
            .replace("Mobile ", "")
            .replace(" Mobile", "")
        return if (linux == mobileUa) {
            "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"
        } else {
            linux
        }
    }

    fun reload(frameId: String): Boolean {
        val web = webView(frameId) ?: return false
        web.reload()
        return true
    }

    fun traverseHistory(frameId: String, delta: Int): Boolean {
        val web = webView(frameId) ?: return false
        return when {
            delta < 0 && web.canGoBack() -> { web.goBack(); true }
            delta > 0 && web.canGoForward() -> { web.goForward(); true }
            else -> false
        }
    }

    fun find(frameId: String, query: String, reply: ExactReply) {
        val web = webView(frameId)
        if (web == null) {
            reply.send(findPayload(0, 0, query))
            return
        }
        val state = stateOf(web)
        cancelPendingFind(state)
        state.findQuery = query
        if (query.isEmpty()) {
            state.lastActive = 0
            state.lastTotal = 0
            web.clearMatches()
            reply.send(findPayload(0, 0, ""))
            return
        }
        installFindListener(web, state)
        armPendingFind(state, reply, timeoutMs = 3000L, fallbackToLast = false)
        web.findAllAsync(query)
    }

    fun findNext(frameId: String, forward: Boolean, reply: ExactReply) {
        val web = webView(frameId)
        if (web == null) {
            reply.send(findPayload(0, 0, ""))
            return
        }
        val state = stateOf(web)
        cancelPendingFind(state)
        if (state.findQuery.isEmpty() || state.lastTotal <= 0) {
            reply.send(findPayload(0, 0, state.findQuery))
            return
        }
        if (state.lastTotal == 1) {
            web.findNext(forward)
            reply.send(findPayload(1, 1, state.findQuery))
            return
        }
        installFindListener(web, state)
        armPendingFind(state, reply, timeoutMs = 800L, fallbackToLast = true)
        web.findNext(forward)
    }

    fun findClear(frameId: String) {
        val web = webView(frameId) ?: return
        val state = stateOf(web)
        cancelPendingFind(state)
        state.findQuery = ""
        state.lastActive = 0
        state.lastTotal = 0
        web.clearMatches()
    }

    private fun findPayload(active: Int, total: Int, query: String): JSONObject =
        JSONObject().put("active", active).put("total", total).put("query", query)

    private fun installFindListener(web: WebView, state: PageState) {
        if (state.findListenerInstalled) return
        state.findListenerInstalled = true
        web.setFindListener { activeOrdinal, numberOfMatches, isDone ->
            val active = if (numberOfMatches > 0) activeOrdinal + 1 else 0
            state.lastActive = active
            state.lastTotal = numberOfMatches
            if (!isDone) return@setFindListener
            val pending = state.pendingFind ?: return@setFindListener
            state.pendingFind = null
            state.pendingFindTimeout?.let { main.removeCallbacks(it) }
            state.pendingFindTimeout = null
            pending.send(findPayload(active, numberOfMatches, state.findQuery))
        }
    }

    private fun armPendingFind(state: PageState, reply: ExactReply, timeoutMs: Long, fallbackToLast: Boolean) {
        state.pendingFind = reply
        val expectedQuery = state.findQuery
        val timeout = Runnable {
            val pending = state.pendingFind ?: return@Runnable
            state.pendingFind = null
            state.pendingFindTimeout = null
            if (fallbackToLast && state.findQuery == expectedQuery) {
                pending.send(findPayload(state.lastActive, state.lastTotal, expectedQuery))
            } else {
                pending.send(findPayload(state.lastActive, state.lastTotal, expectedQuery))
            }
        }
        state.pendingFindTimeout = timeout
        main.postDelayed(timeout, timeoutMs)
    }

    private fun cancelPendingFind(state: PageState) {
        state.pendingFindTimeout?.let { main.removeCallbacks(it) }
        state.pendingFindTimeout = null
        // Empty query sentinel tells Contract this reply was superseded by a newer search.
        state.pendingFind?.send(findPayload(0, 0, ""))
        state.pendingFind = null
    }

    fun captureTab(appContext: Context, isAgent: Boolean, frameId: String, appPath: String, reply: ExactReply) {
        val web = webView(frameId)
        if (web == null || web.width <= 0 || web.height <= 0) {
            reply.send(JSONObject().put("ok", false).put("path", ""))
            return
        }
        val dir = resolveAppCacheDir(appContext, isAgent)
        if (dir == null) {
            reply.send(JSONObject().put("ok", false).put("path", ""))
            return
        }
        val relName = appPath.removePrefix("app:/cache/")
        if (relName.isEmpty() || relName.contains("/") || relName.contains("..")) {
            reply.send(JSONObject().put("ok", false).put("path", ""))
            return
        }
        val scale = min(1f, 540f / web.width.toFloat())
        val targetW = (web.width * scale).roundToInt().coerceAtLeast(1)
        val targetH = (web.height * scale).roundToInt().coerceAtLeast(1)
        val bitmap = try {
            Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
        } catch (_: OutOfMemoryError) {
            reply.send(JSONObject().put("ok", false).put("path", ""))
            return
        }
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.WHITE)
        canvas.scale(scale, scale)
        canvas.translate(-web.scrollX.toFloat(), -web.scrollY.toFloat())
        try {
            web.draw(canvas)
        } catch (_: Throwable) {
            bitmap.recycle()
            reply.send(JSONObject().put("ok", false).put("path", ""))
            return
        }
        web.post { web.invalidate() }

        io.execute {
            try {
                dir.mkdirs()
                val dest = File(dir, relName)
                val tmp = File(dir, "$relName.tmp")
                FileOutputStream(tmp).use { out ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 90, out)
                }
                if (!tmp.renameTo(dest)) {
                    tmp.copyTo(dest, overwrite = true)
                    tmp.delete()
                }
                reply.send(JSONObject().put("ok", true).put("path", appPath))
            } catch (_: Throwable) {
                reply.send(JSONObject().put("ok", false).put("path", ""))
            } finally {
                bitmap.recycle()
            }
        }
    }

    private fun resolveAppCacheDir(appContext: Context, isAgent: Boolean): File? {
        if (isAgent || System.getenv("EXACT_AGENT") != null) return null
        val base = System.getenv("XDG_CACHE_HOME")?.takeIf { it.isNotEmpty() }
            ?: appContext.cacheDir.absolutePath
        return File(base, "exact/${appContext.packageName}/cache")
    }
}
