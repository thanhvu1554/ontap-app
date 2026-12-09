import OnCore
import SwiftUI
import UIKit
import WebKit

/// MathView: đoạn markdown + LaTeX (KaTeX) tự đo chiều cao, dùng ở mọi nơi hiện đề, lời giải, kiến thức.
///
/// ```swift
/// MathView("Đỉnh của parabol $y=x^2-4x+3$ là")                  // chữ thường
/// MathView(cau.loiGiai ?? "", style: .solution)                   // lời giải: serif, mỗi dòng một đoạn
/// MathView(steps, style: .steps)                                   // "1. ...\n2. ..." thành các bước tròn
/// MathView(congThuc, style: .formulaCards)                         // mỗi dòng một thẻ công thức
/// MathView("@tip Thấy chữ \"lớn nhất\" thì tìm đỉnh.\n@trap Quên điều kiện $a\ne0$.")   // hộp mẹo/bẫy
/// ```
/// Dòng bắt đầu bằng `@tip `, `@trap `, `@note `, `@key ` (liên tiếp) thành hộp nhấn có nhãn.
/// Văn bản thuần (không có ký hiệu markdown/LaTeX) vẽ bằng `Text` gốc, không tạo WKWebView.
///
/// Hiệu năng: WebView lấy từ `MathPagePool` khi hiện và trả lại khi khuất (LazyVStack cuộn qua), nên trang đã nạp
/// KaTeX được dùng lại; chiều cao đã đo nhớ trong `MathHeightCache` để dựng lại không nhảy bố cục.
/// Cỡ chữ theo Dynamic Type; công thức rộng tự thu cỡ, còn rộng thì cuộn ngang (chỉ khối đó nhận chạm).
struct MathStyle: Hashable, Sendable {
    var serif = false
    /// "body" 17 pt, "small" 15 pt, "large" 19 pt (trước khi nhân hệ số Dynamic Type).
    var size = "body"
    var steps = false
    var breaks = false
    var muted = false
    /// Mỗi đoạn/công thức cấp cao nhất là một thẻ công thức.
    var cards = false

    static let body = MathStyle()
    static let small = MathStyle(size: "small")
    static let muted = MathStyle(size: "small", muted: true)
    static let steps = MathStyle(steps: true)
    static let solution = MathStyle(serif: true, breaks: true)
    static let reading = MathStyle(serif: true, size: "large")
    static let formulaCards = MathStyle(breaks: true, cards: true)

    var key: String { "\(serif ? "s" : "a")\(size)\(steps ? "t" : "")\(breaks ? "b" : "")\(muted ? "m" : "")\(cards ? "c" : "")" }

    var pointSize: CGFloat { size == "small" ? 15 : (size == "large" ? 19 : 17) }
}

/// Hệ số cỡ chữ theo Dynamic Type (thang chữ "body" của Apple: 17 pt ở cỡ mặc định).
enum MathScale {
    static func of(_ d: DynamicTypeSize) -> CGFloat {
        let pt: CGFloat
        switch d {
        case .xSmall: pt = 14
        case .small: pt = 15
        case .medium: pt = 16
        case .large: pt = 17
        case .xLarge: pt = 19
        case .xxLarge: pt = 21
        case .xxxLarge: pt = 23
        case .accessibility1: pt = 28
        case .accessibility2: pt = 33
        case .accessibility3: pt = 40
        case .accessibility4: pt = 47
        case .accessibility5: pt = 53
        default: pt = 17
        }
        // Trên 2× công thức khó đọc trên màn hẹp hơn là giúp: chặn lại.
        return min(2, pt / 17)
    }
}

/// Nhớ chiều cao đã đo để dựng lại (cuộn qua LazyVStack) không nhảy bố cục.
@MainActor
enum MathHeightCache {
    private static var heights: [String: CGFloat] = [:]

    static func get(_ key: String) -> CGFloat? { heights[key] }

    static func set(_ key: String, _ h: CGFloat) {
        if heights.count > 800 { heights.removeAll() }
        heights[key] = h
    }

    static func key(_ text: String, _ style: MathStyle, _ scale: CGFloat) -> String {
        "\(style.key)@\(Int((scale * 100).rounded()))|\(text)"
    }

    /// Ước lượng khi chưa đo: bỏ ký hiệu LaTeX khi đếm ký tự, ~40 ký tự một dòng ở cỡ 17 pt trên iPhone.
    static func estimate(_ text: String, _ style: MathStyle, _ scale: CGFloat) -> CGFloat {
        if let h = get(key(text, style, scale)) { return h }
        let perLine = max(16, Int(40 / scale * 17 / style.pointSize))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { acc, l in
            let visible = l.filter { !"$\\{}^_".contains($0) }.count
            return acc + max(1, Int((Double(visible) / Double(perLine)).rounded(.up)))
        }
        let per = style.pointSize * scale * 1.5 + (style.breaks || style.steps ? 6 : 0)
        return max(per, CGFloat(lines) * per)
    }
}

/// Kho WebView `math.html` đã nạp sẵn: lấy khi một MathView hiện, trả khi khuất.
@MainActor
enum MathPagePool {
    private static var idle: [WebPage] = []
    private static let maxIdle = 5

    static func take() -> WebPage {
        if let p = idle.popLast() { return p }
        let p = WebPage(name: "math")
        p.webView.scrollView.isScrollEnabled = false
        p.webView.scrollView.bounces = false
        p.webView.scrollView.showsHorizontalScrollIndicator = false
        p.webView.scrollView.showsVerticalScrollIndicator = false
        return p
    }

    static func give(_ p: WebPage) {
        p.onMessage = nil
        p.onReload = nil
        p.webView.removeFromSuperview()
        guard idle.count < maxIdle else { return }
        // Xoá nội dung cũ để lần dùng sau không loé chữ của khối khác.
        p.call("math.set(\"\", {})")
        idle.append(p)
    }
}

private struct MathOpts: Encodable {
    var font: String
    var size: String
    var steps: Bool
    var breaks: Bool
    var muted: Bool
    var cards: Bool
    var scale: Double
}

@MainActor @Observable
final class MathBox {
    var height: CGFloat
    /// Còn công thức rộng hơn màn sau khi thu cỡ: khối này nhận chạm để cuộn ngang.
    var wide = false
    private(set) var page: WebPage?
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var text = ""
    @ObservationIgnored private var style = MathStyle()
    @ObservationIgnored private var scale: CGFloat = 1
    @ObservationIgnored private var dark = false
    /// Đã đo xong ít nhất một lần; lần đổi nội dung sau đó (hé thêm bước) thì giãn chiều cao có hoạt cảnh.
    @ObservationIgnored private var measured = false
    @ObservationIgnored private var animateNext = false

    init(height: CGFloat) { self.height = height }

    /// Lấy WebView từ kho và vẽ nội dung hiện tại.
    func attach(dark: Bool) {
        self.dark = dark
        guard page == nil else { return }
        let p = MathPagePool.take()
        p.webView.alpha = 0
        p.onMessage = { [weak self] body in
            guard let self, body["type"] as? String == "height", let h = body["h"] as? Double else { return }
            let v = CGFloat(h)
            if abs(v - self.height) > 0.5 {
                if self.animateNext {
                    withAnimation(Motion.smooth) { self.height = v }
                } else {
                    self.height = v
                }
            }
            self.animateNext = false
            self.measured = true
            let w = body["wide"] as? Bool ?? false
            if w != self.wide { self.wide = w }
            if !self.key.isEmpty { MathHeightCache.set(self.key, v) }
            self.page?.webView.alpha = 1
        }
        // Tiến trình web bị hệ điều hành giết (thiếu RAM): trang tự nạp lại, gửi lại nội dung.
        p.onReload = { [weak self] in self?.send() }
        page = p
        p.setTheme(dark: dark)
        send()
    }

    /// Trả WebView về kho; giữ chiều cao để khung không co lại.
    func detach() {
        guard let p = page else { return }
        page = nil
        animateNext = false
        MathPagePool.give(p)
    }

    func setTheme(dark: Bool) {
        self.dark = dark
        page?.setTheme(dark: dark)
    }

    func update(_ text: String, _ style: MathStyle, scale: CGFloat) {
        let k = MathHeightCache.key(text, style, scale)
        guard k != key else { return }
        animateNext = measured && page != nil
        key = k
        self.text = text
        self.style = style
        self.scale = scale
        if let cached = MathHeightCache.get(k), abs(cached - height) > 0.5 { height = cached }
        send()
    }

    private func send() {
        guard let page, !key.isEmpty else { return }
        let opts = MathOpts(font: style.serif ? "serif" : "sans", size: style.size, steps: style.steps,
                            breaks: style.breaks, muted: style.muted, cards: style.cards, scale: Double(scale))
        page.call("math.set(\(WebPage.literal(text)), \(WebPage.literal(opts)))")
    }
}

/// Gắn WebView của kho vào một khung riêng: WebView có thể chuyển sang khung khác khi được dùng lại,
/// nên khi gỡ chỉ bỏ nó ra nếu nó còn nằm trong khung này.
private struct MathWebHost: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .clear
        v.clipsToBounds = true
        return v
    }

    func updateUIView(_ container: UIView, context: Context) {
        guard webView.superview !== container else { return }
        webView.frame = container.bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(webView)
    }

    static func dismantleUIView(_ container: UIView, coordinator: ()) {
        for v in container.subviews { v.removeFromSuperview() }
    }
}

@MainActor
struct MathView: View {
    let text: String
    let style: MathStyle
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var box: MathBox

    init(_ text: String, style: MathStyle = .body) {
        self.text = text
        self.style = style
        _box = State(initialValue: MathBox(height: MathHeightCache.estimate(text, style, 1)))
    }

    private var scale: CGFloat { MathScale.of(typeSize) }

    var body: some View {
        if Self.isPlain(text, style) {
            Text(text)
                .font(Self.font(style, scale: scale))
                .foregroundStyle(style.muted ? Ink.secondary : Ink.primary)
                .lineSpacing((style.size == "small" ? 3 : 4) * scale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Group {
                if let page = box.page {
                    MathWebHost(webView: page.webView)
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: max(1, box.height))
            .allowsHitTesting(box.wide)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(LoiDoc.doc(text))
            .onAppear {
                box.update(text, style, scale: scale)
                box.attach(dark: scheme == .dark)
            }
            .onDisappear { box.detach() }
            .onChange(of: scheme) { _, new in box.setTheme(dark: new == .dark) }
            .onChange(of: MathHeightCache.key(text, style, scale)) { box.update(text, style, scale: scale) }
        }
    }

    static func font(_ style: MathStyle, scale: CGFloat = 1) -> Font {
        .system(size: style.pointSize * scale, weight: .regular, design: style.serif ? .serif : .default)
    }

    private static let specials: Set<Character> = ["$", "\\", "*", "_", "`", "|", "#", "@", "[", "]", "~"]

    /// Không có ký hiệu markdown/LaTeX nào thì dùng `Text` thẳng.
    static func isPlain(_ s: String, _ st: MathStyle) -> Bool {
        if st.steps || st.cards { return false }
        for ch in s where Self.specials.contains(ch) { return false }
        for line in s.split(separator: "\n") {
            if line.hasPrefix("- ") || line.hasPrefix("+ ") || line.hasPrefix("> ") { return false }
            let digits = line.prefix(while: { $0.isNumber })
            if !digits.isEmpty {
                let rest = line.dropFirst(digits.count)
                if rest.hasPrefix(". ") || rest.hasPrefix(") ") { return false }
            }
        }
        return true
    }
}
