import OnCore
import SwiftUI

/// Máy nhạc hai màn hình gập: màn trên là sân khấu (nhân vật nhảy ở một nơi trên thế giới),
/// màn dưới là thư viện nhạc, lời bài hát, chọn nhân vật, chọn nơi.
struct MayNhacView: View {
    let model: AppModel
    /// Trang mở sẵn (CI chụp ảnh).
    var trangDau = TrangMay.thuVien

    @Environment(\.colorScheme) private var scheme
    @State private var may = MayNhac.shared
    @State private var trang = TrangMay.thuVien
    @State private var chon = 0
    @State private var ro = 0
    @State private var chao = Date.distantPast
    @State private var tim = ""

    private static let nau = Color(hex: 0x4A2A26)
    private static let kem = Color(hex: 0xFFFAEA)
    private static let muc = Color(hex: 0x3B2A22)
    private static let cham = Color(hex: 0x3D348B)

    private var vo: NhanVat { NhanVat.tatCa[may.nhom.first ?? 0] }
    private var dem: Bool { may.dem ?? VuonAnh.dem(scheme) }

    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width - 24, 430)
            let manTren = (w - 60) * 204 / 320
            let manDuoi = max(170, g.size.height - manTren - 300)
            ScrollView {
                VStack(spacing: 0) {
                    vai
                    nap(cao: manTren)
                    banLe
                    than(cao: manDuoi)
                }
                .frame(width: w)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .background { NenVuon(bo: false) }
        .environment(\.dynamicTypeSize, .large)   // cái máy có cỡ cố định
        .navigationTitle("Máy nhạc")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { trang = trangDau }
        .task { await may.chay(mock: model.options.mock) }
    }

    // MARK: Vỏ máy

    private func khoi(_ bac: Int = 3) -> some View {
        KhungPixel(p: 4, bac: bac).fill(Color(hex: vo.vo))
            .overlay(alignment: .top) { Color(hex: vo.sang).frame(height: 4).padding(.horizontal, 16).padding(.top, 4) }
            .overlay(alignment: .bottom) { Color(hex: vo.toi).frame(height: 4).padding(.horizontal, 16).padding(.bottom, 4) }
            .overlay { KhungPixel(p: 4, bac: bac).stroke(Self.nau, lineWidth: 4) }
    }

    private var vai: some View {
        HStack {
            nutVai("◀ L", "Bài trước") { may.truoc() }
            Spacer()
            nutVai("R ▶", "Bài sau") { may.sau() }
        }
        .padding(.horizontal, 14)
    }

    private func nutVai(_ chu: String, _ doc: String, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); lam() } label: {
            Text(chu)
                .font(Self.chu(20))
                .foregroundStyle(.white)
                .frame(width: 92, height: 44)
                .background { KhungPixel(p: 4, bac: 2).fill(Color(hex: vo.toi)) }
                .overlay { KhungPixel(p: 4, bac: 2).stroke(Self.nau, lineWidth: 4) }
        }
        .buttonStyle(NutMay())
        .accessibilityLabel(doc)
    }

    private func nap(cao: CGFloat) -> some View {
        SanKhau(may: may, dem: dem, chao: chao) { i in
            chao = Date()
            AmThanh.shared.keu(i)
        }
        .frame(height: cao)
        .padding(8)
        .background { KhungPixel(p: 4, bac: 1).fill(Color(hex: 0x221C2B)) }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background { khoi() }
    }

    private var banLe: some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { _ in Color(hex: vo.toi) }
        }
        .frame(height: 14)
        .background(Self.nau)
        .padding(.horizontal, 40)
        .accessibilityHidden(true)
    }

    private func than(cao: CGFloat) -> some View {
        VStack(spacing: 12) {
            VStack(spacing: 0) {
                theTrang
                Group {
                    switch trang {
                    case .thuVien: thuVien
                    case .loi: LoiChay(may: may)
                    case .nhanVat: luoiNhanVat
                    case .noi: luoiNoi
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                ThanhNhac(may: may, ghiChu: ghiChu)
            }
            .frame(height: cao)
            .background(Self.kem)
            .environment(\.colorScheme, .light)
            .clipped()
            .padding(8)
            .background { KhungPixel(p: 4, bac: 1).fill(Color(hex: 0x221C2B)) }
            bangNut
        }
        .padding(14)
        .background { khoi() }
    }

    private var ghiChu: String? {
        switch trang {
        case .nhanVat: return NhanVat.tatCa[ro].ten
        case .noi: return NoiMay.tatCa[may.noi].ten
        default: return nil
        }
    }

    // MARK: Màn dưới

    private var theTrang: some View {
        HStack(spacing: 3) {
            ForEach(TrangMay.allCases, id: \.self) { t in
                Button { Haptics.select(); trang = t } label: {
                    Text(t.ten)
                        .font(Self.chu(17))
                        .foregroundStyle(Self.muc)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(t == trang ? Self.kem : Color(hex: 0xDCCAA5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(t == trang ? .isSelected : [])
            }
        }
        .padding([.horizontal, .top], 4)
        .background(Color(hex: 0xF1E3C6))
    }

    private var baiLoc: [BaiNhac] {
        let t = tim.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? may.bai : may.bai.filter { $0.ten.localizedStandardContains(t) || $0.caSi.localizedStandardContains(t) }
    }

    private var thuVien: some View {
        ScrollViewReader { cuon in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if may.dangMo != nil {
                        if may.bai.count > 12 {
                            TextField("Tìm bài, ca sĩ", text: $tim)
                                .font(Self.chu(18))
                                .foregroundStyle(Self.muc)
                                .autocorrectionDisabled()
                                .padding(.horizontal, 10)
                                .frame(height: 40)
                                .background(Color(hex: 0xF1E3C6))
                                .onChange(of: tim) { chon = 0 }
                        }
                        ForEach(Array(baiLoc.enumerated()), id: \.offset) { i, b in
                            dong(i, b.ten, b.caSi, dangHat: b == may.hienTai) { chon = i; phat(b) }
                        }
                        if baiLoc.isEmpty { ghi("Không thấy bài nào.") }
                    } else {
                        ForEach(Array(may.danhSach.enumerated()), id: \.offset) { i, d in
                            dong(i, d.ten, d.phu, dangHat: false) { mo(d) }
                        }
                        if may.quyen != .duoc { hang_quyen }
                        else if may.danhSach.count < 2 { ghi("Thư viện nhạc đang trống. Thêm bài hoặc playlist trong app Nhạc rồi mở lại.") }
                    }
                }
            }
            .onChange(of: chon) { withAnimation(.linear(duration: 0.1)) { cuon.scrollTo(chon) } }
        }
    }

    @ViewBuilder
    private var hang_quyen: some View {
        if may.quyen == .chuaHoi {
            dong(may.danhSach.count, "Nhạc trong máy", "Chạm để nối với Apple Music", dangHat: false) { Task { await may.xinQuyen() } }
        } else {
            dong(may.danhSach.count, "Chưa được xem thư viện nhạc", "Chạm để bật trong Cài đặt của iPhone", dangHat: false) {
                if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
            }
        }
    }

    private func ghi(_ s: String) -> some View {
        Text(s)
            .font(Self.chu(17))
            .foregroundStyle(Self.muc.opacity(0.7))
            .multilineTextAlignment(.center)
            .padding(12)
    }

    private func dong(_ i: Int, _ ten: String, _ phu: String, dangHat: Bool, _ lam: @escaping () -> Void) -> some View {
        let sang = i == chon
        let mau: [UInt32] = [0x7AC74F, 0x6A5ACD, 0xE4577B, 0xF0A030, 0x3F86DB]
        return Button { Haptics.tap(); lam() } label: {
            HStack(spacing: 10) {
                Rectangle().fill(Color(hex: mau[i % 5]))
                    .overlay(alignment: .top) { Self.nau.frame(height: 7) }
                    .border(Self.nau, width: 3)
                    .frame(width: 22, height: 26)
                VStack(alignment: .leading, spacing: 0) {
                    Text(ten).font(Self.chu(19)).lineLimit(1)
                    if !phu.isEmpty { Text(phu).font(Self.chu(15, dam: false)).lineLimit(1).opacity(0.75) }
                }
                Spacer(minLength: 0)
                if dangHat { Text("♪").font(Self.chu(20)) }
            }
            .foregroundStyle(sang ? Color.white : Self.muc)
            .padding(.horizontal, 10)
            .frame(minHeight: 46)
            .background(sang ? Self.cham : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(i)
    }

    private var luoiNhanVat: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 0) {
                ForEach(NhanVat.tatCa.indices, id: \.self) { i in
                    let thu = may.nhom.firstIndex(of: i)
                    Button { moi(i) } label: {
                        Image(uiImage: AnhMay.nhanVat(i, thu == nil ? 0 : 2))
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 48, height: 60)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 2)
                            .background(thu == nil ? .clear : Color(hex: 0xFFD9A0))
                            .overlay(alignment: .topTrailing) {
                                if let thu { Text("\(thu + 1)").font(Self.chu(17)).foregroundStyle(Self.cham).padding(.trailing, 4) }
                            }
                            .border(i == ro ? Self.cham : .clear, width: 3)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(NhanVat.tatCa[i].ten)
                    .accessibilityAddTraits(thu == nil ? [] : .isSelected)
                }
            }
        }
    }

    private var luoiNoi: some View {
        ScrollViewReader { cuon in
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                    ForEach(NoiMay.tatCa.indices, id: \.self) { i in
                        Button { Haptics.select(); may.den(i) } label: {
                            Image(uiImage: AnhMay.noi(i, dem: dem))
                                .interpolation(.low)
                                .resizable()
                                .aspectRatio(320 / 204, contentMode: .fit)
                                .border(i == may.noi ? Self.cham : .clear, width: 4)
                        }
                        .buttonStyle(.plain)
                        .id(i)
                        .accessibilityLabel(NoiMay.tatCa[i].ten)
                        .accessibilityAddTraits(i == may.noi ? .isSelected : [])
                    }
                }
                .padding(4)
            }
            .onChange(of: may.noi) { withAnimation(.linear(duration: 0.1)) { cuon.scrollTo(may.noi) } }
        }
    }

    // MARK: Nút

    private var bangNut: some View {
        HStack(spacing: 0) {
            ZStack {
                Color(hex: 0x3A3140).frame(width: 44, height: 44)
                nutDen("▲", "Lên") { huong(0, -1) }.offset(y: -44)
                nutDen("▼", "Xuống") { huong(0, 1) }.offset(y: 44)
                nutDen("◀", ngang ? "Trái" : "Lùi 10 giây") { huong(-1, 0) }.offset(x: -44)
                nutDen("▶", ngang ? "Phải" : "Tới 10 giây") { huong(1, 0) }.offset(x: 44)
            }
            .frame(width: 132, height: 132)
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                nutGiua(may.dangPhat ? "dừng" : "phát") { may.batTat() }
                nutGiua(dem ? "ngày" : "đêm") { may.dem = !dem }
            }
            Spacer(minLength: 0)
            ZStack {
                nutTron("X", 0x3F77C9, "Đổi trang") { trang = trang.ke }.offset(y: -44)
                nutTron("Y", 0x3F9A56, "Cả nhóm chào") { caNhomChao() }.offset(x: -44)
                nutTron("A", 0xD63F55, "Chọn") { bamA() }.offset(x: 44)
                nutTron("B", 0xE0A526, "Quay lại") { bamB() }.offset(y: 44)
            }
            .frame(width: 132, height: 132)
        }
    }

    private func nutDen(_ chu: String, _ doc: String, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.select(); lam() } label: {
            Text(chu)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background { KhungPixel(p: 3, bac: 1).fill(Color(hex: 0x3A3140)) }
                .overlay { KhungPixel(p: 3, bac: 1).stroke(Self.nau, lineWidth: 3) }
        }
        .buttonStyle(NutMay())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(doc)
    }

    private func nutGiua(_ chu: String, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); lam() } label: {
            Text(chu)
                .font(Self.chu(17))
                .foregroundStyle(.white)
                .frame(width: 56, height: 44)
                .background { KhungPixel(p: 3, bac: 2).fill(Color(hex: 0x3A3140)) }
                .overlay { KhungPixel(p: 3, bac: 2).stroke(Self.nau, lineWidth: 3) }
        }
        .buttonStyle(NutMay())
    }

    private func nutTron(_ chu: String, _ mau: UInt32, _ doc: String, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); lam() } label: {
            Text(chu)
                .font(Self.chu(22))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background { KhungPixel(p: 4, bac: 3).fill(Color(hex: mau)) }
                .overlay { KhungPixel(p: 4, bac: 3).stroke(Self.nau, lineWidth: 3) }
        }
        .buttonStyle(NutMay())
        .accessibilityLabel("\(chu): \(doc)")
    }

    private var ngang: Bool { trang == .nhanVat || trang == .noi }

    private func huong(_ x: Int, _ y: Int) {
        switch trang {
        case .nhanVat:
            let n = NhanVat.tatCa.count
            ro = (ro + x + y * 5 + n) % n
        case .noi:
            may.den(may.noi + x + y * 3)
        case .thuVien:
            if x != 0 { may.tua(den: may.giay() + Double(x) * 10); return }
            let n = may.dangMo == nil ? may.danhSach.count + (may.quyen == .duoc ? 0 : 1) : baiLoc.count
            if n > 0 { chon = min(n - 1, max(0, chon + y)) }
        case .loi:
            if x != 0 { may.tua(den: may.giay() + Double(x) * 10); return }
            let k = may.cau + y
            if may.loi.indices.contains(k), may.loi[k].t >= 0 { may.tua(den: may.loi[k].t) }
        }
    }

    private func bamA() {
        switch trang {
        case .nhanVat: moi(ro)
        case .noi: may.den(may.noi + 1)
        case .loi: may.batTat()
        case .thuVien:
            if may.dangMo != nil {
                if baiLoc.indices.contains(chon) { phat(baiLoc[chon]) }
            } else if may.danhSach.indices.contains(chon) {
                mo(may.danhSach[chon])
            } else if may.quyen == .chuaHoi {
                Task { await may.xinQuyen() }
            }
        }
    }

    private func bamB() {
        if trang != .thuVien { trang = .thuVien } else if may.dangMo != nil { dongDs() }
    }

    private func mo(_ d: DsNhac) {
        tim = ""
        chon = 0
        may.mo(d)
    }

    private func dongDs() {
        tim = ""
        chon = 0
        may.dong()
    }

    private func phat(_ b: BaiNhac) {
        if b == may.hienTai, may.dangPhat { trang = .loi; return }
        may.phat(b)
        trang = .loi
    }

    private func moi(_ i: Int) {
        ro = i
        chao = Date()
        AmThanh.shared.keu(i)
        may.moi(i)
    }

    private func caNhomChao() {
        chao = Date()
        for (k, i) in may.nhom.enumerated() {
            Task {
                try? await Task.sleep(for: .milliseconds(180 * k))
                AmThanh.shared.keu(i)
            }
        }
    }

    static func chu(_ co: CGFloat, dam: Bool = true) -> Font { .custom(dam ? "Handjet-Bold" : "Handjet-Regular", fixedSize: co) }
}

enum TrangMay: CaseIterable {
    case thuVien, loi, nhanVat, noi

    var ten: String {
        switch self {
        case .thuVien: return "Thư viện"
        case .loi: return "Lời"
        case .nhanVat: return "Nhân vật"
        case .noi: return "Nơi"
        }
    }

    var ke: TrangMay {
        let ds = Self.allCases
        return ds[(ds.firstIndex(of: self)! + 1) % ds.count]
    }
}

/// Nút máy: bấm thì lún xuống.
private struct NutMay: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 3 : 0)
            .contentShape(Rectangle())
    }
}

/// Thanh dưới cùng của màn dưới: tên bài, vạch thời gian.
private struct ThanhNhac: View {
    let may: MayNhac
    let ghiChu: String?

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.5, paused: !may.dangPhat)) { tl in
            let t = may.giay(tl.date)
            let dai = max(1, may.hienTai?.dai ?? 1)
            HStack(spacing: 8) {
                Text(ghiChu ?? may.hienTai?.ten ?? "Chưa có bài")
                    .lineLimit(1)
                    .layoutPriority(1)
                GeometryReader { g in
                    Rectangle().fill(Color(hex: 0xD3C09A))
                        .overlay(alignment: .leading) { Color(hex: 0xE4577B).frame(width: g.size.width * min(1, t / dai)) }
                }
                .frame(minWidth: 40)
                .frame(height: 8)
                Text(String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)).monospacedDigit()
            }
            .font(MayNhacView.chu(16))
            .foregroundStyle(Color(hex: 0x3B2A22))
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(Color(hex: 0xF1E3C6))
    }
}

/// Lời chạy theo nhạc; chạm một câu để tua tới câu đó.
private struct LoiChay: View {
    let may: MayNhac

    var body: some View {
        switch may.loiTT {
        case .trong: ghi("Mở một bài trong Thư viện để xem lời.", nil)
        case .dangTim: ghi("Đang tìm lời…", nil)
        case .khongCo: ghi("Kho lời chưa có bài này.", "Tìm lại")
        case .matMang: ghi("Không tải được lời. Kiểm tra mạng nhé.", "Thử lại")
        case .co: danhSach
        }
    }

    private var danhSach: some View {
        let chay = (may.loi.first?.t ?? -1) >= 0
        return ScrollViewReader { cuon in
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(may.loi.enumerated()), id: \.offset) { i, c in
                        let nay = i == may.cau
                        Text(c.chu.isEmpty ? "♪" : c.chu)
                            .font(MayNhacView.chu(nay ? 24 : 20, dam: nay || !chay))
                            .foregroundStyle(nay ? Color(hex: 0x3D348B) : Color(hex: 0x3B2A22, opacity: chay ? 0.55 : 0.9))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture { if c.t >= 0 { may.tua(den: c.t) } }
                            .id(i)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 60)
            }
            .onAppear { cuon.scrollTo(max(0, may.cau), anchor: .center) }
            .onChange(of: may.cau) { withAnimation(.easeOut(duration: 0.25)) { cuon.scrollTo(max(0, may.cau), anchor: .center) } }
        }
    }

    private func ghi(_ s: String, _ nut: String?) -> some View {
        VStack(spacing: 10) {
            Text(s).font(MayNhacView.chu(19)).multilineTextAlignment(.center)
            if let nut {
                Button(nut) { Haptics.tap(); may.timLai() }
                    .font(MayNhacView.chu(18))
                    .foregroundStyle(Color(hex: 0x3D348B))
                    .frame(minHeight: 44)
            }
        }
        .foregroundStyle(Color(hex: 0x3B2A22))
        .padding(12)
    }
}

/// Màn trên: cảnh, thời tiết, nhân vật nhún theo nhịp. Toạ độ vẽ 320×204.
private struct SanKhau: View {
    let may: MayNhac
    let dem: Bool
    let chao: Date
    let cham: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { tl in
                Canvas { c, co in
                    c.scaleBy(x: co.width / 320, y: co.height / 204)
                    ve(&c, tl.date)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { p in
                let n = may.nhom.count
                let x = p.x / max(1, g.size.width) * 320
                let i = Int(((x - (160 - CGFloat(n) * 42)) / 84).rounded(.down))
                cham(may.nhom[min(n - 1, max(0, i))])
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Sân khấu: " + may.nhom.map { NhanVat.tatCa[$0].ten }.joined(separator: ", ") + " ở " + NoiMay.tatCa[may.noi].ten)
    }

    private func o(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ m: UInt32, _ mo: Double = 1) {
        c.fill(Path(CGRect(x: x.rounded(), y: y.rounded(), width: w, height: h)), with: .color(Color(hex: m, opacity: mo)))
    }

    private func ve(_ c: inout GraphicsContext, _ luc: Date) {
        let now = luc.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
        let phat = may.dangPhat
        let phach = may.giay(luc) * may.bpm / 60
        let so = Int(phach)
        let p = phach - Double(so)
        c.draw(Image(uiImage: AnhMay.noi(may.noi, dem: dem)).interpolation(.none), in: CGRect(x: 0, y: 0, width: 320, height: 204))
        thoiTiet(c, now)
        // hoa nhún theo nhịp
        let mau: [UInt32] = [0xF58FB0, 0xFFD25E, 0xB58CF0, 0xFF8F6B]
        for i in 0..<29 {
            let ngau = abs(sin(Double(i * 13 + so * 7)))
            let v: Double = phat ? (ngau * 26 * (1 - p)).rounded() : Double(2 + i * 7 % 4)
            let x = Double(4 + i * 11)
            o(c, x + 3, 200 - v, 2, v + 4, 0x3F8F45)
            o(c, x + 1, 195 - v, 6, 6, mau[i % 4])
            o(c, x + 3, 197 - v, 2, 2, 0xFFF6C9)
        }
        let chaoLuc = luc.timeIntervalSince(chao)
        let dangChao = chaoLuc >= 0 && chaoLuc < 0.9
        let n = may.nhom.count
        for (i, id) in may.nhom.enumerated() {
            let nv = NhanVat.tatCa[id]
            let giua = 160 + (Double(i) - Double(n - 1) / 2) * 84
            let khung = dangChao ? 3 : !phat ? 4 : so % 2 == 0 ? 1 : 2
            var y = 0.0, dx = 0.0, lat = 1.0
            if phat {
                let s = sin(p * .pi)
                switch nv.dieu {
                case .nhun: y = s * 5
                case .nhay: y = s * 14
                case .lac: dx = so % 2 == 0 ? 5 : -5
                case .xoay: y = s * 4; lat = so / 2 % 2 == 0 ? 1 : -1
                case .dung: y = s * 1.5
                case .bay: break
                }
            }
            if nv.dieu == .bay { y += 6 + sin(now * 3 + Double(i)) * 4 }
            o(c, giua - 22, 187, 44, 4, 0x000000, 0.2)
            var k = c
            k.translateBy(x: (giua + dx).rounded(), y: 0)
            k.scaleBy(x: lat, y: 1)
            k.draw(Image(uiImage: AnhMay.nhanVat(id, khung)).interpolation(.none), in: CGRect(x: -32, y: (109 - y).rounded(), width: 64, height: 80))
        }
        if phat {
            for j in 0..<3 {
                let q = (phach / 6 + Double(j) / 3).truncatingRemainder(dividingBy: 1)
                let x = 110 + Double(j) * 50 + sin(q * 12 + Double(j)) * 6
                let y = 112 - q * 90
                for (lx, ly, m) in [(1.0, 1.0, UInt32(0x4A2A26)), (0, 0, 0xFFFFFF)] {
                    o(c, x + lx + 4, y + ly, 2, 10, m, 1 - q)
                    o(c, x + lx + 4, y + ly, 5, 3, m, 1 - q)
                    o(c, x + lx, y + ly + 8, 6, 4, m, 1 - q)
                }
            }
        }
        if dangChao {
            let y = 96 - chaoLuc * 20
            for (a, b, w, h) in [(4.0, 0.0, 4.0, 4.0), (12, 0, 4, 4), (2, 2, 16, 6), (6, 8, 8, 3), (8, 11, 4, 2)] { o(c, 150 + a, y + b, w, h, 0xE4577B) }
        }
    }

    /// Thời tiết: mỗi hạt là hàm của thời gian nên không cần nhớ gì.
    private func thoiTiet(_ c: GraphicsContext, _ now: Double) {
        let troi = NoiMay.tatCa[may.noi].troi
        let so: Int
        switch troi {
        case .mua: so = 40
        case .tuyet: so = 45
        case .cat: so = 24
        case .chim: so = 4
        default: so = 16
        }
        for i in 0..<so {
            let d = Double(i)
            let r1 = abs(sin(d * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
            let r2 = abs(sin(d * 78.233 + 1) * 12543.123).truncatingRemainder(dividingBy: 1)
            let r3 = abs(sin(d * 39.425 + 2) * 9871.77).truncatingRemainder(dividingBy: 1)
            let v = 0.5 + r3
            let g = sin(now * 2 + r1 * 6)
            func troiQua(_ a: Double, _ toc: Double, _ dai: Double) -> Double {
                let q = (a * dai + now * toc).truncatingRemainder(dividingBy: dai)
                return q < 0 ? q + dai : q
            }
            switch troi {
            case .hoa:
                if dem, may.noi == 0 {
                    if g > -0.3 { o(c, r1 * 320 + g * 10, troiQua(r2, -8 * v, 210), 2, 2, 0xFFF08A) }
                } else {
                    o(c, troiQua(r1, -20 * v, 330) + g * 4, troiQua(r2, 24 * v, 210), g > 0 ? 4 : 2, 3, may.noi == 9 ? 0xFFD25E : 0xFFB3CF)
                }
            case .la:
                o(c, troiQua(r1, -30 * v, 330) + g * 6, troiQua(r2, 27 * v, 210), g > 0 ? 4 : 3, g > 0 ? 2 : 4, [0xE0503C, 0xF0862E, 0xFFD25E][i % 3])
            case .mua:
                o(c, troiQua(r1, -60, 330), troiQua(r2, 200 + 80 * v, 214) - 6, 1, 5, dem ? 0xB9B4FF : 0xFFFFFF, 0.7)
            case .tuyet:
                o(c, r1 * 320 + g * 8, troiQua(r2, 28 * v, 210), v > 1 ? 3 : 2, v > 1 ? 3 : 2, 0xFFFFFF)
            case .cat:
                o(c, troiQua(r1, 90 * v, 330) - 5, r2 * 204, 4, 1, 0xFFF3CF)
            case .den:
                let x = r1 * 320 + g * 4, y = troiQua(r2, -14 * v, 214) - 5
                o(c, x, y, 4, 5, 0xFFB13D)
                o(c, x + 1, y + 1, 2, 2, 0xFFF6C0)
            case .sao:
                if i < 2 {
                    let q = troiQua(r1, 180, 1400)
                    o(c, 320 - q, r2 * 60 + q * 0.2, 8, 1, 0xFFFFFF)
                } else if g > 0 {
                    o(c, r1 * 320, r2 * 100, 2, 2, 0xFFFFFF)
                }
            case .chim:
                guard !dem else { continue }
                let x = troiQua(r1, 28 * v, 340) - 10, y = 20 + r2 * 50
                let f: Double = sin(now * 6 + r3 * 6) > 0 ? 2 : -1
                o(c, x - 5, y - f, 4, 2, 0xFFFFFF)
                o(c, x + 2, y - f, 4, 2, 0xFFFFFF)
                o(c, x - 1, y, 3, 2, 0x556666)
            }
        }
    }
}

/// Cái máy nhạc bé xíu nằm trên thảm dã ngoại ở bờ ao.
struct MayNhacBe: View {
    var body: some View {
        Canvas { c, _ in
            func o(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ m: UInt32) {
                c.fill(Path(CGRect(x: x * 2, y: y * 2, width: w * 2, height: h * 2)), with: .color(Color(hex: m)))
            }
            o(1, 0, 14, 17, 0x4A2A26)
            o(0, 1, 16, 15, 0x4A2A26)
            o(1, 1, 14, 7, 0xF0705F)
            o(1, 9, 14, 7, 0xF0705F)
            o(3, 2, 10, 5, 0x221C2B)
            o(4, 3, 8, 3, 0x8FD3F0)
            o(4, 5, 8, 1, 0x7AC74F)
            o(5, 10, 6, 4, 0xFFFAEA)
            o(2, 11, 2, 2, 0x3A3140)
            o(12, 10, 2, 2, 0xE0A526)
            o(12, 13, 2, 2, 0x3F77C9)
        }
        .frame(width: 32, height: 34)
    }
}
