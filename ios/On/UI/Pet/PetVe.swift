import SwiftUI

/// Điều pet đang làm. `moc` là lúc bắt đầu (giây, timeIntervalSinceReferenceDate).
enum PetHanhDong: Equatable, Sendable {
    case thuong
    case vui(moc: Double)
    case an(moc: Double)
    case ngu
}

/// Vẽ pet pixel bằng Canvas. Sprite 32×40 ở `PetPixel` (sinh từ scripts/pet_pixel.py).
/// Mọi dịch chuyển đều theo bước nguyên điểm ảnh để giữ chất pixel.
enum PetVe {
    static let muc = Color(hex: 0x2A2233)

    private struct Cham: Sendable {
        let x: Int
        let y: Int
    }

    /// Mỗi lớp: các điểm gom theo ký hiệu màu.
    private static let lop: [String: [Character: [Cham]]] = PetPixel.lop.mapValues { s in
        var r: [Character: [Cham]] = [:]
        for (y, hang) in s.split(separator: "/", omittingEmptySubsequences: false).enumerated() {
            for (x, ch) in hang.enumerated() where ch != "." {
                r[ch, default: []].append(Cham(x: x, y: y))
            }
        }
        return r
    }

    private static func bangMau(_ long: String) -> [Character: UInt32] {
        var m = PetPixel.mau
        let v = PetPixel.long[long] ?? []
        for (ch, hex) in zip("obshwd", v) { m[ch] = hex }
        return m
    }

    /// Vẽ một lớp; `goc` là góc trên trái (pt), `px` là cạnh một điểm ảnh, `dx`/`dy` tính bằng điểm ảnh.
    static func ve(_ c: GraphicsContext, _ ten: String, goc: CGPoint, px: CGFloat, dx: Int = 0, dy: Int = 0, mau: [Character: UInt32] = PetPixel.mau) {
        guard let l = lop[ten] else { return }
        for (ch, ds) in l {
            guard let hex = mau[ch] else { continue }
            var p = Path()
            for q in ds {
                let x = goc.x + CGFloat(q.x + dx) * px
                let y = goc.y + CGFloat(q.y + dy) * px
                p.addRect(CGRect(x: x, y: y, width: px, height: px))
            }
            c.fill(p, with: .color(Color(hex: hex)))
        }
    }

    /// `khung`: vùng dành cho pet; pet đứng sát đáy, giữa khung, phóng theo số nguyên lần.
    static func pet(_ c: GraphicsContext, khung: CGRect, _ ch: PetCauHinh, _ hd: PetHanhDong, t: Double, now: Double, viec: String? = nil) {
        let px = max(1, (khung.height / 40).rounded(.down))
        let goc = CGPoint(x: (khung.midX - 16 * px).rounded(), y: (khung.maxY - 40 * px).rounded())
        let mau = bangMau(ch.long.rawValue)
        let l = ch.loai.rawValue

        var nhay = 0
        var thap = sin(t * 2.4) > 0.2 ? 1 : 0      // thở: đầu hạ một điểm ảnh
        var mat = t.truncatingRemainder(dividingBy: 3.7) < 0.17 ? "nham" : "mo"
        var tienAn: Double = -1
        var tienVui: Double = -1
        switch hd {
        case .thuong:
            break
        case .ngu:
            mat = "nham"
            thap = sin(t * 1.3) > 0 ? 2 : 1
        case .vui(let moc):
            let p = (now - moc) / 1.5
            if p >= 0, p < 1 {
                tienVui = p
                mat = "cuoi"
                let s: Double = abs(sin(p * .pi * 3))
                nhay = Int((s * 8 * (1 - p * 0.6)).rounded())
                thap = s < 0.25 ? 2 : 0
            }
        case .an(let moc):
            let p = (now - moc) / 1.5
            if p >= 0, p < 1 {
                tienAn = p
                if p < 0.4 {
                    mat = p > 0.12 ? "an" : "mo"
                } else {
                    let nhai = Int(p * 14) % 2 == 0
                    mat = nhai ? "an" : "cuoi"
                    thap = nhai ? 1 : 0
                }
            }
        }

        // bóng dưới chân
        let bong = CGFloat(nhay)
        let rb = (22 - bong) * px
        c.fill(Path(CGRect(x: goc.x + 16 * px - rb / 2, y: goc.y + 39 * px, width: rb, height: px * 2)), with: .color(Color.black.opacity(0.18)))

        let nhipDuoi: Double = tienVui >= 0 ? 16 : 3
        let duoi = hd == .ngu ? 0 : (sin(t * nhipDuoi) > 0 ? 1 : 0)
        let kinh = ch.deo == .kinh
        ve(c, "than_\(l)_\(duoi)", goc: goc, px: px, dy: -nhay, mau: mau)
        if !kinh { ve(c, "deo_\(ch.deo.rawValue)", goc: goc, px: px, dy: -nhay, mau: mau) }
        let dyDau = thap - nhay
        ve(c, "dau_\(l)", goc: goc, px: px, dy: dyDau, mau: mau)
        ve(c, "hoa_\(ch.hoaVan.rawValue)", goc: goc, px: px, dy: dyDau, mau: mau)
        ve(c, "mat_\(l)_\(mat)", goc: goc, px: px, dy: dyDau, mau: mau)
        if kinh { ve(c, "deo_kinh", goc: goc, px: px, dy: dyDau, mau: mau) }
        ve(c, "doi_\(ch.doi.rawValue)", goc: goc, px: px, dy: dyDau, mau: mau)
        if let viec {
            // tai nghe đi theo đầu; phấn, ống nghiệm, sách theo thân
            let nhip = sin(t * (viec == "anh" ? 1.6 : 5)) > 0 ? 1 : 0
            ve(c, "viec_\(viec)_\(nhip)", goc: goc, px: px, dy: viec == "nn" ? dyDau : -nhay, mau: mau)
        }

        if tienAn >= 0, tienAn < 0.4 {
            let q = tienAn / 0.4
            ve(c, "vat_ca", goc: goc, px: px, dx: 8, dy: Int((-14 + 34 * q * q).rounded()))
        }
        if tienVui >= 0 {
            for i in 0..<3 {
                let len = Int((tienVui * 14).rounded())
                let cao = i == 1 ? 4 : 0
                var d = c
                d.opacity = tienVui > 0.75 ? 0.5 : 1
                ve(d, "vat_tim", goc: goc, px: px, dx: -3 + i * 15, dy: 10 - len - cao)
            }
        }
        if hd == .ngu { zzz(c, goc: goc, px: px, t: t) }
    }

    /// Pet chibi 20×22 trên bản đồ làng; `chan` là điểm đặt chân.
    static func mini(_ c: GraphicsContext, chan: CGPoint, px: CGFloat, _ ch: PetCauHinh, mat: String, buoc: Int, nhay: Int = 0, lat: Bool = false) {
        var d = c
        let x0 = chan.x - 10 * px, y0 = chan.y - 22 * px
        d.fill(Path(CGRect(x: chan.x - 6 * px, y: chan.y - px, width: 12 * px, height: 2 * px)), with: .color(Color.black.opacity(0.16)))
        if lat {
            d.translateBy(x: chan.x * 2, y: 0)
            d.scaleBy(x: -1, y: 1)
        }
        let goc = CGPoint(x: x0, y: y0)
        let mau = bangMau(ch.long.rawValue)
        let l = ch.loai.rawValue
        for ten in ["mini_\(l)_\(buoc)", "minimat_\(l)_\(mat)", "minideo_\(ch.deo.rawValue)", "minidoi_\(ch.doi.rawValue)"] {
            ve(d, ten, goc: goc, px: px, dy: -nhay, mau: mau)
        }
    }

    private static func zzz(_ c: GraphicsContext, goc: CGPoint, px: CGFloat, t: Double) {
        for i in 0..<3 {
            let q: Double = (t * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            var d = c
            d.opacity = sin(q * .pi)
            let co = px * CGFloat(q < 0.5 ? 4 : 6)
            let chu = Text("z").font(.system(size: co, weight: .black, design: .monospaced)).foregroundStyle(Color.white)
            let x = goc.x + px * CGFloat(27 + Int(q * 6))
            let y = goc.y + px * CGFloat(14 - Int(q * 16))
            d.draw(chu, at: CGPoint(x: x, y: y))
        }
    }
}

/// Khung chữ nhật góc bậc thang kiểu pixel.
struct KhungPixel: Shape {
    var p: CGFloat = 4
    var bac = 2

    func path(in r: CGRect) -> Path {
        var q = Path()
        let n = CGFloat(bac)
        var goc: [CGPoint] = []   // góc trên trái, đi từ cạnh trái lên cạnh trên
        for i in 0..<bac {
            let k = CGFloat(i)
            goc.append(CGPoint(x: k * p, y: (n - k) * p))
            goc.append(CGPoint(x: (k + 1) * p, y: (n - k) * p))
        }
        goc.append(CGPoint(x: n * p, y: 0))
        let tl = goc.map { CGPoint(x: r.minX + $0.x, y: r.minY + $0.y) }
        let tr = goc.reversed().map { CGPoint(x: r.maxX - $0.x, y: r.minY + $0.y) }
        let br = goc.map { CGPoint(x: r.maxX - $0.x, y: r.maxY - $0.y) }
        let bl = goc.reversed().map { CGPoint(x: r.minX + $0.x, y: r.maxY - $0.y) }
        q.addLines(tl + tr + br + bl)
        q.closeSubpath()
        return q
    }
}

/// Một món pixel nhỏ (cá, tim…) vẽ rời.
struct PetVat: View {
    let ten: String
    var px: CGFloat = 1.5

    var body: some View {
        let ten = ten
        let px = px
        Canvas { ctx, _ in PetVe.ve(ctx, ten, goc: .zero, px: px) }
            .accessibilityHidden(true)
    }
}

/// Pet (và cảnh nền nếu `coCanh`). `dong` = false thì vẽ một khung tĩnh, dùng trong tủ đồ.
struct PetView: View {
    let cauHinh: PetCauHinh
    var hanhDong = PetHanhDong.thuong
    var coCanh = false
    var dong = true
    /// Chiều cao pet so với chiều cao khung.
    var tiLe: CGFloat = 0.92
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let chay = dong && !reduceMotion
        let ch = cauHinh
        let hd = hanhDong
        let k = tiLe
        let nen = coCanh
        TimelineView(.animation(minimumInterval: 1.0 / 15, paused: !chay)) { tl in
            let now = tl.date.timeIntervalSinceReferenceDate
            let t: Double = chay ? now.truncatingRemainder(dividingBy: 10_000) : 1.5
            let gio = Calendar.current.component(.hour, from: tl.date)
            Canvas { ctx, size in
                let a = size.height * k
                let dat = nen ? size.height * 0.83 : size.height * 0.97
                if nen { PetCanh.ve(ctx, ch.canh, size: size, dat: dat, t: t, gio: gio) }
                let khung = CGRect(x: 0, y: dat - a, width: size.width, height: a)
                PetVe.pet(ctx, khung: khung, ch, hd, t: t, now: now)
            }
        }
        .accessibilityHidden(true)
    }
}
