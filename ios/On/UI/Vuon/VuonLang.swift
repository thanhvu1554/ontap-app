import OnCore
import SwiftUI

/// Bản đồ làng: chạm vào một nơi là pet đi bộ tới đó và đổi sang môn đó.
/// Cư dân nơi nào có học hôm nay thì thức, chưa học thì ngủ; luống hoa nở theo số dạng đã thạo.
struct VuonLang: View {
    let model: AppModel
    let chon: (MonHoc) -> Void
    @State private var kho = PetKho.shared
    @State private var tu: NoiHoc?
    @Environment(\.colorScheme) private var scheme
    @State private var moc: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Cho: Sendable {
        let noi: NoiHoc
        let thuc: Bool
        let no: Int
        let mam: Int
    }

    private struct ViTri {
        var p: CGPoint
        var di = false
        var lat = false
    }

    private var den: NoiHoc { NoiHoc(model.mon) }

    var body: some View {
        let den = den
        let tu = tu
        let moc = moc
        let pet = kho.cauHinh
        let cacCho = NoiHoc.allCases.map { n -> Cho in
            let l = model.luongHoa(n)
            return Cho(noi: n, thuc: n == den || model.homNay(n).lam > 0, no: l.no, mam: l.mam)
        }
        let dem = VuonAnh.dem(scheme)
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 380)
            .overlay {
        ZStack(alignment: .topLeading) {
            VuonAnh.anh(dem ? "nha_toi" : "nha_ngay", 220, 380).offset(y: -380)   // nửa trên là trời, tràn lên sau thanh đầu trang
                .frame(width: 440, height: 380, alignment: .topLeading)
            TimelineView(.animation(minimumInterval: 1.0 / 12, paused: reduceMotion || !model.path.isEmpty)) { tl in
                let now = tl.date.timeIntervalSinceReferenceDate
                let vt = Self.viTri(tu: tu, den: den, qua: reduceMotion ? 999 : now - moc)
                Canvas { ctx, _ in
                    Self.ve(ctx, cacCho, pet: pet, vt: vt, den: den, t: now.truncatingRemainder(dividingBy: 10_000))
                }
            }
            .frame(width: 440, height: 380)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            ForEach(NoiHoc.allCases) { n in
                Color.clear
                    .frame(width: n.nha.width * 2, height: n.nha.height * 2)
                    .contentShape(Rectangle())
                    .onTapGesture { toi(n) }
                    .position(x: n.nha.midX * 2, y: n.nha.midY * 2)
                    .accessibilityHidden(true)
                bien(n)
                    .position(x: n.bien.x * 2, y: n.bien.y * 2)
            }
        }
        .frame(width: 440, height: 380)
            }
    }

    private func bien(_ n: NoiHoc) -> some View {
        let on = n == den
        let so = model.homNay(n).lam
        return Button { toi(n) } label: {
            HStack(spacing: 4) {
                Text(n.nhan)
                if so > 0 {
                    Text("\(so)").foregroundStyle(on ? Palette.onAccent : n.sac.mau)
                }
            }
            .font(.on(size: 16, weight: .bold))
            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
            .padding(.horizontal, 8)
            .frame(minHeight: 26)
            .background { NenPixel(mau: on ? n.sac.mau : nil) }
            .fixedSize()
            .frame(minWidth: Size.tap, minHeight: Size.tap)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.92))
        .accessibilityLabel("\(n.mon?.ten ?? "Ngoại ngữ"), hôm nay \(so) câu")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Nơi khác thì đi tới; đang đứng ở đó rồi thì vào luyện.
    private func toi(_ n: NoiHoc) {
        guard let m = n.mon else {
            Haptics.tap()
            model.open(.ngoaiNgu)
            return
        }
        guard n != den else {
            Haptics.tap()
            model.open(.luyen)
            return
        }
        tu = den
        moc = Date().timeIntervalSinceReferenceDate
        AmThanh.shared.choi(.di)
        chon(m)
    }

    // MARK: Vẽ

    private static func ve(_ c: GraphicsContext, _ cacCho: [Cho], pet: PetCauHinh, vt: ViTri, den: NoiHoc, t: Double) {
        let k: CGFloat = 2
        for o in cacCho {
            let cot = o.noi == .nn ? 3 : 6
            for i in 0..<min(6, o.no + o.mam) {
                let x = o.noi.luong.x + CGFloat(i % cot) * 7
                let y = o.noi.luong.y + CGFloat(i / cot) * 6
                PetVe.ve(c, i < o.no ? "luong_no\(i % 4 + 1)" : "luong_mam", goc: CGPoint(x: x * k, y: y * k), px: k)
            }
        }
        // ai đứng thấp hơn thì vẽ sau
        var daVePet = false
        for o in cacCho.sorted(by: { $0.noi.chanCuDan.y < $1.noi.chanCuDan.y }) {
            if !daVePet, o.noi.chanCuDan.y > vt.p.y {
                vePet(c, pet, vt, den, t)
                daVePet = true
            }
            veCuDan(c, o, t)
        }
        if !daVePet { vePet(c, pet, vt, den, t) }
    }

    private static func veCuDan(_ c: GraphicsContext, _ o: Cho, _ t: Double) {
        let nhip = t + o.noi.lechNhip
        let chan = CGPoint(x: o.noi.chanCuDan.x * 2, y: o.noi.chanCuDan.y * 2)
        guard o.thuc else {
            PetVe.mini(c, chan: chan, px: 2, o.noi.cuDan, mat: "nham", buoc: 0)
            let q = (nhip * 0.4).truncatingRemainder(dividingBy: 1)
            var d = c
            d.opacity = sin(q * .pi)
            let z = Text("z").font(.custom("Handjet-Bold", fixedSize: 18)).foregroundStyle(Color.white)
            d.draw(z, at: CGPoint(x: chan.x + 16, y: chan.y - 38 - CGFloat(Int(q * 8)) * 2))
            return
        }
        let chop = nhip.truncatingRemainder(dividingBy: 3.3) < 0.18
        let nhay = nhip.truncatingRemainder(dividingBy: 4) < 0.35 ? 2 : 0
        PetVe.mini(c, chan: chan, px: 2, o.noi.cuDan, mat: chop ? "nham" : "mo", buoc: Int(nhip * 2) % 2, nhay: nhay)
    }

    private static func vePet(_ c: GraphicsContext, _ pet: PetCauHinh, _ vt: ViTri, _ den: NoiHoc, _ t: Double) {
        let chan = CGPoint(x: vt.p.x * 2, y: vt.p.y * 2)
        if vt.di {
            let nhip = Int(t * 8) % 2
            PetVe.mini(c, chan: chan, px: 2, pet, mat: "cuoi", buoc: nhip, nhay: nhip, lat: vt.lat)
        } else {
            let chop = t.truncatingRemainder(dividingBy: 3.7) < 0.17
            PetVe.mini(c, chan: chan, px: 2, pet, mat: chop ? "nham" : "mo", buoc: Int(t * 2) % 2)
            bongNghi(c, chan, den, t)
        }
    }

    /// Vị trí pet trên đường đi, `qua` giây sau khi xuất phát (55 điểm ảnh mỗi giây).
    private static func viTri(tu: NoiHoc?, den: NoiHoc, qua: Double) -> ViTri {
        guard let tu, tu != den else { return ViTri(p: den.chan) }
        var con = CGFloat(max(0, qua) * 55)
        let ds = [tu.chan, tu.nga, den.nga, den.chan]
        for i in 0..<(ds.count - 1) {
            let a = ds[i], b = ds[i + 1]
            let dx = b.x - a.x, dy = b.y - a.y
            let dai = (dx * dx + dy * dy).squareRoot()
            if dai > 0, con < dai {
                let f = con / dai
                return ViTri(p: CGPoint(x: (a.x + dx * f).rounded(), y: (a.y + dy * f).rounded()), di: true, lat: dx < -1)
            }
            con -= dai
        }
        return ViTri(p: den.chan)
    }

    /// Bong bóng trên đầu pet: thứ nó đang nghĩ ở nơi này.
    private static func bongNghi(_ c: GraphicsContext, _ chan: CGPoint, _ n: NoiHoc, _ t: Double) {
        let ds: [String]
        switch n {
        case .toan: ds = ["x²", "π", "√2"]
        case .ly: ds = ["s=vt", "g", "F"]
        case .hoa: ds = ["H₂O", "Fe", "e⁻"]
        case .anh: ds = ["Aa", "Hi!", "?"]
        case .nn: ds = ["あ", "Ja", "Yo"]
        }
        let chu = ds[Int(t / 2.2) % ds.count]
        let nhun: CGFloat = sin(t * 2) > 0 ? 2 : 0
        let o = CGRect(x: chan.x - 23, y: chan.y - 78 - nhun, width: 46, height: 24)
        let khung = KhungPixel(p: 2, bac: 2).path(in: o)
        c.fill(khung, with: .color(.white))
        c.stroke(khung, with: .color(Color(hex: 0x8A6A55)), lineWidth: 2)
        c.fill(Path(CGRect(x: chan.x - 2, y: o.maxY + 2, width: 4, height: 4)), with: .color(.white))
        let nhan = Text(chu).font(.custom("Handjet-Bold", fixedSize: 18)).foregroundStyle(PetVe.muc)
        c.draw(nhan, at: CGPoint(x: o.midX, y: o.midY))
    }
}

// MARK: - Hộp thoại dưới bản đồ

/// Hộp thoại kiểu trò chơi: chân dung pet, lời nói về việc học hôm nay, cấp, cho ăn, tủ đồ.
struct VuonHop: View {
    let model: AppModel
    /// Bản một hàng, nổi trên phông nền trang chủ.
    var gon = false
    @State private var kho = PetKho.shared
    @State private var hanhDong = PetHanhDong.thuong
    @State private var loiRieng: String?
    @State private var moTu = false
    @State private var hen: Task<Void, Never>?

    private var soCa: Int { kho.soCa(model.attemptTimes) }

    @ViewBuilder
    private var noiDung: some View {
        if gon {
            HStack(spacing: Space.s) {
                Button { xoa() } label: {
                    PetView(cauHinh: kho.cauHinh, hanhDong: hanhDong, tiLe: 0.95)
                        .frame(width: 56, height: 62)
                        .background(Color.adaptive(light: 0xBFE3A0, dark: 0x3E7355), in: KhungPixel(p: 3))
                }
                .accessibilityLabel("Xoa đầu \(kho.cauHinh.ten)")
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(kho.cauHinh.ten), cấp \(kho.cap)").font(MayNhacView.chu(18)).foregroundStyle(Palette.accent).lineLimit(1)
                    Text(loiRieng ?? loi)
                        .font(MayNhacView.chu(17, dam: false))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    thanhCap
                }
                nutCa
                nutTu
            }
            .buttonStyle(PressScaleStyle(scale: 0.94))
            .frame(minHeight: 68)
        } else {
            hopTo
        }
    }

    var body: some View {
        noiDung
        .padding(gon ? Space.s : Space.m)
        .surface()
        .onAppear {
            if model.options.mock { kho.dungMau() }
            if model.options.screen == .pet { moTu = true }
        }
        .onChange(of: model.mon) { loiRieng = nil }
        .sheet(isPresented: $moTu) {
            PetTuDo(kho: kho).presentationCornerRadius(0).kieuGiaoDien()
        }
    }

    private var hopTo: some View {
        VStack(spacing: Space.m) {
            HStack(alignment: .center, spacing: Space.m) {
                Button { xoa() } label: {
                    PetView(cauHinh: kho.cauHinh, hanhDong: hanhDong, tiLe: 0.95)
                        .frame(width: 84, height: 92)
                        .background(Palette.paperDeep, in: KhungPixel(p: 3))
                }
                .buttonStyle(PressScaleStyle(scale: 0.95))
                .accessibilityLabel("Xoa đầu \(kho.cauHinh.ten)")
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("\(kho.cauHinh.ten), cấp \(kho.cap)")
                        .font(TypeScale.headline)
                        .foregroundStyle(Palette.accent)
                    Text(loiRieng ?? loi)
                        .font(TypeScale.body)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            HStack(spacing: Space.s) {
                thanhCap
                nutCa
                nutTu
            }
            .buttonStyle(PressScaleStyle(scale: 0.92))
        }
    }

    private var thanhCap: some View {
        HStack(spacing: 2) {
            ForEach(0..<10, id: \.self) { i in
                Rectangle()
                    .fill(Double(i) < kho.tienCap * 10 ? Color(hex: 0xF2698C) : Ink.faint)
                    .frame(height: 10)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Còn \(kho.conLenCap) con cá nữa lên cấp")
    }

    private var nutCa: some View {
        Button { choAn() } label: {
            HStack(spacing: 6) {
                PetVat(ten: "vat_ca", px: 1.5).frame(width: 24, height: 15)
                Text("\(soCa)").font(TypeScale.calloutStrong)
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.tap)
            .background { NenPixel() }
        }
        .accessibilityLabel("Cho ăn, còn \(soCa) con cá")
    }

    private var nutTu: some View {
        Button {
            Haptics.tap()
            moTu = true
        } label: {
            Ico(.wand, size: 20)
                .foregroundStyle(Palette.ink)
                .frame(width: Size.tap, height: Size.tap)
                .background { NenPixel() }
        }
        .accessibilityLabel("Trang trí")
    }

    private var loi: String {
        let n = NoiHoc(model.mon)
        let h = model.homNay(n)
        if model.trangThai(model.mon) == .trong { return "Chưa có đề \(model.mon.tenNgan), tớ ngồi ở \(n.ten) chờ." }
        if h.lam == 0 { return "Tớ ở \(n.ten) \(n.viec) nè. Hôm nay chưa làm câu nào." }
        return "Nay làm \(h.lam) câu \(model.mon.tenNgan), đúng \(h.dung). Tớ \(n.viec) cùng \(n.cuDan.ten)."
    }

    private func xoa() {
        Haptics.tap()
        AmThanh.shared.choi(.xoa)
        dien(.vui(moc: Date().timeIntervalSinceReferenceDate), nil)
    }

    private func choAn() {
        guard soCa > 0 else {
            Haptics.fail()
            dien(.thuong, "Hết cá rồi, làm một câu là có thêm.")
            return
        }
        Haptics.select()
        AmThanh.shared.choi(.an)
        let len = withAnimation(Motion.pop) { kho.choAn() }
        let cau = len ? "Lên cấp \(kho.cap)! Xem đồ mới đi." : "Măm măm. Còn \(kho.conLenCap) con nữa lên cấp."
        dien(.an(moc: Date().timeIntervalSinceReferenceDate), cau)
        if len { AmThanh.shared.choi(.lencap) }
    }

    private func dien(_ h: PetHanhDong, _ s: String?) {
        hanhDong = h
        loiRieng = s
        hen?.cancel()
        hen = Task {
            try? await Task.sleep(for: .seconds(1.6))
            if Task.isCancelled { return }
            hanhDong = .thuong
            try? await Task.sleep(for: .seconds(2.5))
            if Task.isCancelled { return }
            loiRieng = nil
        }
    }
}
