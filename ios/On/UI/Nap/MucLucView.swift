import OnCore
import SwiftUI

/// Mục lục kiến thức thi: văn bản server sinh (cũng là cái bot dùng), vẽ lại theo chương và dạng; ★ dạng vàng tô màu nhấn.
struct MucLucView: View {
    let model: AppModel
    private let kit = DeKit.shared
    @State private var chiVang = false

    private var doc: MucLucDoc? { kit.mucluc }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Mục lục kiến thức thi")
                        .font(TypeScale.largeTitle)
                        .foregroundStyle(Palette.ink)
                    if doc != nil {
                        Text("Số bên phải mỗi dạng là số lần ra trong đề thật. ★ là dạng vàng 80/20, nên ôn trước. Chạm một dạng để mở.")
                            .font(TypeScale.caption)
                            .foregroundStyle(Ink.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let d = doc {
                    HStack(spacing: Space.s) {
                        stat("\(d.chuong.count)", "chương")
                        stat("\(d.soDang)", "dạng")
                        stat("\(d.soVang)", "dạng vàng", accent: true)
                    }
                    Toggle(isOn: $chiVang.animation(Motion.smooth)) {
                        Label("Chỉ dạng vàng", systemImage: "star.fill").font(TypeScale.callout)
                    }
                    .tint(Palette.accent)
                    ForEach(d.chuong) { c in
                        let dang = chiVang ? c.dang.filter(\.vang) : c.dang
                        if !dang.isEmpty { chuong(c, dang) }
                    }
                } else if let loi = kit.muclucLoi {
                    ErrorLine(text: loi)
                    Button("Thử lại") { Task { await kit.loadMucLuc(model: model) } }
                        .buttonStyle(QuietButtonStyle(compact: true))
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, Space.xxl)
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .refreshable { await kit.loadMucLuc(model: model) }
        .navigationTitle("Mục lục thi")
        .deScreen()
        .task { await kit.loadMucLuc(model: model) }
    }

    private func stat(_ n: String, _ label: String, accent: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(n)
                .font(Font.system(.title, design: .serif, weight: .semibold).monospacedDigit())
                .foregroundStyle(accent ? Palette.accent : Palette.ink)
            Text(label).font(TypeScale.caption).foregroundStyle(Ink.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.m)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
    }

    private func chuong(_ c: MucLucChuong, _ dang: [MucLucDang]) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(c.cd).font(TypeScale.headline).foregroundStyle(Palette.accent)
                    Text(c.ten).font(TypeScale.headline).foregroundStyle(Palette.ink).lineLimit(2)
                }
                HStack(spacing: Space.s) {
                    Text(c.phamVi)
                        .font(TypeScale.micro)
                        .foregroundStyle(c.phamVi.hasPrefix("Trọng") ? Palette.accent : Ink.secondary)
                    if !c.sgk.isEmpty { Text("SGK bài \(c.sgk)").font(.caption2).foregroundStyle(Ink.tertiary) }
                }
            }
            .padding(.horizontal, Space.xs)
            VStack(spacing: 0) {
                ForEach(Array(dang.enumerated()), id: \.element.id) { i, d in
                    if i > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline) }
                    Button {
                        Haptics.tap()
                        model.open(.dang(d.ma))
                    } label: {
                        HStack(alignment: .top, spacing: Space.m) {
                            HStack(spacing: 3) {
                                if d.vang { VangStar(size: 10) } else { Color.clear.frame(width: 10, height: 1) }
                                Text(d.ma)
                                    .font(TypeScale.mono.weight(d.vang ? .bold : .semibold))
                                    .foregroundStyle(d.vang ? Palette.accent : Ink.secondary)
                            }
                            .frame(width: 76, alignment: .leading)
                            .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(d.ten)
                                    .font(TypeScale.callout.weight(d.vang ? .medium : .regular))
                                    .foregroundStyle(Palette.ink)
                                    .multilineTextAlignment(.leading)
                                if let r = d.phamViRieng {
                                    Text(r).font(TypeScale.micro).foregroundStyle(Ink.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(d.deThat)")
                                .font(TypeScale.number)
                                .foregroundStyle(d.deThat > 0 ? Palette.ink : Ink.tertiary)
                                .frame(minWidth: 18, alignment: .trailing)
                        }
                        .padding(.horizontal, Space.m)
                        .padding(.vertical, Space.s + 1)
                        .frame(minHeight: Size.tap)
                        .background(d.vang ? Palette.accent.opacity(0.07) : Color.clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
        }
    }
}
