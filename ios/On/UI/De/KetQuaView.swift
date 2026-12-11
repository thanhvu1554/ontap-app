import OnCore
import SwiftUI

/// Kết quả bài làm: điểm lớn (số lăn), điểm từng phần, dạng sai nhiều nhất, tự chấm tự luận, xem lại từng câu.
struct KetQuaView: View {
    let model: AppModel
    let de: De
    let session: LamBaiSession

    @State private var hienDiem: Double = 0
    @State private var xem: XemCau?
    @State private var hoiLamLai = false

    private struct XemCau: Identifiable { let index: Int; var id: Int { index } }

    private var kq: DeKQ { session.ketQua ?? DeScoring.cham(de, session.state ?? .moi(deID: de.id, phut: de.thoiGian)) }

    var body: some View {
        let kq = self.kq
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                scoreCard(kq)
                if kq.soTLChuaCham > 0 { tuChamNote(kq) }
                phanCard(kq)
                if !kq.dang.filter({ $0.soSai > 0 }).isEmpty { dangCard(kq) }
                if kq.cau.contains(where: { $0.cau.loai == .TL }) { tuChamCard(kq) }
                cauGrid(kq)
                actions
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.l)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $xem) { x in
            Group {
            XemLaiSheet(model: model, de: de, session: session, start: x.index)
                .presentationDetents([.large])
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
        .task {
            try? await Task.sleep(for: .milliseconds(model.options.mock ? 250 : 350))
            withAnimation(Motion.gentle) { hienDiem = kq.tong }
        }
        .onChange(of: kq.tong) { _, new in
            withAnimation(Motion.smooth) { hienDiem = new }
        }
    }

    // MARK: Điểm

    private func scoreCard(_ kq: DeKQ) -> some View {
        VStack(spacing: Space.s) {
            Text("Điểm của bạn")
                .font(TypeScale.caption.weight(.semibold))
                .foregroundStyle(Ink.tertiary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(SoVN.diem(hienDiem))
                    .font(TypeScale.display)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: hienDiem))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("/ \(SoVN.diem(kq.toiDa))")
                    .font(Font.on(.title2, design: .rounded).monospacedDigit())
                    .foregroundStyle(Ink.tertiary)
            }
            Text(nhanXet(kq))
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
                .multilineTextAlignment(.center)
            if let s = session.state {
                let dung = kq.cau.filter { $0.dung == true }.count
                Text("Đúng \(dung)/\(kq.cau.count) câu, làm trong \(thoiGianLam(s, de))")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
        .deCard(padding: Space.l)
    }

    private func nhanXet(_ kq: DeKQ) -> String {
        if let top = kq.dang.first(where: { $0.soSai > 0 }) {
            return "Mất nhiều điểm nhất ở dạng \(top.ma). Xem mục Dạng cần ôn bên dưới."
        }
        return kq.soTLChuaCham > 0 ? "Chưa tính các câu tự luận chưa tự chấm." : "Không có dạng nào bị sai."

    }

    private func thoiGianLam(_ s: LamBaiState, _ de: De) -> String {
        let giay = max(0, Double(de.thoiGian) * 60 - s.conLai)
        let p = Int(giay) / 60
        return p >= 1 ? "\(p) phút" : "\(Int(giay)) giây"
    }

    private func tuChamNote(_ kq: DeKQ) -> some View {
        HStack(alignment: .top, spacing: Space.s) {
            Ico(.taoDe).foregroundStyle(Palette.accent)
            Text("Còn \(kq.soTLChuaCham) câu tự luận chưa tự chấm nên chưa tính vào điểm. Đối chiếu lời giải ở mục Tự chấm bên dưới.")
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
    }

    // MARK: Theo phần

    private func phanCard(_ kq: DeKQ) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Theo phần")
            VStack(spacing: Space.l) {
                ForEach(kq.phan) { p in
                    VStack(spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(LoaiTen.ten(p.loai)).font(TypeScale.body)
                            Spacer()
                            Text("\(SoVN.diem(p.dat))/\(SoVN.diem(p.toiDa)) đ")
                                .font(TypeScale.calloutStrong.monospacedDigit())
                                .contentTransition(.numericText(value: p.dat))
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Ink.wash)
                                Capsule().fill(Palette.accent)
                                    .frame(width: geo.size.width * (p.toiDa > 0 ? CGFloat(p.dat / p.toiDa) : 0))
                            }
                        }
                        .frame(height: 6)
                        HStack {
                            Text("Đúng \(p.soDung)/\(p.soCau) câu").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                            Spacer()
                            if p.chuaCham > 0 {
                                Text("\(p.chuaCham) chưa chấm").font(TypeScale.caption).foregroundStyle(Palette.accent)
                            }
                        }
                    }
                }
            }
            .deCard()
            .animation(Motion.smooth, value: kq.tong)
        }
    }

    // MARK: Theo dạng

    private func dangCard(_ kq: DeKQ) -> some View {
        let sai = kq.dang.filter { $0.soSai > 0 }
        let top = sai[0]
        return VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Dạng cần ôn")
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: 6) {
                    Text(top.ma)
                        .font(TypeScale.mono)
                        .foregroundStyle(Palette.accent)
                    if model.goi?.laVang(top.ma) == true { VangStar() }
                    Spacer()
                    Text("sai \(top.soSai)/\(top.soCau) câu, mất \(SoVN.diem(top.mat)) điểm")
                        .font(TypeScale.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Palette.sai)
                }
                Text(model.goi?.tenDang(top.ma) ?? top.ma)
                    .font(TypeScale.title)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Space.s) { dangNut(top) }
                    VStack(alignment: .leading, spacing: Space.s) { dangNut(top) }
                }
            }
            .deCard()

            if sai.count > 1 {
                VStack(spacing: 0) {
                    ForEach(Array(sai.dropFirst().prefix(5).enumerated()), id: \.element.id) { i, d in
                        if i > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline) }
                        Button {
                            Haptics.tap()
                            model.open(.dang(d.ma))
                        } label: {
                            HStack(spacing: Space.m) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(d.ma)
                                        .font(TypeScale.mono)
                                        .foregroundStyle(Palette.accent)
                                    Text(model.goi?.tenDang(d.ma) ?? d.ma)
                                        .font(TypeScale.callout)
                                        .foregroundStyle(Palette.ink)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: Space.s)
                                Text("sai \(d.soSai)/\(d.soCau)")
                                    .font(TypeScale.caption.monospacedDigit())
                                    .foregroundStyle(Ink.secondary)
                                Ico(.chevronRight, size: 13.8, weight: .semibold).foregroundStyle(Ink.tertiary)
                            }
                            .padding(.horizontal, Space.m)
                            .padding(.vertical, Space.s + 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .surface()
            }
        }
    }

    @ViewBuilder
    private func dangNut(_ top: DangKQ) -> some View {
        Button {
            Haptics.tap()
            model.open(.dang(top.ma))
        } label: { Label { Text("Luyện dạng này") } icon: { Ico(.toan) }.labelStyle(.titleAndIcon) }
            .buttonStyle(PrimaryButtonStyle(compact: true))
        Button { hoiBot(top) } label: { Label { Text("Hỏi bot") } icon: { Ico(.chat) }.labelStyle(.titleAndIcon) }
            .buttonStyle(QuietButtonStyle(compact: true))
    }

    private func hoiBot(_ d: DangKQ) {
        let ten = model.goi?.tenDang(d.ma) ?? d.ma
        let text = "Mình vừa làm \"\(de.ten)\" được \(SoVN.diem(kq.tong))/\(SoVN.diem(kq.toiDa)) điểm, sai \(d.soSai)/\(d.soCau) câu dạng \(d.ma) (\(ten)). Chỉ mình chỗ hay sai và cách làm nhé."
        model.newChat()
        model.chat.send(text, boiCanh: BoiCanh(ma: d.ma, cheDo: "de"))
    }

    // MARK: Tự chấm tự luận

    private func tuChamCard(_ kq: DeKQ) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Tự chấm tự luận")
            VStack(spacing: 0) {
                let tl = kq.cau.filter { $0.cau.loai == .TL }
                ForEach(Array(tl.enumerated()), id: \.element.id) { i, k in
                    if i > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline) }
                    VStack(alignment: .leading, spacing: Space.s) {
                        HStack {
                            Button {
                                xem = XemCau(index: k.stt - 1)
                            } label: {
                                HStack(spacing: 6) {
                                    Text("Câu \(k.stt)").font(TypeScale.headline)
                                    Text("tối đa \(SoVN.diem(k.toiDa)) đ").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                                    Ico(.kienThuc, size: 16.2).foregroundStyle(Palette.accent)
                                }
                            }
                            .buttonStyle(.plain)
                            .frame(minHeight: Size.tap)
                            .accessibilityLabel("Xem lời giải câu \(k.stt)")
                            Spacer()
                            if k.dung != nil {
                                Text("\(SoVN.diem(k.dat)) đ").font(TypeScale.calloutStrong.monospacedDigit())
                                    .contentTransition(.numericText(value: k.dat))
                            }
                        }
                        HStack(spacing: Space.s) {
                            tuChamButton("Chưa đạt", 0, k)
                            tuChamButton("Một phần", 0.5, k)
                            tuChamButton("Đạt", 1, k)
                        }
                    }
                    .padding(.vertical, Space.m)
                }
            }
            .padding(.horizontal, Space.l)
            .surface()
        }
    }

    private func tuChamButton(_ title: String, _ value: Double, _ k: CauKQ) -> some View {
        let chon = k.dung != nil && abs(k.tiLe - value) < 0.001
        let mau: Color = value >= 1 ? Palette.dung : (value <= 0 ? Palette.sai : Palette.accent)
        return Button {
            Haptics.select()
            session.tuCham(k.cau, tiLe: value)
        } label: {
            Text(title)
                .font(TypeScale.calloutStrong)
                .foregroundStyle(chon ? Palette.onAccent : Palette.ink)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Size.tap)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .kinh(chon ? .regular.tint(mau).interactive() : .regular.interactive(), in: .capsule)
        .animation(Motion.snappy, value: chon)
        .accessibilityAddTraits(chon ? .isSelected : [])
    }

    // MARK: Lưới câu

    private func cauGrid(_ kq: DeKQ) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Xem lại từng câu")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: Space.s)], spacing: Space.s) {
                ForEach(kq.cau) { k in
                    let (fill, fg, icon) = style(k)
                    Button {
                        Haptics.tap()
                        xem = XemCau(index: k.stt - 1)
                    } label: {
                        VStack(spacing: 1) {
                            Text("\(k.stt)").font(.on(size: 15, weight: .semibold).monospacedDigit())
                            Ico(sf: icon, size: 11.2, weight: .bold)
                        }
                        .foregroundStyle(fg)
                        .frame(width: 46, height: 46)
                        .background(fill, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                    }
                    .buttonStyle(PressScaleStyle(scale: 0.94))
                    .accessibilityLabel("Câu \(k.stt), \(k.dung == true ? "đúng" : (k.dung == false ? "sai" : "chưa chấm"))")
                }
            }
        }
    }

    private func style(_ k: CauKQ) -> (Color, Color, String) {
        if k.dung == true { return (Palette.dung.opacity(0.18), Palette.dung, "checkmark") }
        if k.dung == nil { return (Ink.wash, Ink.secondary, "minus") }
        if k.tiLe > 0 { return (Palette.accent.opacity(0.18), Palette.accent, "circle.lefthalf.filled") }
        return (Palette.sai.opacity(0.16), Palette.sai, "xmark")
    }

    private var actions: some View {
        VStack(spacing: Space.s) {
            Button {
                Haptics.tap()
                hoiLamLai = true
            } label: { Label { Text("Làm lại đề này") } icon: { Ico(.refresh) } }
                .buttonStyle(QuietButtonStyle())
                .confirmationDialog("Làm lại đề này từ đầu? Kết quả và bài làm hiện tại sẽ bị xóa.", isPresented: $hoiLamLai, titleVisibility: .visible) {
                    Button("Làm lại", role: .destructive) { session.lamLai() }
                    Button("Giữ kết quả", role: .cancel) {}
                }
            Button {
                model.path.removeAll { $0 == .lamBai(de.id) }
                model.open(.de)
            } label: { Text("Về Đề của tôi") }
                .buttonStyle(QuietButtonStyle())
        }
    }
}

// MARK: - Xem lại từng câu (vuốt giữa các câu, lời giải)

private struct XemLaiSheet: View {
    let model: AppModel
    let de: De
    let session: LamBaiSession
    let start: Int
    @Environment(\.dismiss) private var dismiss
    @State private var trang: Int
    @State private var bang = NNBang()

    init(model: AppModel, de: De, session: LamBaiSession, start: Int) {
        self.model = model
        self.de = de
        self.session = session
        self.start = start
        _trang = State(initialValue: start)
    }

    var body: some View {
        NavigationStack {
            TabView(selection: $trang) {
                ForEach(Array(de.cau.enumerated()), id: \.offset) { i, c in
                    ScrollView {
                        VStack(alignment: .leading, spacing: Space.l) {
                            HStack(spacing: Space.s) {
                                Text("Câu \(i + 1)").font(TypeScale.title)
                                QuestionChip(text: LoaiTen.ten(c.loai.rawValue))
                                QuestionChip(text: c.dang, tone: .accent)
                                Spacer(minLength: 0)
                                verdict(c)
                            }
                            if let a = c.nghe { NNBangCard(model: model, bang: bang, ten: a) }
                            QuestionView(cau: c, answer: .constant(session.tra(c)), reveal: c.loai != .TL, showHeader: false)
                            SolutionView(cau: c)
                            Button { hoi(i, c) } label: {
                                Label { Text("Hỏi câu này") } icon: { Ico(.chat) }.labelStyle(.titleAndIcon)
                            }
                            .buttonStyle(QuietButtonStyle(compact: true))
                        }
                        .padding(.horizontal, Space.l)
                        .padding(.vertical, Space.l)
                    }
                    .scrollIndicators(.hidden)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background { NenVuon(bo: false) }
            .onDisappear { bang.dung() }
            .navigationTitle("\(trang + 1)/\(de.cau.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic) }
        }
    }

    /// Mở chat kèm đề bài câu này; bot gợi ý từng bước trước rồi mới giải hẳn.
    private func hoi(_ i: Int, _ c: Cau) {
        let k = session.ketQua?.cau.first(where: { $0.cau.khoa == c.khoa })
        let tinh = k?.dung == true ? "làm đúng nhưng chưa chắc" : (k?.boTrong == true ? "bỏ trống" : "làm sai")
        let deBai = c.de.count > 600 ? String(c.de.prefix(600)) + "…" : c.de
        let text = "Câu \(i + 1) đề \"\(de.ten)\" mình \(tinh):\n\(deBai)\n\nGợi ý từng bước giúp mình, đừng cho đáp án ngay nhé."
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            model.askBot(ma: c.dang, cauID: "\(de.id):\(c.khoa)", text: text)
        }
    }

    @ViewBuilder
    private func verdict(_ c: Cau) -> some View {
        if let k = session.ketQua?.cau.first(where: { $0.cau.khoa == c.khoa }) {
            if k.dung == true {
                Label { Text("Đúng") } icon: { Ico(.checkCircle) }.foregroundStyle(Palette.dung)
            } else if k.dung == false {
                Label { Text(k.boTrong ? "Bỏ trống" : "Sai") } icon: { Ico(.xCircle) }.foregroundStyle(Palette.sai)
            } else {
                Label { Text("Chưa chấm") } icon: { Ico(.minusCircle) }.foregroundStyle(Ink.secondary)
            }
        }
    }
}
