import SwiftUI

/// Điều pet đang làm. `moc` là lúc bắt đầu (giây, timeIntervalSinceReferenceDate).
enum PetHanhDong: Equatable, Sendable {
    case thuong
    case vui(moc: Double)
    case an(moc: Double)
    case ngu
}

/// Vẽ pet bằng Canvas. Hình nằm ở `PetHinh`, lưới 200×200.
enum PetVe {
    static let muc = Color(hex: 0x2A2438)
    private static let hong = Color(hex: 0xF2838F)
    private static let guong = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 200, ty: 0)
    private static let haiMat: [CGFloat] = [75, 125]

    static func net(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }

    static func tron(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    /// Tô rồi viền; `doi` thì vẽ thêm bản soi gương.
    private static func hinh(_ c: GraphicsContext, _ p: Path, _ mau: Color?, vien: CGFloat = 4.5, mauVien: Color = PetVe.muc, doi: Bool = false) {
        let ds: [Path] = doi ? [p, p.applying(guong)] : [p]
        for q in ds {
            if let mau { c.fill(q, with: .color(mau)) }
            if vien > 0 { c.stroke(q, with: .color(mauVien), style: net(vien)) }
        }
    }

    /// Xoay quanh một điểm.
    private static func xoay(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ doGoc: Double, guongTrai: Bool = false) -> GraphicsContext {
        var d = c
        if guongTrai { d.concatenate(guong) }
        d.translateBy(x: x, y: y)
        d.rotate(by: .degrees(doGoc))
        d.translateBy(x: -x, y: -y)
        return d
    }

    /// `khung`: ô vuông (theo tọa độ của ngữ cảnh) tương ứng lưới 200×200.
    static func pet(_ goc: GraphicsContext, khung: CGRect, _ ch: PetCauHinh, _ hd: PetHanhDong, t: Double, now: Double) {
        var c = goc
        let k = khung.width / 200
        c.translateBy(x: khung.minX, y: khung.minY)
        c.scaleBy(x: k, y: k)

        var nhay: Double = 0
        var bep: Double = sin(t * 2.2) * 0.014
        var nham: Bool = t.truncatingRemainder(dividingBy: 3.7) < 0.13
        var cuoi = false
        var mo: Double = 0
        var tienAn: Double = -1
        var tienVui: Double = -1
        let dangNgu = hd == .ngu
        switch hd {
        case .thuong:
            break
        case .ngu:
            nham = true
            bep = sin(t * 1.3) * 0.024
        case .vui(let moc):
            let p = (now - moc) / 1.5
            if p >= 0, p < 1 {
                tienVui = p
                cuoi = true
                let s: Double = abs(sin(p * .pi * 3))
                nhay = s * 30 * (1 - p * 0.6)
                bep = (s - 0.5) * 0.09
            }
        case .an(let moc):
            let p = (now - moc) / 1.5
            if p >= 0, p < 1 {
                tienAn = p
                if p < 0.4 {
                    mo = min(1, p / 0.2)
                } else {
                    mo = abs(sin((p - 0.4) * 22)) * 0.7
                    cuoi = true
                    bep = sin((p - 0.4) * 44) * 0.025
                }
            }
        }

        // bóng dưới chân
        c.fill(tron(100, 187, CGFloat(62 - nhay * 0.5), 7), with: .color(Color.black.opacity(0.16)))

        // thở, nhún quanh mặt đất
        c.translateBy(x: 100, y: CGFloat(184 - nhay))
        c.scaleBy(x: CGFloat(1 - bep * 0.7), y: CGFloat(1 + bep))
        c.translateBy(x: -100, y: -184)

        let long = ch.long.mau
        let sang = ch.long.sang

        // đuôi
        switch ch.loai {
        case .meo:
            let nhip: Double = tienVui >= 0 ? 14 : 2.6
            let bien: Double = dangNgu ? 2 : 8
            let d = xoay(c, 160, 168, sin(t * nhip) * bien)
            hinh(d, PetHinh.duoiMeo, nil, vien: 19)
            hinh(d, PetHinh.duoiMeo, nil, vien: 11, mauVien: long)
        case .tho: hinh(c, PetHinh.duoiTho, sang)
        case .gau: hinh(c, PetHinh.duoiGau, long)
        case .cu: break
        }

        // tai; thỉnh thoảng giật một bên
        let tai: Path
        let trongTai: Path?
        switch ch.loai {
        case .meo: tai = PetHinh.taiMeo; trongTai = PetHinh.taiMeoTrong
        case .tho: tai = PetHinh.taiTho; trongTai = PetHinh.taiThoTrong
        case .gau: tai = PetHinh.taiGau; trongTai = PetHinh.taiGauTrong
        case .cu: tai = PetHinh.taiCu; trongTai = nil
        }
        let giat: Double = t.truncatingRemainder(dividingBy: 5.3) < 0.35 ? sin(t * 30) * 4 : 0
        for phai in [false, true] {
            let d = xoay(c, 70, 76, phai ? giat : -nhay * 0.15, guongTrai: phai)
            hinh(d, tai, long)
            if let trongTai { hinh(d, trongTai, Color(hex: 0xF2A0A8), vien: 0) }
        }

        // thân
        hinh(c, PetHinh.than, long)
        var trong = c
        trong.clip(to: PetHinh.than)
        let dam = Color.black.opacity(0.22)
        switch ch.hoaVan {
        case .tron: break
        case .van:
            hinh(trong, PetHinh.vanTran, nil, vien: 8, mauVien: dam)
            hinh(trong, PetHinh.vanHong, nil, vien: 8, mauVien: dam, doi: true)
        case .mang: hinh(trong, PetHinh.mang, dam, vien: 0)
        case .matNa: hinh(trong, PetHinh.matNa, sang, vien: 0)
        }
        hinh(trong, PetHinh.bung, sang, vien: 0)
        hinh(c, PetHinh.than, nil)
        hinh(c, PetHinh.chan, long, doi: true)

        mat(c, ch, nham: nham, cuoi: cuoi, mo: mo, t: t)
        doDeo(c, ch)
        doDoi(c, ch)

        // tay: vui thì giơ lên
        let gocTay: Double = tienVui >= 0 ? 70 + sin(t * 18) * 12 : sin(t * 2.2) * 3
        for phai in [false, true] {
            hinh(xoay(c, 46, 146, gocTay, guongTrai: phai), PetHinh.tay, long)
        }

        if tienAn >= 0, tienAn < 0.4 { caRoi(c, tienAn / 0.4) }
        if tienVui >= 0 { timBay(c, tienVui, t) }
        if dangNgu { zzz(c, t) }
    }

    private static func caRoi(_ c: GraphicsContext, _ q: Double) {
        var d = c
        let y: Double = -30 + 160 * q * q
        let s: Double = 1 - 0.45 * q
        d.translateBy(x: 100, y: CGFloat(y))
        d.rotate(by: .degrees(-70 + 30 * q))
        d.scaleBy(x: CGFloat(s), y: CGFloat(s))
        hinh(d, PetHinh.ca, Color(hex: 0x6FB7E9), vien: 4)
        d.fill(tron(-12, -3, 2.4, 2.4), with: .color(muc))
    }

    private static func timBay(_ c: GraphicsContext, _ q: Double, _ t: Double) {
        for i in 0..<3 {
            var d = c
            let lech = Double(i - 1) * 56
            let lac: Double = sin(t * 5 + Double(i)) * 5
            let cao: Double = i == 1 ? 18 : 0
            let y: Double = 40 - q * 70 - cao
            let s: Double = 0.8 + 0.5 * min(1, q * 5)
            d.translateBy(x: CGFloat(100 + lech + lac), y: CGFloat(y))
            d.scaleBy(x: CGFloat(s), y: CGFloat(s))
            d.opacity = 1 - q * q
            hinh(d, PetHinh.tim, Color(hex: 0xF0506E), vien: 0)
        }
    }

    private static func zzz(_ c: GraphicsContext, _ t: Double) {
        for i in 0..<3 {
            let q: Double = (t * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            var d = c
            d.opacity = sin(q * .pi)
            let co = CGFloat(18 + 14 * q)
            let chu = Text("z").font(.system(size: co, weight: .heavy, design: .rounded)).foregroundStyle(muc)
            d.draw(chu, at: CGPoint(x: 150 + q * 30, y: 70 - q * 60))
        }
    }

    private static func mat(_ c: GraphicsContext, _ ch: PetCauHinh, nham: Bool, cuoi: Bool, mo: Double, t: Double) {
        let ma = hong.opacity(0.7)
        c.fill(tron(56, 134, 9, 6), with: .color(ma))
        c.fill(tron(144, 134, 9, 6), with: .color(ma))
        if ch.loai == .cu {
            for x in haiMat { hinh(c, tron(x, 117, 23, 23), ch.long.sang, vien: 3) }
        }
        if cuoi {
            hinh(c, PetHinh.matCuoi, nil, doi: true)
        } else if nham {
            hinh(c, PetHinh.matNham, nil, doi: true)
        } else {
            // lâu lâu liếc sang bên
            let l: Double = max(-1, min(1, sin(t * 0.55) * 3)) * 2
            let liec = CGFloat(l)
            for x in haiMat {
                c.fill(tron(x + liec, 117, 9, 10), with: .color(muc))
                c.fill(tron(x + 3 + liec, 112, 3.4, 3.4), with: .color(Color.white))
            }
        }
        if ch.loai == .cu {
            if mo > 0.15 {
                let duoi = PetHinh.mo.applying(CGAffineTransform(translationX: 0, y: CGFloat(8 * mo)))
                hinh(c, duoi, Color(hex: 0xD98A1E), vien: 3)
            }
            hinh(c, PetHinh.mo, Color(hex: 0xF0A030), vien: 3.5)
        } else {
            if mo > 0.15 {
                hinh(c, PetHinh.miengMo, Color(hex: 0x8C2F45), vien: 3.5)
            } else {
                hinh(c, PetHinh.mieng, nil, vien: 3.5)
            }
            hinh(c, PetHinh.mui, ch.loai == .tho ? Color(hex: 0xE8707E) : muc, vien: 0)
        }
        if ch.loai == .meo { hinh(c, PetHinh.rau, nil, vien: 3, doi: true) }
    }

    private static func doDeo(_ c: GraphicsContext, _ ch: PetCauHinh) {
        switch ch.deo {
        case .khong: break
        case .khan:
            let m = Color(hex: 0xD8433B)
            hinh(c, PetHinh.khanDuoi, m)
            hinh(c, PetHinh.khan, m)
        case .noCo:
            let m = Color(hex: 0x2F7DD1)
            hinh(c, PetHinh.noCo, m, doi: true)
            hinh(c, tron(100, 155, 7, 7), m, vien: 4)
        case .kinh:
            for x in haiMat { hinh(c, tron(x, 117, 18, 18), Color.white.opacity(0.18)) }
            hinh(c, PetHinh.kinhCau, nil)
        }
    }

    private static func doDoi(_ c: GraphicsContext, _ ch: PetCauHinh) {
        switch ch.doi {
        case .khong: break
        case .mam:
            hinh(c, PetHinh.mamThan, nil)
            hinh(c, PetHinh.mamLa, Color(hex: 0x5DB85A), doi: true)
        case .no:
            let m = Color(hex: 0xF2698C)
            hinh(c, PetHinh.noCanh, m)
            hinh(c, PetHinh.noCanhPhai, m)
            hinh(c, PetHinh.noNut, m)
        case .len:
            hinh(c, PetHinh.muLenCuc, Color.white)
            hinh(c, PetHinh.muLen, Color(hex: 0xE2574C))
            hinh(c, PetHinh.muLenVien, Color.white)
        case .cuNhan:
            hinh(c, PetHinh.muDuoi, Color(hex: 0x3B3F63))
            hinh(c, PetHinh.muTren, Color(hex: 0x4B5080))
            hinh(c, PetHinh.muDay, nil, vien: 4, mauVien: Color(hex: 0xF5C242))
        case .vuongMien:
            hinh(c, PetHinh.vuongMien, Color(hex: 0xF5C242))
        }
    }
}

/// Pet (và cảnh nền nếu `coCanh`). `dong` = false thì vẽ một khung tĩnh, dùng trong tủ đồ.
struct PetView: View {
    let cauHinh: PetCauHinh
    var hanhDong = PetHanhDong.thuong
    var coCanh = false
    var dong = true
    /// Cạnh ô 200×200 của pet, tính theo chiều cao khung.
    var tiLe: CGFloat = 0.92
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let chay = dong && !reduceMotion
        let ch = cauHinh
        let hd = hanhDong
        let k = tiLe
        let nen = coCanh
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !chay)) { tl in
            let now = tl.date.timeIntervalSinceReferenceDate
            let t: Double = chay ? now.truncatingRemainder(dividingBy: 10_000) : 1.0
            let gio = Calendar.current.component(.hour, from: tl.date)
            Canvas { ctx, size in
                let a = min(size.height * k, size.width)
                let dat = nen ? size.height * 0.83 : size.height * 0.97
                if nen { PetCanh.ve(ctx, ch.canh, size: size, dat: dat, t: t, gio: gio) }
                let khung = CGRect(x: (size.width - a) / 2, y: dat - a * 0.94, width: a, height: a)
                PetVe.pet(ctx, khung: khung, ch, hd, t: t, now: now)
            }
        }
        .accessibilityHidden(true)
    }
}
