import AVFoundation
import OnCore
import SwiftUI

/// Máy phát một băng nghe dài: chạy, dừng, tua, đếm số lần nghe hết.
@MainActor @Observable
final class NNBang {
    var ten: String?
    var chay = false
    var dangTai = false
    var loi = false
    var giay: Double = 0
    var dai: Double = 0
    var lan = 0

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var canh: Task<Void, Never>?

    func bam(_ nn: NgoaiNguStore, _ t: String, base: URL?) {
        Haptics.tap()
        if chay, ten == t { dung(); return }
        if ten == t, player != nil { phat(); return }
        dung()
        player = nil; ten = t; giay = 0; dai = 0; lan = 0; dangTai = true; loi = false
        Task {
            let f = await nn.taiBang("en", t, base: base)
            guard ten == t, dangTai else { return }
            dangTai = false
            guard let f, let p = try? AVAudioPlayer(contentsOf: f) else {
                loi = true
                Haptics.fail()
                return
            }
            player = p
            dai = p.duration
            phat()
        }
    }

    func tua(_ s: Double) {
        giay = min(max(0, s), max(0, dai - 0.1))
        player?.currentTime = giay
    }

    /// Dừng (giữ chỗ đang nghe) và trả phiên âm thanh.
    func dung() {
        canh?.cancel()
        canh = nil
        if dangTai { dangTai = false; ten = nil }   // rời màn lúc đang tải thì thôi phát
        player?.pause()
        guard chay else { return }
        chay = false
        AmThanh.shared.im = false
        AmThanh.shared.traPhien()
    }

    private func phat() {
        guard let p = player else { return }
        AmThanh.shared.im = true
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        p.currentTime = giay
        chay = true
        guard p.play() else { loi = true; dung(); return }
        canh?.cancel()
        canh = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled, let self, let p = self.player else { return }
                if p.isPlaying { self.giay = p.currentTime; continue }
                // tự dừng sát cuối băng là nghe hết; dừng giữa chừng là có cuộc gọi chen ngang
                if self.giay > self.dai - 1 { self.lan += 1; self.giay = 0 }
                self.dung()
                return
            }
        }
    }
}

/// Thẻ băng nghe: nút chạy/dừng, thanh tua, đồng hồ, số lần đã nghe. Dùng ở bài nghe và trong đề Anh.
struct NNBangCard: View {
    let model: AppModel
    let bang: NNBang
    let ten: String
    var lamDe = false

    private var cua: Bool { bang.ten == ten }
    private var chay: Bool { cua && bang.chay }

    var body: some View {
        LuyenCard {
            VStack(spacing: Space.s) {
                HStack(spacing: Space.m) {
                    Button { bang.bam(model.nn, ten, base: model.settings.baseURL) } label: {
                        ZStack {
                            Circle().fill(Palette.accent)
                            if cua && bang.dangTai {
                                ProgressView().tint(Palette.onAccent)
                            } else {
                                Ico(chay ? .stop : .play, size: 28, weight: .semibold).foregroundStyle(Palette.onAccent)
                            }
                        }
                        .frame(width: 58, height: 58)
                    }
                    .buttonStyle(PressScaleStyle(scale: 0.94))
                    .accessibilityLabel(chay ? "Dừng băng nghe" : "Chạy băng nghe")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Băng nghe").font(TypeScale.headline).foregroundStyle(Palette.ink)
                        Text(chuThich).font(TypeScale.caption).foregroundStyle(cua && bang.loi ? Palette.sai : Ink.secondary)
                    }
                    Spacer(minLength: 0)
                    if !lamDe, cua, bang.dai > 0 {
                        Button { Haptics.select(); bang.tua(bang.giay - 5) } label: {
                            HStack(spacing: 3) {
                                Ico(.undo, size: 18, weight: .semibold)
                                Text("5s").font(TypeScale.caption.weight(.semibold))
                            }
                            .foregroundStyle(Palette.accent)
                            .frame(minWidth: Size.tap, minHeight: Size.tap)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Lùi 5 giây")
                    }
                }
                if cua, bang.dai > 0 {
                    Slider(value: Binding(get: { min(bang.giay, bang.dai) }, set: { bang.tua($0) }), in: 0...bang.dai)
                        .tint(Palette.accent)
                        .accessibilityLabel("Vị trí trong băng")
                }
            }
        }
    }

    private var chuThich: String {
        guard cua else { return "Đọc câu hỏi trước, rồi nghe 2 lần." }
        if bang.loi { return "Chưa tải được băng. Kiểm tra mạng rồi bấm lại." }
        if bang.dangTai { return "Đang tải…" }
        let g = "\(SoVN.dongHo(bang.giay)) / \(SoVN.dongHo(bang.dai))"
        return bang.lan > 0 ? "\(g), đã nghe \(bang.lan) lần" : g
    }
}
