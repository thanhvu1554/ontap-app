import OnCore
import SwiftUI

// Thành phần dùng chung của Ma trận đề, Tạo đề, Đề của tôi, Nạp kiến thức.

extension View {
    /// Thẻ chuẩn (bề mặt nổi nhẹ, xem `surface`).
    func deCard(padding: CGFloat = Space.l) -> some View {
        self
            .padding(padding)
            .surface()
    }

    /// Nền giấy cho màn con.
    func deScreen() -> some View {
        self
            .background(Palette.paper.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Nút chính: capsule màu nhấn.
struct PrimaryButtonStyle: ButtonStyle {
    var compact = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? TypeScale.calloutStrong : TypeScale.headline)
            .foregroundStyle(enabled ? Palette.onAccent : Ink.tertiary)
            .padding(.horizontal, compact ? Space.l : Space.xl)
            .frame(minHeight: compact ? Size.buttonCompact : Size.button)
            .frame(maxWidth: compact ? nil : .infinity)
            .background {
                Capsule().fill(enabled ? AnyShapeStyle(LinearGradient(colors: [Palette.accent, Palette.accentDeep],
                                                                       startPoint: .top, endPoint: .bottom))
                                       : AnyShapeStyle(Ink.faint))
            }
            .overlay(Capsule().strokeBorder(.white.opacity(enabled ? 0.18 : 0), lineWidth: Stroke.hairline))
            .shadow(color: Palette.accent.opacity(enabled ? 0.28 : 0), radius: 10, x: 0, y: 5)
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

/// Nút phụ: viền mảnh, chữ mực.
struct QuietButtonStyle: ButtonStyle {
    var compact = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? TypeScale.calloutStrong : TypeScale.headline)
            .foregroundStyle(enabled ? Palette.ink : Ink.tertiary)
            .padding(.horizontal, compact ? Space.l : Space.xl)
            .frame(minHeight: compact ? Size.buttonCompact : Size.button)
            .frame(maxWidth: compact ? nil : .infinity)
            .background(Capsule().fill(Palette.card))
            .overlay(Capsule().stroke(Palette.rule, lineWidth: Stroke.hairline))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

struct MucChip: View {
    let muc: String
    var body: some View {
        Text(muc)
            .font(TypeScale.micro)
            .foregroundStyle(Muc.bac(muc) >= 2 ? Palette.onAccent : Palette.ink)
            .padding(.horizontal, 6)
            .frame(minHeight: 18)
            .background(Palette.mucDo(muc), in: Capsule())
    }
}

struct PhamViChip: View {
    let phamVi: String
    var body: some View {
        let tt = phamVi == "trong_tam"
        Text(PhamViTen.ngan(phamVi))
            .font(TypeScale.micro)
            .foregroundStyle(tt ? Palette.accent : Ink.secondary)
            .padding(.horizontal, 6)
            .frame(minHeight: 18)
            .background((tt ? Palette.accentWash : Ink.wash), in: Capsule())
    }
}

struct VangStar: View {
    var size: CGFloat = 11
    var body: some View {
        Image(systemName: "star.fill")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(Palette.vang)
            .accessibilityLabel("Dạng vàng")
    }
}

/// Thanh tiến độ "mực loang": phần đã chạy có mép lan nhẹ, các vệt mực dao động ở đầu thanh.
struct InkBar: View {
    var value: Double   // 0...100
    var active = true
    var height: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let x = w * min(max(value, 0), 100) / 100
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.wash)
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduce || !active || value >= 100)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    Canvas { ctx, size in
                        let h = size.height
                        ctx.clip(to: Path(roundedRect: CGRect(x: 0, y: 0, width: x, height: h), cornerRadius: h / 2))
                        ctx.fill(Path(CGRect(x: 0, y: 0, width: x, height: h)), with: .color(Palette.accent))
                        // vệt mực sáng chạy dọc phần đã đổ
                        for i in 0..<3 {
                            let phase = t * (0.35 + Double(i) * 0.11) + Double(i) * 1.7
                            let cx = x - (x * 0.5 * (0.5 + 0.5 * sin(phase)))
                            let r = h * (0.9 + 0.35 * sin(phase * 1.3 + 1))
                            ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: h / 2 - r, width: r * 2, height: r * 2)),
                                     with: .color(.white.opacity(0.16)))
                        }
                    }
                    .frame(width: w, height: geo.size.height)
                }
                .frame(width: w, height: geo.size.height)
                // đầu thanh: giọt mực lan
                Circle()
                    .fill(Palette.accent)
                    .frame(width: height * 1.5, height: height * 1.5)
                    .blur(radius: 3)
                    .opacity(value > 0 && value < 100 ? 0.45 : 0)
                    .offset(x: max(0, x - height * 0.75))
            }
        }
        .frame(height: height)
        .animation(Motion.smooth, value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tiến độ")
        .accessibilityValue("\(Int(min(max(value, 0), 100))) phần trăm")
    }
}

/// Dòng lỗi nhỏ màu sai.
struct ErrorLine: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(TypeScale.caption)
            .foregroundStyle(Palette.sai)
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
