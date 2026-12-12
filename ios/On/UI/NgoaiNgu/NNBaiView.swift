import SwiftUI

/// Màn một bài: giới thiệu, thẻ từng mục (chữ, cách đọc, mẹo, ví dụ song ngữ Việt/Anh), thanh kính nổi ở đáy.
struct NNBaiView: View {
    @Bindable var model: AppModel
    let lang: String
    let id: String

    private var nn: NgoaiNguStore { model.nn }

    var body: some View {
        Group {
            if let bai = nn.bai(lang, id), bai.cau != nil {
                NNNgheView(model: model, bai: bai)
            } else if let bai = nn.bai(lang, id), bai.noi != nil {
                NNNoiView(model: model, bai: bai)
            } else if let bai = nn.bai(lang, id) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        header(bai)
                        ForEach(bai.muc) { m in
                            NNMucCard(nn: nn, lang: lang, dang: bai.dang, muc: m)
                        }
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.top, Space.s)
                    .padding(.bottom, 96)
                }
                .safeAreaInset(edge: .bottom) { bottomBar(bai) }
                .onAppear { nn.prefetch(bai) }
            } else {
                ProgressView().padding(.top, 80)
            }
        }
        .background { NenVuon() }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ bai: NNBai) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                Text(bai.cap)
                    .font(TypeScale.micro).tracking(0.6)
                    .foregroundStyle(Palette.accent)
                    .padding(.horizontal, Space.s).padding(.vertical, 4)
                    .background(Palette.accent.opacity(0.12), in: Capsule())
                Text(bai.nhom)
                    .font(TypeScale.caption.weight(.semibold)).foregroundStyle(Ink.tertiary)
            }
            Text(bai.ten)
                .font(TypeScale.largeTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let gt = bai.gioiThieu, !gt.isEmpty {
                LuyenCard {
                    NNRichText(text: gt)
                        .font(TypeScale.callout)
                        .foregroundStyle(Palette.ink)
                }
            }
        }
        .padding(.bottom, Space.xs)
    }

    private func bottomBar(_ bai: NNBai) -> some View {
        GlassEffectContainer(spacing: Space.m) {
            HStack(spacing: Space.m) {
                Button {
                    nn.doiTocDo()
                } label: {
                    Text(nn.rate == 1 ? "1×" : (nn.rate == 0.75 ? "¾×" : "½×"))
                        .font(TypeScale.calloutStrong.monospacedDigit())
                        .contentTransition(.numericText())
                        .frame(width: 50, height: 50)
                }
                .buttonStyle(.plain)
                .kinh(.regular.interactive(), in: .circle)
                .accessibilityLabel("Tốc độ đọc")

                if bai.dang != "ngu_phap", bai.dang != "hoi_thoai" {
                    Button {
                        Haptics.tap()
                        model.open(.nnVe(lang, bai.id))
                    } label: {
                        Ico(.pencil, size: 22.5, weight: .semibold)
                            .frame(width: 50, height: 50)
                    }
                    .buttonStyle(.plain)
                    .kinh(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Tập viết")
                }

                Button {
                    Haptics.tap()
                    model.open(.nnLuyen(lang, bai.id))
                } label: {
                    Label { Text("Luyện bài này") } icon: { Ico(.play) }
                        .font(TypeScale.headline)
                        .foregroundStyle(Palette.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(.plain)
                .kinh(.regular.tint(Palette.accent).interactive(), in: .capsule)
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.bottom, Space.s)
        .animation(Motion.snappy, value: nn.rate)
    }
}

/// Thẻ một mục.
struct NNMucCard: View {
    let nn: NgoaiNguStore
    let lang: String
    let dang: String
    let muc: NNMuc

    var body: some View {
        LuyenCard(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.m) {
                if let cap = muc.capDoi {
                    HStack(alignment: .top, spacing: Space.s) {
                        ForEach(Array(cap.enumerated()), id: \.offset) { i, v in
                            capHalf(v)
                            if i == 0 { Text("≠").font(TypeScale.title).foregroundStyle(Ink.tertiary).padding(.top, Space.s) }
                        }
                    }
                } else {
                    dauMuc
                    if let g = muc.ghiChu, !g.isEmpty {
                        HStack(alignment: .top, spacing: Space.s) {
                            Ico(.bulb, size: 16.2, weight: .semibold)
                                .foregroundStyle(Palette.accent)
                                .padding(.top, 2)
                            NNRichText(text: g)
                                .font(TypeScale.callout)
                                .foregroundStyle(Ink.secondary)
                        }
                    }
                    ForEach(Array((muc.viDu ?? []).enumerated()), id: \.offset) { _, v in
                        NNViDuRow(nn: nn, lang: lang, v: v)
                    }
                }
            }
        }
    }

    private var dauMuc: some View {
        let lon = dang == "chu_cai" || dang == "kanji"
        // bài từ vựng, ngữ pháp: tên mục dài nên cách dùng xuống dòng dưới
        let bo = lon || dang == "phat_am" ? AnyLayout(HStackLayout(spacing: Space.m)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        return HStack(spacing: Space.m) {
            bo {
            Text(muc.chu)
                .font(lon ? .system(size: 40, weight: .medium) : .on(size: 20, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .lineLimit(lon ? 1 : 3)
                .minimumScaleFactor(0.6)
                .frame(minWidth: lon ? 64 : nil, alignment: .leading)
            if let doc = muc.doc {
                Text(doc)
                    .font(.on(size: lon ? 20 : 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            }
            Spacer(minLength: 0)
            NNPlayButton(nn: nn, lang: lang, name: muc.au, size: 44)
        }
    }

    private func capHalf(_ v: NNViDu) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Space.s) {
                NNPlayButton(nn: nn, lang: lang, name: v.au, size: 36)
                Text(v.chu).font(.on(size: 20, weight: .semibold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            if let d = v.doc { Text(d).font(TypeScale.caption).foregroundStyle(Palette.accent) }
            Text(v.nghia).font(TypeScale.callout).foregroundStyle(Palette.ink)
            if let en = v.en { Text(en).font(TypeScale.caption.italic()).foregroundStyle(Ink.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Một dòng ví dụ: ▶ từ · cách đọc · nghĩa Việt · nghĩa Anh (▶ tiếng Anh).
struct NNViDuRow: View {
    let nn: NgoaiNguStore
    let lang: String
    let v: NNViDu

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Rectangle().fill(Palette.rule).frame(height: Stroke.hairline).padding(.bottom, Space.xs)
            HStack(spacing: Space.m) {
                NNPlayButton(nn: nn, lang: lang, name: v.au, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text(v.chu).font(.on(size: 19, weight: .semibold)).foregroundStyle(Palette.ink)
                        if let d = v.doc { Text(d).font(TypeScale.caption).foregroundStyle(Ink.tertiary) }
                    }
                    Text(v.nghia).font(TypeScale.callout).foregroundStyle(Palette.ink)
                    if let en = v.en {
                        Button {
                            nn.play("en", v.auEn)
                        } label: {
                            HStack(spacing: 4) {
                                Text(en).font(TypeScale.callout.italic())
                                Ico(sf: nn.playing == v.auEn && v.auEn != nil ? "speaker.wave.2.fill" : "speaker.wave.1", size: 13.8)
                                    .symbolEffect(.variableColor.iterative, isActive: nn.playing == v.auEn && v.auEn != nil)
                            }
                            .foregroundStyle(Ink.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Nghe tiếng Anh: \(en)")
                    }
                }
                Spacer(minLength: 0)
                if lang == "en" { NNNutCham(nn: nn, v: v) }
            }
        }
    }
}

/// Nút ▶ hình tròn bằng kính; khi đang phát thì sóng âm chạy.
struct NNPlayButton: View {
    let nn: NgoaiNguStore
    let lang: String
    let name: String?
    var size: CGFloat = 40

    var body: some View {
        if let name {
            let on = nn.playing == name
            Button {
                Haptics.tap()
                nn.play(lang, name)
            } label: {
                Ico(sf: on ? "speaker.wave.2.fill" : "play.fill", size: (size * 0.36) * 1.25, weight: .semibold)
                    .foregroundStyle(Palette.accent)
                    .symbolEffect(.variableColor.iterative, isActive: on)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: size, height: size)
            }
            .buttonStyle(.plain)
            .kinh(.regular.tint(Palette.accent.opacity(on ? 0.22 : 0.08)).interactive(), in: .circle)
            .accessibilityLabel("Nghe")
        }
    }
}

/// Markdown nội dòng (**đậm**), giữ xuống dòng.
struct NNRichText: View {
    let text: String

    var body: some View {
        let opts = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let a = (try? AttributedString(markdown: text, options: opts)) ?? AttributedString(text)
        Text(a).fixedSize(horizontal: false, vertical: true)
    }
}
