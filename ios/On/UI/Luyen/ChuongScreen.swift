import OnCore
import SwiftUI

/// Danh sách dạng của một chương: tên, số lần ra trong đề thật, hạng 80/20, độ thành thạo. Thẻ dạng zoom sang màn dạng.
struct ChuongScreen: View {
    @Bindable var model: AppModel
    let cd: String
    /// Xếp dạng theo thứ tự ưu tiên ôn (hạng 80/20 × phạm vi thi × độ yếu) thay vì thứ tự SGK.
    @AppStorage("chuongXepUuTien") private var xepUuTien = false

    var body: some View {
        ScrollView {
            if let goi = model.goi, let taxo = goi.taxonomy[cd] {
                let dangs = sapXep(goi, model.luyen.onlyGold ? taxo.dang.filter { goi.laVang($0.ma) } : taxo.dang)
                LazyVStack(spacing: Space.m) {
                    header(goi, taxo)
                    ForEach(dangs) { d in
                        DangCardView(model: model, goi: goi, dang: d)
                    }
                    if dangs.isEmpty {
                        Text("Chương này không có dạng vàng.")
                            .font(TypeScale.callout).foregroundStyle(Ink.secondary).padding(.top, Space.l)
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, Space.xxl)
                .animation(Motion.smooth, value: model.luyen.onlyGold)
                .animation(Motion.smooth, value: xepUuTien)
            } else {
                ProgressView().padding(.top, 80)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle(cd)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ goi: GoiDuLieu, _ taxo: ChuongTaxo) -> some View {
        let maDang = taxo.dang.map(\.ma)
        let muc = goi.phamVi.chuong[cd]?.muc ?? "trong_tam"
        let tb = model.tienDo.trungBinh(maDang)
        return VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .top, spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.s) {
                    HStack(spacing: Space.s) {
                        QuestionChip(text: cd, tone: .accent)
                        ScopeChip(muc: muc)
                    }
                    Text(taxo.ten)
                        .font(TypeScale.largeTitle)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Thành thạo \(model.tienDo.soThanhThao(maDang))/\(maDang.count) dạng")
                        .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                }
                Spacer(minLength: 0)
                ProgressRing(progress: tb, size: 56, lineWidth: 5)
            }
            if goi.tomTat?[cd] != nil {
                Button {
                    Haptics.tap()
                    model.open(.tomTat(cd))
                } label: {
                    HStack(spacing: Space.s) {
                        Image(systemName: "star.fill").font(.system(size: 13))
                        Text("Tóm tắt 80/20").font(TypeScale.headline)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Palette.onAccent)
                    .padding(.horizontal, Space.l)
                    .frame(height: 50)
                    .background(Palette.accent, in: Capsule())
                }
                .buttonStyle(PressScaleStyle())
            }
            if let ma = DangYeu.sapXep(maDang, goi: goi, tienDo: model.tienDo).first,
               DangYeu.diemUuTien(goi: goi, tienDo: model.tienDo, ma: ma) != nil {
                onTiep(goi, ma)
            }
            ScrollView(.horizontal) {
                HStack(spacing: Space.s) {
                    GoldFilterChip(store: model.luyen)
                    FilterChip(title: "Ưu tiên ôn", symbol: "arrow.up.arrow.down", isOn: $xepUuTien)
                        .accessibilityHint("Xếp dạng theo hạng 80/20, phạm vi thi và độ yếu")
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .padding(.top, Space.s)
        .padding(.bottom, Space.xs)
    }
}

extension ChuongScreen {
    fileprivate func sapXep(_ goi: GoiDuLieu, _ ds: [DangTaxo]) -> [DangTaxo] {
        guard xepUuTien else { return ds }
        let thuTu = DangYeu.sapXep(ds.map { $0.ma }, goi: goi, tienDo: model.tienDo)
        let theoMa = Dictionary(ds.map { ($0.ma, $0) }, uniquingKeysWith: { a, _ in a })
        return thuTu.compactMap { theoMa[$0] }
    }

    /// Gợi ý một dạng nên ôn tiếp trong chương (điểm ưu tiên cao nhất).
    fileprivate func onTiep(_ goi: GoiDuLieu, _ ma: String) -> some View {
        Button {
            Haptics.tap()
            model.open(.dang(ma))
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: "scope").font(.title3).foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nên ôn tiếp · \(ma)").font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                    Text(goi.tenDang(ma) ?? ma).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                HangBadge(hang: goi.hang(ma), compact: true)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Ink.tertiary)
            }
            .padding(Space.m + 2)
            .background(Palette.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.accent.opacity(0.25), lineWidth: Stroke.hairline))
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Dạng có điểm ưu tiên cao nhất: hạng 80/20, phạm vi thi, chưa thành thạo")
    }
}

struct DangCardView: View {
    let model: AppModel
    let goi: GoiDuLieu
    let dang: DangTaxo

    var body: some View {
        let ma = dang.ma
        let st = model.tienDo.thongKe(ma)
        let ra = goi.soLanRaDeThat(ma)
        return Button {
            Haptics.tap()
            model.open(.dang(ma))
        } label: {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    Text(ma)
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Palette.accent)
                    HangBadge(hang: goi.hang(ma), compact: true)
                    Spacer(minLength: 0)
                    Text(st.muc.ten)
                        .font(TypeScale.caption)
                        .foregroundStyle(st.daThanhThao ? Palette.dung : Ink.secondary)
                }
                Text(dang.ten)
                    .font(TypeScale.headline)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Space.s) {
                    Text(ra > 0 ? "Ra \(ra) lần trong đề thật" : "Chưa thấy trong đề thật")
                        .font(TypeScale.caption).foregroundStyle(Ink.secondary)
                    Spacer(minLength: 0)
                    if st.lan > 0 {
                        Text("\(Int((st.thanhThao * 100).rounded()))%")
                            .font(.system(size: 13, weight: .medium).monospacedDigit())
                            .foregroundStyle(Ink.secondary)
                            .contentTransition(.numericText())
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Ink.faint)
                        Capsule()
                            .fill(st.daThanhThao ? Palette.dung : Palette.accent)
                            .frame(width: max(st.lan > 0 ? 4 : 0, geo.size.width * st.thanhThao))
                    }
                }
                .frame(height: 4)
                .animation(Motion.smooth, value: st.thanhThao)
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .modifier(ZoomSource(id: ma))
        .accessibilityElement(children: .combine)
    }
}
