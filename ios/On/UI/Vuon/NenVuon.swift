import SwiftUI
import UIKit

/// Nền của mọi màn. Kiểu Gọn gàng: màu giấy. Kiểu Vườn: thảm cỏ pixel, cánh hoa bay (đêm là đom đóm),
/// và nếu `bo` thì có bụi hoa, hàng rào ở đáy màn. Màn đọc nhiều chữ thì để `bo: false` cho dễ đọc.
struct NenVuon: View {
    var bo = true

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.paper
            if ThemeState.shared.laVuon {
                GachCo()
                if bo {   // màn đọc, làm bài: nền đứng yên, không có gì bay sau chữ
                    ChanVuon()
                    HatBay()
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Thảm cỏ lát gạch 96×96, mỗi điểm 2pt.
struct GachCo: View {
    @Environment(\.colorScheme) private var scheme
    private static var nho: [String: UIImage] = [:]
    static func xoaNho() { nho = [:] }

    var body: some View {
        Image(uiImage: Self.gach(scheme == .dark ? "nen_toi" : "nen_ngay"))
            .interpolation(.none)
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }

    /// Phóng sẵn gạch lên 2 lần bằng ô vuông để lát không bị mờ.
    private static func gach(_ ten: String) -> UIImage {
        if let a = nho[ten] { return a }
        guard let goc = KhoGiaoDien.shared.anh(ten), let cg = goc.cgImage else { return UIImage() }
        let k = 2
        let co = CGSize(width: cg.width * k, height: cg.height * k)
        let kieu = UIGraphicsImageRendererFormat()
        kieu.scale = 1
        kieu.opaque = true
        let a = UIGraphicsImageRenderer(size: co, format: kieu).image { c in
            c.cgContext.interpolationQuality = .none
            goc.draw(in: CGRect(origin: .zero, size: co))
        }
        nho[ten] = a
        return a
    }
}

/// Bụi hoa, hàng rào, hai gốc cây sát đáy.
struct ChanVuon: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 120)
            .overlay { VuonAnh.anh(scheme == .dark ? "chan_toi" : "chan_ngay", 220, 60) }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Ngày: cánh hoa rơi và hai con bướm. Đêm: đom đóm. Vị trí tính thẳng từ giờ nên không giữ trạng thái gì.
struct HatBay: View {
    /// Màn khác đang che: đứng yên cho đỡ tốn pin.
    var dung = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion, !ProcessInfo.processInfo.isLowPowerModeEnabled {
            let dem = VuonAnh.dem(scheme)
            let sac = ThemeState.shared.sac.mau
            TimelineView(.animation(minimumInterval: 1.0 / 12, paused: dung)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000)
                Canvas { ctx, co in
                    if dem { Self.domDom(ctx, co, t) } else { Self.ngay(ctx, co, t, sac) }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private static func ngauNhien(_ i: Int, _ k: Double) -> Double {
        let v = sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453
        return v - v.rounded(.down)
    }

    private static func o(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ m: Color, _ mo: Double = 1) {
        let r = CGRect(x: (x / 2).rounded() * 2, y: (y / 2).rounded() * 2, width: w, height: h)
        c.fill(Path(r), with: .color(m.opacity(mo)))
    }

    private static func ngay(_ c: GraphicsContext, _ co: CGSize, _ t: Double, _ sac: Color) {
        let mau = [Color(hex: 0xF8A9C4), Color(hex: 0xFFD3E2), Color(hex: 0xFFFFFF), sac]
        for i in 0..<12 {
            let nhanh = 16 + 16 * ngauNhien(i, 1)
            let cao = Double(co.height) + 40
            let doc: Double = t * nhanh + ngauNhien(i, 2) * cao
            let y = doc.truncatingRemainder(dividingBy: cao) - 20
            let rong = Double(co.width) + 40
            let lac: Double = sin(t * 0.9 + Double(i)) * 16
            let ngang: Double = ngauNhien(i, 3) * rong + t * 7 + lac
            let x = ngang.truncatingRemainder(dividingBy: rong) - 20
            let xoay = Int(t * 2 + Double(i)) % 3
            let m = mau[i % 4]
            let mo = i % 4 == 3 ? 0.35 : 0.8
            switch xoay {
            case 0:
                o(c, x, y, 6, 4, m, mo)
                o(c, x + 2, y + 4, 4, 2, m, mo)
            case 1:
                o(c, x, y, 4, 6, m, mo)
            default:
                o(c, x, y + 2, 6, 2, m, mo)
            }
        }
        for i in 0..<2 {
            let d = Double(i)
            let gx: Double = t * (0.17 + 0.06 * d) + d * 2.1
            let gy: Double = t * (0.23 + 0.05 * d) + d * 4
            let x: Double = Double(co.width) * (0.5 + 0.46 * sin(gx))
            let y: Double = Double(co.height) * (0.42 + 0.3 * sin(gy)) + sin(t * 5 + d) * 6
            let m = Color(hex: i == 0 ? 0xF7B33D : 0x8F7BEA)
            let xoe = Int(t * 8 + d) % 2 == 0
            let w: Double = xoe ? 6 : 2
            o(c, x - w, y - 4, w, 6, m)
            o(c, x + 2, y - 4, w, 6, m)
            o(c, x - w + (xoe ? 2 : 0), y + 2, xoe ? 4 : 2, 4, m, 0.8)
            o(c, x + 2, y + 2, xoe ? 4 : 2, 4, m, 0.8)
            o(c, x, y - 4, 2, 10, Color(hex: 0x43302B))
        }
    }

    private static func domDom(_ c: GraphicsContext, _ co: CGSize, _ t: Double) {
        for i in 0..<14 {
            let d = Double(i)
            let lx: Double = sin(t * 0.5 + d * 1.7) * 26
            let ly: Double = cos(t * 0.4 + d * 2.3) * 22
            let x: Double = Double(co.width) * ngauNhien(i, 4) + lx
            let y: Double = Double(co.height) * ngauNhien(i, 5) + ly
            let sang = max(0, sin(t * 1.3 + d * 2.9))
            if sang < 0.05 { continue }
            let m = Color(hex: 0xFFE98A)
            o(c, x - 4, y - 4, 10, 10, m, sang * 0.14)
            o(c, x - 2, y - 2, 6, 6, m, sang * 0.3)
            o(c, x, y, 2, 2, Color(hex: 0xFFFBE0), sang)
        }
    }
}

// MARK: - Bờ ao phía nam làng

/// Ảnh 220×150 nối liền dưới bản đồ làng: ao có vịt bơi, cá nhảy, lửa trại, thảm dã ngoại. Chạm vào là có trò.
struct BoAo: View {
    /// Chạm cái máy nhạc trên thảm dã ngoại.
    var moMay: () -> Void = {}
    var dung = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var caTu: Double = -100
    @State private var vitTu: Double = -100
    @State private var hoaTu: Double = -100
    @State private var lua: Bool?

    var body: some View {
        let dem = VuonAnh.dem(scheme)
        let chay = lua ?? dem
        let caTu = caTu, vitTu = vitTu, hoaTu = hoaTu
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 300)
            .overlay {
                ZStack(alignment: .topLeading) {
                    VuonAnh.anh(dem ? "ao_toi" : "ao_ngay", 220, 150)
                    TimelineView(.animation(minimumInterval: 1.0 / 12, paused: reduceMotion || dung)) { tl in
                        let now = tl.date.timeIntervalSinceReferenceDate
                        Canvas { c, _ in
                            let t = now.truncatingRemainder(dividingBy: 10_000)
                            Self.ca(c, now - caTu)
                            Self.vit(c, t, giat: now - vitTu < 0.6)
                            if chay { Self.ngonLua(c, t) }
                            Self.hoaRoi(c, now - hoaTu)
                        }
                    }
                    .frame(width: 440, height: 300)
                    .allowsHitTesting(false)
                    vung(CGRect(x: 0, y: 30, width: 206, height: 106)) { p in
                        // chạm nửa trên ao thì vịt kêu, nửa dưới thì cá nhảy
                        if p.y < 50 { self.vitTu = Self.gio; AmThanh.shared.choi(.vit) } else { self.caTu = Self.gio; AmThanh.shared.choi(.nuoc) }
                    }
                    vung(CGRect(x: 272, y: 48, width: 56, height: 48)) { _ in
                        lua = !chay
                        AmThanh.shared.choi(.la)
                    }
                    MayNhacBe().offset(x: 338, y: 104)
                    Text("Máy nhạc")
                        .font(.custom("Handjet-Bold", fixedSize: 15))
                        .foregroundStyle(Color(hex: 0x43302B))
                        .padding(.horizontal, 6)
                        .frame(height: 20)
                        .background { KhungPixel(p: 2, bac: 1).fill(Color(hex: 0xFFFDF3)) }
                        .overlay { KhungPixel(p: 2, bac: 1).stroke(Color(hex: 0x8A6A50), lineWidth: 2) }
                        .fixedSize()
                        .offset(x: 322, y: 140)
                    vung(CGRect(x: 320, y: 82, width: 84, height: 80)) { _ in moMay() }
                    vung(CGRect(x: 378, y: 0, width: 62, height: 74)) { _ in
                        self.hoaTu = Self.gio
                        AmThanh.shared.choi(.la)
                    }
                }
                .frame(width: 440, height: 300)
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private static var gio: Double { Date().timeIntervalSinceReferenceDate }

    private func vung(_ r: CGRect, _ lam: @escaping (CGPoint) -> Void) -> some View {
        Color.clear
            .frame(width: r.width, height: r.height)
            .contentShape(Rectangle())
            .onTapGesture { p in
                if Haptics.enabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                lam(p)
            }
            .offset(x: r.minX, y: r.minY)
    }

    // MARK: Vẽ (toạ độ điểm ảnh, mỗi điểm 2pt)

    private static func o(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ m: UInt32, _ mo: Double = 1) {
        c.fill(Path(CGRect(x: x.rounded() * 2, y: y.rounded() * 2, width: w * 2, height: h * 2)), with: .color(Color(hex: m, opacity: mo)))
    }

    /// Mẹ vịt và hai vịt con bơi vòng trong ao.
    private static func vit(_ c: GraphicsContext, _ t: Double, giat: Bool) {
        for i in 0..<3 {
            let g = t * 0.28 - Double(i) * 0.36
            let x = 50 + CGFloat(cos(g)) * 26
            let y = 40 + CGFloat(sin(g)) * 11 - (giat ? CGFloat(Int(t * 10) % 2) * 2 : 0)
            let phai = sin(g) < 0
            let s: CGFloat = phai ? 1 : -1
            let to: CGFloat = i == 0 ? 1 : 0
            let long: UInt32 = i == 0 ? 0xFFFFFF : 0xFFE27A
            o(c, x - 5 - to, y + 3, 10 + 2 * to, 1, 0xD8F4FD, 0.8)
            o(c, x - 4 - to, y, 8 + 2 * to, 3, long)
            o(c, x - 3 - to, y + 2, 6 + 2 * to, 1, i == 0 ? 0xDDE3EA : 0xF2C24B)
            let dau = x + s * (3 + to) - 1.5
            o(c, dau, y - 3 - to, 3 + to, 4, long)
            o(c, phai ? dau + 3 + to : dau - 2, y - 1 - to, 2, 1, 0xF08A3C)
            o(c, phai ? dau + 2 : dau + to, y - 2 - to, 1, 1, 0x2A2233)
        }
    }

    /// Cá nhảy cầu vồng rồi toé nước.
    private static func ca(_ c: GraphicsContext, _ q: Double) {
        guard q >= 0, q < 1.1 else { return }
        if q < 0.7 {
            let k = q / 0.7
            let x = 38 + CGFloat(k) * 26
            let y = 50 - CGFloat(sin(k * .pi)) * 22
            o(c, x - 3, y, 6, 3, 0xF2894B)
            o(c, x - 2, y + 2, 4, 1, 0xFFD9B8)
            o(c, x - 5, y - 1, 2, 2, 0xF2894B)
            o(c, x + 1, y, 1, 1, 0x2A2233)
        }
        for (x, luc) in [(CGFloat(38), 0.0), (CGFloat(64), 0.65)] {
            let k = (q - luc) / 0.4
            guard k >= 0, k < 1 else { continue }
            for j in [-2, -1, 1, 2] {
                let gx: CGFloat = x + CGFloat(j) * CGFloat(1 + k * 3)
                let gy: CGFloat = 50 - CGFloat(sin(k * .pi)) * CGFloat(7 - abs(j))
                o(c, gx, gy, 1, 2, 0xE6FAFF, 1 - k)
            }
        }
    }

    private static func ngonLua(_ c: GraphicsContext, _ t: Double) {
        let n = Int(t * 8) % 3
        for (w, h, m) in [(CGFloat(9), CGFloat(9), UInt32(0xE8554F)), (7, 7, 0xF7A23D), (3, 4, 0xFFF0A8)] {
            let lech = CGFloat([0, 1, -1][n])
            o(c, 151 - (w - 1) / 2, 37 - h + 2, w, h - 2, m)
            o(c, 151 - (w - 1) / 4 + lech, 37 - h - 1, max(1, w / 2), 3, m)
        }
        for i in 0..<4 {
            let k = (t * 0.6 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
            o(c, 151 + CGFloat(sin(k * 7 + Double(i)) * 4), 28 - CGFloat(k * 20), 1, 1, 0xFFD95A, 1 - k)
        }
    }

    /// Rung cây đào: cánh hoa rơi lả tả.
    private static func hoaRoi(_ c: GraphicsContext, _ q: Double) {
        guard q >= 0, q < 2 else { return }
        for i in 0..<14 {
            let k = q / 2
            let lac = CGFloat(sin(q * 4 + Double(i)) * 3)
            let roi = CGFloat(k * Double(24 + (i * 7) % 16))
            let x: CGFloat = 194 + CGFloat((i * 11) % 26) + lac
            let y: CGFloat = 8 + CGFloat((i * 5) % 14) + roi
            o(c, x, y, 2, 1, i % 2 == 0 ? 0xF9B9CD : 0xFFE0EA, 1 - k)
        }
    }
}
