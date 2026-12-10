import SwiftUI
import WebKit

/// Một trang trong gói web của app (`web/<name>.html`): hiện có `chat`. Lệnh gọi được xếp hàng cho tới khi trang
/// báo `{type:"ready"}`; nếu tiến trình web bị hệ điều hành giết thì tải lại và chủ sở hữu vẽ lại nội dung.
@MainActor @Observable
final class WebPage: NSObject, @preconcurrency WKScriptMessageHandler, @preconcurrency WKNavigationDelegate {
    let name: String
    private(set) var ready = false
    let webView: WKWebView
    @ObservationIgnored var onMessage: (([String: Any]) -> Void)?
    @ObservationIgnored var onReady: (() -> Void)?
    @ObservationIgnored var onReload: (() -> Void)?
    @ObservationIgnored private var queue: [String] = []
    @ObservationIgnored private var theme = "light"
    private static let maxQueue = 4000

    init(name: String) {
        self.name = name
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        controller.add(WeakPageHandler(self), name: "on")
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        #if DEBUG
        webView.isInspectable = true
        #endif
        if let url = Bundle.main.url(forResource: name, withExtension: "html", subdirectory: "web") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
    }

    func call(_ js: String) {
        guard ready else {
            queue.append(js)
            if queue.count > Self.maxQueue { queue.removeFirst(queue.count - Self.maxQueue) }
            return
        }
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Báo kiểu giao diện cho trang (web/vuon.css tô theo `data-kieu`).
    private static var lenhKieu: String {
        "document.documentElement.dataset.kieu=\"\(ThemeState.shared.kieu.rawValue)\""
    }

    func setTheme(dark: Bool) {
        theme = dark ? "dark" : "light"
        call(Self.lenhKieu)
        call("\(name).setTheme(\"\(theme)\")")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ready = false
        queue.removeAll()
        webView.reload()
        onReload?()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        if body["type"] as? String == "ready" {
            ready = true
            let pending = queue
            queue.removeAll()
            webView.evaluateJavaScript(Self.lenhKieu, completionHandler: nil)
            webView.evaluateJavaScript("\(name).setTheme(\"\(theme)\")", completionHandler: nil)
            for js in pending { webView.evaluateJavaScript(js, completionHandler: nil) }
            onReady?()
        }
        onMessage?(body)
    }

    /// Chuỗi JSON hợp lệ cho một giá trị JavaScript.
    nonisolated static func literal<T: Encodable>(_ value: T) -> String {
        guard let data = try? JSONEncoder().encode(value), let s = String(data: data, encoding: .utf8) else { return "null" }
        return s
    }
}

@MainActor
private final class WeakPageHandler: NSObject, @preconcurrency WKScriptMessageHandler {
    weak var target: (any WKScriptMessageHandler)?
    init(_ t: any WKScriptMessageHandler) { target = t }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        target?.userContentController(c, didReceive: m)
    }
}

struct WebPageView: UIViewRepresentable {
    let page: WebPage
    func makeUIView(context: Context) -> WKWebView { page.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
