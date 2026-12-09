import OnCore
import SwiftUI

enum DangTab: String, CaseIterable, Identifiable {
    case tam = "8020", kienThuc = "kienthuc", luyen = "luyen", deThat = "dethat"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .tam: return "80/20"
        case .kienThuc: return "Kiến thức"
        case .luyen: return "Luyện"
        case .deThat: return "Đề thật"
        }
    }
}

/// Màn một dạng: header + bốn tab (80/20 mặc định, Kiến thức, Luyện, Đề thật). "Hỏi bot" ở thanh trên mọi tab.
/// Cuối mỗi tab có nút sang dạng trước/sau trong chương (đổi tại chỗ, không chồng thêm màn).
struct DangScreen: View {
    @Bindable var model: AppModel
    /// Dạng mở từ thẻ (giữ cho zoom transition khi quay lại).
    private let goc: String
    @State private var ma: String
    @State private var tab: DangTab
    @State private var session = PracticeSession()
    @Namespace private var tabNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: AppModel, ma: String) {
        self.model = model
        self.goc = ma
        _ma = State(initialValue: ma)
        let start = model.luyen.startTab.flatMap(DangTab.init(rawValue:)) ?? .tam
        _tab = State(initialValue: start)
    }

    private var goi: GoiDuLieu? { model.goi }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                header
                tabBar
                Divider().overlay(Palette.rule)
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.xl) {
                        Color.clear.frame(height: 0).id("dang-top")
                        Group {
                            switch tab {
                            case .tam: Tab8020(model: model, ma: ma)
                            case .kienThuc:
                                KienThucTab(model: model, ma: ma,
                                            onJump: { id in
                                                withAnimation(Motion.respecting(reduceMotion, Motion.smooth)) {
                                                    proxy.scrollTo(id, anchor: .top)
                                                }
                                            },
                                            onLuyen: { chonTab(.luyen) })
                            case .luyen: LuyenTab(model: model, ma: ma, session: session)
                            case .deThat: DeThatTab(model: model, ma: ma)
                            }
                        }
                        .id("\(tab.rawValue)|\(ma)")
                        .transition(.opacity)
                        if let goi {
                            DangKeBar(goi: goi, ma: ma, chiVang: model.luyen.onlyGold) { m in
                                doiDang(m)
                                proxy.scrollTo("dang-top", anchor: .top)
                            }
                            .padding(.top, Space.s)
                        }
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.bottom, Space.xxl)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle(ma)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.tap()
                    model.askBot(ma: ma, text: "Giải thích dạng \(ma) (\(goi?.tenDang(ma) ?? ma)) thật ngắn, rồi cho mình một câu luyện nhé.")
                } label: {
                    Label("Hỏi bot", systemImage: "bubble.left")
                        .labelStyle(.titleAndIcon)
                        .font(TypeScale.calloutStrong)
                }
                .tint(Palette.accent)
                .accessibilityHint("Mở chat với bot, kèm bối cảnh dạng này")
            }
        }
        .modifier(ZoomDestination(id: goc))
        .task(id: ma) { await model.luyen.loadBank(ma) }
    }

    private func chonTab(_ t: DangTab) {
        guard t != tab else { return }
        Haptics.select()
        withAnimation(Motion.snappy) { tab = t }
    }

    /// Sang dạng khác ngay trên màn này: phiên luyện mới, giữ tab đang xem.
    private func doiDang(_ m: String) {
        guard m != ma else { return }
        withAnimation(Motion.respecting(reduceMotion, Motion.smooth)) {
            ma = m
            session = PracticeSession()
        }
    }

    // MARK: Đầu trang

    private var header: some View {
        let ra = goi?.soLanRaDeThat(ma) ?? 0
        let tl = goi?.tanSuat[ma]?.theoLoai ?? [:]
        let st = model.tienDo.thongKe(ma)
        return HStack(alignment: .top, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    QuestionChip(text: ma, tone: .accent)
                    HangBadge(hang: goi?.hang(ma))
                    ScopeChip(muc: goi?.phamViDang(ma) ?? "trong_tam")
                }
                Text(goi?.tenDang(ma) ?? ma)
                    .font(.system(.title2, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(ra > 0 ? "Ra \(ra) lần trong đề thật · \(Self.loaiText(tl))" : "Chưa thấy trong đề thật")
                    .font(.footnote).foregroundStyle(Ink.secondary)
            }
            Spacer(minLength: 0)
            ProgressRing(progress: st.thanhThao, size: 48)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.xs)
        .padding(.bottom, Space.m)
    }

    static func loaiText(_ tl: [String: Int]) -> String {
        let parts = ["TN", "DS", "TLN", "TL"].compactMap { k -> String? in
            guard let n = tl[k], n > 0 else { return nil }
            return "\(k == "DS" ? "Đ/S" : k) \(n)"
        }
        return parts.isEmpty ? "chưa phân loại" : parts.joined(separator: " · ")
    }

    // MARK: Thanh tab

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(DangTab.allCases) { t in
                Button {
                    chonTab(t)
                } label: {
                    VStack(spacing: 8) {
                        Text(t.title)
                            .font(.subheadline.weight(tab == t ? .semibold : .regular))
                            .foregroundStyle(tab == t ? Palette.ink : Ink.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity)
                        ZStack {
                            Capsule().fill(Color.clear).frame(height: 2.5)
                            if tab == t {
                                Capsule().fill(Palette.accent).frame(height: 2.5)
                                    .matchedGeometryEffect(id: "tab-underline", in: tabNS)
                            }
                        }
                    }
                    .padding(.top, Space.xs)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == t ? .isSelected : [])
            }
        }
        .padding(.horizontal, Space.l)
    }
}

// MARK: - Tab 80/20

struct Tab8020: View {
    let model: AppModel
    let ma: String

    var body: some View {
        let goi = model.goi
        let dt = goi?.tomTatDang(ma)
        let cd = GoiDuLieu.chuongCua(ma)
        VStack(alignment: .leading, spacing: Space.l) {
            if let dt, let chot = dt.chot, !chot.isEmpty {
                LuyenCard {
                    VStack(alignment: .leading, spacing: Space.m) {
                        HStack {
                            SectionLabel(text: "Chốt trong \(min(3, chot.count)) bước", symbol: "bolt.fill")
                            Spacer()
                            if let hc = dt.hangTrongChuong, hc == .vang, dt.hangToanDe != .vang {
                                QuestionChip(text: "Đầu chương", tone: .accent)
                            }
                        }
                        MathView(markdown(dt), style: MathStyle(size: "large", steps: true))
                    }
                }
            } else {
                LuyenCard {
                    VStack(alignment: .leading, spacing: Space.s) {
                        SectionLabel(text: "80/20", symbol: "star")
                        Text("Dạng này chưa có tóm tắt 80/20. Xem tab Kiến thức hoặc luyện thẳng.")
                            .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                        if let bo = goi?.tomTat?[cd]?.boQua?.first(where: { $0.contains(ma) }) {
                            MathView(bo, style: .muted)
                        }
                    }
                }
            }
            if goi?.tomTat?[cd] != nil {
                Button {
                    Haptics.tap()
                    model.open(.tomTat(cd))
                } label: {
                    HStack(spacing: Space.m) {
                        Image(systemName: "rectangle.stack").font(.system(size: 18)).foregroundStyle(Palette.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tóm tắt cả chương \(cd)").font(TypeScale.calloutStrong).foregroundStyle(Palette.ink)
                            Text("Một câu, cốt lõi, công thức vàng").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.tertiary)
                    }
                    .padding(Space.l)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
                    .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                }
                .buttonStyle(PressScaleStyle(scale: 0.985))
            }
        }
    }

    private func markdown(_ dt: DangTomTat) -> String {
        var s = (dt.chot ?? []).prefix(3).enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        if let meo = dt.meo, !meo.isEmpty { s += "\n@tip " + meo }
        if let bay = dt.bay, !bay.isEmpty { s += "\n@trap " + bay }
        return s
    }
}

// MARK: - Tab Đề thật

struct DeThatTab: View {
    let model: AppModel
    let ma: String

    var body: some View {
        let goi = model.goi
        let cau = goi?.cauThatCuaDang(ma) ?? []
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Câu trong đề thật cùng dạng. Chỉ để xem; bản chép có thể sai chính tả, đáp án không kèm theo.")
                .font(TypeScale.caption).foregroundStyle(Ink.secondary)
            if cau.isEmpty {
                LuyenCard {
                    Text("Chưa có câu thật nào của dạng này trong gói dữ liệu.")
                        .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                }
            }
            ForEach(cau) { c in
                LuyenCard {
                    VStack(alignment: .leading, spacing: Space.m) {
                        HStack(spacing: Space.s) {
                            QuestionChip(text: c.phan == "DS" ? "Đ/S" : c.phan)
                            if let m = c.mucDo { QuestionChip(text: m, tone: .muc(m)) }
                            Spacer(minLength: 0)
                            if let src = c.src {
                                Text(c.trang.map { "\(src) · tr.\($0)" } ?? src)
                                    .font(TypeScale.caption).foregroundStyle(Ink.tertiary)
                            }
                        }
                        MathView(c.tomTat, style: .body)
                        Button {
                            Haptics.tap()
                            model.askBot(ma: ma, cauID: c.id, text: "Giải câu này giúp mình, từng bước theo cách cô giảng (dạng \(ma)):\n\n\(c.tomTat)")
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "bubble.left").font(.system(size: 13))
                                Text("Nhờ bot giải").font(TypeScale.calloutStrong)
                            }
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, Space.m + 2)
                            .frame(height: 36)
                            .background(Palette.accent.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
            }
        }
    }
}
