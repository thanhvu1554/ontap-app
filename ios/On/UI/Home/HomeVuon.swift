import OnCore
import SwiftUI

/// Trang chủ kiểu Vườn: làng là phông nền đứng yên kín màn hình, mọi chức năng xếp nổi lên trên
/// (trên: menu, đếm ngày; dưới: thẻ pet, nút ôn ngay, bảng mười nút). Không cuộn.
struct HomeVuon: View {
    let model: AppModel
    let chon: (MonHoc) -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var moTienDo = false

    private static let nau = Color(hex: 0x2B1B22)

    var body: some View {
        VStack(spacing: 10) {
            dau
            if let ban = CapNhatCard.banMoi(model.health) { CapNhatCard(ban: ban).padding(.horizontal, 14) }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                VuonHop(model: model, gon: true)
                nutOn
                bang
            }
            .padding(.horizontal, 14)
            .padding(.top, 30)
            .padding(.bottom, 4)
            .background { NenBac().padding(.top, 44).ignoresSafeArea(edges: .bottom) }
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
                Color.clear.frame(height: 92)
                VuonLang(model: model, chon: chon)
                BoAo { model.open(.mayNhac) }
            }
        }
        .clipped()
        .overlay { HatBay() }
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
        return ("Ôn ngay: \(goi.tenDang(u.ma) ?? u.ma)", phu, .dang(u.ma))
    }

    private var nutOn: some View {
        let v = viec
        return Button { Haptics.tap(); model.open(v.route) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(v.phu).font(MayNhacView.chu(16, dam: false)).opacity(0.9)
                    Text(v.ten).font(MayNhacView.chu(21))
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

    // MARK: Bảng nút

    private var bang: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 5), spacing: 7) {
            o(.kienThuc, "Kiến thức") { model.open(.mucLuc) }
            o(.luyen, "Luyện dạng") { model.open(.luyen) }
            o(.de, "Làm đề") { model.open(.de) }
            o(.taoDe, "In đề mới") { model.open(.taoDe) }
            o(.chat, "Hỏi bot") { model.open(.chat) }
            o(.maTran, "Ma trận") { model.open(.matran) }
            o(.nap, "Nạp đề") { model.open(.nap) }
            o(.stairs, "Tiến độ") { moTienDo = true }
            o(.ngoaiNgu, "Ngoại ngữ") { model.open(.ngoaiNgu) }
            o(.nhac, "Máy nhạc") { model.open(.mayNhac) }
        }
    }

    private func o(_ h: IcoTen, _ ten: String, _ lam: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); lam() } label: {
            VStack(spacing: 3) {
                Ico(h, size: 24)
                Text(ten).font(MayNhacView.chu(16)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background { KhungPixel(p: 3, bac: 2).fill(Color.white.opacity(0.18)) }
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
