import SwiftUI

/// Cảnh nền sau lưng pet, vẽ pixel bằng Canvas; trời đổi theo giờ thật. Cảnh vẽ trong bề cao chuẩn 320.
struct PetCanh {
    private let c: GraphicsContext
    private let w: CGFloat
    private let h: CGFloat
    private let dat: CGFloat
    private let t: Double
    private let toi: Bool
    private let chieu: Bool

    /// `dat` là y của mặt đất nơi pet đứng.
    static func ve(_ goc: GraphicsContext, _ canh: PetCauHinh.Canh, size: CGSize, dat: CGFloat, t: Double, gio: Int) {
        var c = goc
        let k = size.height / 320
        c.scaleBy(x: k, y: k)
        let s = PetCanh(c: c, w: size.width / k, h: 320, dat: dat / k, t: t,
                        toi: gio >= 18 || gio < 5, chieu: gio >= 16 && gio < 18)
        switch canh {
        case .phong: s.phong()
        case .dongCo: s.dongCo()
        case .bien: s.bien()
        case .dem: s.dem()
        }
    }

    // MARK: Nét cơ bản (mọi thứ bám lưới pixel cạnh P)

    private static let P: CGFloat = 5
    private func bam(_ v: CGFloat) -> CGFloat { (v / Self.P).rounded() * Self.P }

    private func o(_ x: CGFloat, _ y: CGFloat, _ ww: CGFloat, _ hh: CGFloat, _ m: UInt32, bo: CGFloat = 0) {
        let x0 = bam(x), y0 = bam(y)
        let r = CGRect(x: x0, y: y0, width: max(Self.P, bam(x + ww) - x0), height: max(Self.P, bam(y + hh) - y0))
        c.fill(Path(r), with: .color(Color(hex: m)))
    }

    private func vong(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ m: UInt32, mo: Double = 1) {
        let mau = Color(hex: m, opacity: mo)
        let q = Self.P
        if rx < 3 {
            let a: CGFloat = rx > 2 ? q : q * 0.6
            c.fill(Path(CGRect(x: bam(x), y: bam(y), width: a, height: a)), with: .color(mau))
            return
        }
        var p = Path()
        var yy = bam(y - ry)
        let cuoi = min(y + ry, h)
        while yy < cuoi {
            let d = (yy + q / 2 - y) / ry
            if abs(d) < 1 {
                let nua = rx * (1 - d * d).squareRoot()
                let x0 = bam(x - nua), x1 = bam(x + nua)
                if x1 > x0 { p.addRect(CGRect(x: x0, y: yy, width: x1 - x0, height: q + 0.2)) }
            }
            yy += q
        }
        c.fill(p, with: .color(mau))
    }

    private func may(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        let m: Double = toi ? 0.35 : 1
        vong(x, y, 22 * s, 13 * s, 0xFFFFFF, mo: m)
        vong(x + 20 * s, y + 4 * s, 18 * s, 10 * s, 0xFFFFFF, mo: m)
        vong(x - 20 * s, y + 5 * s, 16 * s, 9 * s, 0xFFFFFF, mo: m)
    }

    /// Vị trí x của mây trôi ngang, hết màn thì vòng lại.
    private func troi(_ v: Double, _ lech: Double) -> CGFloat {
        let dai = Double(w) + 120
        let x: Double = (t * v + lech).truncatingRemainder(dividingBy: dai)
        return CGFloat(x - 60)
    }

    private func mauTroi(_ ngay: UInt32) -> UInt32 { toi ? 0x33407A : (chieu ? 0xFBC58D : ngay) }
    private var mauMatTroi: UInt32 { toi ? 0xF4EBC0 : 0xFFD95A }

    // MARK: Bốn cảnh

    private func phong() {
        o(0, 0, w, h, 0xF3D9B8)
        // cửa sổ nhìn ra trời thật
        let cx = w * 0.15
        o(cx - 38, 66, 76, 84, 0x8A5A3B, bo: 8)
        o(cx - 32, 72, 64, 72, mauTroi(0xA8DCF0), bo: 4)
        vong(cx + 14, 92, 10, 10, mauMatTroi)
        o(cx - 2, 72, 4, 72, 0x8A5A3B)
        o(cx - 32, 106, 64, 4, 0x8A5A3B)
        // kệ sách
        let sx = w * 0.85
        let sach: [UInt32] = [0x4B3BC9, 0x1767BF, 0x0A7C86, 0xB2336A, 0xD8A23A]
        let cao: [CGFloat] = [44, 38, 50, 40, 46]
        for i in 0..<5 { o(sx - 38 + CGFloat(i) * 15, 150 - cao[i], 12, cao[i], sach[i], bo: 2) }
        o(sx - 46, 150, 92, 8, 0x8A5A3B, bo: 3)
        // sàn, thảm
        o(0, dat - 24, w, h, 0xC98F5E)
        o(0, dat - 24, w, 4, 0xA9713F)
        vong(w / 2, dat + 4, 124, 20, 0xE2574C)
        vong(w / 2, dat + 4, 104, 15, 0xF28A7C)
    }

    private func dongCo() {
        o(0, 0, w, h, mauTroi(0xBFE6F5))
        vong(w * 0.86, 84, 26, 26, mauMatTroi)
        may(troi(7, 60), 96, 1)
        may(troi(5, 260), 132, 0.75)
        vong(w * 0.1, dat + 30, w * 0.5, 96, toi ? 0x35683F : 0x8FCB7A)
        vong(w * 0.95, dat + 36, w * 0.55, 110, toi ? 0x2F5E3B : 0x7BBE6B)
        o(0, dat - 14, w, h, toi ? 0x3D7A48 : 0x6DB35E)
        let hoa: [UInt32] = [0xFFFFFF, 0xF8C6D8, 0xFFE08A]
        for i in 0..<9 {
            let x = w * (0.04 + 0.115 * CGFloat(i))
            let y = dat - 6 + CGFloat((i * 13) % 18)
            let l = CGFloat(sin(t * 1.6 + Double(i))) * 2
            o(x, y, 5, 10, 0x3F8A44)
            vong(x + l, y, 4.5, 4.5, hoa[i % 3])
        }
    }

    private func bien() {
        o(0, 0, w, h, mauTroi(0xAEE3F2))
        vong(w * 0.16, 92, 26, 26, mauMatTroi)
        may(troi(6, 180), 100, 0.9)
        o(0, dat - 76, w, 100, toi ? 0x24508F : 0x3FA7D6)
        for i in 0..<3 {
            var p = Path()
            let y = dat - 60 + CGFloat(i) * 17
            let nhip = 1.1 + Double(i) * 0.3
            var x: CGFloat = -20
            while x < w + 20 {
                let lech = sin(Double(x) * 0.05 + t * nhip)
                p.addRect(CGRect(x: x, y: bam(y) + (lech > 0 ? Self.P : 0), width: lech > 0.7 || lech < -0.7 ? 15 : 0, height: Self.P))
                x += 15
            }
            c.fill(p, with: .color(Color.white.opacity(0.5)))
        }
        let song = CGFloat(sin(t * 0.9)) * 4
        vong(w * 0.5, dat + 46 + song, w * 0.85, 66, 0xFFFFFF, mo: 0.8)
        vong(w * 0.5, dat + 53, w * 0.85, 66, 0xF6DFA6)
        o(0, dat + 34, w, h, 0xF6DFA6)
    }

    private func dem() {
        o(0, 0, w, h, 0x1D1F45)
        for i in 0..<34 {
            let x = CGFloat((i * 73) % 100) / 100 * w
            let y = CGFloat((i * 47) % 100) / 100 * (dat - 20)
            let s: Double = 0.35 + 0.65 * abs(sin(t * 0.9 + Double(i) * 1.7))
            let r: CGFloat = i % 5 == 0 ? 2.4 : 1.4
            vong(x, y, r, r, 0xFFF6D6, mo: s)
        }
        vong(w * 0.84, 100, 28, 28, 0xF4E7B4)
        vong(w * 0.84 + 12, 92, 24, 24, 0x1D1F45)
        vong(w * 0.5, dat + 78, w * 0.75, 100, 0x6A5FA8)
        vong(w * 0.22, dat + 14, 22, 7, 0x574D92)
        vong(w * 0.78, dat + 20, 28, 8, 0x574D92)
    }
}
