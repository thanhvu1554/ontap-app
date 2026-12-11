import SwiftUI

/// Một câu luyện.
struct NNCau: Identifiable {
    enum Kieu { case nghe, doc, nghia, cap, noi, viet, dien }
    /// Kiểu tự chấm (không chọn đáp án): nói và viết.
    var tuCham: Bool { kieu == .noi || kieu == .viet }
    let id = UUID()
    let unit: NNUnit
    let kieu: Kieu
    /// Đáp án đúng (trong `opts`); với `noi` là chữ cần đọc.
    let dap: String
    let opts: [String]
    /// mp3 phát cho đề (nghe, cap, nghia).
    let phat: String?
    /// Thứ hiện ở phần nhận xét.
    let hien: NNViDu
}

enum NNBoCau {
    /// Trộn kiểu câu theo loại mục: chữ → nghe/đọc; từ → nghe/nghĩa/nói; cặp → phân biệt.
    static func tao(_ pool: [NNUnit], all: [NNUnit], max: Int) -> [NNCau] {
        pool.shuffled().prefix(max).map { u in
            switch u.loai {
            case .cap:
                let v = u.cap.randomElement() ?? NNViDu(chu: u.chu, nghia: "")
                return NNCau(unit: u, kieu: .cap, dap: v.chu, opts: u.cap.map(\.chu), phat: v.au, hien: v)
            case .chu:
                let k: NNCau.Kieu = Bool.random() ? .nghe : .doc
                let hien = NNViDu(chu: u.chu, doc: u.doc, nghia: "", au: u.au)
                if k == .doc, let d = u.doc {
                    return NNCau(unit: u, kieu: .doc, dap: d, opts: lua(u, all) { $0.doc }, phat: nil, hien: hien)
                }
                return NNCau(unit: u, kieu: .nghe, dap: u.chu, opts: lua(u, all) { $0.chu }, phat: u.au, hien: hien)
            case .tu:
                let hien = NNViDu(chu: u.chu, doc: u.doc, nghia: u.nghia ?? "", en: u.en, au: u.au, auEn: u.auEn)
                // câu ngữ pháp: chủ yếu điền ô trống
                if u.trong != nil, let d = u.dap, Int.random(in: 0..<10) < 7 {
                    return NNCau(unit: u, kieu: .dien, dap: d, opts: ([d] + u.nhieu).shuffled(), phat: nil, hien: hien)
                }
                let dai = u.chu.count > (u.key.hasPrefix("ja:") ? 8 : 14)   // câu dài thì không bắt chép chính tả
                switch [NNCau.Kieu.nghe, .nghia, .nghia, .noi, dai ? .nghe : .viet].randomElement()! {
                case .nghia where u.nghia != nil:
                    return NNCau(unit: u, kieu: .nghia, dap: u.nghia!, opts: lua(u, all) { $0.nghia }, phat: u.au, hien: hien)
                case .noi:
                    return NNCau(unit: u, kieu: .noi, dap: u.chu, opts: [], phat: u.au, hien: hien)
                case .viet:
                    return NNCau(unit: u, kieu: .viet, dap: u.chu, opts: [], phat: u.au, hien: hien)
                default:
                    return NNCau(unit: u, kieu: .nghe, dap: u.chu, opts: lua(u, all) { $0.chu }, phat: u.au, hien: hien)
                }
            }
        }
    }

    private static func lua(_ u: NNUnit, _ all: [NNUnit], _ f: (NNUnit) -> String?) -> [String] {
        guard let dung = f(u) else { return [] }
        // mồi nhử cùng cỡ với đáp án, kẻo lẫn câu dài với từ ngắn là đoán ra ngay
        let khac = Set(all.filter { $0.loai == u.loai }.compactMap(f).filter { $0 != dung })
            .shuffled()
            .sorted { abs($0.count - dung.count) < abs($1.count - dung.count) }
            .prefix(10).shuffled().prefix(3)
        return ([dung] + khac).shuffled()
    }
}

/// Màn luyện: một bài (`baiID`) hoặc ôn các mục đến hạn (`baiID == nil`).
struct NNLuyenView: View {
    @Bindable var model: AppModel
    let lang: String
    let baiID: String?

    @State private var cau: [NNCau] = []
    @State private var i = 0
    @State private var chon: String?
    @State private var dung = 0
    @State private var sai: [NNCau] = []
    @State private var xong = false
    @State private var shakeN = 0
    @State private var rippleN = 0
    @State private var confettiN = 0
    @State private var speech = NNSpeech()
    @State private var noiDung: Bool?
    @State private var go = ""
    @FocusState private var goFocus: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    private var nn: NgoaiNguStore { model.nn }
    private var st: NNLangStyle { .of(lang) }

    var body: some View {
        ZStack {
            NenVuon(bo: false)
            if xong {
                ketQua
            } else if i < cau.count {
                cauView(cau[i])
                    .id(cau[i].id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            } else if !cau.isEmpty || baiID == nil {
                PlaceholderScreen(title: "Không có gì để ôn", symbol: "checkmark.seal", detail: "Học bài mới rồi quay lại nhé.",
                                  note: nil, embedded: true)
            }
            ConfettiView(trigger: confettiN).allowsHitTesting(false)
        }
        .navigationTitle(giaiDoan?.ten ?? baiID.flatMap { nn.bai(lang, $0)?.ten } ?? "Ôn hôm nay")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { if !xong && i < cau.count { bottomBar(cau[i]) } }
        .onAppear { if cau.isEmpty { batDau() } }
        .onDisappear { speech.cancel() }
    }

    /// Đang thử sức cả giai đoạn (`baiID` dạng "gd:<id>").
    private var giaiDoan: NNGiaiDoan? {
        guard let baiID, baiID.hasPrefix("gd:") else { return nil }
        return nn.data[lang]?.giaiDoan?.first { $0.id == baiID.dropFirst(3) }
    }

    private func batDau() {
        let all = nn.allUnits(lang)
        let pool: [NNUnit]
        if let g = giaiDoan {
            pool = nn.baiCua(g).filter { g.vang.contains($0.id) }.flatMap(nn.units)
        } else if let baiID, let b = nn.bai(lang, baiID) {
            pool = nn.units(b)
            nn.prefetch(b)
        } else {
            pool = nn.denHan(lang)
        }
        cau = NNBoCau.tao(pool, all: all, max: baiID == nil ? 25 : (giaiDoan == nil ? 15 : 20))
        i = 0; dung = 0; sai = []; chon = nil; noiDung = nil; xong = false
        phatDe()
    }

    private func phatDe() {
        guard i < cau.count, let a = cau[i].phat, cau[i].kieu != .doc, cau[i].kieu != .noi else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            nn.play(lang, a)
        }
    }

    // MARK: Câu hỏi

    private func cauView(_ c: NNCau) -> some View {
        ScrollView {
            VStack(spacing: Space.l) {
                HStack(spacing: Space.m) {
                    InkProgressBar(progress: Double(i) / Double(max(1, cau.count)), height: 8)
                    Text("\(i + 1)/\(cau.count)")
                        .font(TypeScale.number).foregroundStyle(Ink.secondary)
                        .contentTransition(.numericText())
                }
                .padding(.top, Space.s)

                deBai(c)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.xl)

                if c.kieu == .noi {
                    noiView(c)
                } else if c.kieu == .viet {
                    vietView(c)
                } else {
                    luaChon(c)
                        .shake(trigger: shakeN, reduceMotion: reduceMotion)
                }

                if chon != nil || noiDung != nil { nhanXet(c) }
            }
            .padding(.horizontal, Space.l)
            .padding(.bottom, 120)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    private func deBai(_ c: NNCau) -> some View {
        switch c.kieu {
        case .nghe, .cap:
            VStack(spacing: Space.l) {
                Text(c.kieu == .cap ? "Nghe — từ nào?" : "Nghe và chọn đúng chữ")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                ZStack {
                    RippleView(trigger: rippleN, color: Palette.accent).frame(width: 96, height: 96)
                    Button {
                        Haptics.tap()
                        nn.play(lang, c.phat)
                    } label: {
                        Ico(sf: nn.playing == c.phat ? "speaker.wave.3.fill" : "speaker.wave.2.fill", size: 42.5, weight: .semibold)
                            .foregroundStyle(Palette.accent)
                            .symbolEffect(.variableColor.iterative, isActive: nn.playing == c.phat)
                            .frame(width: 96, height: 96)
                    }
                    .buttonStyle(.plain)
                    .kinh(.regular.tint(Palette.accent.opacity(0.14)).interactive(), in: .circle)
                }
            }
        case .doc:
            VStack(spacing: Space.s) {
                Text("Chữ này đọc là gì?").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                Text(c.unit.chu).font(.on(size: 88, weight: .medium)).foregroundStyle(Palette.ink)
            }
        case .dien:
            VStack(spacing: Space.m) {
                Text("Điền vào chỗ trống").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                Text(c.unit.trong ?? "").font(.on(size: 28, weight: .semibold)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(c.unit.nghia ?? "").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
            }
        case .nghia:
            VStack(spacing: Space.s) {
                Text("Nghĩa là gì?").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                Text(c.unit.chu).font(.on(size: c.unit.chu.count > 12 ? 28 : 44, weight: .semibold)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center).minimumScaleFactor(0.5)
                HStack(spacing: Space.s) {
                    if let d = c.unit.doc { Text(d).font(TypeScale.callout).foregroundStyle(Ink.tertiary) }
                    NNPlayButton(nn: nn, lang: lang, name: c.phat, size: 34)
                }
            }
        case .noi:
            VStack(spacing: Space.s) {
                Text("Đọc to từ này").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                Text(c.unit.chu).font(.on(size: c.unit.chu.count > 12 ? 28 : 44, weight: .semibold)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center).minimumScaleFactor(0.5)
                HStack(spacing: Space.s) {
                    if let d = c.unit.doc { Text(d).font(TypeScale.callout).foregroundStyle(Ink.tertiary) }
                    NNPlayButton(nn: nn, lang: lang, name: c.phat, size: 34)
                }
                Text(c.unit.nghia ?? "").font(TypeScale.callout).foregroundStyle(Ink.secondary)
            }
        case .viet:
            VStack(spacing: Space.m) {
                Text("Nghe rồi gõ lại từ này").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                NNPlayButton(nn: nn, lang: lang, name: c.phat, size: 56)
                if let n = c.unit.nghia {
                    Text(n).font(TypeScale.headline).foregroundStyle(Palette.ink).multilineTextAlignment(.center)
                }
            }
        }
    }

    /// Chép chính tả: gõ bằng bàn phím máy. Nhận cả chữ gốc lẫn cách đọc (kana/romaji), bỏ dấu câu, không phân biệt hoa thường.
    private func vietView(_ c: NNCau) -> some View {
        VStack(spacing: Space.m) {
            TextField("Gõ từ bạn nghe được", text: $go)
                .font(.on(size: 26, weight: .semibold))
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($goFocus)
                .disabled(noiDung != nil)
                .onSubmit { traViet(c) }
                .padding(.vertical, Space.m)
                .padding(.horizontal, Space.l)
                .kinh(noiDung == nil ? .regular : .regular.tint((noiDung! ? Palette.dung : Palette.sai).opacity(0.25)),
                             in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .shake(trigger: shakeN, reduceMotion: reduceMotion)
            if noiDung == nil {
                if let goiY = st.locale.hasPrefix("ja") ? "Gõ kana hoặc romaji đều được." : (st.locale.hasPrefix("de") ? "Thiếu ä/ö/ü/ß thì gõ ae/oe/ue/ss." : nil) {
                    Text(goiY).font(TypeScale.caption).foregroundStyle(Ink.tertiary)
                }
            } else if noiDung == false {
                Text("Bạn gõ: \(go)").font(TypeScale.callout).foregroundStyle(Ink.secondary)
            }
        }
        .onAppear { goFocus = true }
    }

    private func luaChon(_ c: NNCau) -> some View {
        let cot = c.opts.count == 2 || c.opts.contains { $0.count > 12 } ? 1 : 2
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s), count: cot), spacing: Space.s) {
            ForEach(c.opts, id: \.self) { o in
                let trangThai: Color? = chon == nil ? nil : (o == c.dap ? Palette.dung : (o == chon ? Palette.sai : nil))
                Button {
                    tra(c, o)
                } label: {
                    Text(o)
                        .font(.on(size: c.kieu == .nghia ? 17 : 24, weight: .semibold))
                        .foregroundStyle(trangThai == nil ? Palette.ink : Palette.onAccent)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .padding(.horizontal, Space.s)
                        .background(trangThai ?? Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                            .stroke(trangThai == nil ? Palette.rule : .clear, lineWidth: Stroke.hairline))
                }
                .buttonStyle(PressScaleStyle())
                .disabled(chon != nil)
                .animation(Motion.snappy, value: chon)
            }
        }
    }

    private func noiView(_ c: NNCau) -> some View {
        VStack(spacing: Space.m) {
            if !speech.heard.isEmpty {
                Text("Máy nghe: \(speech.heard[0])")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    .transition(.opacity)
            }
            switch speech.state {
            case .denied:
                Text("Chưa cho phép mic / nhận diện giọng nói. Bật trong Cài đặt iPhone → On.")
                    .font(TypeScale.caption).foregroundStyle(Palette.sai).multilineTextAlignment(.center)
            case .unavailable:
                Text("Máy chưa nhận diện được tiếng này lúc này. Tự chấm bằng nút bên dưới.")
                    .font(TypeScale.caption).foregroundStyle(Ink.secondary).multilineTextAlignment(.center)
            default:
                EmptyView()
            }
            if noiDung == nil {
                HStack(spacing: Space.s) {
                    Button("Mình đọc đúng") { traNoi(c, true) }.buttonStyle(.glass)
                    Button("Chưa đúng") { traNoi(c, false) }.buttonStyle(.glass)
                }
                .font(TypeScale.callout)
            }
        }
        .animation(Motion.snappy, value: speech.heard)
    }

    private func nhanXet(_ c: NNCau) -> some View {
        let ok = c.tuCham ? (noiDung ?? false) : chon == c.dap
        return LuyenCard {
            VStack(alignment: .leading, spacing: Space.s) {
                Label { Text(ok ? "Đúng" : "Chưa đúng") } icon: { Ico(sf: ok ? "checkmark.circle.fill" : "xmark.circle.fill") }
                    .font(TypeScale.headline)
                    .foregroundStyle(ok ? Palette.dung : Palette.sai)
                NNViDuRow(nn: nn, lang: lang, v: c.hien)
            }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: Thanh đáy

    @ViewBuilder
    private func bottomBar(_ c: NNCau) -> some View {
        let daTra = chon != nil || noiDung != nil
        GlassEffectContainer(spacing: Space.m) {
            HStack(spacing: Space.m) {
                if c.kieu == .viet && !daTra {
                    Button {
                        traViet(c)
                    } label: {
                        Text("Kiểm tra")
                            .font(TypeScale.headline)
                            .foregroundStyle(Palette.onAccent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(.plain)
                    .kinh(.regular.tint(Palette.accent).interactive(), in: .capsule)
                    .disabled(go.trimmingCharacters(in: .whitespaces).isEmpty)
                } else if c.kieu == .noi && !daTra {
                    Spacer()
                    Button {
                        speech.toggle(locale: st.locale) { heard in
                            if NNMatch.khop(heard, c.dap) { traNoi(c, true) }
                        }
                    } label: {
                        Ico(sf: speech.state == .listening ? "waveform" : "mic.fill", size: 35, weight: .semibold)
                            .foregroundStyle(speech.state == .listening ? Palette.onAccent : Palette.accent)
                            .symbolEffect(.variableColor.iterative, isActive: speech.state == .listening)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 76, height: 76)
                    }
                    .buttonStyle(.plain)
                    .kinh(speech.state == .listening ? .regular.tint(Palette.sai).interactive() : .regular.interactive(), in: .circle)
                    .accessibilityLabel(speech.state == .listening ? "Dừng nghe" : "Bấm rồi đọc")
                    Spacer()
                } else if daTra {
                    Button {
                        tiep()
                    } label: {
                        Text(i + 1 < cau.count ? "Tiếp" : "Xem kết quả")
                            .font(TypeScale.headline)
                            .foregroundStyle(Palette.onAccent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(.plain)
                    .kinh(.regular.tint(Palette.accent).interactive(), in: .capsule)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.bottom, Space.s)
        .animation(Motion.smooth, value: daTra)
        .animation(Motion.snappy, value: speech.state)
    }

    // MARK: Chấm

    private func tra(_ c: NNCau, _ o: String) {
        guard chon == nil else { return }
        withAnimation(Motion.snappy) { chon = o }
        ghi(c, o == c.dap)
    }

    private func traViet(_ c: NNCau) {
        guard noiDung == nil, !go.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        goFocus = false
        traNoi(c, NNMatch.khopViet(go, c.unit))
    }

    private func traNoi(_ c: NNCau, _ ok: Bool) {
        guard noiDung == nil else { return }
        withAnimation(Motion.snappy) { noiDung = ok }
        ghi(c, ok)
    }

    private func ghi(_ c: NNCau, _ ok: Bool) {
        nn.cham(c.unit.key, dung: ok)
        if ok {
            dung += 1
            rippleN += 1
            Haptics.ok()
            if c.kieu == .dien, let a = c.hien.au { nn.play(lang, a) }
        } else {
            sai.append(c)
            shakeN += 1
            Haptics.fail()
            if let a = c.hien.au { nn.play(lang, a) }
        }
    }

    private func tiep() {
        Haptics.tap()
        if i + 1 >= cau.count {
            withAnimation(Motion.smooth) { xong = true }
            if dung * 10 >= cau.count * 8 { confettiN += 1 }
            return
        }
        withAnimation(Motion.smooth) {
            i += 1
            chon = nil
            noiDung = nil
            go = ""
            speech.heard = []
        }
        phatDe()
    }

    // MARK: Kết quả

    private var ketQua: some View {
        ScrollView {
            VStack(spacing: Space.l) {
                Text("\(dung)/\(cau.count)")
                    .font(TypeScale.display)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
                    .padding(.top, Space.xxl)
                Text(dung == cau.count ? "Đúng hết, không có mục nào phải ôn lại." : "Mục sai sẽ quay lại trong phần Ôn hôm nay.")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
                if !sai.isEmpty {
                    LuyenCard {
                        VStack(alignment: .leading, spacing: Space.s) {
                            SectionLabel(text: "Cần ôn lại", symbol: "arrow.uturn.backward")
                            ForEach(sai) { c in NNViDuRow(nn: nn, lang: lang, v: c.hien) }
                        }
                    }
                }
                GlassEffectContainer(spacing: Space.m) {
                    HStack(spacing: Space.m) {
                        Button("Luyện lại") { withAnimation(Motion.smooth) { batDau() } }
                            .buttonStyle(.glass)
                        Button("Xong") { dismiss() }
                            .buttonStyle(.glassProminent)
                            .tint(Palette.accent)
                    }
                    .font(TypeScale.headline)
                    .controlSize(.large)
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.bottom, Space.xxl)
        }
    }
}
