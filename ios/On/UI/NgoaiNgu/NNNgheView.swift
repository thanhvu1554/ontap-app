import OnCore
import SwiftUI

/// Bài nghe: mẹo → băng nghe → câu hỏi → chấm → lời bài nghe song ngữ (chỉ hiện sau khi chấm).
struct NNNgheView: View {
    @Bindable var model: AppModel
    let bai: NNBai

    @State private var bang = NNBang()
    @State private var tra: [String: QuestionAnswer] = [:]
    @State private var cham = false
    @State private var confettiN = 0

    private var nn: NgoaiNguStore { model.nn }
    private var cau: [Cau] { bai.cau ?? [] }
    /// Mỗi câu ABCD, điền từ là 1 điểm; mỗi ý đúng/sai là 1 điểm.
    private var toiDa: Int { cau.reduce(0) { $0 + ($1.loai == .DS ? ($1.y?.count ?? 0) : 1) } }
    private var diem: Int {
        cau.reduce(0) { s, c in
            guard let t = tra[c.id]?.traLoi(cho: c) else { return s }
            let r = Grader.cham(c, t)
            if c.loai == .DS { return s + (r.chiTietDS ?? []).filter { $0 == true }.count }
            return s + (r.dung == true ? 1 : 0)
        }
    }

    var body: some View {
        ScrollViewReader { cuon in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    NNBaiHeader(bai: bai).id("dau")
                    if cham { ketQua }
                    ForEach(Array(cau.enumerated()), id: \.element.id) { i, c in mot(i, c) }
                    if cham {
                        loiBai
                    } else {
                        Button { nop(cuon) } label: { Text("Chấm bài") }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                .padding(.bottom, Space.xxl)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top) {
                if let a = bai.nghe?.au {
                    NNBangCard(model: model, bang: bang, ten: a)
                        .padding(.horizontal, Space.l)
                        .padding(.bottom, Space.xs)
                }
            }
        }
        .overlay { ConfettiView(trigger: confettiN).allowsHitTesting(false) }
        .onDisappear { bang.dung() }
    }

    private func mot(_ i: Int, _ c: Cau) -> some View {
        LuyenCard {
            VStack(alignment: .leading, spacing: Space.m) {
                SectionLabel(text: "Câu \(i + 1)")
                QuestionView(cau: c, answer: Binding(get: { tra[c.id] ?? QuestionAnswer() }, set: { tra[c.id] = $0 }),
                             reveal: cham, showHeader: false)
                if cham, let g = c.loiGiai, !g.isEmpty {
                    HStack(alignment: .top, spacing: Space.s) {
                        Ico(.bulb, size: 16.2, weight: .semibold).foregroundStyle(Palette.accent).padding(.top, 2)
                        NNRichText(text: g).font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    }
                }
            }
        }
    }

    private func nop(_ cuon: ScrollViewProxy) {
        bang.dung()
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        withAnimation(Motion.smooth) { cham = true }
        let t = Double(diem) / Double(max(1, toiDa))
        nn.ghiDiem(bai, t)
        if t >= 0.8 { confettiN += 1 }
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(Motion.smooth) { cuon.scrollTo("dau", anchor: .top) }
        }
    }

    private var ketQua: some View {
        LuyenCard {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Đúng \(diem)/\(toiDa)")
                    .font(TypeScale.largeTitle)
                    .foregroundStyle(diem * 10 >= toiDa * 8 ? Palette.dung : Palette.ink)
                Text("Nghe lại, vừa nghe vừa dò lời ở cuối bài. Rồi luyện nói theo từng câu.")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                Button {
                    Haptics.tap()
                    bang.dung()
                    model.open(.nnLuyen("en", bai.id))
                } label: { Text("Luyện từng câu") }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                Button {
                    withAnimation(Motion.smooth) { tra = [:]; cham = false }
                } label: { Text("Làm lại") }
                    .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
    }

    private var loiBai: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Lời bài nghe")
            LuyenCard {
                VStack(alignment: .leading, spacing: Space.m) {
                    ForEach(Array(bai.muc.flatMap { $0.viDu ?? [] }.enumerated()), id: \.offset) { _, v in
                        HStack(alignment: .top, spacing: Space.m) {
                            NNPlayButton(nn: nn, lang: "en", name: v.au, size: 36)
                                .simultaneousGesture(TapGesture().onEnded { bang.dung() })
                            VStack(alignment: .leading, spacing: 2) {
                                if let ai = v.ai {
                                    Text(ai).font(TypeScale.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                                }
                                Text(v.chu).font(TypeScale.body).foregroundStyle(Palette.ink)
                                Text(v.nghia).font(TypeScale.callout).foregroundStyle(Ink.secondary)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            NNNutCham(nn: nn, v: v)
                        }
                    }
                }
            }
        }
    }
}

/// Đầu bài: cấp, nhóm, tên, mẹo.
struct NNBaiHeader: View {
    let bai: NNBai

    var body: some View {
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
    }
}
