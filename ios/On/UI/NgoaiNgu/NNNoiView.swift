import SwiftUI

/// Bài nói: câu mẫu để nói theo, rồi các đề nói tự do (thu giọng thành chữ, bài mẫu, nhờ bot chữa).
struct NNNoiView: View {
    @Bindable var model: AppModel
    let bai: NNBai

    @State private var speech = NNSpeech()
    @State private var dang: Int?
    @State private var con = 0
    @State private var dem: Task<Void, Never>?
    @State private var noi: [Int: BaiNoi] = [:]
    @State private var xemMau: Set<Int> = []

    private struct BaiNoi {
        var chu: String
        var giay: Int
        var soTu: Int { chu.split(separator: " ").count }
    }

    private var nn: NgoaiNguStore { model.nn }
    private var de: [NNNoi] { bai.noi ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                NNBaiHeader(bai: bai)
                cauMau
                ForEach(Array(de.enumerated()), id: \.offset) { i, d in motDe(i, d) }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xxl)
        }
        .onAppear { nn.prefetch(bai) }
        .onDisappear {
            dem?.cancel()
            speech.cancel()
            dang = nil
        }
    }

    private var cauMau: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Câu nói hay dùng")
            LuyenCard {
                VStack(alignment: .leading, spacing: Space.m) {
                    ForEach(Array(bai.muc.flatMap { $0.viDu ?? [] }.enumerated()), id: \.offset) { _, v in
                        HStack(spacing: Space.m) {
                            NNPlayButton(nn: nn, lang: "en", name: v.au, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(v.chu).font(TypeScale.body).foregroundStyle(Palette.ink)
                                Text(v.nghia).font(TypeScale.callout).foregroundStyle(Ink.secondary)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            NNNutCham(nn: nn, v: v)
                        }
                    }
                    Button {
                        Haptics.tap()
                        model.open(.nnLuyen("en", bai.id))
                    } label: { Text("Luyện đọc to") }
                        .buttonStyle(PrimaryButtonStyle(compact: true))
                }
            }
        }
    }

    private func motDe(_ i: Int, _ d: NNNoi) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "\(d.loai), \(d.giay) giây")
            LuyenCard {
                VStack(alignment: .leading, spacing: Space.m) {
                    Text(d.de).font(TypeScale.title).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                    Text(d.deVi).font(TypeScale.callout).foregroundStyle(Ink.secondary).fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(d.goiY, id: \.self) { g in
                            HStack(spacing: Space.s) {
                                Circle().fill(Palette.accent).frame(width: 5, height: 5)
                                Text(g).font(TypeScale.callout).foregroundStyle(Palette.ink)
                            }
                        }
                    }
                    nutNoi(i, d)
                    if dang == i, let chu = speech.heard.first {
                        Text(chu).font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    }
                    if dang != i, let b = noi[i] { nhanXet(d, b) }
                    baiMau(i, d)
                }
            }
        }
    }

    private func nutNoi(_ i: Int, _ d: NNNoi) -> some View {
        Button { bamNoi(i, d) } label: {
            Label {
                Text(dang == i ? "Dừng, còn \(con) giây" : (noi[i] == nil ? "Bấm rồi nói" : "Nói lại"))
            } icon: {
                Ico(dang == i ? .stop : .mic)
            }
            .monospacedDigit()
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(dang != nil && dang != i)
    }

    @ViewBuilder
    private func nhanXet(_ d: NNNoi, _ b: BaiNoi) -> some View {
        if speech.state == .denied {
            Text("App chưa được phép dùng micro. Vào Cài đặt iPhone, mục Ôn, bật Micro và Nhận dạng giọng nói.")
                .font(TypeScale.callout).foregroundStyle(Palette.sai)
        } else if b.soTu == 0 {
            Text("Máy chưa nghe được gì. Thử nói to và gần điện thoại hơn.")
                .font(TypeScale.callout).foregroundStyle(Palette.sai)
        } else {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Máy nghe được").font(TypeScale.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                Text(b.chu).font(TypeScale.body).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                Text(loiKhuyen(d, b)).font(TypeScale.callout).foregroundStyle(Ink.secondary).fixedSize(horizontal: false, vertical: true)
                Button { nhoChua(d, b.chu) } label: {
                    Label { Text("Nhờ bot chữa bài nói") } icon: { Ico(.chat) }
                }
                .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
    }

    private func loiKhuyen(_ d: NNNoi, _ b: BaiNoi) -> String {
        let can = d.giay * 4 / 3   // khoảng 80 từ mỗi phút là vừa sức lớp 10
        let dau = "\(b.soTu) từ trong \(b.giay) giây. "
        if b.soTu >= can { return dau + "Đủ dài rồi, giờ so với bài mẫu xem thiếu ý nào." }
        return dau + "Cố nói thêm, khoảng \(can) từ là đẹp: thêm một lý do và một ví dụ."
    }

    @ViewBuilder
    private func baiMau(_ i: Int, _ d: NNNoi) -> some View {
        let mo = xemMau.contains(i)
        Button {
            Haptics.select()
            withAnimation(Motion.smooth) { xemMau.formSymmetricDifference([i]) }
        } label: {
            HStack(spacing: Space.s) {
                Text(mo ? "Ẩn bài mẫu" : "Xem bài mẫu").font(TypeScale.calloutStrong)
                Ico(.chevronDown, size: 16, weight: .semibold).rotationEffect(.degrees(mo ? 180 : 0))
            }
            .foregroundStyle(Palette.accent)
            .frame(minHeight: Size.tap)
        }
        .buttonStyle(.plain)
        if mo {
            HStack(alignment: .top, spacing: Space.m) {
                NNPlayButton(nn: nn, lang: "en", name: d.au, size: 36)
                Text(d.mau).font(TypeScale.body).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func bamNoi(_ i: Int, _ d: NNNoi) {
        if dang == i { speech.stop(); return }
        nn.dungPhat()
        speech.heard = []
        speech.state = .idle
        dang = i
        con = d.giay
        speech.toggle(locale: "en-US", giay: Double(d.giay)) { texts in
            xong(i, texts.first ?? "", d.giay - con)
        }
        dem?.cancel()
        dem = Task {
            var cho = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, dang == i else { return }
                switch speech.state {
                case .listening:
                    con = max(0, con - 1)
                case .denied, .unavailable:
                    xong(i, "", 0)
                    return
                case .idle:   // đang xin quyền micro
                    cho += 1
                    if cho > 60 { xong(i, "", 0); return }
                }
            }
        }
    }

    private func xong(_ i: Int, _ chu: String, _ giay: Int) {
        guard dang == i else { return }
        dang = nil
        dem?.cancel()
        let b = BaiNoi(chu: chu, giay: max(1, giay))
        withAnimation(Motion.smooth) { noi[i] = b }
        if b.soTu >= 5 {
            let dat = noi.values.filter { $0.soTu >= 5 }.count
            nn.ghiDiem(bai, Double(dat) / Double(max(1, de.count)))
        }
    }

    private func nhoChua(_ d: NNNoi, _ chu: String) {
        model.ask("Mình luyện nói tiếng Anh lớp 10. Đề: \(d.de)\nMình nói (máy ghi lại, có thể nghe nhầm vài từ): \"\(chu)\"\nSửa 2 lỗi ngữ pháp hoặc dùng từ quan trọng nhất, rồi viết lại bài của mình cho tự nhiên hơn. Trả lời ngắn, tiếng Việt.")
    }
}
