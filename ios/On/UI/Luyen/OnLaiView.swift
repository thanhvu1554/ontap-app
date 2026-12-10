import OnCore
import SwiftUI

extension AppModel {
    /// Câu sai tới hạn ôn lại hôm nay của môn đang chọn.
    var canOnLai: [OnLai.Muc] { OnLai.denHan(tienDo.ghi, now: Date()) }
    var deTuanNay: Int { TuanDe.dem(tienDo.ghi, now: Date()) }
    var mucTieuTuan: Int { max(1, goi?.meta.mucTieuTuan ?? 10) }
}

/// Ôn lại câu sai: câu gốc lấy từ đề đã tải, bậc thang kiến thức hoặc ngân hàng câu luyện. Mỗi lượt tối đa mười câu.
struct OnLaiView: View {
    let model: AppModel
    @State private var items: [Muc]?
    @State private var thieu = 0
    @State private var session = PracticeSession()

    struct Muc {
        let cau: Cau
        let deId: String?
        let buoc: Int
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                if let items {
                    if items.isEmpty { trong } else if session.finished || session.index >= items.count { tongKet(items) } else { lam(items) }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { NenVuon(bo: false) }
        .overlay(alignment: .top) { ConfettiView(trigger: session.confetti).frame(height: 420) }
        .navigationTitle("Ôn lại câu sai")
        .navigationBarTitleDisplayMode(.inline)
        .animation(Motion.smooth, value: session.index)
        .animation(Motion.smooth, value: session.finished)
        .task { if items == nil { await tai() } }
    }

    // MARK: Tải câu

    private func tai() async {
        for _ in 0..<40 where model.goi == nil && model.options.mock { try? await Task.sleep(for: .milliseconds(100)) }
        session = PracticeSession()
        var ra: [Muc] = []
        var mat = 0
        var de: [String: De] = [:]
        var daNap: Set<String> = []
        for m in model.canOnLai where ra.count < 10 {
            if Task.isCancelled { return }
            if let i = m.cauId.firstIndex(of: ":") {
                let id = String(m.cauId[..<i])
                let khoa = String(m.cauId[m.cauId.index(after: i)...])
                if de[id] == nil {
                    if let d = LamBaiStore.cachedDe(id), let x = try? OnJSON.decode(De.self, from: d) {
                        de[id] = x
                    } else if daNap.insert(id).inserted {
                        de[id] = try? await LamBaiSession.layDe(id, model: model)
                    }
                }
                if let c = de[id]?.cau.first(where: { $0.khoa == khoa }) {
                    ra.append(Muc(cau: Self.doiID(c, m.cauId), deId: id, buoc: m.buoc))
                } else { mat += 1 }
            } else {
                var c = model.luyen.questions(m.ma).first { $0.id == m.cauId }
                if c == nil, daNap.insert(m.ma).inserted {
                    await model.luyen.loadBank(m.ma)
                    c = model.luyen.questions(m.ma).first { $0.id == m.cauId }
                }
                if let c { ra.append(Muc(cau: c, deId: nil, buoc: m.buoc)) } else { mat += 1 }
            }
        }
        if Task.isCancelled { return }
        if model.options.mock, ra.isEmpty {
            ra = model.luyen.questions("C5.3").prefix(4).map { Muc(cau: $0, deId: nil, buoc: 1) }
            mat = 0
        }
        thieu = mat
        items = ra
    }

    /// Câu của các đề khác nhau trùng id ("1", "2"…): đổi sang mã đầy đủ để không lẫn bài làm.
    private static func doiID(_ c: Cau, _ id: String) -> Cau {
        var x = c
        x.id = id
        return x
    }

    // MARK: Làm

    private func lam(_ items: [Muc]) -> some View {
        let m = items[session.index]
        return VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    Text("Câu \(session.index + 1)/\(items.count)").font(TypeScale.headline).foregroundStyle(Palette.ink)
                    Spacer(minLength: 0)
                    hoa(m.buoc)
                }
                InkProgressBar(progress: Double(session.index) / Double(items.count), height: 8)
                Text("\(m.cau.dang) · \(model.goi?.tenDang(m.cau.dang) ?? "")")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(2)
            }
            PracticeHost(
                cau: m.cau,
                session: session,
                number: nil,
                nextTitle: session.index + 1 < items.count ? "Câu tiếp" : "Xem kết quả",
                onGraded: { o, giay in ghi(m, o, giay) },
                onNext: {
                    if session.index + 1 < items.count {
                        session.index += 1
                    } else {
                        session.finished = true
                        session.confetti += 1
                        Haptics.ok()
                    }
                }
            )
            .id("\(m.cau.id)#\(session.epoch)")
            .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .trailing)), removal: .opacity))
        }
    }

    /// Ba bông: đã ôn đúng mấy lần thì nở mấy bông.
    private func hoa(_ buoc: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<OnLai.nhip.count, id: \.self) { i in HoaDem(no: i < buoc, loai: i, px: 2) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Đã ôn đúng \(buoc) trên \(OnLai.nhip.count) lần")
    }

    private func ghi(_ m: Muc, _ o: QuestionOutcome, _ giay: Double) {
        guard o.dung != nil || m.cau.loai != .TL else { return }
        model.record(Attempt(ts: Int64(Date().timeIntervalSince1970 * 1000), deId: m.deId, ma: m.cau.dang, cauId: m.cau.id,
                             loai: m.cau.loai, dung: o.dung, diem: nil, giay: giay, cheDo: "onlai", mon: model.mon.rawValue))
    }

    // MARK: Trống, tổng kết

    private var trong: some View {
        LuyenCard {
            VStack(alignment: .leading, spacing: Space.s) {
                Text(thieu > 0 ? "Chưa tải được câu cần ôn" : "Hôm nay không có câu nào phải ôn lại")
                    .font(TypeScale.headline).foregroundStyle(Palette.ink)
                Text(thieu > 0 ? "Có \(thieu) câu tới hạn nhưng máy chưa lấy được đề. Kiểm tra mạng rồi mở lại màn này."
                               : "Câu nào làm sai sẽ quay lại đây sau 1, 3 rồi 7 ngày.")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
            }
        }
    }

    private func tongKet(_ items: [Muc]) -> some View {
        let dung = session.soDung(items.map(\.cau))
        let con = max(0, model.canOnLai.count - thieu)
        return LuyenCard {
            VStack(spacing: Space.m) {
                HStack(spacing: 6) {
                    ForEach(0..<items.count, id: \.self) { i in
                        HoaDem(no: session.outcomes[items[i].cau.id]?.dung == true, loai: i, px: 3)
                    }
                }
                .accessibilityHidden(true)
                Text("Đúng \(dung)/\(items.count) câu").font(TypeScale.title).foregroundStyle(Palette.ink)
                Text(dung == items.count ? "Nhớ hết rồi, vài hôm nữa kiểm tra lại." : "Câu còn sai mai sẽ quay lại.")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                if con > 0 {
                    Button("Ôn tiếp \(con) câu") {
                        Haptics.tap()
                        self.items = nil
                        Task { await tai() }
                    }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                }
                Button("Về trang chủ") {
                    Haptics.tap()
                    model.path = []
                }
                .buttonStyle(QuietButtonStyle(compact: true))
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// Một cây hoa pixel: `no` thì nở, chưa thì là mầm.
struct HoaDem: View {
    let no: Bool
    let loai: Int
    var px: CGFloat = 2

    var body: some View {
        let ten = no ? "luong_no\(loai % 4 + 1)" : "luong_mam"
        let px = px
        Canvas { c, _ in PetVe.ve(c, ten, goc: .zero, px: px) }
            .frame(width: 6 * px, height: 8 * px)
            .accessibilityHidden(true)
    }
}

/// Thẻ "Ôn lại câu sai" ở trang chủ kiểu Gọn gàng.
struct OnLaiCard: View {
    let model: AppModel
    let so: Int

    var body: some View {
        Button {
            Haptics.tap()
            model.open(.onLai)
        } label: {
            HStack(spacing: Space.m) {
                Ico(.refresh, size: 25).foregroundStyle(Palette.accent).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ôn lại \(so) câu sai").font(TypeScale.headline).foregroundStyle(Palette.ink)
                    Text("Tới hạn hôm nay, làm lại để khỏi quên").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                }
                Spacer(minLength: 0)
                Ico(.chevronRight, size: 16.2, weight: .semibold).foregroundStyle(Ink.tertiary)
            }
            .padding(Space.l)
            .surface()
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
    }
}
