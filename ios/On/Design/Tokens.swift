import SwiftUI
import UIKit

/// Token thiết kế theo docs/SPEC.md: một nguồn duy nhất cho màu, chữ, khoảng cách, bo góc và chuyển động.

enum Space {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 48
}

/// Quy tắc bo: nút là capsule/tròn; thẻ `card`; chip và ảnh nhỏ `m`; composer `composer`.
enum Radius {
    static let xs: CGFloat = 6
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let card: CGFloat = 16
    static let l: CGFloat = 20
    static let composer: CGFloat = 26
    static let panel: CGFloat = 32
    /// Thẻ lớn đầu trang (thẻ môn).
    static let hero: CGFloat = 28
}

enum Stroke {
    static let hairline: CGFloat = 1
    static let thin: CGFloat = 1.5
    static let regular: CGFloat = 2
    static let bold: CGFloat = 3
}

enum Size {
    static let tap: CGFloat = 44
    static let icon: CGFloat = 17
    static let send: CGFloat = 36
    static let topBar: CGFloat = 52
    /// Chiều cao nút capsule cỡ nhỏ / cỡ thường (đều ≥ vùng chạm tối thiểu khi gộp với `tap`).
    static let buttonCompact: CGFloat = 44
    static let button: CGFloat = 50
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// Màu đổi theo giao diện sáng/tối.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }
}

/// Màu của app: giấy vở trắng hơi xanh (tối: mực xanh đen), bút đỏ cô chấm cho sai, dạ quang vàng cho 80/20;
/// màu nhấn **đổi theo môn đang học** (xem `SacMon`).
/// `accent` là thuộc tính tính toán đọc `ThemeState.shared` (@Observable) nên mọi view dùng nó tự vẽ lại khi đổi môn.
enum Palette {
    private static var vuon: Bool { ThemeState.shared.laVuon }
    private enum Gon {
        static let paper = Color.adaptive(light: 0xF3F4F8, dark: 0x111218)
        static let paperDeep = Color.adaptive(light: 0xE8EAF0, dark: 0x191A22)
        static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x1A1C25)
        static let rule = Color.adaptive(light: 0xDDE0E9, dark: 0x2C2F3C)
        static let ink = Color.adaptive(light: 0x181B26, dark: 0xE9EAF1)
        static let bubble = Color.adaptive(light: 0xE7E9F1, dark: 0x252734)
    }
    /// Vườn pixel: cỏ non, giấy ngà, viền gỗ; tối thì vườn đêm.
    private enum Vuon {
        static let paper = Color.adaptive(light: 0xE4F3D3, dark: 0x1B2A30)
        static let paperDeep = Color.adaptive(light: 0xD3E8BC, dark: 0x23363C)
        static let card = Color.adaptive(light: 0xFFFDF3, dark: 0x2A3C44)
        static let rule = Color.adaptive(light: 0xDCC9A4, dark: 0x46606A)
        static let ink = Color.adaptive(light: 0x43302B, dark: 0xF6EFDD)
        static let bubble = Color.adaptive(light: 0xFBE3DC, dark: 0x3A4E57)
        static let vien = Color.adaptive(light: 0x8A6A55, dark: 0x6C8891)
    }
    static var paper: Color { vuon ? Vuon.paper : Gon.paper }
    /// Nền phụ (vùng nhóm, thanh chọn môn) đậm hơn giấy một chút.
    static var paperDeep: Color { vuon ? Vuon.paperDeep : Gon.paperDeep }
    static var card: Color { vuon ? Vuon.card : Gon.card }
    static var rule: Color { vuon ? Vuon.rule : Gon.rule }
    static var ink: Color { vuon ? Vuon.ink : Gon.ink }
    /// Viền khung pixel (chỉ dùng ở kiểu Vườn).
    static var vienPixel: Color { Vuon.vien }
    static var accent: Color { ThemeState.shared.sac.mau }
    /// Sắc đậm của màu nhấn: cuối dải gradient, chữ nhấn trên nền nhạt.
    static var accentDeep: Color { ThemeState.shared.sac.dam }
    /// Nền nhạt pha màu nhấn (chip, ô chọn).
    static var accentWash: Color { ThemeState.shared.sac.mau.opacity(0.13) }
    static let onAccent = Color.adaptive(light: 0xFFFFFF, dark: 0x111218)
    static let dung = Color.adaptive(light: 0x17804D, dark: 0x5DD39A)
    static let sai = Color.adaptive(light: 0xD02A2A, dark: 0xFF7070)
    /// Vàng 80/20 (sao dạng vàng) không đổi theo môn để luôn nhận ra.
    static let vang = Color.adaptive(light: 0xC98A12, dark: 0xF2BE4A)
    /// Bong bóng tin của học sinh.
    static var bubble: Color { vuon ? Vuon.bubble : Gon.bubble }
    static let dim = Color.black.opacity(0.28)

    /// Bốn sắc độ của màu nhấn cho NB/TH/VD/VDC.
    static func mucDo(_ muc: String) -> Color {
        switch muc {
        case "NB": return accent.opacity(0.35)
        case "TH": return accent.opacity(0.55)
        case "VD": return accent.opacity(0.8)
        default: return accent
        }
    }
}

/// Mực: các mức đậm nhạt của chữ.
enum Ink {
    static var primary: Color { Palette.ink }
    static var secondary: Color { Palette.ink.opacity(0.65) }
    /// 0,55 (trước 0,45): chữ phụ nhỏ trên nền giấy đạt tương phản gần 4:1 thay vì ~3:1.
    static var tertiary: Color { Palette.ink.opacity(0.55) }
    static var faint: Color { Palette.ink.opacity(0.14) }
    static var wash: Color { Palette.ink.opacity(0.06) }
}

/// Thang chữ: SF Rounded đậm cho tiêu đề và số (thân thiện, đọc nhanh trên điện thoại); SF thường cho nội dung; số dùng monospacedDigit.
/// Dùng text style của hệ thống để chữ co giãn theo Dynamic Type (cỡ mặc định giữ gần như cũ);
/// riêng `display` (số điểm khổng lồ) cố định vì đã có `minimumScaleFactor`.
enum TypeScale {
    /// Phông pixel Handjet cho tiêu đề và số ở kiểu Vườn; kiểu Gọn gàng trả nil. Chữ đọc dài luôn là SF.
    private static func pixel(_ co: CGFloat, _ theo: Font.TextStyle) -> Font? {
        ThemeState.shared.laVuon ? Font.custom("Handjet-Bold", size: co, relativeTo: theo) : nil
    }

    static var greeting: Font { pixel(40, .largeTitle) ?? Font.on(.largeTitle, design: .rounded, weight: .bold) }
    static var largeTitle: Font { pixel(34, .title) ?? Font.on(.title, design: .rounded, weight: .bold) }
    static var title: Font { pixel(28, .title2) ?? Font.on(.title2, design: .rounded, weight: .bold) }
    static var headline: Font { pixel(20, .headline) ?? Font.on(.headline) }
    static var body: Font { Font.on(.body) }
    static var callout: Font { Font.on(.subheadline) }
    static var calloutStrong: Font { Font.on(.subheadline, weight: .semibold) }
    static var caption: Font { Font.on(.footnote) }
    static var micro: Font { Font.on(.caption2, weight: .semibold) }
    static var number: Font { Font.on(.subheadline, weight: .medium).monospacedDigit() }
    /// Mã dạng (C5.3…): chữ tròn đậm, số thẳng cột.
    static var mono: Font { pixel(16, .caption) ?? Font.on(.caption, design: .rounded, weight: .bold).monospacedDigit() }
    static var display: Font { pixel(110, .largeTitle) ?? Font.on(size: 96, weight: .bold, design: .rounded).monospacedDigit() }
    /// Tiêu đề mục trong màn (nhỏ hơn `title`).
    static var section: Font { pixel(26, .title3) ?? Font.on(.title3, design: .rounded, weight: .bold) }
    /// Nhãn nhỏ phía trên tiêu đề (viết thường, không giãn chữ).
    static var eyebrow: Font { Font.on(.footnote, weight: .semibold) }
    /// Số lớn trong thẻ (đếm ngược, phần trăm): co giãn theo Dynamic Type từ cỡ largeTitle.
    static var bigNumber: Font { pixel(42, .largeTitle) ?? Font.on(.largeTitle, design: .rounded, weight: .heavy).monospacedDigit() }
}

/// Từ vựng chuyển động: mọi animation là một trong các spring này; tôn trọng Reduce Motion.
///
/// - `snappy` 0,26 s: thay đổi nhỏ tại chỗ (nút, chip, ký hiệu).
/// - `smooth` 0,42 s: thứ di chuyển (ngăn kéo, màn con).
/// - `gentle` 0,7 s: xuất hiện hiếm (lời chào).
enum Motion {
    static let snappy = Animation.spring(duration: 0.26, bounce: 0)
    static let smooth = Animation.spring(duration: 0.42, bounce: 0)
    static let gentle = Animation.spring(duration: 0.7, bounce: 0)
    static let pop = Animation.spring(duration: 0.4, bounce: 0.3)
    /// Đổi môn: chỉ báo trượt có chút nảy, màu chảy theo.
    static let swap = Animation.spring(duration: 0.5, bounce: 0.18)

    static func respecting(_ reduce: Bool, _ animation: Animation) -> Animation {
        reduce ? snappy : animation
    }

    /// Cuối một cú kéo: mang vận tốc ngón tay vào spring `smooth`.
    static func release(velocity: CGFloat, distance: CGFloat) -> Animation {
        guard abs(distance) > 0.5 else { return smooth }
        let v = max(-12, min(12, velocity / distance))
        let fast = abs(velocity) > 900
        return .interpolatingSpring(duration: 0.42, bounce: fast ? 0.1 : 0, initialVelocity: v)
    }

    static let quick: Double = 0.18
    static let standard: Double = 0.32
}

/// Nhấn nút: co 0,97 khi chạm, trả về khi nhả.
struct PressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

/// Rung nhẹ, kèm tiếng pixel ở kiểu Vườn (`AmThanh`). `enabled` đồng bộ từ Cài đặt ("Rung nhẹ") nên mọi nơi gọi đều tôn trọng lựa chọn của người dùng.
@MainActor
enum Haptics {
    static var enabled = true

    static func tap() { AmThanh.shared.choi(.cham); if enabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() } }
    static func select() { AmThanh.shared.choi(.chon); if enabled { UISelectionFeedbackGenerator().selectionChanged() } }
    static func ok() { AmThanh.shared.choi(.dung); if enabled { UINotificationFeedbackGenerator().notificationOccurred(.success) } }
    static func fail() { AmThanh.shared.choi(.sai); if enabled { UINotificationFeedbackGenerator().notificationOccurred(.error) } }
}

/// Nét parabol + chấm tự vẽ: dấu hiệu riêng của app.
struct ParabolaMark: View {
    var progress: CGFloat = 1
    var lineWidth: CGFloat = 3
    var dotScale: CGFloat = 1

    var body: some View {
        if ThemeState.shared.laVuon {
            Ico(.toan, size: 30).foregroundStyle(Palette.accent)
        } else {
            cong
        }
    }

    private var cong: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Path { p in
                    let n = 40
                    for i in 0...n {
                        let t = CGFloat(i) / CGFloat(n)
                        let x = w * t
                        let u = t * 2 - 1
                        let y = h * (0.28 + 0.72 * (1 - u * u))
                        if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .trim(from: 0, to: progress)
                .stroke(Palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                Circle()
                    .fill(Palette.accent)
                    .frame(width: lineWidth * 2.6, height: lineWidth * 2.6)
                    .scaleEffect(dotScale)
                    .position(x: w / 2, y: h - lineWidth * 3.6)
            }
        }
    }
}
