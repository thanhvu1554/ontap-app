import OnCore
import SwiftUI

/// Chọn màn đích cho một `Route`. Giai đoạn 1: các màn học là màn trống có tiêu đề (giai đoạn 2 làm nội dung).
struct RouteView: View {
    @Bindable var model: AppModel
    let route: Route

    var body: some View {
        let tt = model.trangThai(model.mon)
        if route.canDuLieuMon && (tt == .trong || tt == .loi) {
            MonChoDuLieuView(model: model, mon: model.mon)
                .navigationTitle(model.mon.ten)
        } else {
            CanhHocKhung(model: model, noi: NoiHoc.cua(route, mon: model.mon)) { screen }
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .chat:
            ChatScreen(model: model)
        case .luyen:
            LuyenHomeView(model: model)
        case .onLai:
            OnLaiView(model: model)
        case .chuong(let cd):
            ChuongScreen(model: model, cd: cd)
        case .tomTat(let cd):
            TomTatScreen(model: model, cd: cd)
        case .matran:
            MaTranView(model: model)
        case .de:
            DeListView(model: model)
        case .nap:
            NapView(model: model)
        case .taoDe:
            TaoDeView(model: model)
        case .job(let id):
            JobView(model: model, jobID: id)
        case .mucLuc:
            MucLucView(model: model)
        case .dang(let ma):
            DangScreen(model: model, ma: ma)
        case .cau(let id):
            PlaceholderScreen(title: "Câu \(id)", symbol: "questionmark.circle", detail: nil)
        case .lamBai(let id):
            LamBaiView(model: model, deID: id)
        case .mayNhac:
            MayNhacView(model: model, trangDau: trangMayMau)
        case .ngoaiNgu:
            NNHomeView(model: model)
        case .nnBai(let lang, let id):
            NNBaiView(model: model, lang: lang, id: id)
        case .nnLuyen(let lang, let id):
            NNLuyenView(model: model, lang: lang, baiID: id)
        case .nnVe(let lang, let id):
            NNVeView(model: model, lang: lang, baiID: id)
        case .caidat:
            SettingsView(model: model)
        }
    }
}

extension RouteView {
    /// Trang của Máy nhạc khi CI chụp ảnh.
    fileprivate var trangMayMau: TrangMay? {
        switch model.options.screen {
        case .maynhacloi: return .loi
        case .maynhacnv: return .nhanVat
        case .maynhacnoi: return .noi
        default: return nil
        }
    }
}

extension Route {
    /// Màn chỉ có nghĩa khi môn đã có gói dữ liệu (môn trống thì thay bằng màn chờ đề/vở).
    var canDuLieuMon: Bool {
        switch self {
        case .luyen, .onLai, .chuong, .tomTat, .dang, .matran, .mucLuc, .taoDe: return true
        default: return false
        }
    }
}

/// Màn trống có tiêu đề: dấu hiệu của màn chưa làm xong.
struct PlaceholderScreen: View {
    let title: String
    let symbol: String
    let detail: String?
    /// Dòng ghi chú nhỏ dưới cùng (mặc định: màn chưa làm). `nil` để ẩn.
    var note: String? = "Chưa làm xong phần này."
    /// Có thì hiện nút "Thử lại" (màn lỗi tải).
    var retry: (() -> Void)?
    /// Đặt trong màn khác (không đổi tiêu đề điều hướng, không phủ nền).
    var embedded = false

    var body: some View {
        VStack(spacing: Space.l) {
            ZStack {
                Circle().fill(Palette.accent.opacity(0.12))
                Ico(sf: symbol, size: 37.5, weight: .regular)
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
            }
            .frame(width: 76, height: 76)
            Text(title)
                .font(TypeScale.largeTitle)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
            if let detail {
                Text(detail)
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
            }
            if let note {
                Text(note)
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, 6)
                    .background(Ink.wash, in: Capsule())
            }
            if let retry {
                Button("Thử lại") { Haptics.tap(); retry() }
                    .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
        .padding(.horizontal, Space.xl)
        .frame(maxWidth: .infinity, maxHeight: embedded ? nil : .infinity)
        .background { if !embedded { NenVuon() } }
        .navigationTitle(embedded ? "" : title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
