import OnCore
import SwiftUI

/// Màn chính "Bàn học": chọn môn ở trên, thẻ môn (đếm ngược, tiến độ), "Hôm nay nên ôn", bốn lối vào
/// (Kiến thức · Luyện dạng · Đề · Ma trận), Ngoại ngữ. Môn chưa có dữ liệu: màn chờ upload đề/vở.
/// Nút "Hỏi bot" nổi bằng Liquid Glass ở góc dưới.
struct HomeView: View {
    @Bindable var model: AppModel
    @Namespace private var monNS
    @Environment(\.colorScheme) private var scheme
    @State private var huong: Edge = .trailing
    @State private var cao: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var mon: MonHoc { model.mon }
    private var sac: SacMon { SacMon(model.mon) }

    var body: some View {
        let vuon = ThemeState.shared.laVuon
        ScrollView {
            if vuon {
                VStack(spacing: 0) {
                    VStack(spacing: 0) {
                        header.padding(.horizontal, Space.l).zIndex(1)
                        // trời cao thêm cho cảnh làng vừa kín một màn hình
                        Color.clear.frame(height: max(0, min(250, cao - 680)))
                        VuonLang(model: model) { chon($0) }
                    }
                    .background(VuonAnh.troi(scheme))
                    BoAo { model.open(.mayNhac) }
                    VStack(alignment: .leading, spacing: Space.xl) {
                        VuonHop(model: model)
                        capNhat
                        noiDung
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.top, -40)   // hộp thoại nằm đè lên bãi cỏ tan dần của bờ ao
                    .padding(.bottom, Space.xl)
                    ChanVuon()
                }
                .background { GachCo() }
            } else {
                VStack(alignment: .leading, spacing: Space.xl) {
                    header
                    capNhat
                    PetSan(model: model)
                    MonSwitcher(model: model, ns: monNS) { chon($0) }
                    noiDung
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, 96)
            }
        }
        .scrollIndicators(.hidden)
        .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.bottom } action: { cao = $0 }
        .background {
            VStack(spacing: 0) {
                if vuon { VuonAnh.troi(scheme) }
                Palette.paper
            }
            .ignoresSafeArea()
        }
        .overlay { if vuon { HatBay().ignoresSafeArea() } }
        .overlay(alignment: .bottomTrailing) { askButton }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await model.refreshHealth()
            await model.refreshBundle()
        }
        .animation(Motion.swap, value: mon)
    }

    @ViewBuilder
    private var capNhat: some View {
        if let ban = CapNhatCard.banMoi(model.health) { CapNhatCard(ban: ban) }
    }

    @ViewBuilder
    private var noiDung: some View {
        hero
        Group {
            switch model.trangThai(mon) {
            case .coDuLieu:
                if let goi = model.goi {
                    HStack(spacing: Space.s) {
                        Button { Haptics.tap(); model.open(.taoDe) } label: {
                            Label { Text("In đề mới") } icon: { Ico(.taoDe) }.labelStyle(.titleAndIcon)
                        }
                        Button { Haptics.tap(); model.open(.de) } label: {
                            Label { Text("Nhập kết quả") } icon: { Ico(.pencil) }.labelStyle(.titleAndIcon)
                        }
                    }
                    .buttonStyle(QuietButtonStyle(compact: true))
                    HomNayCard(model: model, goi: goi)
                    BoTemCard(model: model, goi: goi)
                    LoiVaoGrid(model: model, goi: goi)
                }
            case .trong, .loi:
                MonChoDuLieuView(model: model, mon: mon, embedded: true)
            case .chuaTai, .dangTai:
                HomeSkeleton()
            }
        }
        .id(mon)
        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.push(from: huong).combined(with: .opacity))
        NgoaiNguCard { model.open(.ngoaiNgu) }
    }

    private func chon(_ m: MonHoc) {
        guard m != mon else { return }
        let a = MonHoc.allCases.firstIndex(of: mon) ?? 0
        let b = MonHoc.allCases.firstIndex(of: m) ?? 0
        huong = b > a ? .trailing : .leading
        model.chonMon(m)
    }

    private func buoc(_ d: Int) {
        let all = MonHoc.allCases
        guard let i = all.firstIndex(of: mon) else { return }
        let j = i + d
        guard all.indices.contains(j) else { Haptics.fail(); return }
        chon(all[j])
    }

    // MARK: Thanh trên

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Button {
                    Haptics.tap()
                    withAnimation(Motion.smooth) { model.drawerOpen.toggle() }
                } label: {
                    Ico(.menu, size: 23.8, weight: .regular)
                        .frame(width: Size.tap, height: Size.tap)
                }
                .buttonStyle(PressScaleStyle(scale: 0.92))
                .accessibilityLabel("Mở menu")
                .padding(.leading, -Space.s)
                Spacer()
                if model.streak > 0 {
                    Label { Text("\(model.streak)") } icon: { Ico(.flame) }
                        .labelStyle(.titleAndIcon)
                        .font(TypeScale.calloutStrong.monospacedDigit())
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, Space.m)
                        .frame(minHeight: 32)
                        .background {
                            if ThemeState.shared.laVuon { NenPixel() } else { Capsule().fill(Palette.accentWash) }
                        }
                        .accessibilityLabel("Chuỗi \(model.streak) ngày học liên tiếp")
                }
                statusDot
            }
            .foregroundStyle(ThemeState.shared.laVuon ? VuonAnh.chuTroi(scheme) : Palette.ink)
        }
        .padding(.top, Space.xs)
    }

    private var statusDot: some View {
        let (color, text): (Color, String) = {
            switch model.connection {
            case .online: return (Palette.dung, "Máy chủ sẵn sàng")
            case .offline: return (Palette.sai, "Không kết nối được máy chủ")
            case .unknown: return (Ink.faint, "Đang kết nối")
            }
        }()
        return Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .frame(width: 28, height: Size.tap)
            .accessibilityElement()
            .accessibilityLabel(text)
    }

    // MARK: Thẻ môn

    private var hero: some View {
        MonHeroCard(model: model, mon: mon)
            .contentShape(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { v in
                        guard abs(v.translation.width) > 70, abs(v.translation.width) > abs(v.translation.height) * 1.5 else { return }
                        buoc(v.translation.width < 0 ? 1 : -1)
                    }
            )
            .accessibilityAction(named: "Môn sau") { buoc(1) }
            .accessibilityAction(named: "Môn trước") { buoc(-1) }
    }

    // MARK: Hỏi bot

    private var askButton: some View {
        Button {
            Haptics.tap()
            model.open(.chat)
        } label: {
            Label { Text("Hỏi bot") } icon: { Ico(.chat) }
                .labelStyle(.titleAndIcon)
                .font(TypeScale.headline)
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, Space.xl)
                .frame(minHeight: Size.button)
        }
        .buttonStyle(.plain)
        .kinh(.regular.tint(Palette.accent.opacity(0.18)).interactive(), in: .capsule)
        .padding(.trailing, Space.l)
        .padding(.bottom, Space.s)
        .accessibilityHint("Mở trò chuyện với bot ôn thi")
    }
}

// MARK: - Thanh chọn môn

/// Bốn môn trên một rãnh: viên chọn trượt giữa các môn (matchedGeometry), màu theo môn.
struct MonSwitcher: View {
    let model: AppModel
    let ns: Namespace.ID
    let chon: (MonHoc) -> Void

    var body: some View {
        // Liquid Glass: mỗi môn một viên kính, viên đang chọn tô màu môn; đổi môn thì kính "chảy" sang (glassEffectID).
        GlassEffectContainer(spacing: Space.xs) {
            HStack(spacing: Space.xs) {
                ForEach(MonHoc.allCases) { m in
                    let on = m == model.mon
                    let trong = model.trangThai(m) == .trong
                    Button {
                        chon(m)
                    } label: {
                        HStack(spacing: 5) {
                            Ico(sf: SacMon(m).symbol, size: 15, weight: .semibold)
                            Text(m.tenNgan)
                                .font(TypeScale.calloutStrong)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(on ? Palette.onAccent : (trong ? Ink.tertiary : Palette.ink))
                        .frame(maxWidth: .infinity, minHeight: Size.tap)
                        .overlay(alignment: .topTrailing) {
                            if trong && !on {
                                Circle().strokeBorder(Ink.tertiary, lineWidth: 1).frame(width: 6, height: 6).padding(6)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .kinh(on ? .regular.tint(SacMon(m).mau).interactive() : .regular.interactive(), in: .capsule)
                    .glassEffectID(m.rawValue, in: ns)
                    .accessibilityLabel("Môn \(m.ten)\(trong ? ", chưa có dữ liệu" : "")")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

// MARK: - Thẻ môn

/// Thẻ môn: tờ lịch bloc đếm ngược (dải đỏ như bút cô chấm) bên trái, tiến độ môn bên phải. Vuốt ngang để đổi môn.
struct MonHeroCard: View {
    let model: AppModel
    let mon: MonHoc

    private var sac: SacMon { SacMon(mon) }

    var body: some View {
        let goi = model.goi
        let co = model.trangThai(mon) == .coDuLieu && goi != nil
        let all = goi.map { g in g.chuongSapXep.flatMap { g.taxonomy[$0]?.dang.map(\.ma) ?? [] } } ?? []
        let vang = goi.map { g in all.filter { g.laVang($0) } } ?? []
        let td = model.tienDo

        HStack(alignment: .top, spacing: Space.l) {
            LichBloc(ngay: model.ngayConLai, ky: model.kyThi)
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: Space.s) {
                    MonBadge(sac: sac, size: 24)
                    Text(mon.ten).font(TypeScale.headline).foregroundStyle(Palette.ink)
                }
                if co {
                    TienDoDong(nhan: "Dạng đã thạo", so: td.soThanhThao(all), tong: all.count, mau: Palette.accent)
                    TienDoDong(nhan: "Dạng vàng 80/20", so: td.soThanhThao(vang), tong: vang.count, mau: Palette.vang)
                    Text("\(goi?.cauThat.count ?? 0) câu đề thật để luyện")
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                } else {
                    Label { Text(model.trangThai(mon) == .loi ? "Chưa tải được dữ liệu" : "Chưa có đề, vở \(mon.tenNgan)") } icon: { Ico(sf: model.trangThai(mon) == .loi ? "wifi.slash" : "tray.and.arrow.down") }
                        .font(TypeScale.callout)
                        .foregroundStyle(Ink.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Space.l)
        .surface(radius: Radius.l)
        .accessibilityElement(children: .combine)
    }
}

/// Tờ lịch bloc: dải đỏ ghi ngày thi, số ngày còn lại to ở giữa, hai lỗ gáy, một tờ lót bên dưới.
struct LichBloc: View {
    let ngay: Int?
    let ky: Date?
    @ScaledMetric(relativeTo: .largeTitle) private var so: CGFloat = 50
    @ScaledMetric(relativeTo: .largeTitle) private var rong: CGFloat = 96

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
        VStack(spacing: 0) {
            Text(ky.map { "Thi " + $0.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(Locale(identifier: "vi_VN"))) } ?? "Ngày thi")
                .font(TypeScale.caption.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.top, 15)
                .padding(.bottom, 5)
                .background(Palette.sai)
                .overlay(alignment: .top) {
                    HStack(spacing: rong * 0.36) { lo; lo }.padding(.top, 3)
                }
            Text(ngay.map { "\(max(0, $0))" } ?? "–")
                .font(ThemeState.shared.laVuon ? .custom("Handjet-Bold", size: so * 1.2) : .on(size: so, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(Palette.ink)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.top, Space.s)
            Text(ngay == 0 ? "hôm nay thi" : "ngày nữa")
                .font(TypeScale.caption)
                .foregroundStyle(Ink.secondary)
                .padding(.bottom, Space.m)
        }
        .frame(width: rong)
        .background(Palette.card)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Palette.rule, lineWidth: Stroke.hairline))
        .background(alignment: .bottom) {
            shape.fill(Palette.card)
                .overlay(shape.strokeBorder(Palette.rule, lineWidth: Stroke.hairline))
                .padding(.horizontal, 5)
                .offset(y: 4)
        }
        .padding(.bottom, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ngay.map { "Còn \($0) ngày nữa thi" } ?? "Chưa có ngày thi")
    }

    private var lo: some View {
        Capsule().fill(Palette.paper).frame(width: 6, height: 9)
    }
}

/// Một dòng tiến độ: nhãn, số x/y, thanh mảnh.
private struct TienDoDong: View {
    let nhan: String
    let so: Int
    let tong: Int
    let mau: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(nhan).font(TypeScale.caption).foregroundStyle(Ink.secondary)
                Spacer(minLength: Space.s)
                Text("\(so)/\(tong)")
                    .font(TypeScale.number)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Ink.faint)
                    Capsule().fill(mau)
                        .frame(width: tong > 0 && so > 0 ? max(6, g.size.width * CGFloat(so) / CGFloat(tong)) : 0)
                }
            }
            .frame(height: 6)
        }
        .animation(Motion.smooth, value: so)
    }
}

// MARK: - Hôm nay nên ôn

/// Ba dạng nên ôn trước, xếp bằng `DangYeu.chon` (80/20 × phạm vi thi × độ yếu × tần suất đề thật).
struct HomNayCard: View {
    let model: AppModel
    let goi: GoiDuLieu

    var body: some View {
        let ds = DangYeu.chon(goi: goi, tienDo: model.tienDo, gioiHan: 3)
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Hôm nay nên ôn").font(TypeScale.section).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
            }
            if ds.isEmpty {
                Button {
                    Haptics.tap()
                    model.open(.taoDe)
                } label: {
                    HStack(spacing: Space.m) {
                        Ico(.seal, size: 27.5).foregroundStyle(Palette.dung)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Đã thạo mọi dạng trong phạm vi thi").font(TypeScale.headline).foregroundStyle(Palette.ink)
                            Text("Làm một đề tổng để giữ phong độ").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                        }
                        Spacer(minLength: 0)
                        Ico(.chevronRight, size: 16.2, weight: .semibold).foregroundStyle(Ink.tertiary)
                    }
                    .padding(Space.l)
                    .surface()
                }
                .buttonStyle(PressScaleStyle(scale: 0.985))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(ds.enumerated()), id: \.element.ma) { i, u in
                        if i > 0 { Rectangle().fill(Palette.rule).frame(height: Stroke.hairline).padding(.leading, 56) }
                        HomNayRow(model: model, goi: goi, ma: u.ma, thuTu: i + 1)
                    }
                }
                .surface()
            }
        }
    }
}

private struct HomNayRow: View {
    let model: AppModel
    let goi: GoiDuLieu
    let ma: String
    let thuTu: Int

    var body: some View {
        Button {
            Haptics.tap()
            model.open(.dang(ma))
        } label: {
            HStack(alignment: .top, spacing: Space.m) {
                Text("\(thuTu)")
                    .font(.on(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: Space.s) {
                        Text(ma).font(TypeScale.mono).foregroundStyle(Palette.accent)
                        if goi.laVang(ma) { VangStar(size: 10) }
                    }
                    Text(goi.tenDang(ma) ?? ma)
                        .font(TypeScale.body.weight(.medium))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    Text(lyDo)
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Ico(.chevronRight, size: 16.2, weight: .semibold)
                    .foregroundStyle(Ink.tertiary)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m + 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
        .accessibilityElement(children: .combine)
    }

    /// Vì sao dạng này đứng đầu: nói bằng lời, không bằng điểm số.
    private var lyDo: String {
        // Sao vàng đã nói "dạng 80/20" nên không nhắc lại; tối đa hai ý cho dễ đọc.
        var p: [String] = []
        if goi.phamViDang(ma) == "trong_tam" { p.append("Trọng tâm thi") }
        let n = goi.soLanRaDeThat(ma)
        if n > 0 { p.append("ra \(n) lần trong đề thật") }
        let st = model.tienDo.thongKe(ma)
        p.append(st.lan == 0 ? "chưa luyện" : "\(Int((st.tiLeDung * 100).rounded()))% đúng gần đây")
        if p.count > 2 { p.removeFirst() }
        let s = p.joined(separator: ", ")
        return s.prefix(1).uppercased() + s.dropFirst()
    }
}

// MARK: - Lối vào

/// Các lối vào của môn: một danh sách gọn (kiểu Cài đặt iOS), không phải lưới thẻ giống nhau.
struct LoiVaoGrid: View {
    let model: AppModel
    let goi: GoiDuLieu

    var body: some View {
        let all = goi.chuongSapXep.flatMap { goi.taxonomy[$0]?.dang.map(\.ma) ?? [] }
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Học \(model.mon.tenNgan)").font(TypeScale.section).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                LoiVaoRow(symbol: "book.closed", title: "Kiến thức",
                          detail: "\(goi.taxonomy.count) chương, \(goi.soDang) dạng") { model.open(.mucLuc) }
                vach
                LoiVaoRow(symbol: "scope", title: "Luyện từng dạng",
                          detail: "Đã thạo \(model.tienDo.soThanhThao(all))/\(all.count) dạng") { model.open(.luyen) }
                vach
                LoiVaoRow(symbol: "doc.text", title: "Làm đề",
                          detail: goi.de.isEmpty ? "Chưa có đề, vào để tạo đề chuẩn" : "\(goi.de.count) đề có sẵn") { model.open(.de) }
                vach
                LoiVaoRow(symbol: "square.grid.3x3", title: "Ma trận đề thật",
                          detail: "\(goi.cauThat.count) câu, xếp theo dạng") { model.open(.matran) }
                vach
                LoiVaoRow(symbol: "camera.viewfinder", title: "Nạp đề hoặc vở mới",
                          detail: "Chụp ảnh, bot chép lại và gắn dạng") { model.open(.nap) }
            }
            .surface()
        }
    }

    private var vach: some View {
        Rectangle().fill(Palette.rule).frame(height: Stroke.hairline).padding(.leading, 56)
    }
}

struct LoiVaoRow: View {
    let symbol: String
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: Space.m) {
                Ico(sf: symbol, size: 22.5, weight: .medium)
                    .foregroundStyle(Palette.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(TypeScale.body.weight(.semibold)).foregroundStyle(Palette.ink)
                    Text(detail)
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Ico(.chevronRight, size: 16.2, weight: .semibold).foregroundStyle(Ink.tertiary)
            }
            .padding(.horizontal, Space.l)
            .frame(minHeight: 62)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ngoại ngữ

struct NgoaiNguCard: View {
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: Space.m) {
                MonBadge(sac: .ngoaiNgu, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Ngoại ngữ").font(TypeScale.body.weight(.semibold)).foregroundStyle(Palette.ink)
                    Text("Nhật, Đức, phát âm tiếng Anh. Ngoài chương trình thi.")
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Ico(.chevronRight, size: 16.2, weight: .semibold).foregroundStyle(Ink.tertiary)
            }
            .padding(.horizontal, Space.l)
            .frame(minHeight: 66)
            .surface()
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Đang tải

/// Khung xương lúc chưa có gói: giữ bố cục, không nhảy.
struct HomeSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Hôm nay nên ôn").font(TypeScale.section)
            VStack(alignment: .leading, spacing: Space.m) {
                ForEach(0..<3, id: \.self) { _ in
                    Text("C0.0 Tên dạng đang tải về máy").font(TypeScale.body)
                }
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface()
        }
        .redacted(reason: .placeholder)
        .accessibilityLabel("Đang tải dữ liệu môn")
    }
}
