import OnCore
import SwiftUI

/// Làm đề online: giới thiệu → làm (đồng hồ, bản đồ câu, vuốt giữa các câu) → nộp → kết quả.
struct LamBaiView: View {
    let model: AppModel
    let deID: String
    @State private var session: LamBaiSession
    @State private var xacNhanNop = false
    @State private var banDo = false
    @State private var baoHetGio = false
    @State private var pdf = DePDFXuat()
    @State private var bang = NNBang()

    init(model: AppModel, deID: String) {
        self.model = model
        self.deID = deID
        let ten = model.goi?.de.first(where: { $0.id == deID })?.ten ?? "Làm bài"
        _session = State(initialValue: LamBaiSession(deID: deID, tenDe: ten, model: model))
    }

    var body: some View {
        ZStack {
            switch session.phase {
            case .tai:
                ProgressView().transition(.opacity)
            case .loi:
                loiView.transition(.opacity)
            case .batDau:
                if let de = session.de { GioiThieuView(de: de, session: session).transition(.opacity) }
            case .lam:
                if let de = session.de { lamBai(de).transition(.opacity) }
            case .phieu:
                if let de = session.de { PhieuDapAnView(de: de, session: session) { xacNhanNop = true }.transition(.opacity) }
            case .ketQua:
                if let de = session.de { KetQuaView(model: model, de: de, session: session).transition(.opacity) }
            }
        }
        .animation(Motion.smooth, value: session.phase)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(session.phase == .lam || session.phase == .batDau || session.phase == .phieu ? "" : (session.phase == .ketQua ? "Kết quả" : session.tenDe))
        .deScreen()
        .toolbar {
            if session.phase == .lam {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { banDo = true } label: { Ico(.maTran) }
                        .accessibilityLabel("Bản đồ câu")
                    Button("Nộp bài") { xacNhanNop = true }
                        .font(TypeScale.calloutStrong)
                }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic)
            }
            if session.phase == .batDau || session.phase == .ketQua {
                ToolbarItem(placement: .topBarTrailing) {
                    XuatPDFMenu(xuat: pdf, model: model, deID: deID, de: session.de)
                }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic)
            }
        }
        .dePDF(pdf)
        // `.task` chạy lại mỗi lần màn hiện lại (vd. quay về từ màn dạng): đã có đề thì không tải lại, kẻo mất bài đang làm.
        .task { if session.de == nil { await session.tai() } }
        .onAppear { session.trolaiMan() }
        .onDisappear { session.roiMan(); bang.dung() }
        .confirmationDialog(textNop, isPresented: $xacNhanNop, titleVisibility: .visible) {
            Button(session.phase == .phieu ? "Chấm bài" : "Nộp bài") { session.nop() }
            Button(session.phase == .phieu ? "Nhập tiếp" : "Làm tiếp", role: .cancel) {}
        }
        .onChange(of: session.phase) { _, p in
            bang.dung()
            if p == .ketQua && session.hetGio { baoHetGio = true }
        }
        .alert("Hết giờ", isPresented: $baoHetGio) {
            Button("Xem kết quả") {}
        } message: {
            Text("Bài đã được nộp tự động.")
        }
        .sheet(isPresented: $banDo) {
            Group {
            if let de = session.de {
                BanDoCauView(de: de, session: session) { i in
                    session.viTri = i
                    banDo = false
                }
                .presentationDetents([.medium, .large])
            }
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
    }

    private var textNop: String {
        guard let de = session.de else { return "Nộp bài?" }
        if session.phase == .phieu {
            let chua = de.cau.filter { $0.loai != .TL }.count - session.soDaLam
            return chua > 0 ? "Còn \(chua) câu chưa nhập, sẽ tính là bỏ trống. Chấm bài?" : "Chấm bài?"
        }
        let chua = de.cau.count - session.soDaLam
        return chua > 0 ? "Còn \(chua) câu chưa làm. Nộp bài?" : "Nộp bài?"
    }

    private var loiView: some View {
        VStack(spacing: Space.m) {
            Ico(.wifiSlash, size: 42.5).foregroundStyle(Ink.tertiary)
                .accessibilityHidden(true)
            Text(session.loiTai ?? "Không tải được đề.")
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
                .multilineTextAlignment(.center)
            Button("Thử lại") { Task { await session.tai() } }
                .buttonStyle(PrimaryButtonStyle(compact: true))
        }
        .padding(Space.xl)
    }

    // MARK: Làm bài

    private func lamBai(_ de: De) -> some View {
        VStack(spacing: 0) {
            header(de)
            TabView(selection: Binding(get: { session.viTri }, set: { session.viTri = $0; Haptics.select() })) {
                ForEach(Array(de.cau.enumerated()), id: \.offset) { i, c in
                    ScrollView {
                        VStack(alignment: .leading, spacing: Space.l) {
                            cauHeader(i, c, tong: de.cau.count)
                            if let a = c.nghe { NNBangCard(model: model, bang: bang, ten: a, lamDe: true) }
                            QuestionView(cau: c, answer: Binding(get: { session.tra(c) }, set: { session.datTra(c, $0) }),
                                         number: nil, showHeader: false)
                        }
                        .padding(.horizontal, Space.l)
                        .padding(.top, Space.m)
                        .padding(.bottom, Space.xl)
                    }
                    .scrollIndicators(.hidden)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            bottomNav(de)
        }
    }

    private func header(_ de: De) -> some View {
        VStack(spacing: Space.s) {
            HStack {
                DongHoLam(session: session)
                Spacer()
                Text("Đã làm \(session.soDaLam)/\(de.cau.count)")
                    .font(TypeScale.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Ink.secondary)
                    .contentTransition(.numericText(value: Double(session.soDaLam)))
                    .animation(Motion.snappy, value: session.soDaLam)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Ink.wash)
                    Capsule().fill(Palette.accent)
                        .frame(width: geo.size.width * CGFloat(session.viTri + 1) / CGFloat(max(de.cau.count, 1)))
                }
            }
            .frame(height: 3)
            .animation(Motion.smooth, value: session.viTri)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.m)
        .padding(.bottom, Space.xs)
    }

    private func cauHeader(_ i: Int, _ c: Cau, tong: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text("Câu \(i + 1)").font(TypeScale.title)
            Text("/\(tong)").font(TypeScale.callout).foregroundStyle(Ink.tertiary).monospacedDigit()
            QuestionChip(text: LoaiTen.ten(c.loai.rawValue))
            if let d = DeScoring.diemHienThi(session.de, c) { QuestionChip(text: d, tone: .accent) }
            Spacer(minLength: 0)
            Button {
                Haptics.select()
                withAnimation(Motion.snappy) { session.doiDauCo(c) }
            } label: {
                Ico(sf: session.danhDau(c) ? "flag.fill" : "flag", size: 21.2)
                    .foregroundStyle(session.danhDau(c) ? Palette.accent : Ink.tertiary)
                    .frame(width: Size.tap, height: Size.tap)
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel(session.danhDau(c) ? "Bỏ đánh dấu" : "Đánh dấu xem lại")
        }
    }

    private func bottomNav(_ de: De) -> some View {
        let i = session.viTri
        let cuoi = i >= de.cau.count - 1
        // Thanh nút nổi bằng Liquid Glass trên nội dung (không còn dải nền đặc).
        return GlassEffectContainer(spacing: Space.m) { HStack(spacing: Space.m) {
            Button {
                go(i - 1)
            } label: {
                Ico(.chevronLeft, size: 20, weight: .semibold)
                    .frame(width: 52, height: 48)
            }
            .buttonStyle(QuietButtonStyle(compact: true))
            .disabled(i <= 0)
            .accessibilityLabel("Câu trước")
            if cuoi {
                Button { xacNhanNop = true } label: { Text("Nộp bài") }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button { go(i + 1) } label: {
                    HStack(spacing: Space.s) { Text("Câu sau"); Ico(.chevronRight, size: 17.5, weight: .semibold) }
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        } }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
    }

    private func go(_ i: Int) {
        guard let n = session.de?.cau.count, i >= 0, i < n else { return }
        withAnimation(Motion.smooth) { session.viTri = i }
    }
}

extension DeScoring {
    static func diemHienThi(_ de: De?, _ c: Cau) -> String? {
        guard let de else { return nil }
        return "\(SoVN.diem(toiDa(de, c))) đ"
    }
}

// MARK: - Giới thiệu

private struct GioiThieuView: View {
    let de: De
    let session: LamBaiSession
    @State private var hoiLamLai = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(de.ten)
                        .font(TypeScale.largeTitle)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(de.cau.count) câu, \(de.thoiGian) phút, \(SoVN.diem(tong)) điểm")
                        .font(TypeScale.callout)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                }
                VStack(spacing: 0) {
                    ForEach(Array(phan.enumerated()), id: \.element.loai) { i, p in
                        if i > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline) }
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                SectionLabel(text: LoaiTen.phan(p.loai))
                                Text(LoaiTen.ten(p.loai)).font(TypeScale.body)
                            }
                            Spacer()
                            Text("\(p.n) câu, \(SoVN.diem(p.diem)) điểm")
                                .font(TypeScale.callout)
                                .foregroundStyle(Ink.secondary)
                                .monospacedDigit()
                        }
                        .padding(.vertical, Space.m)
                    }
                }
                .padding(.horizontal, Space.l)
                .surface()

                VStack(alignment: .leading, spacing: Space.xs) {
                    Label { Text("Đồng hồ chạy khi bạn ở trong bài, tạm dừng khi thoát ra.") } icon: { Ico(.timer) }
                    Label { Text("Bài làm dở được lưu trên máy.") } icon: { Ico(.server) }
                    Label { Text("Tự luận: làm ra giấy, nộp xong tự chấm theo lời giải.") } icon: { Ico(.taoDe) }
                }
                .font(TypeScale.caption)
                .foregroundStyle(Ink.secondary)
                .labelStyle(.titleAndIcon)

                VStack(spacing: Space.s) {
                    if let nhap = session.nhap, nhap.lamGiay == true {
                        Button { session.batDauGiay() } label: { Text("Nhập tiếp đáp án") }
                            .buttonStyle(PrimaryButtonStyle())
                    } else if let nhap = session.nhap {
                        Button {
                            session.batDau(tiepTuc: true)
                        } label: { Text("Làm tiếp, còn \(SoVN.dongHo(nhap.conLai))") }
                            .buttonStyle(PrimaryButtonStyle())
                        Button { hoiLamLai = true } label: { Text("Làm lại từ đầu") }
                            .buttonStyle(QuietButtonStyle())
                            .confirmationDialog("Bỏ phần đã làm dở và bắt đầu lại từ câu 1?", isPresented: $hoiLamLai, titleVisibility: .visible) {
                                Button("Làm lại từ đầu", role: .destructive) { session.batDau(tiepTuc: false) }
                                Button("Giữ bài đang làm", role: .cancel) {}
                            }
                    } else {
                        Button { session.batDau(tiepTuc: false) } label: { Label { Text("Làm trên máy") } icon: { Ico(.play) } }
                            .buttonStyle(PrimaryButtonStyle())
                        Button { session.batDauGiay() } label: { Label { Text("Đã làm trên giấy, nhập đáp án") } icon: { Ico(.pencil) } }
                            .buttonStyle(QuietButtonStyle())
                    }
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.l)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
    }

    private var tong: Double { de.cau.reduce(0) { $0 + DeScoring.toiDa(de, $1) } }

    private var phan: [(loai: String, n: Int, diem: Double)] {
        LoaiCau.allCases.compactMap { l in
            let ds = de.cau.filter { $0.loai == l }
            guard !ds.isEmpty else { return nil }
            return (l.rawValue, ds.count, ds.reduce(0) { $0 + DeScoring.toiDa(de, $1) })
        }
    }
}

// MARK: - Bản đồ câu

private struct BanDoCauView: View {
    let de: De
    let session: LamBaiSession
    let onPick: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    ForEach(LoaiCau.allCases, id: \.self) { l in
                        let ds = de.cau.enumerated().filter { $0.element.loai == l }
                        if !ds.isEmpty {
                            VStack(alignment: .leading, spacing: Space.s) {
                                SectionLabel(text: "\(LoaiTen.phan(l.rawValue)): \(LoaiTen.ten(l.rawValue))")
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: Space.s)], spacing: Space.s) {
                                    ForEach(ds, id: \.offset) { i, c in cell(i, c) }
                                }
                            }
                        }
                    }
                    HStack(spacing: Space.l) {
                        legend(fill: Palette.accent, text: "Đã làm")
                        legend(fill: Ink.wash, text: "Chưa làm")
                        HStack(spacing: 5) { Ico(.flag, size: 12.5).foregroundStyle(Palette.accent); Text("Đánh dấu") }
                            .font(TypeScale.caption).foregroundStyle(Ink.secondary)
                    }
                }
                .padding(Space.l)
            }
            .background { NenVuon(bo: false) }
            .navigationTitle("Bản đồ câu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic) }
        }
    }

    private func cell(_ i: Int, _ c: Cau) -> some View {
        let xong = session.daLam(c)
        let hien = i == session.viTri
        return Button {
            Haptics.select()
            onPick(i)
        } label: {
            ZStack(alignment: .topTrailing) {
                Text("\(i + 1)")
                    .font(.on(size: 16, weight: .semibold).monospacedDigit())
                    .foregroundStyle(xong ? Palette.onAccent : Palette.ink)
                    .frame(width: 48, height: 48)
                    .background(xong ? Palette.accent : Ink.wash, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                        .stroke(hien ? Palette.ink : .clear, lineWidth: Stroke.regular))
                if session.danhDau(c) {
                    Ico(.flag, size: 11.2)
                        .foregroundStyle(xong ? Palette.onAccent : Palette.accent)
                        .padding(5)
                }
            }
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
        .accessibilityLabel("Câu \(i + 1)\(xong ? ", đã làm" : "")\(session.danhDau(c) ? ", đã đánh dấu" : "")")
    }

    private func legend(fill: Color, text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(fill).frame(width: 12, height: 12)
            Text(text).font(TypeScale.caption).foregroundStyle(Ink.secondary)
        }
    }
}

/// Đồng hồ đếm ngược: view duy nhất đọc `conLai`, để mỗi nhịp không vẽ lại cả bài.
private struct DongHoLam: View {
    let session: LamBaiSession

    var body: some View {
        let con = session.conLai
        let gap = con < 300
        HStack(spacing: 6) {
            Ico(.timer, size: 17.5, weight: .semibold)
            Text(SoVN.dongHo(con))
                .font(TypeScale.headline.monospacedDigit())
                .contentTransition(.numericText(countsDown: true))
        }
        .foregroundStyle(gap ? Palette.sai : Palette.ink)
        .padding(.horizontal, Space.m)
        .frame(minHeight: 32)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Thời gian còn lại")
        .accessibilityValue("\(Int(con / 60)) phút")
        .background((gap ? Palette.sai.opacity(0.12) : Ink.wash), in: Capsule())
    }
}
