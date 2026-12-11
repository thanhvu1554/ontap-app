import AVFoundation
import UIKit

/// Tiếng của Vườn pixel (Resources/Am, sinh từ scripts/am_thanh.py).
enum TiengVuon: String, CaseIterable, Sendable {
    case cham, chon, dung, sai, an, lencap, di, nuoc, vit, la, xoa
}

/// Tiếng động và nhạc nền của kiểu Vườn. Nguyên tắc: **không bao giờ át nhạc của người dùng**.
/// Phiên `.ambient` hoà chung với app khác và im theo nút gạt; đang có nhạc thì nhạc nền tự tắt, tiếng động nhỏ hẳn đi.
@MainActor
final class AmThanh {
    static let shared = AmThanh()

    var tiengOn = true
    var nhacOn = true { didSet { capNhat() } }
    /// Đang ở Máy nhạc: không chen nhạc nền.
    var im = false { didSet { if im != oldValue { capNhat() } } }

    /// Đang phát giọng đọc ngoại ngữ: nhạc nền nhỏ xuống chứ không tắt.
    var dangDoc = false { didSet { if dangDoc != oldValue { capNhat() } } }

    private var hoatDong = false
    private var tieng: [TiengVuon: AVAudioPlayer] = [:]
    private var keuP: [Int: AVAudioPlayer] = [:]
    private var nen: AVAudioPlayer?
    private var nenTen = ""
    private var canh: Task<Void, Never>?
    private var tat: Task<Void, Never>?

    private init() {}

    private var phien: AVAudioSession { AVAudioSession.sharedInstance() }
    private var coNhac: Bool { phien.isOtherAudioPlaying || phien.secondaryAudioShouldBeSilencedHint }

    /// Có tệp tiếng mới: lần phát sau nạp lại (nhạc nền đang chạy thì để nguyên).
    func xoaNho() {
        tieng = [:]
        keuP = [:]
    }

    /// App hiện hay ẩn.
    func hien(_ on: Bool) {
        guard on != hoatDong else { return }
        hoatDong = on
        canh?.cancel()
        canh = nil
        if on {
            // iOS không báo lúc app khác bắt đầu phát, nên nhìn lại mỗi 2 giây.
            canh = Task { [weak self] in
                while !Task.isCancelled {
                    self?.capNhat()
                    try? await Task.sleep(for: .seconds(2))
                }
            }
        } else {
            capNhat()
        }
    }

    func choi(_ t: TiengVuon) {
        guard tiengOn, hoatDong, ThemeState.shared.laVuon, phien.category != .playAndRecord else { return }
        if phien.category != .playback { vePhienNen() }
        if tieng[t] == nil { tieng[t] = Self.nap("am_\(t.rawValue)") }
        guard let p = tieng[t] else { return }
        p.volume = coNhac ? 0.1 : 0.32
        p.currentTime = 0
        p.play()
    }

    /// Tiếng kêu của nhân vật ở Máy nhạc.
    func keu(_ i: Int) {
        guard tiengOn, hoatDong, phien.category != .playAndRecord else { return }
        if phien.category != .playback { vePhienNen() }
        if keuP[i] == nil { keuP[i] = Self.nap("am_keu_\(i)") }
        guard let p = keuP[i] else { return }
        p.volume = coNhac ? 0.12 : 0.4
        p.currentTime = 0
        p.play()
    }

    /// Nghe, nói ngoại ngữ xong: trả phiên âm thanh về kiểu hoà chung.
    func traPhien() {
        vePhienNen()
        dangDoc = false
        capNhat()
    }

    private func vePhienNen() {
        guard phien.category != .ambient else { return }
        try? phien.setCategory(.ambient, mode: .default)
    }

    /// Bật hoặc tắt dần nhạc nền cho khớp tình hình.
    func capNhat() {
        let bat = hoatDong && nhacOn && !im && ThemeState.shared.laVuon && !coNhac
            && phien.category != .playAndRecord
            && (phien.category != .playback || phien.categoryOptions.contains(.mixWithOthers))   // .playback riêng là của Máy nhạc
        guard bat else { return tatNen() }
        let dem = VuonAnh.dem(UITraitCollection.current.userInterfaceStyle == .dark ? .dark : .light)
        let ten = dem ? "am_nen_toi" : "am_nen_ngay"
        tat?.cancel()
        tat = nil
        if ten != nenTen || nen == nil {
            nen?.stop()
            nen = Self.nap(ten)
            nen?.numberOfLoops = -1
            nen?.volume = 0
            nenTen = ten
        }
        guard let nen else { return }
        if !nen.isPlaying {
            if !dangDoc { vePhienNen() }
            nen.volume = 0
            nen.play()
        }
        let muc: Float = dangDoc ? 0.05 : 0.14
        if abs(nen.volume - muc) > 0.005 { nen.setVolume(muc, fadeDuration: dangDoc ? 0.2 : 1.5) }
    }

    private func tatNen() {
        guard let nen, nen.isPlaying, tat == nil else { return }
        nen.setVolume(0, fadeDuration: 0.5)
        tat = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.55))
            if Task.isCancelled { return }
            self?.nen?.pause()
            self?.tat = nil
        }
    }

    private static func nap(_ ten: String) -> AVAudioPlayer? {
        guard let u = KhoGiaoDien.shared.tep(ten, "wav"), let p = try? AVAudioPlayer(contentsOf: u) else { return nil }
        p.prepareToPlay()
        return p
    }
}
