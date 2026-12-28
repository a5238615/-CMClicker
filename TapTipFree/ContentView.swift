import SwiftUI
import WebKit

struct ContentView: View {
    @State private var address = "https://example.com"
    @State private var interval = 1.0
    @State private var maxClicks = 0
    @State private var mode = "循环"
    @State private var running = false
    @State private var clicks = 0
    @State private var points: [CGPoint] = [CGPoint(x: 0.5, y: 0.5)]
    @State private var editingPoints = true
    @State private var status = "打开网页后，点击页面添加连点位置。"
    @State private var webView: WKWebView?

    private let modes = ["单点", "循环", "随机", "同时"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    TextField("输入网页地址", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { loadPage() }

                    Button("打开") { loadPage() }
                        .buttonStyle(.borderedProminent)

                    Button {
                        webView?.reload()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("刷新网页")
                }
                .padding(.horizontal)

                Picker("操作方式", selection: $editingPoints) {
                    Text("添加点位").tag(true)
                    Text("操作网页").tag(false)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                ZStack(alignment: .topLeading) {
                    BrowserView(
                        webView: $webView,
                        editingPoints: editingPoints,
                        onTap: { location, size in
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
                            status = "已设置 \(points.count) 个点位。"
                        },
                        onCount: { count in
                            clicks = count
                        },
                        onFinished: { count in
                            clicks = count
                            running = false
                            status = "已完成，共点击 \(count) 次。"
                        }
                    )

                    GeometryReader { geometry in
                        ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                            ZStack {
                                Circle()
                                    .fill(Color.red.opacity(0.85))
                                    .frame(width: 30, height: 30)
                                Circle()
                                    .stroke(Color.white, lineWidth: 2)
                                    .frame(width: 30, height: 30)
                                Text("\(index + 1)")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            }
                            .position(
                                x: point.x * geometry.size.width,
                                y: point.y * geometry.size.height
                            )
                        }
                    }
                    .allowsHitTesting(false)

                    Text(editingPoints ? "点击网页添加点位 · 已设 \(points.count) 个" : "网页操作模式 · 点位不会被修改")
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(8)
                        .allowsHitTesting(false)
                }

                Form {
                    Picker("点击模式", selection: $mode) {
                        ForEach(modes, id: \.self) { Text($0) }
                    }
                    .disabled(running)

                    HStack {
                        Text("间隔")
                        Slider(value: $interval, in: 0.1...10, step: 0.1)
                            .disabled(running)
                        Text(String(format: "%.1fs", interval))
                            .monospacedDigit()
                            .frame(width: 48, alignment: .trailing)
                    }

                    Stepper(
                        "点击次数：\(maxClicks == 0 ? "不限" : "\(maxClicks)")",
                        value: $maxClicks,
                        in: 0...100_000,
                        step: 10
                    )
                    .disabled(running)

                    HStack {
                        Text("累计点击")
                        Spacer()
                        Text("\(clicks)").monospacedDigit()
                    }

                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    HStack {
                        Button("清除点位") {
                            points.removeAll()
                            status = "点位已清除。"
                        }
                        .buttonStyle(.bordered)
                        .disabled(running || points.isEmpty)

                        Button("中心点") {
                            points = [CGPoint(x: 0.5, y: 0.5)]
                            status = "已恢复为中心点。"
                        }
                        .buttonStyle(.bordered)
                        .disabled(running)

                        Spacer()

                        Button(running ? "停止" : "开始") {
                            if running {
                                stop()
                            } else {
                                start()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(running ? .red : .green)
                        .disabled(points.isEmpty)
                    }
                }
                .frame(height: 290)
            }
            .navigationTitle("免费连点器")
            .onDisappear { stop() }
        }
    }

    private func loadPage() {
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
        webView?.load(URLRequest(url: url))
        status = "正在打开网页…"
    }

    private func start() {
        guard !points.isEmpty else {
            status = "请先添加至少一个点位。"
            return
        }
        guard let webView else {
            status = "网页还没有准备好，请稍后再试。"
            return
        }

        clicks = 0
        running = true
        status = "正在连点，切换到“操作网页”也不会改变点位。"

        let normalized = points.map { ["x": Double($0.x), "y": Double($0.y)] }
        let script = "window.__tapTipStart && window.__tapTipStart(\(json(normalized)), \(max(0.1, interval)), \(maxClicks), '\(mode)');"
        webView.evaluateJavaScript(script) { _, error in
            if error != nil {
                running = false
                status = "启动失败：请等网页加载完成后再试。"
            }
        }
    }

    private func stop() {
        let wasRunning = running
        running = false
        webView?.evaluateJavaScript("window.__tapTipStop && window.__tapTipStop();")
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
}

struct BrowserView: UIViewRepresentable {
    @Binding var webView: WKWebView?
    var editingPoints: Bool
    var onTap: (CGPoint, CGSize) -> Void
    var onCount: (Int) -> Void
    var onFinished: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            editingPoints: editingPoints,
            onTap: onTap,
            onCount: onCount,
            onFinished: onFinished
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.addUserScript(
            WKUserScript(source: Self.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        controller.add(WeakScriptMessageHandler(delegate: context.coordinator), name: "tapTip")

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller
        configuration.allowsInlineMediaPlayback = true

        let view = WKWebView(frame: .zero, configuration: configuration)
        view.allowsBackForwardNavigationGestures = true

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tap.delegate = context.coordinator
        tap.cancelsTouchesInView = true
        view.addGestureRecognizer(tap)

        context.coordinator.view = view
        if let url = URL(string: "https://example.com") {
            view.load(URLRequest(url: url))
        }
        DispatchQueue.main.async { webView = view }
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.editingPoints = editingPoints
        context.coordinator.onTap = onTap
        context.coordinator.onCount = onCount
        context.coordinator.onFinished = onFinished
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate, WKScriptMessageHandler {
        weak var view: WKWebView?
        var editingPoints: Bool
        var onTap: (CGPoint, CGSize) -> Void
        var onCount: (Int) -> Void
        var onFinished: (Int) -> Void

        init(
            editingPoints: Bool,
            onTap: @escaping (CGPoint, CGSize) -> Void,
            onCount: @escaping (Int) -> Void,
            onFinished: @escaping (Int) -> Void
        ) {
            self.editingPoints = editingPoints
            self.onTap = onTap
            self.onCount = onCount
            self.onFinished = onFinished
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard editingPoints, let view else { return }
            onTap(gesture.location(in: view), view.bounds.size)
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
            DispatchQueue.main.async {
                if type == "finished" {
                    self.onFinished(count)
                } else if type == "count" {
                    self.onCount(count)
                }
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
          post('count', count);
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

        window.__tapTipTimer = setInterval(tick, Math.max(100, interval * 1000));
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
