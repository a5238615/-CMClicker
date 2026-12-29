import SwiftUI
import WebKit

// MARK: - Independent click session (one webpage + one task)

struct HistoryItem: Codable, Identifiable {
    var id: String { url + "|" + String(date.timeIntervalSince1970) }
    let url: String
    let title: String
    let date: Date
}

final class ClickSession: NSObject, ObservableObject, Identifiable, UIGestureRecognizerDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    let id: Int
    let webView: WKWebView

    @Published var address: String
    @Published var interval: Double
    @Published var maxClicks: Int
    @Published var mode: String
    @Published var running = false
    @Published var clicks = 0
    @Published var points: [CGPoint]
    @Published var editingPoints = true
    @Published var status = "打开网页后，点击页面添加连点位置。"
    @Published var history: [HistoryItem] = []

    let modes = ["单点", "循环", "随机", "同时"]

    private var defaultsPrefix: String { "session\(id)." }

    init(index: Int) {
        id = index
        let defaults = UserDefaults.standard
        let prefix = "session\(index)."
        address = defaults.string(forKey: prefix + "address") ?? "https://example.com"
        let savedInterval = defaults.double(forKey: prefix + "interval")
        interval = savedInterval > 0 ? savedInterval : 1.0
        maxClicks = defaults.integer(forKey: prefix + "maxClicks")
        mode = defaults.string(forKey: prefix + "mode") ?? "循环"
        if let data = defaults.data(forKey: prefix + "points"),
           let decoded = try? JSONDecoder().decode([CGPoint].self, from: data),
           !decoded.isEmpty {
            points = decoded
        } else {
            points = [CGPoint(x: 0.5, y: 0.5)]
        }

        if let data = defaults.data(forKey: prefix + "history"),
           let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            history = decoded
        }

        let controller = WKUserContentController()
        controller.addUserScript(
            WKUserScript(source: Self.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller
        configuration.allowsInlineMediaPlayback = true
        // Each session gets its own persistent website data store:
        // cookies, local storage and logins are kept across launches,
        // while the four webpages never interfere with each other.
        let storeKey = prefix + "dataStoreID"
        let storeID: UUID
        if let saved = defaults.string(forKey: storeKey), let uuid = UUID(uuidString: saved) {
            storeID = uuid
        } else {
            storeID = UUID()
            defaults.set(storeID.uuidString, forKey: storeKey)
        }
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: storeID)
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        controller.add(WeakScriptMessageHandler(delegate: self), name: "tapTip")
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = self

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.delegate = self
        tap.cancelsTouchesInView = true
        webView.addGestureRecognizer(tap)

        if let url = URL(string: address) {
            webView.load(URLRequest(url: url))
        }
    }

    var title: String { "任务 \(id + 1)" }

    func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(address, forKey: defaultsPrefix + "address")
        defaults.set(interval, forKey: defaultsPrefix + "interval")
        defaults.set(maxClicks, forKey: defaultsPrefix + "maxClicks")
        defaults.set(mode, forKey: defaultsPrefix + "mode")
        if let data = try? JSONEncoder().encode(points) {
            defaults.set(data, forKey: defaultsPrefix + "points")
        }
    }

    func clearHistory() {
        history.removeAll()
        UserDefaults.standard.removeObject(forKey: defaultsPrefix + "history")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let url = webView.url?.absoluteString, url.hasPrefix("http") else { return }
        let item = HistoryItem(url: url, title: webView.title ?? url, date: Date())
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.history.first?.url == url {
                self.history[0] = item
            } else {
                self.history.insert(item, at: 0)
            }
            if self.history.count > 100 {
                self.history = Array(self.history.prefix(100))
            }
            if let data = try? JSONEncoder().encode(self.history) {
                UserDefaults.standard.set(data, forKey: self.defaultsPrefix + "history")
            }
            self.address = url
            self.saveSettings()
        }
    }

    func loadPage() {
        stop()
        var value = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if !value.lowercased().hasPrefix("http://") && !value.lowercased().hasPrefix("https://") {
            value = "https://" + value
        }
        guard let url = URL(string: value) else {
            status = "网页地址不正确。"
            return
        }
        address = value
        saveSettings()
        webView.load(URLRequest(url: url))
        status = "正在打开网页…"
    }

    func reload() {
        if webView.url == nil {
            loadPage()
        } else {
            webView.reloadFromOrigin()
        }
        status = "正在刷新网页…"
    }

    func addPoint(at location: CGPoint, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let point = CGPoint(
            x: min(max(location.x / size.width, 0), 1),
            y: min(max(location.y / size.height, 0), 1)
        )
        if points.count == 1 && points[0] == CGPoint(x: 0.5, y: 0.5) {
            points = [point]
        } else {
            points.append(point)
        }
        saveSettings()
        status = "已设置 \(points.count) 个点位。"
    }

    func clearPoints() {
        points.removeAll()
        saveSettings()
        status = "点位已清除。"
    }

    func centerPoint() {
        points = [CGPoint(x: 0.5, y: 0.5)]
        saveSettings()
        status = "已恢复为中心点。"
    }

    func start() {
        guard !running else { return }
        guard !points.isEmpty else {
            status = "请先添加至少一个点位。"
            return
        }
        saveSettings()
        editingPoints = false
        clicks = 0
        running = true
        status = "正在连点。"

        let normalized = points.map { ["x": Double($0.x), "y": Double($0.y)] }
        let script = "window.__tapTipStart && window.__tapTipStart(\(json(normalized)), \(max(0.01, interval)), \(maxClicks), '\(mode)');"
        webView.evaluateJavaScript(script) { [weak self] _, error in
            if error != nil {
                self?.running = false
                self?.status = "启动失败：请等网页加载完成后再试。"
            }
        }
    }

    func stop() {
        let wasRunning = running
        running = false
        webView.evaluateJavaScript("window.__tapTipStop && window.__tapTipStop();")
        if wasRunning {
            status = "已停止，共点击 \(clicks) 次。"
        }
    }

    private func json(_ value: [[String: Double]]) -> String {
        guard
            let data = try? JSONSerialization.data(withJSONObject: value),
            let text = String(data: data, encoding: .utf8)
        else {
            return "[]"
        }
        return text
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        guard editingPoints else { return }
        addPoint(at: gesture.location(in: webView), in: webView.bounds.size)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        editingPoints
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard
            let body = message.body as? [String: Any],
            let type = body["type"] as? String
        else {
            return
        }
        let count = (body["count"] as? NSNumber)?.intValue ?? 0
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.clicks = count
            if type == "finished" {
                self.running = false
                self.status = "已完成，共点击 \(count) 次。"
            }
        }
    }

    private static let script = #"""
    (function() {
      window.__tapTipTimer = null;

      function post(type, count) {
        try {
          window.webkit.messageHandlers.tapTip.postMessage({type: type, count: count});
        } catch (e) {}
      }

      window.__tapTipStop = function() {
        if (window.__tapTipTimer) {
          clearInterval(window.__tapTipTimer);
          window.__tapTipTimer = null;
        }
      };

      window.__tapTipStart = function(points, interval, limit, mode) {
        window.__tapTipStop();
        if (!points || points.length === 0) return;

        let count = 0;
        let index = 0;

        function dispatch(el, type, x, y) {
          let event;
          try {
            if (type.startsWith('pointer') && window.PointerEvent) {
              event = new PointerEvent(type, {
                bubbles: true,
                cancelable: true,
                clientX: x,
                clientY: y,
                view: window,
                pointerId: 1,
                pointerType: 'touch',
                isPrimary: true
              });
            } else {
              event = new MouseEvent(type, {
                bubbles: true,
                cancelable: true,
                clientX: x,
                clientY: y,
                view: window
              });
            }
            el.dispatchEvent(event);
          } catch (e) {}
        }

        function fire(point) {
          if (limit > 0 && count >= limit) return false;
          const x = point.x * window.innerWidth;
          const y = point.y * window.innerHeight;
          const el = document.elementFromPoint(x, y);
          if (!el) return false;

          if (typeof el.focus === 'function') {
            try { el.focus({preventScroll: true}); } catch (e) {}
          }
          ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click'].forEach(function(type) {
            dispatch(el, type, x, y);
          });
          count += 1;
          if (count % 10 === 0) post('count', count);
          return true;
        }

        function tick() {
          if (mode === '单点') {
            fire(points[0]);
          } else if (mode === '同时') {
            for (const point of points) {
              if (!fire(point)) break;
            }
          } else if (mode === '随机') {
            fire(points[Math.floor(Math.random() * points.length)]);
          } else {
            fire(points[index % points.length]);
            index += 1;
          }

          if (limit > 0 && count >= limit) {
            window.__tapTipStop();
            post('finished', count);
          }
        }

        window.__tapTipTimer = setInterval(tick, Math.max(10, interval * 1000));
      };
    })();
    """#
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

// MARK: - Web view wrapper (reuses the session's own WKWebView)

struct BrowserView: UIViewRepresentable {
    let session: ClickSession

    func makeUIView(context: Context) -> WKWebView {
        session.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

// MARK: - Point markers

struct PointMarkers: View {
    let points: [CGPoint]
    var markerSize: CGFloat = 30

    var body: some View {
        GeometryReader { geometry in
            ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.85))
                        .frame(width: markerSize, height: markerSize)
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                        .frame(width: markerSize, height: markerSize)
                    Text("\(index + 1)")
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                }
                .position(
                    x: point.x * geometry.size.width,
                    y: point.y * geometry.size.height
                )
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - One panel in the 2x2 grid

struct SessionPanel: View {
    @ObservedObject var session: ClickSession
    var isExpandedElsewhere: Bool
    var onExpand: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(session.running ? Color.green : Color.gray.opacity(0.5))
                    .frame(width: 9, height: 9)
                Text(session.title)
                    .font(.subheadline.bold())
                Text("\(session.clicks) 次")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                Button {
                    session.running ? session.stop() : session.start()
                } label: {
                    Image(systemName: session.running ? "stop.fill" : "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(session.running ? .red : .green)
                .controlSize(.small)
                .disabled(session.points.isEmpty)
                .accessibilityLabel(session.running ? "停止\(session.title)" : "开始\(session.title)")

                Button {
                    onExpand()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("放大\(session.title)设置")
            }

            ZStack {
                if isExpandedElsewhere {
                    Color.secondary.opacity(0.12)
                    Text("正在放大设置")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    BrowserView(session: session)
                    if session.editingPoints { PointMarkers(points: session.points, markerSize: 16) }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
            )
        }
        .padding(2)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Full-size editor for one session

struct SessionEditor: View {
    @ObservedObject var session: ClickSession
    var onClose: () -> Void
    @State private var showSettings = true
    @State private var showHistory = false

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text(session.title)
                    .font(.headline)
                Circle()
                    .fill(session.running ? Color.green : Color.gray.opacity(0.5))
                    .frame(width: 9, height: 9)
                Spacer()
                Button(showSettings ? "隐藏设置" : "显示设置") { showSettings.toggle() }
                    .buttonStyle(.bordered)
                Button("返回四宫格") { onClose() }
                    .buttonStyle(.bordered)
            }
            .padding(.horizontal)

            HStack(spacing: 8) {
                TextField("输入网页地址", text: $session.address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { session.loadPage() }

                Button("打开") { session.loadPage() }
                    .buttonStyle(.borderedProminent)

                Button {
                    session.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("刷新网页")

                Button {
                    showHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("浏览记录")
            }
            .padding(.horizontal)

            Picker("操作方式", selection: $session.editingPoints) {
                Text("添加点位").tag(true)
                Text("操作网页").tag(false)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            ZStack(alignment: .topLeading) {
                BrowserView(session: session)
                if session.editingPoints {
                    PointMarkers(points: session.points, markerSize: 24)
                }

            }

            if showSettings {
            Form {
                Picker("点击模式", selection: $session.mode) {
                    ForEach(session.modes, id: \.self) { Text($0) }
                }
                .disabled(session.running)

                HStack {
                    Text("间隔")
                    Slider(value: $session.interval, in: 0.01...10, step: 0.01)
                        .disabled(session.running)
                    Text(String(format: "%.2fs", session.interval))
                        .monospacedDigit()
                        .frame(width: 48, alignment: .trailing)
                }

                HStack {
                    Text("快速间隔")
                    Spacer()
                    ForEach([0.01, 0.05, 0.1, 0.5, 1.0], id: \.self) { value in
                        Button(String(format: "%.2fs", value)) {
                            session.interval = value
                            session.saveSettings()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(abs(session.interval - value) < 0.001 ? .blue : .gray)
                    }
                }
                .disabled(session.running)

                Stepper(
                    "点击次数：\(session.maxClicks == 0 ? "不限" : "\(session.maxClicks)")",
                    value: $session.maxClicks,
                    in: 0...100_000,
                    step: 10
                )
                .disabled(session.running)

                HStack {
                    Text("累计点击")
                    Spacer()
                    Text("\(session.clicks)").monospacedDigit()
                }

                Text(session.status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                HStack {
                    Button("清除点位") { session.clearPoints() }
                        .buttonStyle(.bordered)
                        .disabled(session.running || session.points.isEmpty)

                    Button("中心点") { session.centerPoint() }
                        .buttonStyle(.bordered)
                        .disabled(session.running)

                    Spacer()

                    Button(session.running ? "停止" : "开始") {
                        session.running ? session.stop() : session.start()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(session.running ? .red : .green)
                    .disabled(session.points.isEmpty)
                }
            }
            .frame(height: 340)
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .sheet(isPresented: $showHistory) {
            NavigationStack {
                List {
                    if session.history.isEmpty {
                        Text("暂无浏览记录")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(session.history) { item in
                        Button {
                            session.address = item.url
                            session.loadPage()
                            showHistory = false
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title.isEmpty ? item.url : item.title)
                                    .lineLimit(1)
                                Text(item.url)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .navigationTitle("\(session.title)浏览记录")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("清空") { session.clearHistory() }
                            .disabled(session.history.isEmpty)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("关闭") { showHistory = false }
                    }
                }
            }
        }
    }
}

// MARK: - Main view: 4 independent webpages in one interface

struct ContentView: View {
    @State private var sessions: [ClickSession] = (0..<4).map { ClickSession(index: $0) }
    @State private var expandedID: Int?

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Button("全部开始") {
                            sessions.forEach { $0.start() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)

                        Button("全部停止") {
                            sessions.forEach { $0.stop() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)

                        Button("全部刷新") {
                            sessions.forEach { $0.reload() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)

                        Spacer()

                        Text("4 个网页互不干涉")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal)

                    GeometryReader { geometry in
                        let spacing: CGFloat = 4
                        let cellWidth = (geometry.size.width - spacing) / 2
                        let cellHeight = (geometry.size.height - spacing) / 2
                        LazyVGrid(
                            columns: [
                                GridItem(.fixed(cellWidth), spacing: spacing),
                                GridItem(.fixed(cellWidth), spacing: spacing)
                            ],
                            spacing: spacing
                        ) {
                            ForEach(sessions) { session in
                                SessionPanel(
                                    session: session,
                                    isExpandedElsewhere: expandedID == session.id,
                                    onExpand: { expandedID = session.id }
                                )
                                .frame(width: cellWidth, height: cellHeight)
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }

                if let expandedID,
                   let session = sessions.first(where: { $0.id == expandedID }) {
                    SessionEditor(session: session) {
                        self.expandedID = nil
                    }
                    .transition(.opacity)
                }
            }
            .navigationTitle("免费连点器")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear {
                sessions.forEach { $0.stop() }
            }
        }
    }
}
