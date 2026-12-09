import OnCore
import SwiftUI

/// Màn 2 · Luyện theo dạng: danh sách chương (header gradient nhỏ, vòng tiến độ, nhãn phạm vi, số dạng vàng).
struct LuyenHomeView: View {
    @Bindable var model: AppModel
    @State private var query = ""

    private var goi: GoiDuLieu? { model.goi }

    var body: some View {
        ScrollView {
            if let goi {
                let q = query.trimmingCharacters(in: .whitespaces)
                if q.isEmpty {
                    LazyVStack(spacing: Space.m) {
                        overview(goi)
                        ForEach(chuongList(goi), id: \.self) { cd in
                            ChuongCardView(model: model, goi: goi, cd: cd, index: GoiDuLieu.soChuong(cd))
                        }
                        if chuongList(goi).isEmpty {
                            Text("Chưa có chương nào có dạng vàng.")
                                .font(TypeScale.callout).foregroundStyle(Ink.secondary).padding(.top, Space.xl)
                        }
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.top, Space.s)
                    .padding(.bottom, Space.xxl)
                    .animation(Motion.smooth, value: model.luyen.onlyGold)
                } else {
                    ketQua(goi, q)
                }
            } else if model.connection == .offline {
                ContentUnavailableView {
                    Label("Chưa tải được dữ liệu", systemImage: "wifi.slash")
                } description: {
                    Text("Không kết nối được máy chủ. Kiểm tra Tailscale và địa chỉ máy chủ trong Cài đặt.")
                } actions: {
                    Button("Thử lại") {
                        Haptics.tap()
                        Task {
                            await model.refreshHealth()
                            await model.refreshBundle()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.accent)
                }
                .padding(.top, 60)
            } else {
                ProgressView("Đang tải dữ liệu…").padding(.top, 80)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Luyện theo dạng")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Tìm dạng, mã, từ khoá")
    }

    // MARK: Tìm kiếm

    @ViewBuilder
    private func ketQua(_ goi: GoiDuLieu, _ q: String) -> some View {
        let ds = goi.timDang(q)
        if ds.isEmpty {
            ContentUnavailableView.search(text: q).padding(.top, 40)
        } else {
            LazyVStack(alignment: .leading, spacing: Space.m) {
                Text("\(ds.count) dạng khớp")
                    .font(.footnote).foregroundStyle(Ink.secondary)
                ForEach(ds, id: \.self) { ma in
                    if let d = goi.taxonomy[GoiDuLieu.chuongCua(ma)]?.dang.first(where: { $0.ma == ma }) {
                        DangCardView(model: model, goi: goi, dang: d)
                    }
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xxl)
        }
    }

    private func chuongList(_ goi: GoiDuLieu) -> [String] {
        let all = goi.chuongSapXep
        return model.luyen.onlyGold ? all.filter { goi.soDangVang($0) > 0 } : all
    }

    // MARK: Tổng quan

    private func overview(_ goi: GoiDuLieu) -> some View {
        let all = goi.chuongSapXep.flatMap { goi.taxonomy[$0]?.dang.map(\.ma) ?? [] }
        let vang = all.filter { goi.laVang($0) }
        let tb = model.tienDo.trungBinh(all)
        return VStack(spacing: Space.m) {
            LuyenCard {
                HStack(spacing: Space.l) {
                    ProgressRing(progress: tb, size: 64, lineWidth: 6)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tiến độ tổng")
                            .font(TypeScale.title)
                        Text("Thành thạo \(model.tienDo.soThanhThao(all))/\(all.count) dạng")
                            .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Palette.vang)
                            Text("Dạng vàng \(model.tienDo.soThanhThao(vang))/\(vang.count)")
                                .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            HStack {
                GoldFilterChip(store: model.luyen)
                Spacer()
            }
        }
    }
}

/// Thẻ một chương.
struct ChuongCardView: View {
    let model: AppModel
    let goi: GoiDuLieu
    let cd: String
    let index: Int

    var body: some View {
        let taxo = goi.taxonomy[cd]
        let maDang = taxo?.dang.map(\.ma) ?? []
        let muc = goi.phamVi.chuong[cd]?.muc ?? "trong_tam"
        let vang = goi.soDangVang(cd)
        let tb = model.tienDo.trungBinh(maDang)
        return Button {
            Haptics.tap()
            model.open(.chuong(cd))
        } label: {
            HStack(alignment: .top, spacing: Space.m) {
                // Mã chương to, màu môn: thay dải gradient cũ, vẫn liếc là thấy chương nào.
                Text(cd)
                    .font(TypeScale.section.monospacedDigit())
                    .foregroundStyle(Palette.accent)
                    .frame(minWidth: 44, alignment: .leading)
                VStack(alignment: .leading, spacing: 6) {
                    Text(taxo?.ten ?? cd)
                        .font(TypeScale.headline)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: Space.s) {
                        ScopeChip(muc: muc)
                        Text("\(maDang.count) dạng").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                        if vang > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill").imageScale(.small).foregroundStyle(Palette.vang)
                                Text("\(vang) vàng").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                            }
                        }
                    }
                }
                Spacer(minLength: Space.s)
                ProgressRing(progress: tb, size: 42)
            }
            .padding(Space.l)
            .surface()
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
    }
}

/// Chip "★ Chỉ dạng vàng (80/20)" gắn với `LuyenStore.onlyGold`.
struct GoldFilterChip: View {
    @Bindable var store: LuyenStore

    var body: some View {
        FilterChip(title: "Chỉ dạng vàng (80/20)", symbol: "star.fill", isOn: $store.onlyGold)
    }
}
