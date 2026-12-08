import OnCore
import SwiftUI
import UIKit

// MARK: 1. Nét mực

/// Bát parabol: từ đầu trái xuống đỉnh rồi lên đầu phải (để dùng với `trim`).
struct BowlShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let n = 60
        for i in 0...n {
            let t = Double(i) / Double(n)
            let u = t * 2 - 1
            let pt = CGPoint(x: rect.minX + rect.width * t, y: rect.minY + rect.height * (1 - u * u))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}

/// Parabol được vẽ dần bằng `trim`, đỉnh nảy thành chấm, lời chào hiện theo từng chữ.
struct InkSplash: View {
    let data: SplashData
    let p: Double

    var body: some View {
        let draw = Ease.out(Ease.seg(p, 0.0, 0.55))
        let pop = Ease.back(Ease.seg(p, 0.5, 0.72))
        let text = Ease.seg(p, 0.55, 1.0)
        VStack(spacing: 26) {
            ZStack {
                BowlShape()
                    .trim(from: 0, to: draw)
                    .stroke(Palette.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                Circle()
                    .fill(Palette.accent)
                    .frame(width: 26, height: 26)
                    .scaleEffect(pop)
                    .offset(y: 47)
            }
            .frame(width: 210, height: 150)
            Text(revealedText(data.buoi.loiChao, progress: text, color: Palette.ink))
                .font(TypeScale.greeting)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .offset(y: -30)
    }
}

// MARK: 2. Đếm ngày

/// Số ngày còn lại lật kiểu bảng sân bay; dòng phụ nhắc chương hôm nay.
struct CountdownSplash: View {
    let data: SplashData
    let p: Double

    var body: some View {
        let n = max(0, data.ngayConLai ?? 28)
        let digits = String(n).map { Int(String($0)) ?? 0 }
        let padded = digits.count < 2 ? [0] + digits : digits
        VStack(spacing: 28) {
            HStack(spacing: 10) {
                ForEach(Array(padded.enumerated()), id: \.offset) { i, d in
                    FlapTile(target: d, q: Ease.seg(p, 0.04 + 0.1 * Double(i), 0.62 + 0.1 * Double(i)))
                }
            }
            VStack(spacing: 8) {
                Text("ngày nữa là thi")
                    .font(TypeScale.title)
                    .opacity(Ease.seg(p, 0.6, 0.8))
                    .offset(y: (1 - Ease.out(Ease.seg(p, 0.6, 0.85))) * 8)
                Text("Hôm nay ôn \(data.chuong) nhé")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .opacity(Ease.seg(p, 0.75, 0.95))
            }
        }
        .offset(y: -20)
    }
}

struct FlapTile: View {
    let target: Int
    let q: Double
    private let steps = 8.0

    var body: some View {
        let s = (q * steps + 0.5).rounded(.down)
        let value = (target + Int(steps - s) % 10 + 10) % 10
        let squash = abs(cos(Double.pi * q * steps))
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ink)
            Text("\(value)")
                .font(.system(size: 76, weight: .semibold, design: .serif).monospacedDigit())
                .foregroundStyle(Palette.paper)
                .scaleEffect(y: max(0.04, squash))
            Rectangle().fill(Palette.paper.opacity(0.35)).frame(height: 1.5)
        }
        .frame(width: 74, height: 108)
    }
}

// MARK: 3. Vectơ

/// Các mũi tên bay vào ghép thành chữ "Ôn", rồi tan thành hạt.
struct VectorSplash: View {
    let data: SplashData
    let p: Double

    private struct Arrow {
        var tail: CGPoint
        var head: CGPoint
    }

    /// Chữ "Ôn" trong hộp đơn vị 1,0 × 0,7: mỗi nét chia thành các đoạn là các mũi tên.
    private static let arrows: [Arrow] = {
        var out: [Arrow] = []
        func chain(_ points: [CGPoint]) {
            for i in 0..<(points.count - 1) { out.append(Arrow(tail: points[i], head: points[i + 1])) }
        }
        // Ô: elip + mũ
        var ring: [CGPoint] = []
        for i in 0...10 {
            let a = Double.pi * 0.5 + 2 * Double.pi * Double(i) / 10
            ring.append(CGPoint(x: 0.22 + 0.17 * cos(a), y: 0.46 + 0.22 * sin(a)))
        }
        chain(ring)
        chain([CGPoint(x: 0.11, y: 0.17), CGPoint(x: 0.22, y: 0.03)])
        chain([CGPoint(x: 0.22, y: 0.03), CGPoint(x: 0.33, y: 0.17)])
        // n: thân trái, vòm, thân phải
        chain((0...3).map { CGPoint(x: 0.58, y: 0.70 - 0.30 * Double($0) / 3) })
        var arch: [CGPoint] = []
        for i in 0...5 {
            let a = Double.pi - Double.pi * Double(i) / 5
            arch.append(CGPoint(x: 0.71 + 0.13 * cos(a), y: 0.46 - 0.13 * sin(a)))
        }
        chain(arch)
        chain((0...3).map { CGPoint(x: 0.84, y: 0.46 + 0.24 * Double($0) / 3) })
        return out
    }()

    var body: some View {
        let caption = Ease.seg(p, 0.55, 0.78) * (1 - Ease.seg(p, 0.85, 1.0))
        ZStack {
            Canvas { ctx, size in
                let side = min(size.width - 56, 340)
                let origin = CGPoint(x: (size.width - side) / 2, y: size.height * 0.42 - side * 0.35)
                func map(_ pt: CGPoint) -> CGPoint { CGPoint(x: origin.x + pt.x * side, y: origin.y + pt.y * side) }
                for (i, a) in Self.arrows.enumerated() {
                    // Hạt giả ngẫu nhiên xác định theo chỉ số: hướng bay vào và hướng tan.
                    let ang = Double(i) * 2.399963
                    let fly = Ease.out(Ease.seg(p, 0.0 + 0.012 * Double(i), 0.52 + 0.012 * Double(i)))
                    let away = CGFloat(1 - fly) * size.width * 0.9
                    let dx = CGFloat(cos(ang)) * away
                    let dy = CGFloat(sin(ang)) * away * 0.8
                    let dissolve = Ease.seg(p, 0.8, 1.0)
                    let alpha = (0.15 + 0.85 * fly) * (1 - dissolve)
                    let t = map(a.tail), h = map(a.head)
                    let tail = CGPoint(x: t.x + dx, y: t.y + dy), head = CGPoint(x: h.x + dx, y: h.y + dy)
                    var line = Path()
                    line.move(to: tail)
                    line.addLine(to: head)
                    let ux = head.x - tail.x, uy = head.y - tail.y
                    let len = max(0.001, hypot(ux, uy))
                    let nx = ux / len, ny = uy / len
                    let hs: CGFloat = 7
                    line.move(to: CGPoint(x: head.x - nx * hs + ny * hs * 0.6, y: head.y - ny * hs - nx * hs * 0.6))
                    line.addLine(to: head)
                    line.addLine(to: CGPoint(x: head.x - nx * hs - ny * hs * 0.6, y: head.y - ny * hs + nx * hs * 0.6))
                    ctx.stroke(line, with: .color(Palette.accent.opacity(alpha)),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    // Tan thành hạt
                    if dissolve > 0 {
                        let mid = CGPoint(x: (head.x + tail.x) / 2, y: (head.y + tail.y) / 2)
                        for k in 0..<3 {
                            let pa = ang + Double(k) * 2.1
                            let dist = dissolve * (26 + Double(k) * 14)
                            let c = CGPoint(x: mid.x + CGFloat(cos(pa) * dist), y: mid.y + CGFloat(sin(pa) * dist - dissolve * 10))
                            let r = CGFloat(3.2 * (1 - dissolve) + 0.6)
                            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                                     with: .color(Palette.accent.opacity((1 - dissolve) * 0.9)))
                        }
                    }
                }
            }
            VStack {
                Spacer()
                Text("Ôn thi cuối kỳ I")
                    .font(TypeScale.title)
                    .foregroundStyle(Ink.secondary)
                    .opacity(caption)
                    .padding(.bottom, 150)
            }
        }
    }
}

// MARK: 4. Ảnh theo giờ

/// Ảnh theo giờ (Resources/Photos), Ken Burns chậm, lớp mờ giấy. Thiếu ảnh thì dùng gradient.
struct PhotoSplash: View {
    let data: SplashData
    let p: Double

    static func photo(_ buoi: BuoiTrongNgay) -> UIImage? {
        guard let path = Bundle.main.path(forResource: buoi.tenAnh, ofType: "jpg") else { return nil }
        return UIImage(contentsOfFile: path)
    }

    private var gradient: LinearGradient {
        let colors: [Color]
        switch data.buoi {
        case .sang: colors = [Color(hex: 0xF4C9A0), Color(hex: 0xF5EBD8)]
        case .chieu: colors = [Color(hex: 0xE9A96B), Color(hex: 0xD9C7B0)]
        case .toi: colors = [Color(hex: 0x4A4A6A), Color(hex: 0xC8643B)]
        case .khuya: colors = [Color(hex: 0x0E1224), Color(hex: 0x30344F)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottomLeading) {
                if let img = Self.photo(data.buoi) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(1.0 + 0.09 * Ease.inOut(p))
                        .clipped()
                } else {
                    gradient.ignoresSafeArea()
                }
                Palette.paper.opacity(0.28)
                LinearGradient(colors: [Palette.paper.opacity(0), Palette.paper.opacity(0.88)],
                               startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 8) {
                    Text(data.buoi.loiChao)
                        .font(TypeScale.greeting)
                        .foregroundStyle(Palette.ink)
                    if let d = data.ngayConLai {
                        Text("Còn \(d) ngày nữa là thi")
                            .font(TypeScale.callout)
                            .foregroundStyle(Ink.secondary)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 96)
                .opacity(Ease.seg(p, 0.15, 0.55))
                .offset(y: (1 - Ease.out(Ease.seg(p, 0.15, 0.7))) * 14)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

// MARK: 5. Chuỗi ngày học

/// Ngọn lửa, số ngày liên tiếp tăng dần, bảy ô trong tuần sáng lần lượt.
struct StreakSplash: View {
    let data: SplashData
    let p: Double

    private static let days = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    var body: some View {
        let n = max(1, data.streak)
        let shown = Int((Double(n) * Ease.out(Ease.seg(p, 0.05, 0.6))).rounded())
        let pulse = 1 + 0.05 * sin(p * Double.pi * 6)
        VStack(spacing: 14) {
            Image(systemName: "flame.fill")
                .font(.system(size: 76))
                .foregroundStyle(Palette.accent)
                .scaleEffect(pulse * (0.7 + 0.3 * Ease.back(Ease.seg(p, 0, 0.3))))
            Text("\(shown)")
                .font(TypeScale.display)
                .contentTransition(.numericText())
            Text("ngày học liên tiếp")
                .font(TypeScale.title)
                .foregroundStyle(Ink.secondary)
                .opacity(Ease.seg(p, 0.4, 0.65))
            HStack(spacing: 10) {
                ForEach(0..<7, id: \.self) { i in
                    let on = i < data.tuanNay.count && data.tuanNay[i]
                    let lit = on ? Ease.back(Ease.seg(p, 0.35 + 0.07 * Double(i), 0.55 + 0.07 * Double(i))) : 0
                    VStack(spacing: 6) {
                        Circle()
                            .fill(on ? Palette.accent : Ink.faint)
                            .frame(width: 30, height: 30)
                            .overlay { if on { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Palette.onAccent) } }
                            .scaleEffect(on ? 0.5 + 0.5 * lit : 1)
                            .opacity(on ? Ease.clamp(lit * 1.2) : 1)
                        Text(Self.days[i])
                            .font(TypeScale.micro)
                            .foregroundStyle(Ink.tertiary)
                    }
                }
            }
            .padding(.top, 18)
        }
        .offset(y: -20)
    }
}

// MARK: 6. Trục số

/// Điểm chạy trên trục số, khoảng nghiệm [-1; 3] được tô dần.
struct NumberLineSplash: View {
    let data: SplashData
    let p: Double

    var body: some View {
        let run = Ease.inOut(Ease.seg(p, 0.05, 0.68))
        let lo = -3.0, hi = 5.0
        let x = lo + (hi - lo) * run
        let a = -1.0, b = 3.0
        let fillEnd = min(max(x, a), b)
        VStack(spacing: 34) {
            GeometryReader { geo in
                let w: CGFloat = geo.size.width - 48
                let left: CGFloat = 24
                let y: CGFloat = geo.size.height / 2
                let px: (Double) -> CGFloat = { v in left + w * CGFloat((v - lo) / (hi - lo)) }
                ZStack {
                    Path { path in
                        path.move(to: CGPoint(x: left, y: y))
                        path.addLine(to: CGPoint(x: left + w, y: y))
                    }
                    .stroke(Ink.tertiary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    ForEach(-3...5, id: \.self) { v in
                        Path { path in
                            path.move(to: CGPoint(x: px(Double(v)), y: y - 7))
                            path.addLine(to: CGPoint(x: px(Double(v)), y: y + 7))
                        }
                        .stroke(Ink.tertiary, lineWidth: 1.5)
                        Text("\(v)")
                            .font(TypeScale.number)
                            .foregroundStyle(Ink.secondary)
                            .position(x: px(Double(v)), y: y + 26)
                    }
                    if fillEnd > a {
                        Path { path in
                            path.move(to: CGPoint(x: px(a), y: y))
                            path.addLine(to: CGPoint(x: px(fillEnd), y: y))
                        }
                        .stroke(Palette.accent, style: StrokeStyle(lineWidth: 8, lineCap: .butt))
                    }
                    bracket(at: px(a), y: y, opening: true)
                        .opacity(x >= a ? 1 : 0)
                    bracket(at: px(b), y: y, opening: false)
                        .opacity(x >= b ? 1 : 0)
                    Circle()
                        .fill(Palette.ink)
                        .frame(width: 18, height: 18)
                        .position(x: px(x), y: y)
                }
            }
            .frame(height: 90)
            VStack(spacing: 8) {
                Text("−1 ≤ x ≤ 3")
                    .font(TypeScale.largeTitle.monospacedDigit())
                    .opacity(Ease.seg(p, 0.66, 0.86))
                Text("Hôm nay ôn \(data.chuong) nhé")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .opacity(Ease.seg(p, 0.78, 0.98))
            }
        }
        .offset(y: -20)
    }

    private func bracket(at x: CGFloat, y: CGFloat, opening: Bool) -> some View {
        let dir: CGFloat = opening ? 1 : -1
        return Path { path in
            path.move(to: CGPoint(x: x + dir * 9, y: y - 20))
            path.addLine(to: CGPoint(x: x, y: y - 20))
            path.addLine(to: CGPoint(x: x, y: y + 20))
            path.addLine(to: CGPoint(x: x + dir * 9, y: y + 20))
        }
        .stroke(Palette.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
    }
}
