import PencilKit
import SwiftUI
import UIKit

/// Tập viết tay: vẽ chữ (kana, chữ cái, từ ngắn) bằng ngón tay lên bảng.
/// Bước 1 tô theo chữ mẫu mờ; bước 2 tắt mẫu, nghe rồi tự viết. Máy chấm bằng độ trùng nét với chữ mẫu.
struct NNVeView: View {
    @Bindable var model: AppModel
    let lang: String
    let baiID: String

    @State private var muc: [NNUnit] = []
    @State private var i = 0
    @State private var drawing = PKDrawing()
    @State private var hienMau = true
    @State private var diem: Double?
    @State private var dat = 0
    @State private var canvasN = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var nn: NgoaiNguStore { model.nn }

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()
            if i < muc.count {
                noiDung(muc[i])
            } else if !muc.isEmpty {
                ketThuc
            } else {
                PlaceholderScreen(title: "Bài này chưa có chữ để viết", symbol: "pencil.slash", detail: nil, note: nil, embedded: true)
            }
        }
        .navigationTitle("Tập viết")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { if i < muc.count { bottomBar(muc[i]) } }
        .onAppear(perform: batDau)
    }

    private func batDau() {
        guard muc.isEmpty, let b = nn.bai(lang, baiID) else { return }
        // Ưu tiên chữ đơn (bảng chữ cái); bài toàn từ thì lấy từ ngắn.
        let all = nn.units(b).filter { $0.loai != .cap }
        let chu = all.filter { $0.loai == .chu }
        muc = chu.isEmpty ? all.filter { $0.chu.count <= 4 } : chu
        phat()
    }

    private func phat() {
        guard i < muc.count, let a = muc[i].au else { return }
        nn.play(lang, a)
    }

    // MARK: Nội dung

    private func noiDung(_ u: NNUnit) -> some View {
        VStack(spacing: Space.l) {
            HStack(spacing: Space.m) {
                InkProgressBar(progress: Double(i) / Double(max(1, muc.count)), height: 8)
                Text("\(i + 1)/\(muc.count)")
                    .font(TypeScale.number).foregroundStyle(Ink.secondary)
                    .contentTransition(.numericText())
            }
            HStack(spacing: Space.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hienMau ? "Tô theo chữ mẫu" : "Nghe rồi tự viết")
                        .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text(hienMau ? u.chu : "?").font(.system(size: 34, weight: .semibold))
                        if let d = u.doc { Text(d).font(TypeScale.headline).foregroundStyle(Ink.secondary) }
                    }
                    if let n = u.nghia, !n.isEmpty { Text(n).font(TypeScale.caption).foregroundStyle(Ink.tertiary) }
                }
                Spacer(minLength: 0)
                NNPlayButton(nn: nn, lang: lang, name: u.au, size: 44)
            }

            BangVe(chu: u.chu, hienMau: hienMau, drawing: $drawing, diem: diem)
                .id(canvasN)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 420)

            if let d = diem {
                Label(d >= NNNet.nguong ? "Trùng \(Int(d * 100))% nét mẫu" : "Mới trùng \(Int(d * 100))% — viết lại cho khớp nét nhé",
                      systemImage: d >= NNNet.nguong ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
                    .font(TypeScale.headline)
                    .foregroundStyle(d >= NNNet.nguong ? Palette.dung : Palette.sai)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.s)
        .animation(Motion.snappy, value: diem)
    }

    private var ketThuc: some View {
        VStack(spacing: Space.l) {
            Image(systemName: "pencil.and.scribble").font(.system(size: 56)).foregroundStyle(Palette.accent)
            Text("Viết xong \(muc.count) chữ").font(TypeScale.title)
            Text("\(dat) chữ viết không nhìn mẫu đạt").font(TypeScale.callout).foregroundStyle(Ink.secondary)
            Button("Viết lại từ đầu") {
                withAnimation(Motion.smooth) { i = 0; dat = 0; hienMau = true; xoa() }
                phat()
            }
            .buttonStyle(PrimaryButtonStyle(compact: true))
        }
        .padding(Space.xl)
    }

    // MARK: Thanh đáy

    private func bottomBar(_ u: NNUnit) -> some View {
        GlassEffectContainer(spacing: Space.m) {
            HStack(spacing: Space.m) {
                Button {
                    Haptics.tap(); xoa()
                } label: {
                    Image(systemName: "eraser").font(.system(size: 18, weight: .semibold)).frame(width: 50, height: 50)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Xóa bảng")

                Button {
                    Haptics.select()
                    withAnimation(Motion.snappy) { hienMau.toggle(); xoa() }
                    if !hienMau { phat() }
                } label: {
                    Image(systemName: hienMau ? "eye.slash" : "eye").font(.system(size: 18, weight: .semibold)).frame(width: 50, height: 50)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel(hienMau ? "Ẩn chữ mẫu" : "Hiện chữ mẫu")

                if let d = diem, d >= NNNet.nguong {
                    Button { tiep(u) } label: {
                        Text(hienMau ? "Viết không nhìn" : (i + 1 < muc.count ? "Chữ tiếp" : "Xong"))
                            .font(TypeScale.headline).foregroundStyle(Palette.onAccent)
                            .frame(maxWidth: .infinity).frame(height: 50)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(Palette.dung).interactive(), in: .capsule)
                } else {
                    Button { cham(u) } label: {
                        Text("Chấm").font(TypeScale.headline).foregroundStyle(Palette.onAccent)
                            .frame(maxWidth: .infinity).frame(height: 50)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(Palette.accent).interactive(), in: .capsule)
                    .disabled(drawing.strokes.isEmpty)
                }
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.bottom, Space.s)
    }

    // MARK: Hành động

    private func xoa() {
        drawing = PKDrawing()
        diem = nil
        canvasN += 1
    }

    private func cham(_ u: NNUnit) {
        let d = NNNet.diem(drawing: drawing, chu: u.chu, side: NNNet.side)
        withAnimation(Motion.snappy) { diem = d }
        if d >= NNNet.nguong { Haptics.ok() } else { Haptics.fail() }
        if !hienMau { nn.cham(u.key, dung: d >= NNNet.nguong) }
    }

    private func tiep(_ u: NNUnit) {
        Haptics.tap()
        if hienMau {
            withAnimation(Motion.snappy) { hienMau = false; xoa() }
            phat()
            return
        }
        dat += 1
        withAnimation(Motion.smooth) {
            i += 1
            hienMau = true
            xoa()
        }
        phat()
    }
}

/// Bảng vẽ: ô kẻ chữ điền (đường giữa), chữ mẫu mờ phía sau, nét mực PencilKit (vẽ bằng ngón tay).
private struct BangVe: View {
    let chu: String
    let hienMau: Bool
    @Binding var drawing: PKDrawing
    let diem: Double?

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            ZStack {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Palette.card)
                Path { p in
                    p.move(to: CGPoint(x: s / 2, y: 0)); p.addLine(to: CGPoint(x: s / 2, y: s))
                    p.move(to: CGPoint(x: 0, y: s / 2)); p.addLine(to: CGPoint(x: s, y: s / 2))
                }
                .stroke(Palette.rule, style: StrokeStyle(lineWidth: 1, dash: [6, 6]))
                if hienMau {
                    Image(uiImage: NNNet.mau(chu, side: s, color: UIColor.label.withAlphaComponent(0.13)))
                        .resizable().frame(width: s, height: s)
                        .allowsHitTesting(false)
                }
                CanvasRep(drawing: $drawing, nib: max(8, s / 28))
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(diem.map { $0 >= NNNet.nguong ? Palette.dung : Palette.sai } ?? Palette.rule,
                        lineWidth: diem == nil ? Stroke.hairline : 2))
            .onAppear { NNNet.side = s }
            .onChange(of: s) { _, v in NNNet.side = v }
        }
    }
}

private struct CanvasRep: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    let nib: CGFloat

    func makeUIView(context: Context) -> PKCanvasView {
        let v = PKCanvasView()
        v.drawingPolicy = .anyInput
        v.backgroundColor = .clear
        v.isOpaque = false
        v.isScrollEnabled = false
        v.tool = PKInkingTool(.pen, color: .label, width: nib)
        v.drawing = drawing
        v.delegate = context.coordinator
        return v
    }

    func updateUIView(_ v: PKCanvasView, context: Context) {
        if v.drawing != drawing { v.drawing = drawing }
    }

    func makeCoordinator() -> Coord { Coord(self) }

    @MainActor
    final class Coord: NSObject, PKCanvasViewDelegate {
        let parent: CanvasRep
        init(_ p: CanvasRep) { parent = p }
        func canvasViewDrawingDidChange(_ v: PKCanvasView) {
            parent.drawing = v.drawing
        }
    }
}

/// Vẽ chữ mẫu và chấm độ trùng nét.
@MainActor
enum NNNet {
    /// Cạnh bảng vẽ (điểm) lúc đang hiển thị, để chấm cùng hệ tọa độ.
    static var side: CGFloat = 320
    static let nguong = 0.6
    private static let n = 48

    /// Chữ mẫu canh giữa ô vuông, cỡ tự co theo độ dài chữ.
    static func mau(_ chu: String, side: CGFloat, color: UIColor) -> UIImage {
        let r = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return r.image { _ in
            var size = side * (chu.count <= 1 ? 0.72 : min(0.72, 1.3 / CGFloat(chu.count)))
            var font = UIFont.systemFont(ofSize: size, weight: .regular)
            var str = NSAttributedString(string: chu, attributes: [.font: font, .foregroundColor: color])
            while str.size().width > side * 0.9, size > 10 {
                size *= 0.9
                font = UIFont.systemFont(ofSize: size, weight: .regular)
                str = NSAttributedString(string: chu, attributes: [.font: font, .foregroundColor: color])
            }
            let b = str.size()
            str.draw(at: CGPoint(x: (side - b.width) / 2, y: (side - b.height) / 2))
        }
    }

    /// Điểm 0…1 = min(phần nét mẫu được phủ, phần nét viết nằm trên mẫu), sai lệch cho phép ~2 ô lưới.
    /// Cả hai được chuẩn hóa theo khung bao (giữ tỉ lệ) nên viết lệch chỗ hay to nhỏ khác mẫu vẫn chấm được.
    static func diem(drawing: PKDrawing, chu: String, side: CGFloat) -> Double {
        guard !drawing.strokes.isEmpty else { return 0 }
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
        let ink = luoi(drawing.image(from: rect, scale: 1))
        let g = luoi(mau(chu, side: side, color: .black))
        let inkD = gian(ink, 2), gD = gian(g, 2)
        var gN = 0, gHit = 0, iN = 0, iHit = 0
        for k in 0..<(n * n) {
            if g[k] { gN += 1; if inkD[k] { gHit += 1 } }
            if ink[k] { iN += 1; if gD[k] { iHit += 1 } }
        }
        guard gN > 0, iN > 0 else { return 0 }
        return min(Double(gHit) / Double(gN), Double(iHit) / Double(iN))
    }

    /// Ảnh → lưới n×n: tìm khung bao nét trên lưới 128, phóng khung (vuông, chừa lề) cho kín lưới n.
    private static func luoi(_ img: UIImage) -> [Bool] {
        let rong = [Bool](repeating: false, count: n * n)
        guard let cg = img.cgImage else { return rong }
        let m = 128
        var big = [UInt8](repeating: 0, count: m * m)
        let ok: Bool = big.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: m, height: m, bitsPerComponent: 8, bytesPerRow: m,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: m, height: m))
            return true
        }
        guard ok else { return rong }
        var x0 = m, y0 = m, x1 = -1, y1 = -1
        for y in 0..<m {
            for x in 0..<m where big[y * m + x] > 40 {
                x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
            }
        }
        guard x1 >= x0, y1 >= y0 else { return rong }
        let sq = CGFloat(max(x1 - x0 + 1, y1 - y0 + 1)) * 1.1
        let cx = CGFloat(x0 + x1 + 1) / 2, cy = CGFloat(y0 + y1 + 1) / 2
        let bx = cx - sq / 2, by = cy - sq / 2
        let k = CGFloat(n) / sq
        var px = [UInt8](repeating: 0, count: n * n)
        let ok2: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return false }
            ctx.interpolationQuality = .medium
            // Gốc tọa độ CG ở dưới: điểm (u, v) tính từ trên của lưới 128 → (u - bx)·k, n - (v - by)·k.
            ctx.draw(cg, in: CGRect(x: -bx * k, y: CGFloat(n) + by * k - CGFloat(m) * k,
                                    width: CGFloat(m) * k, height: CGFloat(m) * k))
            return true
        }
        guard ok2 else { return rong }
        return px.map { $0 > 40 }
    }

    private static func gian(_ m: [Bool], _ r: Int) -> [Bool] {
        var out = [Bool](repeating: false, count: n * n)
        for y in 0..<n {
            for x in 0..<n where m[y * n + x] {
                for dy in -r...r {
                    for dx in -r...r {
                        let yy = y + dy, xx = x + dx
                        if yy >= 0, yy < n, xx >= 0, xx < n { out[yy * n + xx] = true }
                    }
                }
            }
        }
        return out
    }
}
