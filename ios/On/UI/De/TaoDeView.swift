import OnCore
import SwiftUI

/// Tạo đề: chọn chế độ (Ôn tổng CV 7991 / Theo dạng) → server lập khung tức thì → đổi dạng từng ô → chọn model → Sinh.
struct TaoDeView: View {
    let model: AppModel

    enum Mode: String, CaseIterable { case tong = "Ôn tổng", dang = "Theo dạng" }
    private struct OEdit: Identifiable { let index: Int; var id: Int { index } }

    private let kit = DeKit.shared
    @State private var mode: Mode = .tong
    @State private var chon: Set<String> = []
    @State private var soCau: [String: Int] = ["TN": 5, "DS": 0, "TLN": 0, "TL": 0]
    @State private var khung: Khung?
    @State private var dangLap = false
    @State private var dangSinh = false
    @State private var loi: String?
    @State private var seed = 11
    @State private var suaO: OEdit?
    @State private var chonDang = false
    @State private var khoiTao = false
    /// Mã của lần lập khung mới nhất: kết quả của lần cũ (đã đổi chế độ/bấm lại) bị bỏ.
    @State private var lanLap = 0

    private var vang: Set<String> { kit.vang(model.goi) }

    var body: some View {
        ScrollViewReader { proxy in
            scroll
                .onChange(of: khung?.id) { _, new in
                    guard new != nil, model.options.mock, model.options.screen == .khung else { return }
                    Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        withAnimation(Motion.smooth) { proxy.scrollTo("khung", anchor: .top) }
                    }
                }
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                modePicker
                if mode == .tong { tongInfo } else { dangConfig }
                if let loi {
                    ErrorLine(text: loi)
                    if mode == .tong, khung == nil, !dangLap {
                        Button("Thử lại") { Task { await lap() } }
                            .buttonStyle(QuietButtonStyle(compact: true))
                    }
                }
                if mode == .tong, khung == nil, dangLap {
                    HStack(spacing: Space.s) {
                        ProgressView()
                        Text("Đang lập khung đề…").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.l)
                    .accessibilityElement(children: .combine)
                }
                if let k = khung {
                    khungView(k).id("khung")
                    modelRow
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle("Tạo đề")
        .deScreen(large: true)
        .sheet(item: $suaO) { e in
            Group {
            if let k = khung, e.index < k.o.count {
                DangChonMotSheet(goi: model.goi, vang: vang, loai: k.o[e.index].loai, hienTai: k.o[e.index].dang) { ma in
                    // Khung có thể đã được lập lại (ngắn hơn) trong lúc sheet mở: đọc lại bản hiện tại, kiểm chỉ số.
                    guard let g = model.goi, var cur = khung, e.index < cur.o.count else { return }
                    cur.o[e.index] = cur.o[e.index].doiDang(ma, goi: g)
                    withAnimation(Motion.smooth) { khung = cur }
                }
                .presentationDetents([.large])
            }
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
        .sheet(isPresented: $chonDang) {
            Group {
            DangChonNhieuSheet(goi: model.goi, vang: vang, chon: $chon)
                .presentationDetents([.large])
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
        .task { await khoiTaoMan() }
        .onChange(of: mode) { _, new in
            lanLap += 1   // hủy hiệu lực lần lập khung đang chờ của chế độ cũ
            dangLap = false
            withAnimation(Motion.smooth) { khung = nil; loi = nil }
            if new == .tong { Task { await lap() } }
        }
    }

    // MARK: Chế độ

    private var modePicker: some View {
        ChonDoan(nhan: "Chế độ", muc: Mode.allCases.map { ($0, $0.rawValue) }, chon: $mode)
    }

    private var tongInfo: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Đề cuối kỳ đúng cấu trúc của Bộ")
                .font(TypeScale.headline)
            Text("12 câu trắc nghiệm, 2 câu đúng/sai, 4 câu trả lời ngắn, 3 câu tự luận, làm trong 90 phút. Dạng được chọn theo phạm vi thi và tần suất trong đề thật.")
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deCard()
    }

    private var dangConfig: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack {
                    SectionLabel(text: "Dạng đã chọn: \(chon.count)")
                    Spacer()
                    Button("Chọn dạng") { chonDang = true }
                        .font(TypeScale.calloutStrong)
                        .frame(minHeight: Size.tap)
                        .contentShape(Rectangle())
                }
                if chon.isEmpty {
                    Text("Chưa chọn dạng nào. Chạm \"Chọn dạng\" hoặc dùng nhóm dạng vàng.")
                        .font(TypeScale.callout)
                        .foregroundStyle(Ink.secondary)
                } else {
                    FlowChips(items: chon.sorted { DeKit.soMa($0) < DeKit.soMa($1) }, vang: vang)
                }
                if !vang.isEmpty, chon != vang {
                    Button {
                        Haptics.select()
                        withAnimation(Motion.snappy) { chon = vang }
                    } label: { Label { Text("Dùng nhóm dạng vàng (\(vang.count))") } icon: { Ico(.starFill) } }
                        .buttonStyle(QuietButtonStyle(compact: true))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .deCard()

            VStack(alignment: .leading, spacing: Space.s) {
                SectionLabel(text: "Số câu mỗi loại")
                ForEach(LoaiTen.thuTu, id: \.self) { l in
                    HStack {
                        Text(LoaiTen.ten(l)).font(TypeScale.body)
                        Spacer()
                        Text("\(soCau[l] ?? 0)")
                            .font(TypeScale.number)
                            .contentTransition(.numericText(value: Double(soCau[l] ?? 0)))
                            .animation(Motion.snappy, value: soCau[l])
                            .frame(width: 30, alignment: .trailing)
                        BuocSo(nhan: LoaiTen.ten(l), so: Binding(get: { soCau[l] ?? 0 }, set: { soCau[l] = $0 }), khoang: 0...20)
                            .labelsHidden()
                    }
                }
            }
            .deCard()

            Button { Task { await lap() } } label: {
                HStack(spacing: Space.s) {
                    if dangLap { ProgressView().tint(Palette.onAccent) }
                    Text(khung == nil ? "Lập khung" : "Lập lại khung")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(chon.isEmpty || dangLap || soCau.values.reduce(0, +) == 0)
        }
    }

    // MARK: Khung

    private func khungView(_ k: Khung) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(k.ten).font(TypeScale.title).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Space.s)
                    if mode == .tong {
                        Button {
                            Haptics.select()
                            seed += 1
                            Task { await lap() }
                        } label: {
                            Ico(.refresh, size: 20, weight: .medium)
                                .frame(width: Size.tap, height: Size.tap)
                        }
                        .accessibilityLabel("Lập lại khung")
                    }
                }
                Text("\(k.o.count) câu, \(k.thoiGian) phút, \(SoVN.diem(k.tongDiem)) điểm")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .contentTransition(.numericText())
            }
            ForEach(k.theoPhan) { phan in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 1) {
                            SectionLabel(text: LoaiTen.phan(phan.loai))
                            Text(LoaiTen.ten(phan.loai)).font(TypeScale.headline)
                        }
                        Spacer()
                        Text("\(phan.ds.count) câu, \(SoVN.diem(phan.ds.reduce(0) { $0 + ($1.o.diem ?? 0) })) điểm")
                            .font(TypeScale.caption)
                            .foregroundStyle(Ink.secondary)
                            .monospacedDigit()
                    }
                    .padding(.bottom, Space.s)
                    VStack(spacing: 0) {
                        ForEach(Array(phan.ds.enumerated()), id: \.element.index) { n, item in
                            if n > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline) }
                            oRow(n + 1, item.index, item.o)
                        }
                    }
                    .deCard(padding: Space.m)
                }
            }
            if let luat = k.luat, !luat.isEmpty {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        ForEach(luat, id: \.self) { l in
                            Text("• " + l).font(TypeScale.caption).foregroundStyle(Ink.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Space.xs)
                } label: {
                    Text("Luật chọn dạng").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func oRow(_ stt: Int, _ index: Int, _ o: KhungO) -> some View {
        Button {
            Haptics.tap()
            suaO = OEdit(index: index)
        } label: {
            HStack(alignment: .top, spacing: Space.m) {
                Text("\(stt)")
                    .font(TypeScale.mono)
                    .foregroundStyle(Ink.tertiary)
                    .frame(width: 28, alignment: .trailing)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(o.dang)
                            .font(TypeScale.mono)
                            .foregroundStyle(Palette.accent)
                        if vang.contains(o.dang) { VangStar() }
                        if let pv = o.phamVi { PhamViChip(phamVi: pv) }
                    }
                    Text(o.tenDang ?? o.dang)
                        .font(TypeScale.callout)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 4) {
                        if let ys = o.mucY, !ys.isEmpty {
                            ForEach(Array(ys.enumerated()), id: \.offset) { _, m in MucChip(muc: m) }
                        } else if let m = o.muc {
                            MucChip(muc: m)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Ico(.chevronUpDown, size: 13.8, weight: .semibold)
                    .foregroundStyle(Ink.tertiary)
                    .padding(.top, 4)
            }
            .padding(.vertical, Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Đổi dạng của câu này")
    }

    private var modelRow: some View {
        HStack {
            Text("Ra đề bằng").font(TypeScale.body)
            Spacer()
            Menu {
                ForEach(model.raDeModels) { m in
                    Button {
                        model.settings.modelRaDe = m.id
                        Haptics.select()
                    } label: {
                        if m.id == model.raDeModelID { Label { Text(m.ten) } icon: { Ico(.check) } } else { Text(m.ten) }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(model.raDeModels.first(where: { $0.id == model.raDeModelID })?.ten ?? "Model")
                        .font(TypeScale.caption.weight(.semibold))
                    Ico(.chevronUpDown, size: 11.2, weight: .semibold)
                }
                .foregroundStyle(Ink.secondary)
                .padding(.horizontal, Space.m)
                .frame(height: Size.send)
                .background(Ink.wash, in: Capsule())
                .frame(minHeight: Size.tap)
                .contentShape(Rectangle())
            }
            .disabled(model.raDeModels.isEmpty)
        }
        .deCard(padding: Space.m)
    }

    private var bottomBar: some View {
        Group {
            if khung != nil {
                Button { Task { await sinh() } } label: {
                    HStack(spacing: Space.s) {
                        if dangSinh { ProgressView().tint(Palette.onAccent) }
                        Label { Text("Sinh đề") } icon: { Ico(.wand) }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(dangSinh)
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.s)
            }
        }
    }

    // MARK: Hành động

    private func khoiTaoMan() async {
        guard !khoiTao else { return }
        khoiTao = true
        await kit.loadMucLuc(model: model)
        chon = vang
        if model.options.mock, model.options.screen == .taode {
            mode = .dang
            return
        }
        if mode == .tong { await lap() }
    }

    private func lap() async {
        lanLap += 1
        let toi = lanLap
        let cheDo = mode
        dangLap = true
        loi = nil
        defer { if toi == lanLap { dangLap = false } }
        do {
            let ma = cheDo == .dang ? chon.sorted() : []
            let sc = cheDo == .dang ? soCau.filter { $0.value > 0 } : [:]
            let k = try await kit.api(for: model).khung(mon: model.mon.rawValue, cheDo: cheDo == .tong ? "tong" : "dang", ma: ma, soCau: sc, seed: seed)
            // Đã đổi chế độ hoặc có lần lập mới hơn trong lúc chờ: bỏ kết quả cũ.
            guard toi == lanLap, cheDo == mode else { return }
            withAnimation(Motion.smooth) { khung = k }
        } catch {
            guard toi == lanLap, cheDo == mode else { return }
            withAnimation { loi = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
        }
    }

    private func sinh() async {
        guard let k = khung else { return }
        dangSinh = true
        loi = nil
        defer { dangSinh = false }
        do {
            let run = try await kit.start(.raDe(model: model.raDeModelID, khung: k), ten: k.ten, model: model)
            Haptics.tap()
            model.open(.job(run.id))
        } catch {
            withAnimation { loi = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
        }
    }
}

/// Dãy chip mã dạng tự xuống dòng.
struct FlowChips: View {
    let items: [String]
    let vang: Set<String>

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { ma in
                HStack(spacing: 4) {
                    if vang.contains(ma) { VangStar(size: 9) }
                    Text(ma).font(TypeScale.mono)
                }
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, 9)
                .frame(minHeight: 26)
                .background(Palette.accent.opacity(0.12), in: Capsule())
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0, x + sz.width > w { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: maxX, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > bounds.minX, x + sz.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}

extension DeKit {
    /// Khóa sắp xếp mã dạng: C5.3 → (5, 3); mã ngoài khung C5.n1 xếp cuối chương.
    nonisolated static func soMa(_ ma: String) -> Int {
        let parts = ma.dropFirst().split(separator: ".")
        let c = Int(parts.first ?? "") ?? 99
        let d = parts.count > 1 ? (Int(parts[1]) ?? 99) : 0
        return c * 1000 + d
    }
}
