import OnCore
import SwiftUI

/// Màn chính "Bàn học": chọn môn ở trên, thẻ môn (đếm ngược, tiến độ), "Hôm nay nên ôn", bốn lối vào
/// (Kiến thức · Luyện dạng · Đề · Ma trận), Ngoại ngữ. Môn chưa có dữ liệu: màn chờ upload đề/vở.
/// Nút "Hỏi bot" nổi bằng Liquid Glass ở góc dưới.
struct HomeView: View {
    @Bindable var model: AppModel
    @Namespace private var monNS
    @State private var huong: Edge = .trailing
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var mon: MonHoc { model.mon }
    private var sac: SacMon { SacMon(model.mon) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                header
                MonSwitcher(model: model, ns: monNS) { chon($0) }
                hero
                Group {
                    switch model.trangThai(mon) {
                    case .coDuLieu:
                        if let goi = model.goi {
                            HomNayCard(model: model, goi: goi)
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
            .padding(.horizontal, Space.l)
            .padding(.bottom, 96)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) { backdrop }
        .background(Palette.paper.ignoresSafeArea())
        .overlay(alignment: .bottomTrailing) { askButton }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await model.refreshHealth()
            await model.refreshBundle()
        }
        .animation(Motion.swap, value: mon)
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

    /// Quầng màu môn mờ phía trên: cả màn "nhuộm" theo môn mà không lấn chữ.
    private var backdrop: some View {
        RadialGradient(colors: [Palette.accent.opacity(0.20), Palette.accent.opacity(0)],
                       center: .topLeading, startRadius: 10, endRadius: 420)
            .frame(height: 420)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Thanh trên

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Button {
                    Haptics.tap()
                    withAnimation(Motion.smooth) { model.drawerOpen.toggle() }
                } label: {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 19, weight: .regular))
                        .frame(width: Size.tap, height: Size.tap)
                }
                .buttonStyle(PressScaleStyle(scale: 0.92))
                .accessibilityLabel("Mở menu")
                .padding(.leading, -Space.s)
                Spacer()
                if model.streak > 0 {
                    Label("\(model.streak)", systemImage: "flame.fill")
                        .labelStyle(.titleAndIcon)
                        .font(TypeScale.calloutStrong.monospacedDigit())
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, Space.m)
                        .frame(minHeight: 32)
                        .background(Palette.accentWash, in: Capsule())
                        .accessibilityLabel("Chuỗi \(model.streak) ngày học liên tiếp")
                }
                statusDot
            }
            .foregroundStyle(Palette.ink)
            Text(BuoiTrongNgay(date: Date()).loiChao)
                .font(TypeScale.eyebrow)
                .textCase(.uppercase)
                .tracking(1)
                .foregroundStyle(Ink.tertiary)
            Text("Hôm nay ôn gì?")
                .font(TypeScale.greeting)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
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
            Label("Hỏi bot", systemImage: "bubble.left.and.text.bubble.right.fill")
                .labelStyle(.titleAndIcon)
                .font(TypeScale.headline)
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, Space.xl)
                .frame(minHeight: Size.button)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(Palette.accent.opacity(0.18)).interactive(), in: .capsule)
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
        HStack(spacing: Space.xxs) {
            ForEach(MonHoc.allCases) { m in
                let on = m == model.mon
                let trong = model.trangThai(m) == .trong
                Button {
                    chon(m)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: SacMon(m).symbol)
                            .font(.system(size: 12, weight: .semibold))
                        Text(m.tenNgan)
                            .font(TypeScale.calloutStrong)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? Color.white : (trong ? Ink.tertiary : Palette.ink))
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background {
                        if on {
                            Capsule()
                                .fill(SacMon(m).gradient)
                                .shadow(color: SacMon(m).mau.opacity(0.35), radius: 8, x: 0, y: 3)
                                .matchedGeometryEffect(id: "monPill", in: ns)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if trong && !on {
                            Circle().strokeBorder(Ink.tertiary, lineWidth: 1).frame(width: 6, height: 6).padding(7)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressScaleStyle(scale: 0.95))
                .accessibilityLabel("Môn \(m.ten)\(trong ? ", chưa có dữ liệu" : "")")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(Space.xs)
        .background(Palette.paperDeep, in: Capsule())
        .overlay(Capsule().stroke(Palette.rule.opacity(0.6), lineWidth: Stroke.hairline))
    }
}

// MARK: - Thẻ môn (hero)

struct MonHeroCard: View {
    let model: AppModel
    let mon: MonHoc

    @ScaledMetric(relativeTo: .largeTitle) private var soCo: CGFloat = 64

    private var sac: SacMon { SacMon(mon) }

    var body: some View {
        let goi = model.goi
        let co = model.trangThai(mon) == .coDuLieu && goi != nil
        let all = goi.map { g in g.chuongSapXep.flatMap { g.taxonomy[$0]?.dang.map(\.ma) ?? [] } } ?? []
        let vang = goi.map { g in all.filter { g.laVang($0) } } ?? []
        let td = model.tienDo
        let tb = td.trungBinh(all)

        VStack(alignment: .leading, spacing: Space.l) {
            HStack(spacing: Space.s) {
                Image(systemName: sac.symbol).font(.system(size: 13, weight: .bold))
                Text("\(mon.ten) · lớp 10")
                    .font(TypeScale.eyebrow)
                    .textCase(.uppercase)
                    .tracking(1)
                Spacer()
                if let ky = model.kyThi {
                    Text("Thi " + ky.formatted(.dateTime.day().month(.defaultDigits).year().locale(Locale(identifier: "vi_VN"))))
                        .font(TypeScale.caption.weight(.semibold))
                        .padding(.horizontal, Space.s + 2)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())
                }
            }
            .foregroundStyle(.white.opacity(0.92))

            HStack(alignment: .bottom, spacing: Space.l) {
                VStack(alignment: .leading, spacing: 0) {
                    if let d = model.ngayConLai {
                        Text("\(d)")
                            .font(.system(size: soCo, weight: .bold, design: .serif).monospacedDigit())
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(d == 0 ? "Hôm nay thi, bình tĩnh nhé" : "ngày nữa thi")
                            .font(TypeScale.callout.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                    } else {
                        Text("Ôn thi").font(.system(size: soCo * 0.7, weight: .bold, design: .serif))
                    }
                }
                Spacer(minLength: 0)
                if co {
                    HeroRing(progress: tb)
                }
            }
            .foregroundStyle(.white)

            if co {
                HStack(spacing: Space.m) {
                    heroStat("\(td.soThanhThao(all))/\(all.count)", "dạng thạo")
                    divider
                    heroStat("\(td.soThanhThao(vang))/\(vang.count)", "dạng vàng ★")
                    divider
                    heroStat("\(goi?.cauThat.count ?? 0)", "câu đề thật")
                }
            } else {
                Label(model.trangThai(mon) == .loi ? "Chưa tải được dữ liệu" : "Đang chờ đề/vở \(mon.tenNgan)",
                      systemImage: model.trangThai(mon) == .loi ? "wifi.slash" : "tray.and.arrow.down")
                    .labelStyle(.titleAndIcon)
                    .font(TypeScale.calloutStrong)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Space.m)
                    .frame(minHeight: 34)
                    .background(.white.opacity(0.16), in: Capsule())
            }
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .bottomTrailing) {
                sac.gradient
                MonWatermark(sac: sac, size: 170, opacity: 0.13)
                    .offset(x: 18, y: 46)
                    .id(sac)
                    .transition(AnyTransition.scale(scale: 0.8).combined(with: .opacity))
                // Ánh sáng chéo nhẹ để thẻ có chiều sâu.
                LinearGradient(colors: [.white.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: Stroke.hairline))
        .shadow(color: sac.dam.opacity(0.35), radius: 22, x: 0, y: 12)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.25)).frame(width: Stroke.hairline, height: 28)
    }

    private func heroStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(TypeScale.headline.monospacedDigit())
                .contentTransition(.numericText())
            Text(label)
                .font(TypeScale.caption)
                .foregroundStyle(.white.opacity(0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Vòng tiến độ trắng trên nền màu môn.
struct HeroRing: View {
    let progress: Double
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 76

    var body: some View {
        let p = min(1, max(0, progress))
        ZStack {
            Circle().stroke(.white.opacity(0.22), lineWidth: 7)
            Circle()
                .trim(from: 0, to: max(p, 0.001))
                .stroke(.white, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: -2) {
                Text("\(Int((p * 100).rounded()))")
                    .font(.system(size: size * 0.3, weight: .bold, design: .serif).monospacedDigit())
                    .contentTransition(.numericText())
                Text("% thạo").font(.system(size: size * 0.13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .animation(Motion.smooth, value: p)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Thành thạo trung bình \(Int((p * 100).rounded())) phần trăm")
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
                Text("80/20 × phạm vi × dạng yếu")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if ds.isEmpty {
                Button {
                    Haptics.tap()
                    model.open(.taoDe)
                } label: {
                    HStack(spacing: Space.m) {
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 22)).foregroundStyle(Palette.dung)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Đã thạo mọi dạng trong phạm vi thi").font(TypeScale.headline).foregroundStyle(Palette.ink)
                            Text("Làm một đề tổng để giữ phong độ").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.tertiary)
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
                    .font(.system(.title2, design: .serif, weight: .bold))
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
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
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
        var p: [String] = []
        if goi.laVang(ma) { p.append("dạng vàng 80/20") }
        if goi.phamViDang(ma) == "trong_tam" { p.append("trọng tâm thi") }
        let n = goi.soLanRaDeThat(ma)
        if n > 0 { p.append("ra \(n) lần trong đề thật") }
        let st = model.tienDo.thongKe(ma)
        p.append(st.lan == 0 ? "chưa luyện" : "\(Int((st.tiLeDung * 100).rounded()))% đúng gần đây")
        return p.joined(separator: " · ")
    }
}

// MARK: - Lối vào

struct LoiVaoGrid: View {
    let model: AppModel
    let goi: GoiDuLieu

    var body: some View {
        let all = goi.chuongSapXep.flatMap { goi.taxonomy[$0]?.dang.map(\.ma) ?? [] }
        let cols = [GridItem(.flexible(), spacing: Space.m), GridItem(.flexible(), spacing: Space.m)]
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Học \(model.mon.tenNgan)").font(TypeScale.section).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: cols, spacing: Space.m) {
                LoiVaoTile(symbol: "book.closed", title: "Kiến thức",
                           detail: "\(goi.taxonomy.count) chương · \(goi.soDang) dạng") { model.open(.mucLuc) }
                LoiVaoTile(symbol: "scope", title: "Luyện dạng",
                           detail: "Thạo \(model.tienDo.soThanhThao(all))/\(all.count)") { model.open(.luyen) }
                LoiVaoTile(symbol: "doc.text", title: "Đề",
                           detail: goi.de.isEmpty ? "Tạo đề chuẩn" : "\(goi.de.count) đề sẵn") { model.open(.de) }
                LoiVaoTile(symbol: "square.grid.3x3", title: "Ma trận",
                           detail: "\(goi.cauThat.count) câu đề thật") { model.open(.matran) }
            }
            Button {
                Haptics.tap()
                model.open(.nap)
            } label: {
                HStack(spacing: Space.m) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Nạp đề/vở mới").font(TypeScale.headline).foregroundStyle(Palette.ink)
                        Text("Chụp ảnh, bot chép và gắn dạng").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.tertiary)
                }
                .padding(.horizontal, Space.l)
                .frame(minHeight: 60)
                .background(Palette.accentWash, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
            .buttonStyle(PressScaleStyle(scale: 0.985))
        }
    }
}

struct LoiVaoTile: View {
    let symbol: String
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: Space.m) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 40, height: 40)
                    .background(Palette.accentWash, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(TypeScale.headline)
                        .foregroundStyle(Palette.ink)
                    Text(detail)
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .surface()
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.97))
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
                MonBadge(sac: .ngoaiNgu, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ngoại ngữ").font(TypeScale.headline).foregroundStyle(Palette.ink)
                    Text("Nhật · Đức · Anh, nghe và nói mỗi ngày")
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Text(SacMon.ngoaiNgu.kyTu)
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .foregroundStyle(SacMon.ngoaiNgu.mau.opacity(0.35))
                    .accessibilityHidden(true)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.tertiary)
            }
            .padding(Space.l)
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
                    Text("C0.0 · Tên dạng đang tải về máy").font(TypeScale.body)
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
