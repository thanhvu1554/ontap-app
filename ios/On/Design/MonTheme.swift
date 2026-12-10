import Observation
import OnCore
import SwiftUI

/// Sắc nhận diện của từng môn (và module Ngoại ngữ). Mỗi môn một vùng màu cách xa nhau trên vòng màu
/// để chỉ cần liếc là biết đang ở môn nào: Toán mực tím, Lí xanh dương, Hóa xanh ngọc, Anh đỏ mận, Ngoại ngữ chàm xám.
/// Tránh xanh lá (trùng màu "đúng"), đỏ (trùng bút đỏ "sai") và vàng (trùng 80/20).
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
        case .toan: return Color.adaptive(light: 0x4B3BC9, dark: 0xA99DFF)
        case .ly: return Color.adaptive(light: 0x1767BF, dark: 0x6CB4F0)
        case .hoa: return Color.adaptive(light: 0x0A7C86, dark: 0x4CC9D0)
        case .anh: return Color.adaptive(light: 0xB2336A, dark: 0xF27BAA)
        case .ngoaiNgu: return Color.adaptive(light: 0x3B4A6B, dark: 0xA7B6D8)
        }
    }

    /// Sắc đậm (cuối gradient thẻ môn).
    var dam: Color {
        switch self {
        case .toan: return Color.adaptive(light: 0x2D2190, dark: 0x6F5FE0)
        case .ly: return Color.adaptive(light: 0x103E70, dark: 0x2B67A3)
        case .hoa: return Color.adaptive(light: 0x05545B, dark: 0x1E8E94)
        case .anh: return Color.adaptive(light: 0x711A41, dark: 0xA43F6C)
        case .ngoaiNgu: return Color.adaptive(light: 0x242E45, dark: 0x5E6E95)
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

    /// Nền phẳng màu môn (giữ kiểu LinearGradient để các chỗ gọi cũ không phải đổi; không còn pha màu trang trí).
    var gradient: LinearGradient {
        LinearGradient(colors: [mau, mau], startPoint: .top, endPoint: .bottom)
    }
}

/// Sắc đang áp dụng cho toàn app. AppModel đặt khi đổi môn hoặc khi vào/ra Ngoại ngữ.
/// Không gắn MainActor để `Palette.accent` (static, nonisolated) đọc được ở mọi nơi; chỉ ghi trên luồng chính.
@Observable
final class ThemeState: @unchecked Sendable {
    static let shared = ThemeState()
    var sac: SacMon = .toan
    var kieu: KieuGiaoDien = .gon
    var laVuon: Bool { kieu == .vuon }
}

// MARK: - Bề mặt và độ nổi

/// Bề mặt thẻ: viền mảnh + mép đáy 1pt khi sáng; tối chỉ viền.
struct SurfaceModifier: ViewModifier {
    var radius: CGFloat = Radius.card
    var fill: Color = Palette.card
    var raised = true
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if ThemeState.shared.laVuon {
            content.background { NenPixel(nen: fill) }
        } else {
            phang(content)
        }
    }

    private func phang(_ content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return content
            .background(fill, in: shape)
            .overlay(shape.stroke(Palette.rule.opacity(scheme == .dark ? 1 : 0.7), lineWidth: Stroke.hairline))
            // Phẳng như tờ giấy: chỉ một mép bóng 1pt ở đáy khi sáng, không quầng mờ.
            .shadow(color: .black.opacity(raised && scheme != .dark ? 0.04 : 0), radius: 0, x: 0, y: 1)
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
                Ico(sf: sac.symbol, size: (size * 0.46) * 1.25, weight: .semibold)
                    .foregroundStyle(Palette.onAccent)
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
            .font(.on(size: size, weight: .bold, design: .serif))
            .italic()
            .foregroundStyle(.white.opacity(opacity))
            .rotationEffect(.degrees(-8))
            .fixedSize()
            .accessibilityHidden(true)
    }
}
