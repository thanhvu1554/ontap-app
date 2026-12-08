import OnCore
import SwiftUI

/// Chọn màn đích cho một `Route`. Giai đoạn 1: các màn học là màn trống có tiêu đề (giai đoạn 2 làm nội dung).
struct RouteView: View {
    @Bindable var model: AppModel
    let route: Route

    var body: some View {
        switch route {
        case .luyen:
            PlaceholderScreen(title: "Luyện theo dạng", symbol: "function",
                              detail: model.goi.map { "\($0.taxonomy.count) chương · \($0.soDang) dạng" })
        case .matran:
            PlaceholderScreen(title: "Ma trận đề", symbol: "square.grid.3x3",
                              detail: model.goi.map { "\($0.tanSuat.count) dạng có trong đề thật" })
        case .de:
            PlaceholderScreen(title: "Đề của tôi", symbol: "doc.text",
                              detail: model.goi.map { "\($0.de.count) đề có sẵn" })
        case .nap:
            PlaceholderScreen(title: "Nạp kiến thức", symbol: "camera.viewfinder", detail: nil)
        case .taoDe:
            PlaceholderScreen(title: "Tạo đề", symbol: "wand.and.stars",
                              detail: "Ôn tổng: 12 TN · 2 Đ/S · 4 TLN · 3 TL, 90 phút")
        case .dang(let ma):
            PlaceholderScreen(title: ma, symbol: "function", detail: model.goi?.tenDang(ma))
        case .cau(let id):
            PlaceholderScreen(title: "Câu \(id)", symbol: "questionmark.circle", detail: nil)
        case .lamBai(let id):
            PlaceholderScreen(title: model.goi?.de.first(where: { $0.id == id })?.ten ?? "Làm bài", symbol: "timer", detail: nil)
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
