import OnCore
import SwiftUI

/// Chọn màn đích cho một `Route`. Giai đoạn 1: các màn học là màn trống có tiêu đề (giai đoạn 2 làm nội dung).
struct RouteView: View {
    @Bindable var model: AppModel
    let route: Route

    var body: some View {
        switch route {
        case .luyen:
            LuyenHomeView(model: model)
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
        case .ngoaiNgu:
            NNHomeView(model: model)
        case .nnBai(let lang, let id):
            NNBaiView(model: model, lang: lang, id: id)
        case .nnLuyen(let lang, let id):
            NNLuyenView(model: model, lang: lang, baiID: id)
        case .caidat:
            SettingsView(model: model)
        }
    }
}

/// Màn trống có tiêu đề: dấu hiệu của màn sẽ có ở giai đoạn sau.
struct PlaceholderScreen: View {
    let title: String
    let symbol: String
    let detail: String?

    var body: some View {
        VStack(spacing: Space.l) {
            ZStack {
                Circle().fill(Palette.accent.opacity(0.12))
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(Palette.accent)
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
            Text("Màn này sẽ có ở giai đoạn 2.")
                .font(TypeScale.caption)
                .foregroundStyle(Ink.tertiary)
                .padding(.horizontal, Space.m)
                .padding(.vertical, 6)
                .background(Ink.wash, in: Capsule())
        }
        .padding(.horizontal, Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
