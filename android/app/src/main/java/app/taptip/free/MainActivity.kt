package app.taptip.free

import android.annotation.SuppressLint
import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.os.Bundle
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.webkit.ProfileStore
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.max

data class ClickPoint(val x: Double, val y: Double)

class MarkerView(context: Context) : View(context) {
    var points: List<ClickPoint> = emptyList()
    var showMarkers: Boolean = false
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(200, 255, 59, 48) }
    private val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; style = Paint.Style.STROKE; strokeWidth = 3f
    }
    private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; textAlign = Paint.Align.CENTER; textSize = 26f; isFakeBoldText = true
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (!showMarkers) return
        points.forEachIndexed { i, p ->
            val cx = (p.x * width).toFloat()
            val cy = (p.y * height).toFloat()
            canvas.drawCircle(cx, cy, 24f, fill)
            canvas.drawCircle(cx, cy, 24f, stroke)
            canvas.drawText("${i + 1}", cx, cy + 9f, textPaint)
        }
    }
}

@SuppressLint("SetJavaScriptEnabled", "AddJavascriptInterface")
class ClickSession(private val activity: Activity, val index: Int) {
    val title = "任务 ${index + 1}"
    private val prefs = activity.getSharedPreferences("session$index", Context.MODE_PRIVATE)
    val webView = WebView(activity)
    val markerView = MarkerView(activity)
    val container = FrameLayout(activity)

    var address: String = prefs.getString("address", "https://example.com") ?: "https://example.com"
    var interval: Double = prefs.getString("interval", "1.00")?.toDoubleOrNull() ?: 1.0
    var mode: String = prefs.getString("mode", "循环") ?: "循环"
    var maxClicks: Int = prefs.getInt("maxClicks", 0)
    var points: MutableList<ClickPoint> = mutableListOf()
    var history: MutableList<Pair<String, String>> = mutableListOf()
    var running = false
    var editingPoints = false
    var clicks = 0
    var onStateChanged: (() -> Unit)? = null

    init {
        try {
            val arr = JSONArray(prefs.getString("points", "[]"))
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                points.add(ClickPoint(o.getDouble("x"), o.getDouble("y")))
            }
            val h = JSONArray(prefs.getString("history", "[]"))
            for (i in 0 until h.length()) {
                val o = h.getJSONObject(i)
                history.add(o.getString("title") to o.getString("url"))
            }
        } catch (_: Exception) {
        }

        // Each session gets its own persistent WebView profile (cookies,
        // local storage, logins) when the device WebView supports it.
        if (WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
            try {
                val name = "taptip_session_$index"
                ProfileStore.getInstance().getOrCreateProfile(name)
                WebViewCompat.setProfile(webView, name)
            } catch (_: Exception) {
            }
        }
        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(webView, true)

        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            databaseEnabled = true
            loadWithOverviewMode = true
            useWideViewPort = true
            setSupportZoom(true)
            builtInZoomControls = true
            displayZoomControls = false
            mediaPlaybackRequiresUserGesture = false
        }
        webView.webChromeClient = WebChromeClient()
        webView.webViewClient = object : WebViewClient() {
            override fun onPageFinished(view: WebView, url: String) {
                if (url.startsWith("http")) {
                    address = url
                    val item = (view.title ?: url) to url
                    if (history.firstOrNull()?.second == url) history[0] = item
                    else history.add(0, item)
                    while (history.size > 100) history.removeAt(history.lastIndex)
                    save()
                    CookieManager.getInstance().flush()
                }
            }
        }
        webView.addJavascriptInterface(Bridge(), "TapTipBridge")

        container.addView(webView, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        markerView.isClickable = false
        container.addView(markerView, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        refreshMarkers()
        loadPage()
    }

    inner class Bridge {
        @JavascriptInterface
        fun onCount(count: Int) {
            activity.runOnUiThread {
                clicks = count
                onStateChanged?.invoke()
            }
        }

        @JavascriptInterface
        fun onFinished(count: Int) {
            activity.runOnUiThread {
                clicks = count
                running = false
                onStateChanged?.invoke()
                Toast.makeText(activity, "$title 连点完成，共 $count 次", Toast.LENGTH_SHORT).show()
            }
        }
    }

    fun refreshMarkers() {
        markerView.points = points
        markerView.showMarkers = editingPoints
        markerView.invalidate()
    }

    fun save() {
        val arr = JSONArray()
        points.forEach { arr.put(JSONObject().put("x", it.x).put("y", it.y)) }
        val h = JSONArray()
        history.forEach { h.put(JSONObject().put("title", it.first).put("url", it.second)) }
        prefs.edit()
            .putString("address", address)
            .putString("interval", interval.toString())
            .putString("mode", mode)
            .putInt("maxClicks", maxClicks)
            .putString("points", arr.toString())
            .putString("history", h.toString())
            .apply()
    }

    fun normalizedAddress(): String {
        var text = address.trim()
        if (text.isEmpty()) text = "https://example.com"
        if (!text.startsWith("http://") && !text.startsWith("https://")) text = "https://$text"
        return text
    }

    fun loadPage() {
        address = normalizedAddress()
        save()
        webView.loadUrl(address)
    }

    fun addPoint(x: Double, y: Double) {
        points.add(ClickPoint(x.coerceIn(0.0, 1.0), y.coerceIn(0.0, 1.0)))
        save()
        refreshMarkers()
        onStateChanged?.invoke()
    }

    fun start() {
        if (points.isEmpty()) {
            Toast.makeText(activity, "$title 还没有点位，先放大添加点位", Toast.LENGTH_SHORT).show()
            return
        }
        save()
        editingPoints = false
        refreshMarkers()
        clicks = 0
        running = true
        val pts = points.joinToString(",") { "{x:${it.x},y:${it.y}}" }
        val js = """
            (function(){
              if (window.__tapTipTimer) { clearInterval(window.__tapTipTimer); }
              var points = [$pts];
              var mode = "$mode";
              var intervalMs = Math.max(10, ${max(0.01, interval)} * 1000);
              var maxClicks = $maxClicks;
              var count = 0;
              var idx = 0;
              function fire(p){
                var x = p.x * window.innerWidth;
                var y = p.y * window.innerHeight;
                var el = document.elementFromPoint(x, y);
                if (!el) return;
                ['pointerdown','mousedown','pointerup','mouseup','click'].forEach(function(type){
                  var ev;
                  try { ev = new PointerEvent(type, {bubbles:true, cancelable:true, clientX:x, clientY:y, pointerId:1, pointerType:'touch', isPrimary:true}); }
                  catch(e) { ev = new MouseEvent(type, {bubbles:true, cancelable:true, clientX:x, clientY:y}); }
                  el.dispatchEvent(ev);
                });
              }
              function tick(){
                if (mode === '单点') { fire(points[0]); }
                else if (mode === '同时') { points.forEach(fire); }
                else if (mode === '随机') { fire(points[Math.floor(Math.random()*points.length)]); }
                else { fire(points[idx % points.length]); idx++; }
                count++;
                if (count % 10 === 0 && window.TapTipBridge) TapTipBridge.onCount(count);
                if (maxClicks > 0 && count >= maxClicks) {
                  clearInterval(window.__tapTipTimer);
                  window.__tapTipTimer = null;
                  if (window.TapTipBridge) TapTipBridge.onFinished(count);
                }
              }
              window.__tapTipTimer = setInterval(tick, intervalMs);
            })();
        """.trimIndent()
        webView.evaluateJavascript(js, null)
        onStateChanged?.invoke()
    }

    fun stop() {
        running = false
        webView.evaluateJavascript(
            "if(window.__tapTipTimer){clearInterval(window.__tapTipTimer);window.__tapTipTimer=null;}", null)
        onStateChanged?.invoke()
    }
}

class MainActivity : Activity() {
    private lateinit var sessions: List<ClickSession>
    private lateinit var root: FrameLayout
    private lateinit var gridRoot: LinearLayout
    private var editorRoot: View? = null
    private val headerLabels = mutableListOf<TextView>()
    private val toggleButtons = mutableListOf<Button>()
    private val placeholders = mutableListOf<TextView>()
    private var expandedIndex = -1

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun smallButton(text: String, onClick: () -> Unit): Button =
        Button(this).apply {
            this.text = text
            textSize = 12f
            minWidth = 0
            minimumWidth = 0
            setPadding(dp(8), 0, dp(8), 0)
            setOnClickListener { onClick() }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sessions = (0..3).map { ClickSession(this, it) }
        sessions.forEach { s -> s.onStateChanged = { refreshHeaders() } }

        root = FrameLayout(this)
        gridRoot = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }

        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(4), dp(6), dp(4))
        }
        topBar.addView(TextView(this).apply {
            text = "免费连点器"; textSize = 16f; setTypeface(typeface, android.graphics.Typeface.BOLD)
        }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        topBar.addView(smallButton("全部开始") { sessions.forEach { it.start() }; refreshHeaders() })
        topBar.addView(smallButton("全部停止") { sessions.forEach { it.stop() }; refreshHeaders() })
        gridRoot.addView(topBar)

        for (row in 0..1) {
            val rowLayout = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            for (col in 0..1) {
                val index = row * 2 + col
                rowLayout.addView(makePanel(index),
                    LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f))
            }
            gridRoot.addView(rowLayout,
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        }
        root.addView(gridRoot, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        setContentView(root)
        refreshHeaders()
    }

    private fun makePanel(index: Int): View {
        val session = sessions[index]
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(2), dp(2), dp(2), dp(2))
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val label = TextView(this).apply { textSize = 12f }
        headerLabels.add(label)
        header.addView(label, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        val toggle = smallButton("开始") {
            if (session.running) session.stop() else session.start()
            refreshHeaders()
        }
        toggleButtons.add(toggle)
        header.addView(toggle)
        header.addView(smallButton("放大") { openEditor(index) })
        panel.addView(header)

        val slot = FrameLayout(this)
        val placeholder = TextView(this).apply {
            text = "正在放大设置"
            gravity = Gravity.CENTER
            visibility = View.GONE
            setBackgroundColor(Color.argb(30, 0, 0, 0))
        }
        placeholders.add(placeholder)
        slot.addView(session.container, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        slot.addView(placeholder, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        panel.addView(slot, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        return panel
    }

    private fun refreshHeaders() {
        sessions.forEachIndexed { i, s ->
            headerLabels.getOrNull(i)?.text =
                "${s.title} · ${s.clicks} 次${if (s.running) " · 运行中" else ""}"
            toggleButtons.getOrNull(i)?.text = if (s.running) "停止" else "开始"
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun openEditor(index: Int) {
        if (editorRoot != null) return
        expandedIndex = index
        val session = sessions[index]
        placeholders[index].visibility = View.VISIBLE
        (session.container.parent as? ViewGroup)?.removeView(session.container)

        val editor = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
            setPadding(dp(6), dp(4), dp(6), dp(4))
        }

        val titleBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
        }
        titleBar.addView(TextView(this).apply {
            text = session.title; textSize = 16f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
        }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        lateinit var settingsBox: LinearLayout
        titleBar.addView(smallButton("隐藏设置") {
            settingsBox.visibility =
                if (settingsBox.visibility == View.VISIBLE) View.GONE else View.VISIBLE
        })
        titleBar.addView(smallButton("返回四宫格") { closeEditor() })
        editor.addView(titleBar)

        val webSlot = FrameLayout(this)
        webSlot.addView(session.container, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        editor.addView(webSlot, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        // Tap on webpage adds a point while in point-adding mode.
        session.webView.setOnTouchListener { v, event ->
            if (session.editingPoints && event.action == MotionEvent.ACTION_UP) {
                session.addPoint(
                    (event.x / v.width).toDouble(),
                    (event.y / v.height).toDouble())
                true
            } else false
        }

        settingsBox = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val scroll = ScrollView(this)
        scroll.addView(settingsBox)
        editor.addView(scroll, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(300)))

        fun row(): LinearLayout = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(3), 0, dp(3))
        }

        val addressRow = row()
        val addressInput = EditText(this).apply {
            setText(session.address); hint = "输入网址"; textSize = 14f
            setSingleLine(true)
        }
        addressRow.addView(addressInput,
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        addressRow.addView(smallButton("打开") {
            session.address = addressInput.text.toString(); session.loadPage()
        })
        settingsBox.addView(addressRow)

        val navRow = row()
        navRow.addView(smallButton("后退") { if (session.webView.canGoBack()) session.webView.goBack() })
        navRow.addView(smallButton("前进") { if (session.webView.canGoForward()) session.webView.goForward() })
        navRow.addView(smallButton("刷新") { session.webView.reload() })
        navRow.addView(smallButton("浏览记录") { showHistory(session, addressInput) })
        settingsBox.addView(navRow)

        val modeRow = row()
        modeRow.addView(TextView(this).apply { text = "模式 " })
        listOf("单点", "循环", "随机", "同时").forEach { m ->
            modeRow.addView(smallButton(m) {
                session.mode = m; session.save()
                Toast.makeText(this, "模式：$m", Toast.LENGTH_SHORT).show()
            })
        }
        settingsBox.addView(modeRow)

        val intervalRow = row()
        intervalRow.addView(TextView(this).apply { text = "间隔(秒) " })
        val intervalInput = EditText(this).apply {
            setText(String.format("%.2f", session.interval)); textSize = 14f
            inputType = android.text.InputType.TYPE_CLASS_NUMBER or
                android.text.InputType.TYPE_NUMBER_FLAG_DECIMAL
        }
        intervalRow.addView(intervalInput,
            LinearLayout.LayoutParams(dp(80), ViewGroup.LayoutParams.WRAP_CONTENT))
        listOf(0.01, 0.05, 0.10, 0.50, 1.00).forEach { preset ->
            intervalRow.addView(smallButton(String.format("%.2f", preset)) {
                session.interval = preset; session.save()
                intervalInput.setText(String.format("%.2f", preset))
            })
        }
        settingsBox.addView(intervalRow)

        val maxRow = row()
        maxRow.addView(TextView(this).apply { text = "最大次数(0=不限) " })
        val maxInput = EditText(this).apply {
            setText(session.maxClicks.toString()); textSize = 14f
            inputType = android.text.InputType.TYPE_CLASS_NUMBER
        }
        maxRow.addView(maxInput,
            LinearLayout.LayoutParams(dp(90), ViewGroup.LayoutParams.WRAP_CONTENT))
        settingsBox.addView(maxRow)

        val pointRow = row()
        val pointLabel = TextView(this).apply { text = "点位 ${session.points.size} 个 " }
        session.onStateChanged = {
            refreshHeaders()
            pointLabel.text = "点位 ${session.points.size} 个 "
        }
        pointRow.addView(pointLabel)
        pointRow.addView(smallButton("添加点位") {
            session.editingPoints = true; session.refreshMarkers()
            Toast.makeText(this, "点击网页添加点位", Toast.LENGTH_SHORT).show()
        })
        pointRow.addView(smallButton("操作网页") {
            session.editingPoints = false; session.refreshMarkers()
        })
        pointRow.addView(smallButton("撤销") {
            if (session.points.isNotEmpty()) {
                session.points.removeAt(session.points.lastIndex)
                session.save(); session.refreshMarkers()
                pointLabel.text = "点位 ${session.points.size} 个 "
            }
        })
        pointRow.addView(smallButton("清空") {
            session.points.clear(); session.save(); session.refreshMarkers()
            pointLabel.text = "点位 0 个 "
        })
        settingsBox.addView(pointRow)

        val runRow = row()
        runRow.addView(smallButton("开始连点") {
            session.interval = max(0.01, intervalInput.text.toString().toDoubleOrNull() ?: 1.0)
            session.maxClicks = maxInput.text.toString().toIntOrNull() ?: 0
            session.address = addressInput.text.toString()
            session.start(); refreshHeaders()
        })
        runRow.addView(smallButton("停止") { session.stop(); refreshHeaders() })
        settingsBox.addView(runRow)

        editorRoot = editor
        root.addView(editor, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
    }

    private fun showHistory(session: ClickSession, addressInput: EditText) {
        if (session.history.isEmpty()) {
            Toast.makeText(this, "暂无浏览记录", Toast.LENGTH_SHORT).show()
            return
        }
        val labels = session.history.map { "${it.first}\n${it.second}" }.toTypedArray()
        AlertDialog.Builder(this)
            .setTitle("${session.title}浏览记录")
            .setItems(labels) { _, which ->
                session.address = session.history[which].second
                addressInput.setText(session.address)
                session.loadPage()
            }
            .setNegativeButton("清空记录") { _, _ ->
                session.history.clear(); session.save()
            }
            .setPositiveButton("关闭", null)
            .show()
    }

    private fun closeEditor() {
        val index = expandedIndex
        if (index < 0) return
        val session = sessions[index]
        session.editingPoints = false
        session.refreshMarkers()
        session.webView.setOnTouchListener(null)
        session.onStateChanged = { refreshHeaders() }
        (session.container.parent as? ViewGroup)?.removeView(session.container)
        // Put the webview back into its grid slot (the placeholder's parent).
        val slot = placeholders[index].parent as FrameLayout
        slot.addView(session.container, 0, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        placeholders[index].visibility = View.GONE
        editorRoot?.let { root.removeView(it) }
        editorRoot = null
        expandedIndex = -1
        refreshHeaders()
    }

    override fun onBackPressed() {
        if (editorRoot != null) closeEditor() else super.onBackPressed()
    }

    override fun onPause() {
        super.onPause()
        CookieManager.getInstance().flush()
        sessions.forEach { it.save() }
    }
}
