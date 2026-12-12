import SwiftUI
import UIKit

// Pixel hoá toàn app ở kiểu Vườn.
// Các kiểu `Circle`, `Capsule`, `RoundedRectangle` dưới đây CHE tên cùng loại của SwiftUI trong module này:
// kiểu Gọn gàng trả đúng hình của SwiftUI, kiểu Vườn trả hình bậc thang. Nhờ vậy mọi màn cứ viết như thường.

enum HinhPixel {
    /// Chữ nhật góc bậc thang, cỡ bậc theo cạnh ngắn.
    static func chuNhat(_ r: CGRect, bo: CGFloat) -> Path {
        let m = min(r.width, r.height)
        guard m > 3, bo > 1 else { return Path(r) }
        if m < 12 { return KhungPixel(p: max(1, (m / 5).rounded()), bac: 1).path(in: r) }
        if m < 30 || bo < 9 { return KhungPixel(p: 2, bac: 2).path(in: r) }
        return KhungPixel(p: 3, bac: 2).path(in: r)
    }

    /// Hình tròn bậc thang, đi từ điểm bên phải theo chiều kim đồng hồ (như SwiftUI, để `trim` chạy đúng).
    static func tron(_ rect: CGRect) -> Path {
        let d = min(rect.width, rect.height)
        let r = d / 2
        let cx = rect.midX, cy = rect.midY
        guard d > 7 else {
            let o = CGRect(x: cx - r, y: cy - r, width: d, height: d)
            return d > 4 ? KhungPixel(p: 1, bac: 1).path(in: o) : Path(o)
        }
        let nua = max(4, min(8, (r / 2.5).rounded()))   // số ô trên một bán kính
        let o = r / nua
        func bam(_ v: CGFloat) -> CGFloat { (v * nua).rounded() * o }
        var ds: [CGPoint] = []
        let n = 96
        for i in 0...n {
            let a = Double(i) / Double(n) * 2 * Double.pi
            let q = CGPoint(x: cx + bam(CGFloat(cos(a))), y: cy + bam(CGFloat(sin(a))))
            if let t = ds.last {
                if t == q { continue }
                if abs(t.x - q.x) > 0.01, abs(t.y - q.y) > 0.01 {
                    let doc = i <= n / 4 || (i > n / 2 && i <= 3 * n / 4)
                    ds.append(doc ? CGPoint(x: t.x, y: q.y) : CGPoint(x: q.x, y: t.y))
                }
            }
            ds.append(q)
        }
        var p = Path()
        p.addLines(ds)
        p.closeSubpath()
        return p
    }
}

struct Circle: InsettableShape {
    var lui: CGFloat = 0

    nonisolated func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: lui, dy: lui)
        return ThemeState.shared.laVuon ? HinhPixel.tron(r) : SwiftUI.Circle().path(in: r)
    }

    nonisolated func inset(by amount: CGFloat) -> Circle {
        var c = self
        c.lui += amount
        return c
    }
}

struct Capsule: InsettableShape {
    var style: RoundedCornerStyle = .continuous
    var lui: CGFloat = 0

    nonisolated func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: lui, dy: lui)
        return ThemeState.shared.laVuon ? HinhPixel.chuNhat(r, bo: 99) : SwiftUI.Capsule(style: style).path(in: r)
    }

    nonisolated func inset(by amount: CGFloat) -> Capsule {
        var c = self
        c.lui += amount
        return c
    }
}

struct RoundedRectangle: InsettableShape {
    var cornerRadius: CGFloat
    var style: RoundedCornerStyle = .continuous
    var lui: CGFloat = 0

    nonisolated func path(in rect: CGRect) -> Path {
        if ThemeState.shared.laVuon {
            return HinhPixel.chuNhat(rect.insetBy(dx: lui, dy: lui), bo: cornerRadius)
        }
        return SwiftUI.RoundedRectangle(cornerRadius: cornerRadius, style: style).inset(by: lui).path(in: rect)
    }

    nonisolated func inset(by amount: CGFloat) -> RoundedRectangle {
        var c = self
        c.lui += amount
        return c
    }

    /// Góc bo đổi dần (màn chính lùi khi mở ngăn kéo) vẫn chạy mượt.
    nonisolated var animatableData: CGFloat {
        get { cornerRadius }
        set { cornerRadius = newValue }
    }
}

// MARK: - Icon

/// Quy icon vẽ tay (lưới 24) về lưới 16×16: ô nào nét phủ từ nửa trở lên thì tô.
@MainActor
enum IcoPixel {
    private static var nho: [IcoTen: [CGPoint]] = [:]

    static func o(_ ten: IcoTen) -> [CGPoint] {
        if let c = nho[ten] { return c }
        if ten == .maTran {
            // lưới 3×3 ô, ô đặc ô rỗng: vẽ tay vì quy lưới bị dính
            var o: [CGPoint] = []
            for y in 0..<16 {
                for x in 0..<16 where x % 6 < 4 && y % 6 < 4 {
                    let dac = [0, 4, 6].contains(y / 6 * 3 + x / 6)
                    let vien = x % 6 == 0 || x % 6 == 3 || y % 6 == 0 || y % 6 == 3
                    if dac || vien { o.append(CGPoint(x: x, y: y)) }
                }
            }
            nho[ten] = o
            return o
        }
        let n = 16
        let g = ten.glyph
        var net = Path()
        for x in g.stroke { x.add(to: &net) }
        net = net.strokedPath(StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
        var to = Path()
        for x in g.fill { x.add(to: &to) }
        let coTo = !g.fill.isEmpty
        var ds: [CGPoint] = []
        let k = 24 / CGFloat(n)
        for y in 0..<n {
            for x in 0..<n {
                var dem = 0
                for a in 0..<4 {
                    for b in 0..<4 {
                        let qx = (CGFloat(x) + (CGFloat(a) + 0.5) / 4) * k
                        let qy = (CGFloat(y) + (CGFloat(b) + 0.5) / 4) * k
                        let q = CGPoint(x: qx, y: qy)
                        if net.contains(q) || (coTo && to.contains(q)) { dem += 1 }
                    }
                }
                if dem >= 8 { ds.append(CGPoint(x: x, y: y)) }
            }
        }
        nho[ten] = ds
        return ds
    }
}

struct IcoPixelShape: Shape {
    let o: [CGPoint]

    nonisolated func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 16
        var p = Path()
        // chồng mép một chút để không hở đường kẻ giữa các ô
        for q in o { p.addRect(CGRect(x: r.minX + q.x * k, y: r.minY + q.y * k, width: k + 0.05, height: k + 0.05)) }
        return p
    }
}

// MARK: - Chữ

extension Font {
    /// Thay cho `Font.system`: kiểu Vườn dùng phông pixel Handjet, kiểu Gọn gàng là SF.
    static func on(_ style: Font.TextStyle, design: Font.Design? = nil, weight: Font.Weight? = nil) -> Font {
        guard ThemeState.shared.laVuon else { return .system(style, design: design, weight: weight) }
        var dam = laDam(weight)
        let co: CGFloat
        switch style {
        case .largeTitle: co = 40; dam = true
        case .title: co = 34; dam = true
        case .title2: co = 28; dam = true
        case .title3: co = 25; dam = true
        case .headline: co = 20; dam = true
        case .body: co = 20
        case .callout: co = 19
        case .subheadline: co = 18
        case .footnote: co = 16.5
        case .caption: co = 15.5
        default: co = 14.5
        }
        return .custom(dam ? "Handjet-Bold" : "Handjet-Regular", size: co, relativeTo: style)
    }

    static func on(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        guard ThemeState.shared.laVuon else { return .system(size: size, weight: weight, design: design) }
        return .custom(laDam(weight) ? "Handjet-Bold" : "Handjet-Regular", fixedSize: size * 1.18)
    }

    private static func laDam(_ w: Font.Weight?) -> Bool {
        guard let w else { return false }
        return w == .semibold || w == .bold || w == .heavy || w == .black
    }
}

// MARK: - Điều khiển hệ thống

/// Công tắc gỗ: rãnh vuông, núm vuông.
struct PixelToggle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            Haptics.select()
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: Space.m) {
                configuration.label.foregroundStyle(Palette.ink)
                Spacer(minLength: Space.s)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    NenPixel(mau: configuration.isOn ? Palette.dung : Palette.ink.opacity(0.12))
                    KhungPixel(p: 2, bac: 1).fill(Color.white)
                        .overlay(KhungPixel(p: 2, bac: 1).stroke(Palette.vienPixel, lineWidth: 2))
                        .frame(width: 20, height: 20)
                        .padding(.horizontal, 4)
                }
                .frame(width: 52, height: 28)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "Bật" : "Tắt")
    }
}

/// Đang tải: tám ô vuông sáng lần lượt. Có tiến độ thì là thanh mười nấc.
struct PixelProgress: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        if let f = configuration.fractionCompleted {
            HStack(spacing: 2) {
                ForEach(0..<10, id: \.self) { i in
                    Rectangle().fill(Double(i) < f * 10 ? Palette.accent : Ink.faint).frame(height: 10)
                }
            }
        } else {
            VStack(spacing: Space.s) {
                TimelineView(.periodic(from: .now, by: 0.12)) { tl in
                    let k = Int(tl.date.timeIntervalSinceReferenceDate / 0.12) % 8
                    Canvas { ctx, size in
                        let vt: [CGPoint] = [CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 3, y: 1), CGPoint(x: 3, y: 2),
                                             CGPoint(x: 2, y: 3), CGPoint(x: 1, y: 3), CGPoint(x: 0, y: 2), CGPoint(x: 0, y: 1)]
                        let o = size.width / 4
                        for (i, v) in vt.enumerated() {
                            let mo = Double((i - k + 8) % 8 + 1) / 8
                            let r = CGRect(x: v.x * o + 0.5, y: v.y * o + 0.5, width: o - 1, height: o - 1)
                            ctx.fill(Path(r), with: .color(Palette.accent.opacity(mo)))
                        }
                    }
                    .frame(width: 24, height: 24)
                }
                configuration.label
            }
        }
    }
}

/// Chọn một trong vài mục: kiểu Gọn gàng là Picker dạng đoạn, kiểu Vườn là dãy nút pixel.
struct ChonDoan<T: Hashable>: View {
    let nhan: String
    let muc: [(T, String)]
    @Binding var chon: T

    var body: some View {
        if ThemeState.shared.laVuon {
            HStack(spacing: Space.s) {
                ForEach(muc, id: \.0) { m in nut(m.0, m.1) }
            }
        } else {
            Picker(nhan, selection: $chon) {
                ForEach(muc, id: \.0) { m in Text(m.1).tag(m.0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private func nut(_ gia: T, _ ten: String) -> some View {
        let on = gia == chon
        return Button {
            Haptics.select()
            chon = gia
        } label: {
            Text(ten)
                .font(TypeScale.calloutStrong)
                .foregroundStyle(on ? Palette.onAccent : Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: Size.tap)
                .background { NenPixel(mau: on ? Palette.accent : nil) }
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Tăng giảm một số: kiểu Gọn gàng là Stepper, kiểu Vườn là hai nút pixel.
struct BuocSo: View {
    let nhan: String
    @Binding var so: Int
    let khoang: ClosedRange<Int>

    var body: some View {
        if ThemeState.shared.laVuon {
            HStack(spacing: Space.s) {
                nut(.minus, -1, "Bớt")
                nut(.plus, 1, "Thêm")
            }
        } else {
            Stepper(nhan, value: $so, in: khoang)
        }
    }

    private func nut(_ ten: IcoTen, _ d: Int, _ doc: String) -> some View {
        let tat = !khoang.contains(so + d)
        return Button {
            Haptics.select()
            so += d
        } label: {
            Ico(ten, size: 16)
                .foregroundStyle(Palette.ink.opacity(tat ? 0.3 : 1))
                .frame(width: Size.tap, height: 38)
                .background { NenPixel() }
        }
        .buttonStyle(PressScaleStyle(scale: 0.9))
        .disabled(tat)
        .accessibilityLabel("\(doc) \(nhan)")
    }
}

/// Chọn một mục từ menu: kiểu Gọn gàng là Picker thường, kiểu Vườn là nhãn chữ pixel mở menu.
struct ChonMenu: View {
    let nhan: String
    let muc: [(String, String)]
    @Binding var chon: String

    var body: some View {
        if ThemeState.shared.laVuon {
            HStack {
                Text(nhan)
                Spacer(minLength: Space.s)
                Menu { picker } label: {
                    HStack(spacing: 4) {
                        Text(muc.first { $0.0 == chon }?.1 ?? "")
                        Ico(.chevronDown, size: 14)
                    }
                    .font(.on(.body))
                    .foregroundStyle(Palette.accent)
                    .frame(minHeight: Size.tap)
                }
                .accessibilityLabel(nhan)
            }
        } else {
            picker
        }
    }

    private var picker: some View {
        Picker(nhan, selection: $chon) {
            ForEach(muc, id: \.0) { m in Text(m.1).tag(m.0) }
        }
    }
}

extension View {
    /// Đặt ở gốc app (và gốc mỗi sheet): phông mặc định, công tắc, vòng chờ, danh sách theo kiểu giao diện.
    @ViewBuilder
    func kieuGiaoDien() -> some View {
        if ThemeState.shared.laVuon {
            self.font(.on(.body))
                .toggleStyle(PixelToggle())
                .progressViewStyle(PixelProgress())
                .listStyle(.plain)
        } else {
            self
        }
    }

    /// Nút quay lại kiểu pixel cho màn con.
    func nutLuiPixel() -> some View { modifier(NutLui()) }
}

private struct NutLui: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .background { BatVuotLui().frame(width: 0, height: 0).accessibilityHidden(true) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptics.tap()
                        dismiss()
                    } label: {
                        Ico(.chevronLeft, size: 18, weight: .bold)
                            .foregroundStyle(Palette.ink)
                            .frame(width: 38, height: 34)
                            .background { NenPixel() }
                    }
                    .buttonStyle(PressScaleStyle(scale: 0.9))
                    .accessibilityLabel("Quay lại")
                }
                .sharedBackgroundVisibility(.hidden)
            }
    }
}

/// Giấu nút quay lại của hệ thống thì iOS tắt luôn vuốt mép để lùi: bật lại.
/// KHÔNG ghi đè viewDidLoad/delegate của mọi UINavigationController (bản cũ làm vậy và làm hỏng xử lý chạm của
/// UIKit: văng `-[UIGestureRecognizer _delayTouchesForEvent:]` khi chạm vào khung chat WKWebView).
/// Chỉ chen một delegate trung gian vào đúng thanh điều hướng của màn, mọi câu hỏi khác chuyển cho delegate gốc.
private final class VuotLuiDelegate: NSObject, UIGestureRecognizerDelegate {
    weak var nav: UINavigationController?
    weak var goc: (any UIGestureRecognizerDelegate)?

    init(nav: UINavigationController, goc: (any UIGestureRecognizerDelegate)?) {
        self.nav = nav
        self.goc = goc
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let nav, nav.viewControllers.count > 1, nav.transitionCoordinator == nil else { return false }
        return true
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (goc?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let goc, goc.responds(to: aSelector) { return goc }
        return super.forwardingTarget(for: aSelector)
    }
}

private struct BatVuotLui: UIViewControllerRepresentable {
    final class VC: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let nav = navigationController, let g = nav.interactivePopGestureRecognizer else { return }
            if g.delegate is VuotLuiDelegate { return }
            let d = VuotLuiDelegate(nav: nav, goc: g.delegate)
            objc_setAssociatedObject(nav, &BatVuotLui.khoa, d, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            g.delegate = d
        }
    }

    nonisolated(unsafe) static var khoa: UInt8 = 0

    func makeUIViewController(context: Context) -> VC {
        let v = VC()
        v.view.isUserInteractionEnabled = false
        v.view.backgroundColor = .clear
        return v
    }

    func updateUIViewController(_ uiViewController: VC, context: Context) {}
}

/// Phần chữ do UIKit vẽ (tiêu đề và nút chữ trên thanh điều hướng).
@MainActor
enum KieuUIKit {
    static func ap() {
        func f(_ co: CGFloat) -> [NSAttributedString.Key: Any]? {
            guard ThemeState.shared.laVuon, let u = UIFont(name: "Handjet-Bold", size: co) else { return nil }
            return [.font: u]
        }
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = f(22)
        bar.largeTitleTextAttributes = f(40)
        UIBarButtonItem.appearance().setTitleTextAttributes(f(19), for: .normal)
    }
}
