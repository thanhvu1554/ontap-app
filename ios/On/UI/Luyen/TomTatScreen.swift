import OnCore
import SwiftUI

/// Trang 80/20 của một chương: đọc như thẻ ghi nhớ, cuộn được, dùng làm "ôn nhanh trước giờ thi".
struct TomTatScreen: View {
    @Bindable var model: AppModel
    let cd: String

    var body: some View {
        ScrollView {
            if let goi = model.goi, let tt = goi.tomTat?[cd] {
                LazyVStack(alignment: .leading, spacing: Space.l) {
                    head(tt, goi)
                    if let mot = tt.motCau, !mot.isEmpty { motCau(mot) }
                    if let cot = tt.cotLoi, !cot.isEmpty { cotLoi(cot) }
                    if let cong = tt.congThucVang, !cong.isEmpty { congThuc(cong) }
                    dangSection(tt, goi)
                    if let bo = tt.boQua, !bo.isEmpty { boQua(bo) }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, Space.xxxl)
                .animation(Motion.smooth, value: model.luyen.onlyGold)
            } else if model.goi == nil {
                ProgressView("Đang tải…").padding(.top, 80)
            } else {
                ContentUnavailableView {
                    Label { Text("Chưa có tóm tắt 80/20") } icon: { Ico(.starSlash, size: 44) }
                } description: {
                    Text("Chương này chưa có tóm tắt. Xem kiến thức từng dạng ở màn chương.")
                }
                    .padding(.top, 60)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Tóm tắt \(cd)")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Phần đầu

    private func head(_ tt: TomTat, _ goi: GoiDuLieu) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                QuestionChip(text: cd, tone: .accent)
                ScopeChip(muc: goi.phamVi.chuong[cd]?.muc ?? "trong_tam")
                HStack(spacing: 3) {
                    Ico(.starFill, size: 12.5).foregroundStyle(Palette.vang)
                    Text("\(goi.soDangVang(cd)) dạng vàng").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                }
            }
            Text(tt.ten ?? goi.taxonomy[cd]?.ten ?? cd)
                .font(TypeScale.largeTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Ôn nhanh 80/20")
                .font(TypeScale.callout).foregroundStyle(Ink.secondary)
        }
    }

    private func motCau(_ s: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Một câu", symbol: "quote.opening")
            MathView(s, style: MathStyle(serif: true, size: "large"))
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.accent.opacity(0.25), lineWidth: Stroke.hairline))
    }

    private func cotLoi(_ items: [String]) -> some View {
        LuyenCard {
            VStack(alignment: .leading, spacing: Space.m) {
                SectionLabel(text: "Cốt lõi", symbol: "scope")
                MathView(items.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"),
                         style: MathStyle(size: "body", steps: true))
            }
        }
    }

    private func congThuc(_ items: [String]) -> some View {
        LuyenCard {
            VStack(alignment: .leading, spacing: Space.m) {
                SectionLabel(text: "Công thức vàng", symbol: "function")
                MathView(items.map(Self.hienCongThuc).joined(separator: "\n"), style: .formulaCards)
            }
        }
    }

    /// Công thức đứng một mình trên dòng thì vẽ dạng trình bày giữa dòng; có chữ đi kèm thì để nguyên.
    static func hienCongThuc(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("$"), t.hasSuffix("$"), !t.hasPrefix("$$"), t.filter({ $0 == "$" }).count == 2 {
            return "$$\(t.dropFirst().dropLast())$$"
        }
        return t
    }

    // MARK: Các dạng

    private func dangSection(_ tt: TomTat, _ goi: GoiDuLieu) -> some View {
        let all = tt.dang ?? []
        let shown = model.luyen.onlyGold ? all.filter { $0.hangToanDe == .vang } : all
        return VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                SectionLabel(text: "Các dạng theo thứ tự ưu tiên", symbol: "list.number")
                Spacer()
            }
            HStack {
                GoldFilterChip(store: model.luyen)
                Spacer()
            }
            ForEach(shown) { d in
                dangCard(d, goi)
            }
            if shown.isEmpty {
                Text("Chương này không có dạng vàng.").font(TypeScale.callout).foregroundStyle(Ink.secondary)
            }
        }
    }

    private func dangCard(_ d: DangTomTat, _ goi: GoiDuLieu) -> some View {
        var md = (d.chot ?? []).prefix(3).enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        if let m = d.meo, !m.isEmpty { md += "\n@tip " + m }
        if let b = d.bay, !b.isEmpty { md += "\n@trap " + b }
        return LuyenCard {
            VStack(alignment: .leading, spacing: Space.m) {
                Button {
                    Haptics.tap()
                    model.open(.dang(d.ma))
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: Space.s) {
                            Text(d.ma)
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundStyle(Palette.accent)
                            HangBadge(hang: d.hangToanDe, compact: true)
                            Spacer(minLength: 0)
                            if let n = d.deThat, n > 0 {
                                Text("ra \(n) lần").font(TypeScale.caption).foregroundStyle(Ink.tertiary)
                            }
                            Ico(.chevronRight, size: 15, weight: .semibold).foregroundStyle(Ink.tertiary)
                        }
                        Text(goi.tenDang(d.ma) ?? d.ma)
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if !md.isEmpty { MathView(md, style: MathStyle(size: "small", steps: true)) }
            }
        }
    }

    private func boQua(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Có thể bỏ qua nếu thiếu thời gian", symbol: "arrow.uturn.down")
            MathView(items.map { "- " + $0 }.joined(separator: "\n"), style: .muted)
        }
        .padding(.top, Space.s)
    }
}
