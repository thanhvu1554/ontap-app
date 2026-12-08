import OnCore
import SwiftUI

/// Vòng tiến độ: số phần trăm giữa vòng lăn bằng `.numericText()`.
struct ProgressRing: View {
    let progress: Double
    var size: CGFloat = 44
    var lineWidth: CGFloat = 4
    var showsNumber = true

    var body: some View {
        let p = min(1, max(0, progress))
        ZStack {
            Circle().stroke(Ink.faint, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: p)
                .stroke(p >= 0.8 ? Palette.dung : Palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if showsNumber {
                Text("\(Int((p * 100).rounded()))")
                    .font(.system(size: size * 0.32, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
            }
        }
        .frame(width: size, height: size)
        .animation(Motion.smooth, value: p)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tiến độ \(Int((p * 100).rounded())) phần trăm")
    }
}

/// Hạng 80/20: vàng ★ (màu nhấn đặc), bạc (viền), đồng (chữ mờ).
struct HangBadge: View {
    let hang: Hang?
    var compact = false

    var body: some View {
        if let hang {
            HStack(spacing: 3) {
                if hang == .vang { Image(systemName: "star.fill").font(.system(size: 9, weight: .bold)) }
                Text(hang.ten).font(TypeScale.micro).tracking(0.3)
            }
            .foregroundStyle(fg(hang))
            .padding(.horizontal, compact ? 7 : 9)
            .padding(.vertical, 3)
            .background(bg(hang), in: Capsule())
            .overlay(Capsule().stroke(hang == .bac ? Ink.tertiary : Color.clear, lineWidth: Stroke.hairline))
            .accessibilityLabel("Hạng \(hang.ten)")
        }
    }

    private func fg(_ h: Hang) -> Color {
        switch h {
        case .vang: return Palette.onAccent
        case .bac: return Ink.secondary
        case .dong: return Ink.tertiary
        }
    }

    private func bg(_ h: Hang) -> Color {
        switch h {
        case .vang: return Palette.accent
        case .bac: return Color.clear
        case .dong: return Ink.wash
        }
    }
}

struct ScopeChip: View {
    let muc: String
    var onAccent = false

    static func ten(_ muc: String) -> String {
        switch muc {
        case "trong_tam": return "Trọng tâm"
        case "cu": return "Cũ"
        default: return "Ngoài"
        }
    }

    var body: some View {
        Text(Self.ten(muc))
            .font(TypeScale.micro)
            .tracking(0.3)
            .foregroundStyle(onAccent ? Palette.onAccent : (muc == "trong_tam" ? Palette.accent : Ink.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(onAccent ? Palette.onAccent.opacity(0.2) : (muc == "trong_tam" ? Palette.accent.opacity(0.12) : Ink.wash), in: Capsule())
    }
}

/// Thẻ nền trắng bo `card` có viền mảnh.
struct LuyenCard<Content: View>: View {
    var padding: CGFloat = Space.l
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
    }
}

/// Nhãn đầu mục: chữ nhỏ viết hoa, mờ.
struct SectionLabel: View {
    let text: String
    var symbol: String?

    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }
            Text(text).font(TypeScale.micro).textCase(.uppercase).tracking(0.7)
        }
        .foregroundStyle(Ink.tertiary)
    }
}

/// Chip bật/tắt (bộ lọc).
struct FilterChip: View {
    let title: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            Haptics.select()
            withAnimation(Motion.snappy) { isOn.toggle() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                Text(title).font(TypeScale.calloutStrong)
            }
            .foregroundStyle(isOn ? Palette.onAccent : Palette.ink)
            .padding(.horizontal, Space.m + 2)
            .frame(height: 36)
            .background(isOn ? Palette.accent : Palette.card, in: Capsule())
            .overlay(Capsule().stroke(isOn ? Color.clear : Palette.rule, lineWidth: Stroke.hairline))
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: - Thanh tiến độ "mực loang"

private struct InkBarShape: Shape {
    var progress: CGFloat
    var phase: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, phase) }
        set { progress = newValue.first; phase = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let frac = min(1, max(0, progress))
        let edge = rect.width * frac
        guard edge > 0.5 else { return p }
        let wobble: CGFloat = frac < 1 ? min(5, rect.height * 0.55) : 0
        p.move(to: .zero)
        let steps = 16
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let x = edge + wobble * sin(t * 7 + phase)
            p.addLine(to: CGPoint(x: min(rect.width, max(0, x)), y: rect.height * t))
        }
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        // Vài giọt mực loang phía trước mép.
        if frac < 1 {
            for k in 0..<3 {
                let r = rect.height * (0.16 + 0.07 * CGFloat(k)) * (1 + 0.25 * sin(phase * 1.3 + CGFloat(k)))
                let cx = edge + wobble + 6 + CGFloat(k) * 9
                guard cx + r < rect.width else { continue }
                p.addEllipse(in: CGRect(x: cx - r, y: rect.midY - r + CGFloat(k - 1) * 2, width: r * 2, height: r * 2))
            }
        }
        return p
    }
}

struct InkProgressBar: View {
    let progress: Double
    var height: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion || progress >= 1)) { tl in
            let phase = reduceMotion ? 0 : CGFloat(tl.date.timeIntervalSinceReferenceDate * 3.2)
            InkBarShape(progress: CGFloat(progress), phase: phase.truncatingRemainder(dividingBy: 2 * .pi * 40))
                .fill(Palette.accent)
                .frame(height: height)
                .background(Ink.wash, in: Capsule())
                .clipShape(Capsule())
        }
        .frame(height: height)
        .animation(Motion.smooth, value: progress)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int(progress * 100)) phần trăm")
    }
}

// MARK: - Zoom từ thẻ dạng

struct ZoomSource: ViewModifier {
    let id: String
    @Environment(\.zoomNamespace) private var ns

    func body(content: Content) -> some View {
        if let ns { content.matchedTransitionSource(id: id, in: ns) } else { content }
    }
}

struct ZoomDestination: ViewModifier {
    let id: String
    @Environment(\.zoomNamespace) private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let ns, !reduceMotion { content.navigationTransition(.zoom(sourceID: id, in: ns)) } else { content }
    }
}
