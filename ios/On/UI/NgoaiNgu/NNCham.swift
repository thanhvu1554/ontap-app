import AVFoundation
import SwiftUI

// MARK: Chấm phát âm tiếng Anh: ghi âm → box → Space ZeroGPU (wav2vec2 + GOP + cao độ).
// Kiểm trên speechocean762: điểm câu sát giám khảo (PCC 0.64 / 0.79 / 0.79), từng âm thì chưa tin được,
// nên app chỉ chấm câu và tô TỪ nghi sai, không báo lỗi từng âm.

struct NNKQCham: Decodable, Sendable {
    struct Diem: Decodable, Sendable { var chuan: Double; var troi: Double; var ngu: Double }
    struct Tu: Decodable, Sendable { var tu: String; var muc: String? }
    var loi: String?
    var diem: Diem?
    var tu: [Tu]?
    var caoDo: [Double?]?
    var caoDoMau: [Double?]?

    enum CodingKeys: String, CodingKey {
        case loi, diem, tu
        case caoDo = "cao_do"
        case caoDoMau = "cao_do_mau"
    }
}

/// Ghi âm m4a mono 16 kHz vào thư mục tạm.
@MainActor @Observable
final class NNGhiAm {
    private(set) var dangGhi = false
    private(set) var giay: Double = 0
    @ObservationIgnored private var rec: AVAudioRecorder?
    @ObservationIgnored private var dem: Task<Void, Never>?
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("on-cham.m4a")

    func batDau() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try s.setActive(true)
            let r = try AVAudioRecorder(url: file, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue])
            guard r.record(forDuration: 20) else { return false }
            rec = r
        } catch { return false }
        dangGhi = true
        giay = 0
        dem = Task { [weak self] in
            while let self, self.dangGhi, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self.giay = self.rec?.currentTime ?? self.giay
                if self.rec?.isRecording == false { self.dung(); break }
            }
        }
        return true
    }

    func dung() {
        rec?.stop()
        rec = nil
        dem?.cancel()
        dangGhi = false
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
    }
}

/// Màn đọc một câu và nhận điểm.
struct NNChamSheet: View {
    let nn: NgoaiNguStore
    let v: NNViDu
    @Environment(\.dismiss) private var dismiss
    @State private var ghi = NNGhiAm()
    @State private var dangCham = false
    @State private var kq: NNKQCham?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    HStack(alignment: .top, spacing: Space.m) {
                        NNPlayButton(nn: nn, lang: "en", name: v.au, size: 40)
                        VStack(alignment: .leading, spacing: 4) {
                            cauTo.font(.on(size: 22, weight: .semibold))
                            Text(v.nghia).font(TypeScale.callout).foregroundStyle(Ink.secondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    nutGhi
                    if let kq { ketQua(kq) }
                }
                .padding(Space.l)
            }
            .background(Palette.paper)
            .navigationTitle("Luyện phát âm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { ghi.dung(); dismiss() } } }
        }
        .onAppear { if LaunchOptions.current().screen == .cham { kq = Self.mau(v.chu) } }
    }

    /// Kết quả giả cho ảnh chụp CI.
    static func mau(_ cau: String) -> NNKQCham {
        let tu = cau.split(separator: " ").enumerated().map { i, w in NNKQCham.Tu(tu: String(w), muc: i == 1 ? "nghi" : i == 3 ? "tam" : "tot") }
        let ban: [Double?] = (0..<60).map { i in i % 17 == 0 ? nil : 3 * sin(Double(i) / 7) }
        let mau: [Double?] = (0..<60).map { i in i % 19 == 0 ? nil : 4 * sin(Double(i) / 6 + 0.4) }
        return NNKQCham(diem: .init(chuan: 7.4, troi: 8.2, ngu: 5.9), tu: tu, caoDo: ban, caoDoMau: mau)
    }

    /// Câu, từ nghi sai tô đỏ gạch chân, từ tạm tô vàng.
    private var cauTo: Text {
        guard let tu = kq?.tu, !tu.isEmpty else { return Text(v.chu).foregroundStyle(Palette.ink) }
        return tu.enumerated().reduce(Text("")) { t, p in
            let (i, w) = p
            var x = Text(w.tu)
            switch w.muc {
            case "nghi": x = x.foregroundStyle(Palette.sai).underline(true, color: Palette.sai)
            case "tam": x = x.foregroundStyle(Palette.vang)
            default: x = x.foregroundStyle(Palette.ink)
            }
            return t + Text(i > 0 ? " " : "") + x
        }
    }

    private var nutGhi: some View {
        VStack(spacing: Space.s) {
            Button {
                Haptics.tap()
                if ghi.dangGhi {
                    ghi.dung()
                    Task { await guiCham() }
                } else {
                    nn.dungPhat()
                    kq = nil
                    Task { if !(await ghi.batDau()) { Haptics.fail(); kq = NNKQCham(loi: "Không mở được micro") } }
                }
            } label: {
                Ico(sf: ghi.dangGhi ? "stop.fill" : "mic.fill", size: 30, weight: .semibold)
                    .foregroundStyle(ghi.dangGhi ? Palette.onAccent : Palette.accent)
                    .frame(width: 76, height: 76)
                    .background(Circle().fill(ghi.dangGhi ? Palette.sai : Palette.accent.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .disabled(dangCham)
            .accessibilityLabel(ghi.dangGhi ? "Dừng và chấm" : "Bắt đầu đọc")
            Text(dangCham ? "Đang chấm…" : ghi.dangGhi ? String(format: "Đang nghe %.1f s · bấm để dừng", ghi.giay) : "Nghe mẫu, rồi bấm micro và đọc to câu trên")
                .font(TypeScale.caption).foregroundStyle(Ink.secondary)
            if dangCham { ProgressView() }
        }
        .frame(maxWidth: .infinity)
    }

    private func guiCham() async {
        guard ghi.giay > 0.6 else { kq = NNKQCham(loi: "Ghi âm ngắn quá, đọc lại nhé"); return }
        dangCham = true
        defer { dangCham = false }
        kq = await nn.cham(cau: v.chu, mau: v.au, file: ghi.file)
        if kq?.loi == nil { Haptics.ok() } else { Haptics.fail() }
    }

    @ViewBuilder private func ketQua(_ k: NNKQCham) -> some View {
        if let loi = k.loi {
            Text(loi).font(TypeScale.callout).foregroundStyle(Palette.sai)
        } else if let d = k.diem {
            HStack(spacing: Space.s) {
                o("Độ chuẩn", d.chuan)
                o("Trôi chảy", d.troi)
                o("Ngữ điệu", d.ngu)
            }
            if let c = k.caoDo {
                VStack(alignment: .leading, spacing: Space.xs) {
                    SectionLabel(text: "Lên xuống giọng")
                    NNDuongGiong(ban: c, mau: k.caoDoMau ?? [])
                        .frame(height: 120)
                        .padding(Space.m)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Palette.card))
                    HStack(spacing: Space.m) {
                        chuThich(Ink.tertiary, "Giọng mẫu")
                        chuThich(Palette.accent, "Bạn")
                    }
                }
            }
            Text("Từ **đỏ**: máy nghi đọc chưa chuẩn · **vàng**: tạm được. Máy có thể nhầm (nhất là âm *th*), nên nghe lại mẫu rồi tự so.")
                .font(TypeScale.caption).foregroundStyle(Ink.secondary)
        }
    }

    private func o(_ ten: String, _ x: Double) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%.1f", x)).font(.on(size: 26, weight: .bold))
                .foregroundStyle(x >= 8 ? Palette.dung : x >= 6 ? Palette.vang : Palette.sai)
            Text(ten).font(TypeScale.caption).foregroundStyle(Ink.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.m)
        .background(RoundedRectangle(cornerRadius: 14).fill(Palette.card))
    }

    private func chuThich(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 4) {
            Capsule().fill(c).frame(width: 16, height: 3)
            Text(t).font(TypeScale.caption).foregroundStyle(Ink.secondary)
        }
    }
}

/// Hai đường cao độ (nửa cung so với giọng trung bình của mỗi người), co về cùng độ dài để so hình dạng.
struct NNDuongGiong: View {
    let ban: [Double?]
    let mau: [Double?]

    var body: some View {
        Canvas { ctx, size in
            func ve(_ d: [Double?], _ mau: Color, _ day: CGFloat) {
                guard d.count > 1 else { return }
                var p = Path()
                var dangVe = false
                for (i, y) in d.enumerated() {
                    guard let y else { dangVe = false; continue }
                    let pt = CGPoint(x: size.width * CGFloat(i) / CGFloat(d.count - 1),
                                     y: size.height * (0.5 - CGFloat(max(-9, min(9, y))) / 18))
                    if dangVe { p.addLine(to: pt) } else { p.move(to: pt); dangVe = true }
                }
                ctx.stroke(p, with: .color(mau), style: StrokeStyle(lineWidth: day, lineCap: .round, lineJoin: .round))
            }
            var giua = Path()
            giua.move(to: CGPoint(x: 0, y: size.height / 2))
            giua.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            ctx.stroke(giua, with: .color(Ink.faint), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            ve(mau, Ink.tertiary, 2.5)
            ve(ban, Palette.accent, 3)
        }
        .accessibilityLabel("Biểu đồ lên xuống giọng của bạn so với giọng mẫu")
    }
}

/// Nút micro nhỏ cạnh câu tiếng Anh: mở màn chấm phát âm.
struct NNNutCham: View {
    let nn: NgoaiNguStore
    let v: NNViDu
    @State private var mo = false

    var body: some View {
        Button {
            Haptics.tap()
            mo = true
        } label: {
            Ico(sf: "mic", size: 15, weight: .semibold)
                .foregroundStyle(Palette.accent)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Palette.accent.opacity(0.10)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Luyện phát âm câu này")
        .sheet(isPresented: $mo) { NNChamSheet(nn: nn, v: v) }
        .onAppear {
            // Ảnh chụp CI (màn "cham"): tự mở màn chấm của câu đầu tiên.
            guard LaunchOptions.current().screen == .cham, !Self.daMoMau else { return }
            Self.daMoMau = true
            mo = true
        }
    }

    @MainActor private static var daMoMau = false
}
