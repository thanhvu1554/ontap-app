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
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let card: CGFloat = 16
    static let l: CGFloat = 20
    static let composer: CGFloat = 26
    static let panel: CGFloat = 32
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

/// Màu của app: nền giấy ấm, một màu nhấn đất nung; màu phụ chỉ cho trạng thái.
enum Palette {
    static let paper = Color.adaptive(light: 0xF5F3EC, dark: 0x1F1E1B)
    static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x2A2925)
    static let rule = Color.adaptive(light: 0xE6E1D6, dark: 0x3A3832)
    static let ink = Color.adaptive(light: 0x1F1E1B, dark: 0xECE9E1)
    static let accent = Color.adaptive(light: 0xC8643B, dark: 0xD97A52)
    static let onAccent = Color.adaptive(light: 0xFFFFFF, dark: 0x1F1E1B)
    static let dung = Color.adaptive(light: 0x4E8A5B, dark: 0x6BAA78)
    static let sai = Color.adaptive(light: 0xC2453D, dark: 0xDB6A62)
    /// Bong bóng tin của học sinh.
    static let bubble = Color.adaptive(light: 0xECE8DC, dark: 0x34322D)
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
    static let primary = Palette.ink
    static let secondary = Palette.ink.opacity(0.65)
    static let tertiary = Palette.ink.opacity(0.45)
    static let faint = Palette.ink.opacity(0.14)
    static let wash = Palette.ink.opacity(0.06)
}

/// Thang chữ: serif (New York) là giọng của bot và tiêu đề lớn; SF cho giao diện; số dùng monospacedDigit.
enum TypeScale {
    static let greeting = Font.system(size: 34, weight: .regular, design: .serif)
    static let largeTitle = Font.system(size: 30, weight: .regular, design: .serif)
    static let title = Font.system(size: 22, weight: .semibold, design: .serif)
    static let headline = Font.system(size: 17, weight: .semibold)
    static let body = Font.system(size: 17, weight: .regular)
    static let callout = Font.system(size: 15, weight: .regular)
    static let calloutStrong = Font.system(size: 15, weight: .semibold)
    static let caption = Font.system(size: 13, weight: .regular)
    static let micro = Font.system(size: 11, weight: .semibold)
    static let number = Font.system(size: 15, weight: .medium).monospacedDigit()
    static let display = Font.system(size: 96, weight: .semibold, design: .serif).monospacedDigit()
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

@MainActor
enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
    static func ok() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func fail() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
}

/// Nét parabol + chấm tự vẽ: dấu hiệu riêng của app.
struct ParabolaMark: View {
    var progress: CGFloat = 1
    var lineWidth: CGFloat = 3
    var dotScale: CGFloat = 1

    var body: some View {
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
