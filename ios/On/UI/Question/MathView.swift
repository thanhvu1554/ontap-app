import SwiftUI

/// MathView: đoạn markdown + LaTeX (KaTeX) tự đo chiều cao, dùng ở mọi nơi hiện đề, lời giải, kiến thức.
///
/// ```swift
/// MathView("Đỉnh của parabol $y=x^2-4x+3$ là")                  // chữ thường
/// MathView(cau.loiGiai ?? "", style: .solution)                   // lời giải: serif, mỗi dòng một đoạn
/// MathView(steps, style: .steps)                                   // "1. ...\n2. ..." thành các bước tròn
/// MathView("@tip Thấy chữ \"lớn nhất\" thì tìm đỉnh.\n@trap Quên điều kiện $a\ne0$.")   // hộp mẹo/bẫy
/// ```
/// Dòng bắt đầu bằng `@tip `, `@trap `, `@note `, `@key ` (liên tiếp) thành hộp nhấn có nhãn.
/// Văn bản thuần (không có ký hiệu markdown/LaTeX) vẽ bằng `Text` gốc, không tạo WKWebView.
struct MathStyle: Hashable, Sendable {
    var serif = false
    /// "body" 17 pt, "small" 15 pt, "large" 19 pt.
    var size = "body"
    var steps = false
    var breaks = false
    var muted = false

    static let body = MathStyle()
    static let small = MathStyle(size: "small")
    static let muted = MathStyle(size: "small", muted: true)
    static let steps = MathStyle(steps: true)
    static let solution = MathStyle(serif: true, breaks: true)
    static let reading = MathStyle(serif: true, size: "large")

    var key: String { "\(serif ? "s" : "a")\(size)\(steps ? "t" : "")\(breaks ? "b" : "")\(muted ? "m" : "")" }
}

/// Nhớ chiều cao đã đo để dựng lại (cuộn qua LazyVStack) không nhảy bố cục.
@MainActor
enum MathHeightCache {
    private static var heights: [String: CGFloat] = [:]

    static func get(_ key: String) -> CGFloat? { heights[key] }

    static func set(_ key: String, _ h: CGFloat) {
        if heights.count > 600 { heights.removeAll() }
        heights[key] = h
    }

    /// Ước lượng khi chưa đo: ~38 ký tự một dòng, 24 pt một dòng.
    static func estimate(_ text: String, _ style: MathStyle) -> CGFloat {
        if let h = get(style.key + "|" + text) { return h }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { acc, l in
            acc + max(1, Int((Double(l.count) / 38).rounded(.up)))
        }
        let per: CGFloat = style.size == "small" ? 22 : 26
        return max(per, CGFloat(lines) * per)
    }
}

private struct MathOpts: Encodable {
    var font: String
    var size: String
    var steps: Bool
    var breaks: Bool
    var muted: Bool
}

@MainActor @Observable
final class MathBox {
    var height: CGFloat
    @ObservationIgnored private var holder: WebPage?
    @ObservationIgnored private var key = ""

    init(height: CGFloat) { self.height = height }

    var page: WebPage {
        if let holder { return holder }
        let p = WebPage(name: "math")
        p.webView.scrollView.isScrollEnabled = false
        p.webView.scrollView.bounces = false
        p.onMessage = { [weak self] body in
            guard let self, body["type"] as? String == "height", let h = body["h"] as? Double else { return }
            let v = CGFloat(h)
            if abs(v - self.height) > 0.5 { self.height = v }
            if !self.key.isEmpty { MathHeightCache.set(self.key, v) }
        }
        holder = p
        return p
    }

    func update(_ text: String, _ style: MathStyle) {
        let k = style.key + "|" + text
        guard k != key else { return }
        key = k
        if let cached = MathHeightCache.get(k), abs(cached - height) > 0.5 { height = cached }
        let opts = MathOpts(font: style.serif ? "serif" : "sans", size: style.size, steps: style.steps,
                            breaks: style.breaks, muted: style.muted)
        page.call("math.set(\(WebPage.literal(text)), \(WebPage.literal(opts)))")
    }
}

@MainActor
struct MathView: View {
    let text: String
    let style: MathStyle
    @Environment(\.colorScheme) private var scheme
    @State private var box: MathBox

    init(_ text: String, style: MathStyle = .body) {
        self.text = text
        self.style = style
        _box = State(initialValue: MathBox(height: MathHeightCache.estimate(text, style)))
    }

    var body: some View {
        if Self.isPlain(text, style) {
            Text(text)
                .font(Self.font(style))
                .foregroundStyle(style.muted ? Ink.secondary : Ink.primary)
                .lineSpacing(style.size == "small" ? 3 : 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            WebPageView(page: box.page)
                .frame(maxWidth: .infinity)
                .frame(height: max(1, box.height))
                .allowsHitTesting(false)
                .onChange(of: scheme, initial: true) { _, new in box.page.setTheme(dark: new == .dark) }
                .onChange(of: style.key + "|" + text, initial: true) { box.update(text, style) }
        }
    }

    static func font(_ style: MathStyle) -> Font {
        let size: CGFloat = style.size == "small" ? 15 : (style.size == "large" ? 19 : 17)
        return .system(size: size, weight: .regular, design: style.serif ? .serif : .default)
    }

    private static let specials: Set<Character> = ["$", "\\", "*", "_", "`", "|", "#", "@", "[", "]", "~"]

    /// Không có ký hiệu markdown/LaTeX nào thì dùng `Text` thẳng.
    static func isPlain(_ s: String, _ st: MathStyle) -> Bool {
        if st.steps { return false }
        for ch in s where Self.specials.contains(ch) { return false }
        for line in s.split(separator: "\n") {
            if line.hasPrefix("- ") || line.hasPrefix("+ ") { return false }
            let digits = line.prefix(while: { $0.isNumber })
            if !digits.isEmpty {
                let rest = line.dropFirst(digits.count)
                if rest.hasPrefix(". ") || rest.hasPrefix(") ") { return false }
            }
        }
        return true
    }
}
