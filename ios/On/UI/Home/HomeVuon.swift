import OnCore
import SwiftUI

/// Trang chủ kiểu Vườn: làng là phông nền đứng yên kín màn hình, mọi chức năng xếp nổi lên trên
/// (trên: menu, đếm ngày; dưới: thẻ pet, nút ôn ngay, bảng mười nút). Không cuộn.
struct HomeVuon: View {
    let model: AppModel
    let chon: (MonHoc) -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var moTienDo = false

    private var bo: BoCuc.TrangChu { KhoGiaoDien.shared.boCuc.trangChu ?? BoCuc.TrangChu() }

    private static let nau = Color(hex: 0x2B1B22)

    var body: some View {
        VStack(spacing: 10) {
            dau
            if let ban = CapNhatCard.banMoi(model.health) { CapNhatCard(ban: ban).padding(.horizontal, 14) }
            Spacer(minLength: 0)
            VStack(spacing: CGFloat(bo.khoangCach ?? 10)) {
                ForEach(bo.thuTu ?? ["pet", "tuan", "on", "bang"], id: \.self) { k in
                    switch k {
                    case "pet": VuonHop(model: model, gon: true)
                    case "tuan": tuan
                    case "on": hangOn
                    case "bang": bang
                    default: EmptyView()
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .background { NenBac(dam: max(0, min(1, bo.nenToi ?? 0.66))).padding(.top, 44).ignoresSafeArea(edges: .bottom) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { canh }
        .sheet(isPresented: $moTienDo) { tienDo }
        .onChange(of: model.path) { moTienDo = false }
    }

    // MARK: Phông nền

    private var canh: some View {
        VStack(spacing: 0) {
            VuonAnh.troi(scheme).frame(height: 300)
            GachCo()
        }
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                Color.clear.frame(height: CGFloat(max(0, min(400, bo.langTop ?? 92))))
                VuonLang(model: model, chon: chon)
                BoAo(moMay: { model.open(.mayNhac) }, dung: !model.path.isEmpty)
            }
        }
        .clipped()
        .overlay { if bo.hatBay ?? true { HatBay(dung: !model.path.isEmpty) } }
        .ignoresSafeArea()
    }

    // MARK: Trên cùng

    private var dau: some View {
        HStack(spacing: 8) {
            Button {
                Haptics.tap()
                withAnimation(Motion.smooth) { model.drawerOpen.toggle() }
            } label: {
                Ico(.menu, size: 22).frame(width: 44, height: 44).background { nen }
            }
            .buttonStyle(PressScaleStyle(scale: 0.92))
            .accessibilityLabel("Mở menu")
            Spacer(minLength: 0)
            if let n = model.ngayConLai {
                Text(n > 0 ? "Còn \(n) ngày nữa thi" : "Hôm nay thi")
                    .font(MayNhacView.chu(20))
                    .lineLimit(1)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background { nen }
            }
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                if model.streak > 0 {
                    Ico(.flame, size: 18)
                    Text("\(model.streak)").font(MayNhacView.chu(20))
                }
                Rectangle()
                    .fill(model.connection == .online ? Color(hex: 0x6FE08A) : model.connection == .offline ? Color(hex: 0xFF6B6B) : Color(hex: 0xB9B4C8))
                    .frame(width: 8, height: 8)
            }
            .padding(.horizontal, 10)
            .frame(minWidth: 44, minHeight: 44)
            .background { nen }
            .accessibilityElement()
            .accessibilityLabel("\(model.streak > 0 ? "Chuỗi \(model.streak) ngày. " : "")\(model.connection == .online ? "Máy chủ sẵn sàng" : model.connection == .offline ? "Không kết nối được máy chủ" : "Đang kết nối")")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    private var nen: some View { KhungPixel(p: 3, bac: 2).fill(Self.nau.opacity(0.62)) }

    // MARK: Ôn ngay

    /// Dạng nên ôn trước nhất của môn đang chọn; môn chưa có dữ liệu thì mời nạp đề.
    private var viec: (ten: String, phu: String, route: Route) {
        let m = model.mon
        guard model.trangThai(m) == .coDuLieu, let goi = model.goi else {
            let cho = model.trangThai(m) == .chuaTai || model.trangThai(m) == .dangTai
            return (cho ? "Đang tải \(m.ten)…" : "Nạp đề, vở \(m.tenNgan)", cho ? "Chờ chút nha" : "Chưa có dữ liệu", .nap)
        }
        let tat = goi.chuongSapXep.flatMap { goi.taxonomy[$0]?.dang.map(\.ma) ?? [] }
        let phu = "\(m.ten) · đã thạo \(model.tienDo.soThanhThao(tat))/\(tat.count) dạng"
        guard let u = DangYeu.chon(goi: goi, tienDo: model.tienDo, gioiHan: 1).first else { return ("Làm một đề tổng", phu, .taoDe) }
        return (goi.tenDang(u.ma) ?? u.ma, "Ôn ngay \(u.ma) · thạo \(model.tienDo.soThanhThao(tat))/\(tat.count)", .dang(u.ma))
    }

    private var nutOn: some View {
        let v = viec
        return Button { Haptics.tap(); model.open(v.route) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(v.phu).font(MayNhacView.chu(16, dam: false)).opacity(0.9)
                    Text(v.ten).font(MayNhacView.chu(21)).minimumScaleFactor(0.7)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Ico(.chevronRight, size: 20, weight: .bold)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 58)
            .background {
                KhungPixel(p: 4, bac: 2).fill(SacMon(model.mon).mau)
                KhungPixel(p: 4, bac: 2).fill(Color.black.opacity(0.18))
            }
            .overlay { KhungPixel(p: 4, bac: 2).stroke(Self.nau, lineWidth: 3) }
        }
        .buttonStyle(PressScaleStyle(scale: 0.98))
        .accessibilityElement(children: .combine)
    }

    /// Nút ôn ngay, kèm nút ôn lại câu sai khi có câu tới hạn.
    private var hangOn: some View {
        let so = model.trangThai(model.mon) == .coDuLieu ? model.canOnLai.count : 0
        return HStack(spacing: 8) {
            nutOn
            if so > 0 {
                Button { Haptics.tap(); model.open(.onLai) } label: {
                    VStack(spacing: 0) {
                        Text("Ôn lại").font(MayNhacView.chu(16, dam: false))
                        Text("\(so) câu sai").font(MayNhacView.chu(19))
                    }
                    .lineLimit(1)
                    .foregroundStyle(Self.nau)
                    .padding(.horizontal, 12)
                    .frame(height: 58)
                    .background { KhungPixel(p: 4, bac: 2).fill(Color(hex: 0xFFC94D)) }
                    .overlay { KhungPixel(p: 4, bac: 2).stroke(Self.nau, lineWidth: 3) }
                    .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(PressScaleStyle(scale: 0.96))
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Luống đề tuần này

    /// Mỗi đề nộp trong tuần nở một bông, mục tiêu mười đề.
    @ViewBuilder
    private var tuan: some View {
        if model.trangThai(model.mon) == .coDuLieu {
            let so = model.deTuanNay, tong = model.mucTieuTuan
            Button { Haptics.tap(); model.open(.de) } label: {
                HStack(spacing: 0) {
                    Text("Đề \(model.mon.tenNgan) tuần này").font(MayNhacView.chu(17, dam: false)).fixedSize()
                    Spacer(minLength: 8)
                    ForEach(0..<min(tong, 10), id: \.self) { i in
                        HoaDem(no: i < so, loai: i, px: 2).frame(width: 16)
                    }
                    Spacer(minLength: 8)
                    Text("\(so)/\(tong)").font(MayNhacView.chu(19)).fixedSize()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background { KhungPixel(p: 3, bac: 2).fill(Color(hex: 0x5A3A2A)) }
                .overlay { KhungPixel(p: 3, bac: 2).stroke(Self.nau, lineWidth: 2) }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle(scale: 0.98))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Đề \(model.mon.ten) tuần này: \(so) trên \(tong)")
            .accessibilityAddTraits(.isButton)
        }
    }

    // MARK: Bảng nút

    private static let nutMacDinh: [BoCuc.Nut] = [
        .init(icon: "kienThuc", ten: "Kiến thức", mo: "kienthuc"), .init(icon: "luyen", ten: "Luyện dạng", mo: "luyen"),
        .init(icon: "de", ten: "Làm đề", mo: "de"), .init(icon: "taoDe", ten: "In đề mới", mo: "taode"),
        .init(icon: "chat", ten: "Hỏi bot", mo: "chat"), .init(icon: "maTran", ten: "Ma trận", mo: "matran"),
        .init(icon: "nap", ten: "Nạp đề", mo: "nap"), .init(icon: "stairs", ten: "Tiến độ", mo: "tiendo"),
        .init(icon: "ngoaiNgu", ten: "Ngoại ngữ", mo: "ngoaingu"), .init(icon: "nhac", ten: "Máy nhạc", mo: "maynhac"),
    ]

    private var bang: some View {
        let cot = max(1, min(6, bo.cot ?? 5))
        let ds = bo.nut.flatMap { $0.isEmpty ? nil : $0 } ?? Self.nutMacDinh
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: cot), spacing: 7) {
            ForEach(Array(ds.enumerated()), id: \.offset) { _, n in o(n) }
        }
    }

    private func mo(_ k: String) {
        switch k {
        case "kienthuc": model.open(.mucLuc)
        case "luyen": model.open(.luyen)
        case "de": model.open(.de)
        case "taode": model.open(.taoDe)
        case "chat": model.open(.chat)
        case "matran": model.open(.matran)
        case "nap": model.open(.nap)
        case "tiendo": moTienDo = true
        case "ngoaingu": model.open(.ngoaiNgu)
        case "maynhac": model.open(.mayNhac)
        case "caidat": model.open(.caidat)
        default: break
        }
    }

    private static func mau(_ s: String?) -> Color { s.flatMap { UInt32($0, radix: 16) }.map { Color(hex: $0) } ?? .white }

    /// Mỗi chức năng một màu icon để liếc là thấy, khỏi đọc chữ.
    private static let mauIcon: [String: UInt32] = [
        "kienthuc": 0xFFD66B, "luyen": 0xFF93AC, "de": 0x8FC9FF, "taode": 0xFFB680, "chat": 0x98EBAF,
        "matran": 0xCDB0FF, "nap": 0x7FE6E0, "tiendo": 0xC3EC6A, "ngoaingu": 0xF7A8FF, "maynhac": 0xFFE7A0,
    ]

    private func mauNut(_ n: BoCuc.Nut) -> Color {
        if n.mau != nil { return Self.mau(n.mau) }
        return Self.mauIcon[n.mo].map { Color(hex: $0) } ?? Self.mau(bo.chuNut)
    }

    private func o(_ n: BoCuc.Nut) -> some View {
        Button { Haptics.tap(); mo(n.mo) } label: {
            VStack(spacing: 3) {
                Ico(IcoTen(rawValue: n.icon) ?? .circle, size: CGFloat(bo.coIcon ?? 24))
                    .foregroundStyle(mauNut(n))
                Text(n.ten).font(MayNhacView.chu(CGFloat(bo.coChu ?? 16))).lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(Self.mau(bo.chuNut))
            .frame(maxWidth: .infinity)
            .frame(height: CGFloat(max(44, min(140, bo.caoNut ?? 58))))
            .background { KhungPixel(p: 3, bac: 2).fill(Self.mau(bo.nenNut).opacity(bo.moNut ?? 0.18)) }
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
    }

    // MARK: Tờ tiến độ

    private var tienDo: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                MonHeroCard(model: model, mon: model.mon)
                if model.trangThai(model.mon) == .coDuLieu, let goi = model.goi {
                    HomNayCard(model: model, goi: goi)
                    BoTemCard(model: model, goi: goi)
                }
            }
            .padding(Space.l)
            .padding(.top, Space.m)
        }
        .refreshable {
            await model.refreshHealth()
            await model.refreshBundle()
        }
        .background { Palette.paper.ignoresSafeArea() }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(0)
        .kieuGiaoDien()
    }
}
