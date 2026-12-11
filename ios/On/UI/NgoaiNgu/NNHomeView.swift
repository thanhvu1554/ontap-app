import SwiftUI

/// Màn Ngoại ngữ: hero theo ngôn ngữ (gradient + chữ lớn mờ), bộ chọn ngôn ngữ Liquid Glass, "Ôn hôm nay", danh sách bài.
struct NNHomeView: View {
    @Bindable var model: AppModel
    @Namespace private var glassNS

    private var nn: NgoaiNguStore { model.nn }
    private var vuon: Bool { ThemeState.shared.laVuon }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.m) {
                if let L = nn.current {
                    hero(L)
                    if !nn.denHan(nn.lang).isEmpty { onHomNay }
                    if let gd = L.giaiDoan, !gd.isEmpty {
                        NNLoTrinh(model: model, gds: gd).id(nn.lang)
                    } else {
                        danhSach(L)
                    }
                } else if let loi = nn.loi {
                    PlaceholderScreen(title: "Chưa tải được", symbol: "wifi.exclamationmark", detail: loi, note: nil,
                                      retry: { Task { await nn.load(base: model.settings.baseURL) } }, embedded: true)
                        .padding(.top, Space.xxl)
                } else {
                    ProgressView().padding(.top, 80)
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xxl)
            .animation(Motion.smooth, value: nn.lang)
        }
        .background { NenVuon() }
        .navigationTitle("Ngoại ngữ")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await nn.load(base: model.settings.baseURL) }
        .task { if nn.data.isEmpty { await nn.load(base: model.settings.baseURL) } }
    }

    // MARK: Hero

    private func hero(_ L: NNLang) -> some View {
        let st = NNLangStyle.of(nn.lang)
        let (thuoc, tong) = nn.soThuoc(nn.lang)
        return ZStack(alignment: .bottomLeading) {
            // Nền phẳng một màu theo ngôn ngữ; chữ đặc trưng (あ, Ä, Aa) nằm góc dưới phải theo bố cục, không lệch toạ độ cứng.
            Rectangle().fill(st.colors[0])
            Text(st.glyph)
                .font(.on(size: 120, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.16))
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, Space.l)
                .contentTransition(.opacity)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.m) {
                langPicker
                Spacer(minLength: 0)
                Text(L.ten)
                    .font(TypeScale.largeTitle)
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
                HStack(spacing: Space.s) {
                    statChip("\(L.bai.count) bài", symbol: "book.closed")
                    statChip("thuộc \(thuoc)/\(tong)", symbol: "checkmark.seal")
                }
            }
            .padding(Space.l)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: Radius.l, style: .continuous))
    }

    /// Các viên chọn ngôn ngữ: kính trong, viên đang chọn được tô màu, chuyển kiểu "giọt nước".
    private var langPicker: some View {
        GlassEffectContainer(spacing: Space.s) {
            HStack(spacing: Space.s) {
                ForEach(nn.langs, id: \.self) { code in
                    let on = code == nn.lang
                    Button {
                        Haptics.select()
                        withAnimation(Motion.smooth) { nn.lang = code }
                    } label: {
                        Text(nn.data[code]?.ten ?? code)
                            .font(TypeScale.calloutStrong)
                            // kiểu Vườn: viên là khung giấy ngà nên chữ phải là mực, trắng thì mất hút
                            .foregroundStyle(vuon && !on ? Palette.ink : .white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, vuon ? Space.m : Space.l)
                            .frame(minHeight: Size.tap)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .kinh(on ? .regular.tint(vuon ? NNLangStyle.of(code).colors[1] : Color.white.opacity(0.28)).interactive() : .regular.interactive(), in: .capsule)
                    .glassEffectID(code, in: glassNS)
                }
            }
        }
    }

    private func statChip(_ text: String, symbol: String) -> some View {
        Label { Text(text) } icon: { Ico(sf: symbol) }
            .font(TypeScale.caption.weight(.semibold))
            .foregroundStyle(vuon ? Palette.ink : .white)
            .padding(.horizontal, Space.m)
            .padding(.vertical, 6)
            .kinh(.regular, in: .capsule)
    }

    // MARK: Ôn hôm nay

    private var onHomNay: some View {
        let den = nn.denHan(nn.lang).count
        return LuyenCard {
            HStack(spacing: Space.m) {
                ZStack {
                    Circle().fill(Palette.accent.opacity(0.12))
                    Ico(.refresh, size: 25, weight: .semibold)
                        .foregroundStyle(Palette.accent)
                }
                .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ôn hôm nay").font(TypeScale.headline)
                    Text(den == 0 ? "Chưa có mục đến hạn. Học bài mới ở dưới." : "\(den) mục đến hạn ôn")
                        .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                Button("Ôn") {
                    Haptics.tap()
                    model.open(.nnLuyen(nn.lang, nil))
                }
                .buttonStyle(.glassProminent)
                .tint(Palette.accent)
                .controlSize(.large)
                .disabled(den == 0)
            }
        }
    }

    // MARK: Danh sách bài

    private func danhSach(_ L: NNLang) -> some View {
        let groups = Dictionary(grouping: L.bai, by: { "\($0.cap), \($0.nhom)" })
        let order = L.bai.map { "\($0.cap), \($0.nhom)" }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return VStack(alignment: .leading, spacing: Space.s) {
            ForEach(order, id: \.self) { g in
                SectionLabel(text: g)
                    .padding(.top, Space.m)
                    .padding(.leading, Space.xs)
                ForEach(groups[g] ?? []) { b in
                    NNBaiRow(model: model, bai: b)
                }
            }
        }
    }
}

/// Một hàng bài: số thứ tự serif, tên, số mục, vòng tiến độ.
struct NNBaiRow: View {
    let model: AppModel
    let bai: NNBai

    var body: some View {
        let p = model.nn.tienDo(bai)
        Button {
            Haptics.tap()
            model.open(.nnBai(bai.ngonNgu, bai.id))
        } label: {
            HStack(spacing: Space.m) {
                Ico(bai.ico, size: 24, weight: .semibold)
                    .foregroundStyle(Palette.accent)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(bai.ten)
                        .font(.on(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    Text("\(model.nn.units(bai).count) mục")
                        .font(TypeScale.caption).foregroundStyle(Ink.secondary)
                }
                Spacer(minLength: Space.s)
                ProgressRing(progress: p, size: 40)
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
            .surface()
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
    }
}
