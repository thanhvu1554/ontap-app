import Observation
import OnCore
import SwiftUI

/// Sắc nhận diện của từng môn (và module Ngoại ngữ). Mỗi môn một vùng màu cách xa nhau trên vòng màu
/// để chỉ cần liếc là biết đang ở môn nào: Toán đất nung, Lí xanh trời sâu, Hóa lục ngọc, Anh đỏ mận, Ngoại ngữ tím.
/// Bản tối sáng hơn để đủ tương phản trên nền than; chữ trên nền màu dùng `Palette.onAccent`.
enum SacMon: String, CaseIterable, Sendable {
    case toan, ly, hoa, anh, ngoaiNgu

    init(_ mon: MonHoc) {
        switch mon {
        case .toan: self = .toan
        case .ly: self = .ly
        case .hoa: self = .hoa
        case .anh: self = .anh
        }
    }

    var mau: Color {
        switch self {
        case .toan: return Color.adaptive(light: 0xC8562E, dark: 0xF08A5D)
        case .ly: return Color.adaptive(light: 0x1F6DB0, dark: 0x6CB4F0)
        case .hoa: return Color.adaptive(light: 0x0B8566, dark: 0x4CCFA6)
        case .anh: return Color.adaptive(light: 0xB2336A, dark: 0xF27BAA)
        case .ngoaiNgu: return Color.adaptive(light: 0x6045C8, dark: 0xA894FF)
        }
    }

    /// Sắc đậm (cuối gradient thẻ môn).
    var dam: Color {
        switch self {
        case .toan: return Color.adaptive(light: 0x8A3216, dark: 0xB4512C)
        case .ly: return Color.adaptive(light: 0x103E70, dark: 0x2B67A3)
        case .hoa: return Color.adaptive(light: 0x05563F, dark: 0x1D8C6C)
        case .anh: return Color.adaptive(light: 0x711A41, dark: 0xA43F6C)
        case .ngoaiNgu: return Color.adaptive(light: 0x35228A, dark: 0x6A55D0)
        }
    }

    /// Ký tự lớn làm hình nền thẻ môn (serif New York).
    var kyTu: String {
        switch self {
        case .toan: return "π"
        case .ly: return "λ"
        case .hoa: return "Fe"
        case .anh: return "Aa"
        case .ngoaiNgu: return "あ"
        }
    }

    var symbol: String {
        switch self {
        case .toan: return "function"
        case .ly: return "atom"
        case .hoa: return "testtube.2"
        case .anh: return "textformat.abc"
        case .ngoaiNgu: return "globe.asia.australia"
        }
    }

    var ten: String {
        switch self {
        case .toan: return MonHoc.toan.ten
        case .ly: return MonHoc.ly.ten
        case .hoa: return MonHoc.hoa.ten
        case .anh: return MonHoc.anh.ten
        case .ngoaiNgu: return "Ngoại ngữ"
        }
    }

    /// Gradient chéo của thẻ môn: màu nhấn → sắc đậm.
    var gradient: LinearGradient {
        LinearGradient(colors: [mau, dam], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Sắc đang áp dụng cho toàn app. AppModel đặt khi đổi môn hoặc khi vào/ra Ngoại ngữ.
/// Không gắn MainActor để `Palette.accent` (static, nonisolated) đọc được ở mọi nơi; chỉ ghi trên luồng chính.
@Observable
final class ThemeState: @unchecked Sendable {
    static let shared = ThemeState()
    var sac: SacMon = .toan
}

// MARK: - Bề mặt và độ nổi

/// Bề mặt thẻ: sáng thì nổi bằng bóng mềm + viền mảnh; tối thì không bóng (bóng vô hình trên nền tối), chỉ viền.
struct SurfaceModifier: ViewModifier {
    var radius: CGFloat = Radius.card
    var fill: Color = Palette.card
    var raised = true
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(fill, in: shape)
            .overlay(shape.stroke(Palette.rule.opacity(scheme == .dark ? 1 : 0.7), lineWidth: Stroke.hairline))
            .shadow(color: .black.opacity(raised && scheme != .dark ? 0.05 : 0), radius: 1, x: 0, y: 1)
            .shadow(color: .black.opacity(raised && scheme != .dark ? 0.06 : 0), radius: 14, x: 0, y: 6)
    }
}

extension View {
    /// Thẻ chuẩn của app (thay cho nền trắng + viền lặp lại ở từng màn).
    func surface(radius: CGFloat = Radius.card, fill: Color = Palette.card, raised: Bool = true) -> some View {
        modifier(SurfaceModifier(radius: radius, fill: fill, raised: raised))
    }
}

// MARK: - Dấu hiệu môn

/// Huy hiệu môn: ô bo tròn màu môn với biểu tượng trắng. Dùng ở thanh môn, ngăn kéo, tiêu đề màn.
struct MonBadge: View {
    let sac: SacMon
    var size: CGFloat = 32

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(sac.gradient)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: sac.symbol)
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Ký tự môn cỡ lớn, nghiêng, mờ: hình nền cá tính cho thẻ môn và màn trống.
struct MonWatermark: View {
    let sac: SacMon
    var size: CGFloat = 150
    var opacity: Double = 0.16

    var body: some View {
        Text(sac.kyTu)
            .font(.system(size: size, weight: .bold, design: .serif))
            .italic()
            .foregroundStyle(.white.opacity(opacity))
            .rotationEffect(.degrees(-8))
            .fixedSize()
            .accessibilityHidden(true)
    }
}
