import SwiftUI

/// Hiệu ứng chuyển động dùng chung cho câu hỏi: rung ngang (sai), vòng lan (đúng), confetti nhỏ (xong bộ câu).
/// Reduce Motion: không rung, không confetti; vòng lan thành một lần nháy mờ.

struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 9
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(shakes * .pi * 2), y: 0))
    }
}

extension View {
    /// Rung ngang ba nhịp mỗi khi `trigger` tăng (không rung khi Reduce Motion).
    func shake(trigger: Int, reduceMotion: Bool) -> some View {
        modifier(ShakeTrigger(trigger: trigger, reduceMotion: reduceMotion))
    }
}

private struct ShakeTrigger: ViewModifier {
    let trigger: Int
    let reduceMotion: Bool
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .modifier(ShakeEffect(shakes: phase))
            .onChange(of: trigger) {
                guard !reduceMotion else { return }
                phase = 0
                withAnimation(.linear(duration: 0.42)) { phase = 3 }
            }
    }
}

private struct RippleValue {
    var scale: CGFloat = 0.3
    var opacity: CGFloat = 0
}

/// Vòng tròn lan ra rồi tan mỗi khi `trigger` tăng. Đặt phía sau biểu tượng; không nhận chạm.
struct RippleView: View {
    let trigger: Int
    var color: Color = Palette.dung
    var reach: CGFloat = 3.4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .stroke(color, lineWidth: 2.5)
            .keyframeAnimator(initialValue: RippleValue(), trigger: trigger) { view, v in
                view.scaleEffect(v.scale).opacity(v.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    LinearKeyframe(0.3, duration: 0.01)
                    CubicKeyframe(reduceMotion ? 1 : reach, duration: 0.7)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0.55, duration: 0.01)
                    CubicKeyframe(0, duration: 0.7)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Confetti nhỏ vẽ bằng Canvas, chạy khoảng 1,8 s mỗi khi `trigger` tăng.
struct ConfettiView: View {
    let trigger: Int
    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let duration = 1.8
    private static let count = 46

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { tl in
            Canvas { ctx, size in
                guard let start else { return }
                let t = tl.date.timeIntervalSince(start)
                guard t >= 0, t < Self.duration else { return }
                let palette: [Color] = [Palette.accent, Palette.dung, Palette.accent.opacity(0.55), Ink.tertiary, Palette.dung.opacity(0.6)]
                for i in 0..<Self.count {
                    let r1 = Self.rand(i, 1), r2 = Self.rand(i, 2), r3 = Self.rand(i, 3), r4 = Self.rand(i, 4)
                    let angle = -Double.pi / 2 + (r1 - 0.5) * 1.9
                    let speed = 260 + r2 * 360
                    let g = 900.0
                    let x = size.width / 2 + CGFloat(cos(angle) * speed * t)
                    let y = size.height * 0.45 + CGFloat(sin(angle) * speed * t + 0.5 * g * t * t)
                    let fade = 1 - Ease.seg(t, 1.2, Self.duration)
                    let w = CGFloat(5 + r3 * 5), h = CGFloat(3 + r4 * 4)
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    if !ThemeState.shared.laVuon { c.rotate(by: .radians(r3 * 6 + t * (2 + r4 * 6))) }
                    c.opacity = fade
                    c.fill(Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: ThemeState.shared.laVuon ? 0 : 1.5),
                           with: .color(palette[i % palette.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            guard !reduceMotion else { return }
            let mine = Date()
            start = mine
            Task {
                try? await Task.sleep(for: .seconds(Self.duration + 0.1))
                // Có đợt confetti mới hơn thì để nó chạy hết, đừng tắt sớm.
                if start == mine { start = nil }
            }
        }
    }

    /// Số giả ngẫu nhiên xác định theo (chỉ số, kênh) trong [0, 1).
    private static func rand(_ i: Int, _ k: Int) -> Double {
        let v = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453
        return v - v.rounded(.down)
    }
}
