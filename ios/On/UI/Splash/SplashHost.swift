import OnCore
import SwiftUI

/// Hàm làm mượt dùng chung cho các màn chào.
enum Ease {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    /// Phần tiến độ của đoạn [from, to] trong p.
    static func seg(_ p: Double, _ from: Double, _ to: Double) -> Double { clamp((p - from) / (to - from)) }
    static func out(_ t: Double) -> Double { 1 - pow(1 - clamp(t), 3) }
    static func inOut(_ t: Double) -> Double { let x = clamp(t); return x * x * (3 - 2 * x) }
    /// Vọt quá một chút rồi về (cho chấm nảy).
    static func back(_ t: Double) -> Double {
        let x = clamp(t) - 1
        let c = 2.2
        return 1 + (c + 1) * x * x * x + c * x * x
    }
}

/// Dữ liệu một màn chào cần.
struct SplashData {
    var kind: SplashKind
    var ngayConLai: Int?
    var streak: Int
    var tuanNay: [Bool]
    var chuong: String
    var buoi: BuoiTrongNgay
}

/// Màn chào khi mở app: ≤ 1,6 s, chạm để bỏ qua. Reduce Motion: hiện sẵn bản cuối và mờ vào.
struct SplashHost: View {
    let data: SplashData
    /// Cố định tiến độ (chế độ mock để chụp ảnh); nil = chạy thật.
    var hold: Double?
    let onFinish: () -> Void

    static let animation = 1.3
    private static let total = 1.6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var leaving = false
    @State private var appeared = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: hold != nil || reduceMotion)) { tl in
            let raw = hold ?? Ease.clamp(tl.date.timeIntervalSince(start) / Self.animation)
            let p = reduceMotion ? 1 : raw
            ZStack {
                Palette.paper.ignoresSafeArea()
                SplashScene(data: data, p: p)
            }
        }
        .opacity((reduceMotion && !appeared) || leaving ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear {
            start = Date()
            withAnimation(.easeOut(duration: 0.3)) { appeared = true }
        }
        .task {
            guard hold == nil else { return }
            let wait = reduceMotion ? 0.9 : Self.total - 0.25
            try? await Task.sleep(for: .seconds(wait))
            finish()
        }
        .accessibilityHidden(true)
    }

    private func finish() {
        guard !leaving, hold == nil else { return }
        withAnimation(.easeOut(duration: 0.25)) { leaving = true }
        Task {
            try? await Task.sleep(for: .seconds(0.26))
            onFinish()
        }
    }
}

struct SplashScene: View {
    let data: SplashData
    let p: Double

    var body: some View {
        if ThemeState.shared.laVuon {
            VuonChao(data: data, p: p)
        } else {
        switch data.kind {
        case .netMuc: InkSplash(data: data, p: p)
        case .demNgay: CountdownSplash(data: data, p: p)
        case .vecto: VectorSplash(data: data, p: p)
        case .anh: PhotoSplash(data: data, p: p)
        case .chuoiNgay: StreakSplash(data: data, p: p)
        case .trucSo: NumberLineSplash(data: data, p: p)
        }
        }
    }
}

/// Chữ hiện dần từng ký tự (bố cục cố định, ký tự chưa tới còn trong suốt nên không giật).
func revealedText(_ text: String, progress: Double, color: Color) -> AttributedString {
    var out = AttributedString()
    let chars = Array(text)
    let n = Double(chars.count)
    for (i, ch) in chars.enumerated() {
        let a = Ease.clamp(progress * (n + 3) - Double(i))
        var piece = AttributedString(String(ch))
        piece.foregroundColor = color.opacity(a)
        out += piece
    }
    return out
}
