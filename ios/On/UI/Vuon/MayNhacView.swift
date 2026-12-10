import OnCore
import SwiftUI

/// Máy nhạc phủ kín màn hình: cả màn là một nơi trên thế giới, nhân vật nhảy ở giữa, nút nổi ở dưới.
/// Vuốt ngang để đi nơi khác; Thư viện, Nhân vật, Nơi mở thành ngăn kéo từ dưới lên.
struct MayNhacView: View {
    let model: AppModel
    /// Trang mở sẵn (CI chụp ảnh).
    var trangDau: TrangMay?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var may = MayNhac.shared
    @State private var trang: TrangMay?
    @State private var chao = Date.distantPast
    @State private var tim = ""

    private static let nau = Color(hex: 0x2B1B22)
    private static let kem = Color(hex: 0xFFFAEA)
    private static let muc = Color(hex: 0x3B2A22)
    private static let cham = Color(hex: 0x3D348B)

    private var vo: NhanVat { NhanVat.tatCa[may.nhom.first ?? 0] }
    private var dem: Bool { may.dem ?? VuonAnh.dem(scheme) }
    private var coNgan: Bool { trang != nil && trang != .loi }

    var body: some View {
        GeometryReader { g in
            let cao = g.size.height
            let full = cao + g.safeAreaInsets.top + g.safeAreaInsets.bottom
            let ngan = cao * 0.56
            let chan = SanKhau.chan(CGSize(width: g.size.width, height: full))
            let nang = coNgan ? max(0, ngan + g.safeAreaInsets.bottom + 14 - chan) : 0
            ZStack(alignment: .bottom) {
                SanKhau(may: may, dem: dem, chao: chao) { i in
                    chao = Date()
                    AmThanh.shared.keu(i)
                }
                .frame(width: g.size.width, height: full)
                .offset(y: g.safeAreaInsets.bottom - nang)
                .gesture(vuot)

                Color.black.opacity(trang == .loi ? 0.76 : 0)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack(spacing: 0) {
                    dau
                    if trang == .loi {
                        LoiChay(may: may)
                            .frame(maxHeight: .infinity)
                            .mask {
                                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16),
                                                       .init(color: .black, location: 0.84), .init(color: .clear, location: 1)],
                                               startPoint: .top, endPoint: .bottom)
                            }
                            .padding(.top, 8)
                    } else {
                        if !coNgan { LoiNoi(may: may).padding(.top, 14) }
                        Spacer(minLength: 0)
                    }
                    if !coNgan { dieuKhien.transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
                .frame(height: cao)   // ZStack cao bằng cả cảnh nên phải chốt, không thì thanh trên văng khỏi màn

                if let t = trang, t != .loi {
                    nganKeo(t)
                        .frame(height: ngan)
                        .transition(.move(edge: .bottom))
                }
            }
            .frame(width: g.size.width, height: cao, alignment: .bottom)
        }
        .background { Color.black.ignoresSafeArea() }
        .environment(\.dynamicTypeSize, .large)   // chữ pixel có cỡ cố định
        .navigationTitle("Máy nhạc")
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if let trangDau { trang = trangDau } }
        .task { await may.chay(mock: model.options.mock) }
    }

    private var vuot: some Gesture {
        DragGesture(minimumDistance: 30).onEnded { v in
            guard abs(v.translation.width) > 60, abs(v.translation.width) > abs(v.translation.height) else { return }
            di(v.translation.width < 0 ? 1 : -1)
        }
    }

    private func di(_ d: Int) {
        Haptics.select()
        may.den(may.noi + d)
    }

    private func moTrang(_ t: TrangMay?) {
        withAnimation(.spring(duration: 0.38, bounce: 0.12)) { trang = trang == t ? nil : t }
    }

    // MARK: Trên cùng

    private var dau: some View {
        HStack(spacing: 8) {
            nutVuong(.lui, "Quay lại") { dismiss() }
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                nutMuiTen(.trai, "Nơi trước") { di(-1) }
                Text(NoiMay.tatCa[may.noi].ten)
                    .font(Self.chu(20))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                nutMuiTen(.phai, "Nơi sau") { di(1) }
            }
            .background { KhungPixel(p: 3, bac: 2).fill(Self.nau.opacity(0.62)) }
            Spacer(minLength: 0)
            nutVuong(dem ? .troi : .trang, dem ? "Chuyển sang ban ngày" : "Chuyển sang ban đêm") { may.dem = !dem }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    private func nutVuong(_ h: HinhNut, _ doc: String, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); lam() } label: {
            NetNut(h, 2, .white)
                .frame(width: 44, height: 44)
                .background { KhungPixel(p: 3, bac: 2).fill(Self.nau.opacity(0.62)) }
        }
        .buttonStyle(NutMay())
        .accessibilityLabel(doc)
    }

    private func nutMuiTen(_ h: HinhNut, _ doc: String, _ lam: @escaping () -> Void) -> some View {
        Button(action: lam) { NetNut(h, 2, .white).frame(width: 40, height: 44).contentShape(Rectangle()) }
            .buttonStyle(NutMay())
            .accessibilityLabel(doc)
    }

    // MARK: Bảng điều khiển

    private var dieuKhien: some View {
        VStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(may.hienTai?.ten ?? "Chọn một bài nhé").font(Self.chu(28)).lineLimit(1).minimumScaleFactor(0.7)
                if let c = may.hienTai?.caSi, !c.isEmpty { Text(c).font(Self.chu(18, dam: false)).lineLimit(1).opacity(0.85) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            ThanhTua(may: may)
            HStack(spacing: 26) {
                nutMau(.truoc, "Bài trước", 58) { may.truoc() }
                nutMau(may.dangPhat ? .dung : .phat, may.dangPhat ? "Dừng" : "Phát", 74) { may.batTat() }
                nutMau(.sau, "Bài sau", 58) { may.sau() }
            }
            HStack(spacing: 8) {
                ForEach(TrangMay.allCases, id: \.self) { t in
                    Button { Haptics.select(); moTrang(t) } label: {
                        VStack(spacing: 3) {
                            NetNut(t.hinh, 2, trang == t ? Self.nau : .white).frame(height: 24)
                            Text(t.ten).font(Self.chu(16)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(trang == t ? Self.nau : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background { KhungPixel(p: 3, bac: 2).fill(trang == t ? Self.kem : Color.white.opacity(0.16)) }
                    }
                    .buttonStyle(NutMay())
                    .accessibilityAddTraits(trang == t ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 26)
        .padding(.bottom, 4)
        .background { NenBac().ignoresSafeArea(edges: .bottom) }
    }

    private func nutMau(_ h: HinhNut, _ doc: String, _ co: CGFloat, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); lam() } label: {
            NetNut(h, co > 60 ? 3 : 2, .white)
                .frame(width: co, height: co)
                .background {
                    KhungPixel(p: 4, bac: 3).fill(Color(hex: vo.vo))
                        .overlay(alignment: .top) { Color(hex: vo.sang).frame(height: 4).padding(.horizontal, 14).padding(.top, 4) }
                        .overlay(alignment: .bottom) { Color(hex: vo.toi).frame(height: 6).padding(.horizontal, 14).padding(.bottom, 4) }
                }
                .overlay { KhungPixel(p: 4, bac: 3).stroke(Self.nau, lineWidth: 4) }
        }
        .buttonStyle(NutMay())
        .accessibilityLabel(doc)
    }

    // MARK: Ngăn kéo

    private func nganKeo(_ t: TrangMay) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                if t == .thuVien, may.dangMo != nil {
                    Button { Haptics.tap(); dongDs() } label: { NetNut(.lui, 2, Self.muc).frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .buttonStyle(NutMay())
                        .accessibilityLabel("Về danh sách")
                }
                Text(tieuDe(t)).font(Self.chu(24)).foregroundStyle(Self.muc).lineLimit(1).padding(.leading, 8)
                Spacer(minLength: 0)
                Button { Haptics.tap(); moTrang(nil) } label: { NetNut(.dong, 2, Self.muc).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .buttonStyle(NutMay())
                    .accessibilityLabel("Đóng")
            }
            .padding(.horizontal, 6)
            .frame(height: 50)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 20).onEnded { if $0.translation.height > 40 { moTrang(nil) } })
            Group {
                switch t {
                case .nhanVat: luoiNhanVat
                case .noi: luoiNoi
                default: thuVien
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            nhoDuoi
        }
        .padding(5)
        .background { KhungPixel(p: 4, bac: 3).fill(Self.kem) }
        .overlay { KhungPixel(p: 4, bac: 3).stroke(Self.nau, lineWidth: 4).allowsHitTesting(false) }
        .environment(\.colorScheme, .light)
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
    }

    private func tieuDe(_ t: TrangMay) -> String {
        switch t {
        case .nhanVat: return "Mời tối đa 3 bạn"
        case .noi: return "Đi đâu nào?"
        default: return may.dangMo?.ten ?? "Thư viện"
        }
    }

    /// Dải nhạc nhỏ ở đáy ngăn kéo.
    private var nhoDuoi: some View {
        HStack(spacing: 6) {
            Text(may.hienTai?.ten ?? "Chưa có bài").font(Self.chu(18)).foregroundStyle(Self.muc).lineLimit(1).padding(.leading, 10)
            Spacer(minLength: 0)
            Button { Haptics.tap(); may.batTat() } label: { NetNut(may.dangPhat ? .dung : .phat, 2, Self.muc).frame(width: 44, height: 44).contentShape(Rectangle()) }
                .accessibilityLabel(may.dangPhat ? "Dừng" : "Phát")
            Button { Haptics.tap(); may.sau() } label: { NetNut(.sau, 2, Self.muc).frame(width: 44, height: 44).contentShape(Rectangle()) }
                .accessibilityLabel("Bài sau")
        }
        .buttonStyle(NutMay())
        .background(Color(hex: 0xF1E3C6))
    }

    private var baiLoc: [BaiNhac] {
        let t = tim.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? may.bai : may.bai.filter { $0.ten.localizedStandardContains(t) || $0.caSi.localizedStandardContains(t) }
    }

    private var thuVien: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if may.dangMo != nil {
                    if may.bai.count > 12 {
                        TextField("Tìm bài, ca sĩ", text: $tim)
                            .font(Self.chu(19))
                            .foregroundStyle(Self.muc)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(Color(hex: 0xF1E3C6))
                    }
                    ForEach(Array(baiLoc.enumerated()), id: \.offset) { i, b in
                        dong(i, b.ten, b.caSi, dangHat: b == may.hienTai) { phat(b) }
                    }
                    if baiLoc.isEmpty { ghi("Không thấy bài nào.") }
                } else {
                    ForEach(Array(may.danhSach.enumerated()), id: \.offset) { i, d in
                        dong(i, d.ten, d.phu, dangHat: false) { mo(d) }
                    }
                    if may.quyen != .duoc { hangQuyen }
                    else if may.danhSach.count < 2 { ghi("Thư viện nhạc đang trống. Thêm bài hoặc playlist trong app Nhạc rồi mở lại.") }
                }
            }
        }
    }

    @ViewBuilder
    private var hangQuyen: some View {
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
            .font(Self.chu(18))
            .foregroundStyle(Self.muc.opacity(0.7))
            .multilineTextAlignment(.center)
            .padding(16)
    }

    private func dong(_ i: Int, _ ten: String, _ phu: String, dangHat: Bool, _ lam: @escaping () -> Void) -> some View {
        let mau: [UInt32] = [0x7AC74F, 0x6A5ACD, 0xE4577B, 0xF0A030, 0x3F86DB]
        return Button { Haptics.tap(); lam() } label: {
            HStack(spacing: 12) {
                Rectangle().fill(Color(hex: mau[i % 5]))
                    .overlay(alignment: .top) { Self.nau.frame(height: 9) }
                    .border(Self.nau, width: 3)
                    .frame(width: 30, height: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(ten).font(Self.chu(21)).lineLimit(1)
                    if !phu.isEmpty { Text(phu).font(Self.chu(16, dam: false)).lineLimit(1).opacity(0.75) }
                }
                Spacer(minLength: 0)
                if dangHat { NetNut(.not, 2, .white) }
            }
            .foregroundStyle(dangHat ? Color.white : Self.muc)
            .padding(.horizontal, 12)
            .frame(minHeight: 54)
            .background(dangHat ? Self.cham : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var luoiNhanVat: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                ForEach(NhanVat.tatCa.indices, id: \.self) { i in
                    let thu = may.nhom.firstIndex(of: i)
                    Button { Haptics.select(); moi(i) } label: {
                        VStack(spacing: 0) {
                            Image(uiImage: AnhMay.nhanVat(i, thu == nil ? 0 : 2))
                                .interpolation(.none)
                                .resizable()
                                .frame(width: 64, height: 80)
                            Text(NhanVat.tatCa[i].ten).font(Self.chu(16)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(Self.muc)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background { KhungPixel(p: 3, bac: 2).fill(thu == nil ? Color(hex: 0xF1E3C6) : Color(hex: 0xFFCF7A)) }
                        .overlay { if thu != nil { KhungPixel(p: 3, bac: 2).stroke(Self.cham, lineWidth: 3) } }
                    }
                    .buttonStyle(NutMay())
                    .accessibilityLabel(NhanVat.tatCa[i].ten)
                    .accessibilityAddTraits(thu == nil ? [] : .isSelected)
                }
            }
            .padding(8)
        }
    }

    private var luoiNoi: some View {
        ScrollViewReader { cuon in
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 10) {
                    ForEach(NoiMay.tatCa.indices, id: \.self) { i in
                        Button { Haptics.select(); may.den(i) } label: {
                            VStack(spacing: 2) {
                                Color.clear
                                    .aspectRatio(0.72, contentMode: .fit)
                                    .overlay(alignment: .center) {
                                        Image(uiImage: AnhMay.noi(i, dem: dem)).interpolation(.none).resizable().scaledToFill()
                                    }
                                    .clipShape(KhungPixel(p: 3, bac: 2))
                                    .overlay { KhungPixel(p: 3, bac: 2).stroke(i == may.noi ? Self.cham : Self.nau, lineWidth: i == may.noi ? 5 : 2) }
                                Text(NoiMay.tatCa[i].ten).font(Self.chu(16)).foregroundStyle(Self.muc).lineLimit(1).minimumScaleFactor(0.6)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(NutMay())
                        .id(i)
                        .accessibilityLabel(NoiMay.tatCa[i].ten)
                        .accessibilityAddTraits(i == may.noi ? .isSelected : [])
                    }
                }
                .padding(8)
            }
            .onAppear { cuon.scrollTo(may.noi, anchor: .center) }
        }
    }

    // MARK: Việc

    private func mo(_ d: DsNhac) {
        tim = ""
        may.mo(d)
    }

    private func dongDs() {
        tim = ""
        may.dong()
    }

    private func phat(_ b: BaiNhac) {
        if !(b == may.hienTai && may.dangPhat) { may.phat(b) }
        if trang != nil { moTrang(nil) }
    }

    private func moi(_ i: Int) {
        chao = Date()
        AmThanh.shared.keu(i)
        may.moi(i)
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

    fileprivate var hinh: HinhNut {
        switch self {
        case .thuVien: return .not
        case .loi: return .loi
        case .nhanVat: return .nguoi
        case .noi: return .ghim
        }
    }
}

/// Hình trên nút, tự vẽ từng điểm.
private enum HinhNut: String {
    case phat = "##......|####....|######..|########|########|######..|####....|##......"
    case dung = "###..###|###..###|###..###|###..###|###..###|###..###|###..###|###..###"
    case sau = "##.....##|####...##|######.##|#########|#########|######.##|####...##|##.....##"
    case truoc = "##.....##|##...####|##.######|#########|#########|##.######|##...####|##.....##"
    case lui = "....##..|...##...|..##....|.##.....|.##.....|..##....|...##...|....##.."
    case trai = "...##|..##.|.##..|##...|.##..|..##.|...##"
    case phai = "##...|.##..|..##.|...##|..##.|.##..|##..."
    case dong = "##....##|###..###|.######.|..####..|..####..|.######.|###..###|##....##"
    case troi = "....#....|.#..#..#.|..#####..|..#####..|#########|..#####..|..#####..|.#..#..#.|....#...."
    case trang = "...####.|..##....|.##.....|.##.....|.##.....|.###...#|..######|...####."
    case not = "...######|...######|...#....#|...#....#|...#....#|.###..###|####.####|.##...##."
    case loi = "#########|#.......#|#.#####.#|#.......#|#.####..#|#.......#|#########|..##.....|..#......"
    case nguoi = "..####..|.######.|.#.##.#.|.######.|..####..|.######.|########|########"
    case ghim = "..####..|.######.|###..###|###..###|.######.|..####..|...##...|...##..."
}

private struct NetNut: View {
    let hang: [String]
    let p: CGFloat
    let mau: Color

    init(_ h: HinhNut, _ p: CGFloat, _ mau: Color) {
        hang = h.rawValue.split(separator: "|").map(String.init)
        self.p = p
        self.mau = mau
    }

    var body: some View {
        let hang = hang, p = p, mau = mau
        Canvas { c, _ in
            var q = Path()
            for (y, h) in hang.enumerated() {
                for (x, k) in h.enumerated() where k == "#" {
                    q.addRect(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p))
                }
            }
            c.fill(q, with: .color(mau))
        }
        .frame(width: CGFloat(hang.first?.count ?? 0) * p, height: CGFloat(hang.count) * p)
        .accessibilityHidden(true)
    }
}

/// Nền tối dần theo từng bậc, để chữ trắng đọc được trên mọi cảnh.
struct NenBac: View {
    var dam = 0.66

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { i in Color.black.opacity(Double(i + 1) * dam / 6.6).frame(height: 8) }
            Color.black.opacity(dam)
        }
        .allowsHitTesting(false)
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

/// Thanh thời gian: nhân vật đứng đầu chạy trên vạch; kéo để tua.
private struct ThanhTua: View {
    let may: MayNhac
    @State private var keo: Double?

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !may.dangPhat)) { tl in
            let dai = max(1, may.hienTai?.dai ?? 1)
            let t = keo.map { $0 * dai } ?? may.giay(tl.date)
            HStack(spacing: 10) {
                Text(Self.gio(t)).frame(width: 42, alignment: .leading)
                GeometryReader { g in
                    let x = g.size.width * min(1, max(0, t / dai))
                    ZStack(alignment: .leading) {
                        Color.white.opacity(0.3).frame(height: 8)
                        Color(hex: 0xFFCF5A).frame(width: x, height: 8)
                        Image(uiImage: AnhMay.nhanVat(may.nhom.first ?? 0, Int(t * 2) % 2))
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 32, height: 40)
                            .offset(x: x - 16, y: -13)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { keo = min(1, max(0, $0.location.x / max(1, g.size.width))) }
                        .onEnded { _ in
                            if let keo, may.hienTai != nil { may.tua(den: keo * dai) }
                            keo = nil
                        })
                }
                .frame(height: 34)
                Text(Self.gio(may.hienTai?.dai ?? 0)).frame(width: 42, alignment: .trailing)
            }
            .font(MayNhacView.chu(17))
            .monospacedDigit()
            .foregroundStyle(.white)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Thời gian")
            .accessibilityValue("\(Self.gio(t)) trên \(Self.gio(may.hienTai?.dai ?? 0))")
            .accessibilityAdjustableAction { may.tua(den: may.giay() + ($0 == .increment ? 10 : -10)) }
        }
    }

    private static func gio(_ t: Double) -> String { String(format: "%d:%02d", Int(t) / 60, Int(t) % 60) }
}

/// Câu đang hát nổi trên trời, câu sau mờ ở dưới.
private struct LoiNoi: View {
    let may: MayNhac

    var body: some View {
        if may.loi.indices.contains(may.cau) {
            VStack(spacing: 4) {
                cau(may.loi[may.cau].chu, CGFloat(KhoGiaoDien.shared.boCuc.mayNhac?.coLoi ?? 28))
                    .id(may.cau)
                    .transition(.opacity)
                if may.loi.indices.contains(may.cau + 1) { cau(may.loi[may.cau + 1].chu, 19).opacity(0.75) }
            }
            .padding(.horizontal, 24)
            .animation(.easeOut(duration: 0.25), value: may.cau)
            .allowsHitTesting(false)
        }
    }

    private func cau(_ s: String, _ co: CGFloat) -> some View {
        let den = Color(hex: 0x2B1B22)
        return Text(s.isEmpty ? "♪" : s)
            .font(MayNhacView.chu(co))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .shadow(color: den, radius: 0, x: 2, y: 2)
            .shadow(color: den, radius: 0, x: -1, y: -1)
            .shadow(color: den.opacity(0.6), radius: 4)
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
                LazyVStack(spacing: 14) {
                    ForEach(Array(may.loi.enumerated()), id: \.offset) { i, c in
                        let nay = i == may.cau
                        Text(c.chu.isEmpty ? "♪" : c.chu)
                            .font(MayNhacView.chu(nay ? 32 : 24, dam: nay || !chay))
                            .foregroundStyle(nay ? Color(hex: 0xFFD95A) : Color.white.opacity(chay ? 0.6 : 0.95))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture { if c.t >= 0 { may.tua(den: c.t) } }
                            .id(i)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 150)
            }
            .scrollIndicators(.hidden)
            .onAppear { cuon.scrollTo(max(0, may.cau), anchor: .center) }
            .onChange(of: may.cau) { withAnimation(.easeOut(duration: 0.25)) { cuon.scrollTo(max(0, may.cau), anchor: .center) } }
        }
    }

    private func ghi(_ s: String, _ nut: String?) -> some View {
        VStack(spacing: 10) {
            Text(s).font(MayNhacView.chu(22)).multilineTextAlignment(.center)
            if let nut {
                Button(nut) { Haptics.tap(); may.timLai() }
                    .font(MayNhacView.chu(20))
                    .foregroundStyle(Color(hex: 0xFFD95A))
                    .frame(minHeight: 44)
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Cảnh phủ kín màn: nơi chốn, thời tiết, nhân vật nhún theo nhịp. Toạ độ vẽ 220×478, đáy cảnh dính đáy màn.
private struct SanKhau: View {
    let may: MayNhac
    let dem: Bool
    let chao: Date
    let cham: (Int) -> Void

    private struct Canh: Equatable {
        let noi: Int
        let dem: Bool
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cu: Canh?
    @State private var doiLuc = Date.distantPast

    private static func tiLe(_ co: CGSize) -> CGFloat { max(co.width / 220, co.height / 478) }

    /// Khoảng cách từ chân nhân vật tới đáy màn.
    static func chan(_ co: CGSize) -> CGFloat { 156 * tiLe(co) }

    var body: some View {
        GeometryReader { g in
            let s = Self.tiLe(g.size)
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { tl in
                Canvas { c, co in
                    c.translateBy(x: (co.width - 220 * s) / 2, y: co.height - 478 * s)
                    c.scaleBy(x: s, y: s)
                    ve(&c, tl.date)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { p in
                let x = (p.x - (g.size.width - 220 * s) / 2) / s
                let y = (p.y - (g.size.height - 478 * s)) / s
                guard y > 220, y < 340 else { return }
                let n = may.nhom.count
                let i = Int(((x - (110 - CGFloat(n) * 33)) / 66).rounded(.down))
                Haptics.tap()
                cham(may.nhom[min(n - 1, max(0, i))])
            }
        }
        .onChange(of: Canh(noi: may.noi, dem: dem)) { truoc, _ in
            guard !reduceMotion else { return }
            cu = truoc
            doiLuc = Date()
        }
        .accessibilityElement()
        .accessibilityLabel("Sân khấu: " + may.nhom.map { NhanVat.tatCa[$0].ten }.joined(separator: ", ") + " ở " + NoiMay.tatCa[may.noi].ten)
    }

    private func o(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ m: UInt32, _ mo: Double = 1) {
        c.fill(Path(CGRect(x: x.rounded(), y: y.rounded(), width: w, height: h)), with: .color(Color(hex: m, opacity: mo)))
    }

    private func nen(_ c: GraphicsContext, _ k: Canh) {
        c.draw(Image(uiImage: AnhMay.noi(k.noi, dem: k.dem)).interpolation(.none), in: CGRect(x: 0, y: 0, width: 220, height: 478))
    }

    private func ve(_ c: inout GraphicsContext, _ luc: Date) {
        let now = luc.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
        let bo = KhoGiaoDien.shared.boCuc.mayNhac
        let phat = may.dangPhat
        let phach = may.giay(luc) * may.bpm / 60
        let so = Int(phach)
        let p = phach - Double(so)

        // đổi nơi: cảnh mới hiện dần từng ô vuông
        let moi = Canh(noi: may.noi, dem: dem)
        let q = luc.timeIntervalSince(doiLuc) / 0.6
        if let cu, q < 1 {
            nen(c, cu)
            var o = Path()
            for i in 0..<264 {
                let r = abs(sin(Double(i) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
                if r < q { o.addRect(CGRect(x: Double(i % 11) * 20, y: Double(i / 11) * 20, width: 20, height: 20)) }
            }
            var k = c
            k.clip(to: o)
            nen(k, moi)
        } else {
            nen(c, moi)
        }

        // đèn sân khấu quét theo nhịp
        if phat, dem {
            for (j, m) in [UInt32(0xFF7AB8), 0x7AD8FF, 0xFFE27A].enumerated() {
                let goc = sin(phach * 0.35 + Double(j) * 2.1) * 80
                var v = Path()
                let x = 40 + Double(j) * 70
                v.addLines([CGPoint(x: x - 3, y: 0), CGPoint(x: x + 3, y: 0), CGPoint(x: x + goc + 34, y: 330), CGPoint(x: x + goc - 34, y: 330)])
                v.closeSubpath()
                c.fill(v, with: .color(Color(hex: m, opacity: (bo?.den ?? 0.05) * (2 - p))))
            }
        }
        thoiTiet(c, now)

        let chaoLuc = luc.timeIntervalSince(chao)
        let dangChao = chaoLuc >= 0 && chaoLuc < 0.9
        let n = may.nhom.count
        let co: Double = (n == 1 ? 1.5 : n == 2 ? 1.2 : 1.05) * max(0.4, min(2, bo?.coNhanVat ?? 1))
        for (i, id) in may.nhom.enumerated() {
            let nv = NhanVat.tatCa[id]
            let giua = 110 + (Double(i) - Double(n - 1) / 2) * 68
            let khung = dangChao ? 3 : !phat ? 4 : so % 2 == 0 ? 1 : 2
            var y = 0.0, dx = 0.0, lat = 1.0
            if phat {
                let s = sin(p * .pi)
                switch nv.dieu {
                case .nhun: y = s * 6
                case .nhay: y = s * 18
                case .lac: dx = so % 2 == 0 ? 5 : -5
                case .xoay: y = s * 5; lat = so / 2 % 2 == 0 ? 1 : -1
                case .dung: y = s * 2
                case .bay: break
                }
            }
            if nv.dieu == .bay { y += 7 + sin(now * 3 + Double(i)) * 5 }
            o(c, giua - 22 * co, 319, 44 * co, 5, 0x000000, 0.28)
            var k = c
            k.translateBy(x: (giua + dx).rounded(), y: 322 - y.rounded())
            k.scaleBy(x: lat * co, y: co)
            k.draw(Image(uiImage: AnhMay.nhanVat(id, khung)).interpolation(.none), in: CGRect(x: -32, y: -79, width: 64, height: 80))
        }

        // hàng hoa trước sân khấu nhún theo nhịp
        let mau: [UInt32] = [0xF58FB0, 0xFFD25E, 0xB58CF0, 0xFF8F6B]
        for i in 0..<(bo?.hoa == false ? 0 : 20) {
            let ngau = abs(sin(Double(i * 13 + so * 7)))
            let v: Double = phat ? (ngau * 20 * (1 - p)).rounded() : Double(i * 7 % 4)
            let x = Double(2 + i * 11)
            o(c, x + 3, 334 - v, 2, v + 8, 0x3F8F45)
            o(c, x + 1, 329 - v, 6, 6, mau[i % 4])
            o(c, x + 3, 331 - v, 2, 2, 0xFFF6C9)
        }

        if phat {
            for j in 0..<4 {
                let q = (phach / 6 + Double(j) / 4).truncatingRemainder(dividingBy: 1)
                let x = 34 + Double(j) * 46 + sin(q * 12 + Double(j)) * 7
                let y = 236 - q * 130
                for (lx, ly, m) in [(1.0, 1.0, UInt32(0x4A2A26)), (0, 0, 0xFFFFFF)] {
                    o(c, x + lx + 4, y + ly, 2, 10, m, 1 - q)
                    o(c, x + lx + 4, y + ly, 5, 3, m, 1 - q)
                    o(c, x + lx, y + ly + 8, 6, 4, m, 1 - q)
                }
            }
        }
        if dangChao {
            let y = 222 - chaoLuc * 20
            for (a, b, w, h) in [(4.0, 0.0, 4.0, 4.0), (12, 0, 4, 4), (2, 2, 16, 6), (6, 8, 8, 3), (8, 11, 4, 2)] { o(c, 100 + a, y + b, w, h, 0xE4577B) }
        }
    }

    /// Thời tiết: mỗi hạt là hàm của thời gian nên không cần nhớ gì.
    private func thoiTiet(_ c: GraphicsContext, _ now: Double) {
        let troi = NoiMay.tatCa[may.noi].troi
        let so: Int
        switch troi {
        case .mua: so = 60
        case .tuyet: so = 60
        case .cat: so = 28
        case .chim: so = 5
        default: so = 24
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
                    if g > -0.3 { o(c, r1 * 220 + g * 10, 120 + troiQua(r2, -8 * v, 220), 2, 2, 0xFFF08A) }
                } else {
                    o(c, troiQua(r1, -18 * v, 230) + g * 4, troiQua(r2, 34 * v, 350), g > 0 ? 4 : 2, 3, may.noi == 9 ? 0xFFD25E : 0xFFC2D8)
                }
            case .la:
                o(c, troiQua(r1, -26 * v, 230) + g * 6, troiQua(r2, 36 * v, 350), g > 0 ? 4 : 3, g > 0 ? 2 : 4, [0xE0503C, 0xF0862E, 0xFFD25E][i % 3])
            case .mua:
                o(c, troiQua(r1, -50, 230), troiQua(r2, 300 + 100 * v, 360) - 6, 1, 7, dem ? 0xB9B4FF : 0xFFFFFF, 0.55)
            case .tuyet:
                o(c, r1 * 220 + g * 8, troiQua(r2, 34 * v, 350), v > 1 ? 3 : 2, v > 1 ? 3 : 2, 0xFFFFFF)
            case .cat:
                o(c, troiQua(r1, 80 * v, 230) - 5, 150 + r2 * 200, 4, 1, 0xFFF3CF)
            case .den:
                let x = r1 * 220 + g * 4, y = troiQua(r2, -16 * v, 320) - 5
                o(c, x, y, 5, 6, 0xFFB13D)
                o(c, x + 1, y + 1, 3, 3, 0xFFF6C0)
            case .sao:
                if i < 2 {
                    let q = troiQua(r1, 150, 1000)
                    o(c, 220 - q, r2 * 70 + q * 0.25, 8, 1, 0xFFFFFF)
                } else if g > 0 {
                    o(c, r1 * 220, r2 * 230, 2, 2, 0xFFFFFF)
                }
            case .chim:
                guard !dem else { continue }
                let x = troiQua(r1, 24 * v, 240) - 10, y = 80 + r2 * 90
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
