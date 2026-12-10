import AVFoundation
import CryptoKit
import MediaPlayer
import Observation
import OnCore
import UIKit

struct BaiNhac: Identifiable, Equatable, Sendable {
    let id: UInt64
    let ten: String
    let caSi: String
    let dai: Double
}

struct DsNhac: Identifiable, Equatable, Sendable {
    let id: String
    let ten: String
    let phu: String
}

/// Máy nhạc: phát nhạc trong thư viện Apple Music của máy (qua app Nhạc) hoặc ba bài "Băng Mochi" có sẵn, kèm lời chạy theo.
@MainActor @Observable
final class MayNhac {
    static let shared = MayNhac()

    enum Quyen { case chuaHoi, duoc, khong }
    enum LoiTT { case trong, dangTim, co, khongCo, matMang }

    private(set) var quyen = Quyen.chuaHoi
    private(set) var danhSach: [DsNhac] = []
    /// Danh sách đang mở (nil: đang ở trang gốc của thư viện).
    private(set) var dangMo: DsNhac?
    private(set) var bai: [BaiNhac] = []
    private(set) var hienTai: BaiNhac?
    private(set) var dangPhat = false
    private(set) var loi: [CauHat] = []
    private(set) var loiTT = LoiTT.trong
    /// Câu đang hát.
    private(set) var cau = -1

    // Sân khấu (nhớ giữa các lần mở)
    private(set) var nhom: [Int]
    private(set) var noi: Int
    var dem: Bool?

    @ObservationIgnored private var mock = false
    @ObservationIgnored private var bo: [String: [MPMediaItem]] = [:]
    @ObservationIgnored private var dangBang = false
    @ObservationIgnored private var bang: AVAudioPlayer?
    @ObservationIgnored private var moc = 0.0
    @ObservationIgnored private var mocLuc = Date()
    @ObservationIgnored private var docLuc = Date.distantPast
    @ObservationIgnored private var viecLoi: Task<Void, Never>?
    @ObservationIgnored private var nhoLoi: [String: String] = [:]
    @ObservationIgnored private(set) var bpm = 112.0

    private static let goc = "bang"
    static let bangMochi: [(bai: BaiNhac, bpm: Double, loi: [String])] = [
        (BaiNhac(id: 1, ten: "Mầm trên đầu", caSi: "Mochi", dai: 33.1), 118,
         ["Sáng ra nghe nắng gõ bên thềm", "Mầm xanh trên đầu cao thêm", "Một câu đúng là một giọt nước", "Tưới cho vườn mình xanh hơn"]),
        (BaiNhac(id: 2, ten: "Đom đóm ôn bài", caSi: "Ao Vịt", dai: 44.2), 88,
         ["Đêm thả đèn xuống mặt ao", "Đom đóm đọc bài khẽ thôi", "Còn một trang nữa là xong", "Vịt ngủ rồi, mình cũng ngủ thôi"]),
        (BaiNhac(id: 3, ten: "Chạy qua cổng đỏ", caSi: "Làng Pixel", dai: 27.6), 142,
         ["Một hai ba, chạy qua cổng đỏ", "Cánh hoa đuổi theo sau lưng", "Sai thì mình làm lại nhé", "Về đích rồi, cả làng mừng"]),
    ]

    private init() {
        let d = UserDefaults.standard
        let n = (d.array(forKey: "mayNhacNhom") as? [Int] ?? []).filter { NhanVat.tatCa.indices.contains($0) }
        nhom = n.isEmpty ? [0, 8, 10] : Array(n.prefix(3))
        let x = d.object(forKey: "mayNhacNoi") as? Int ?? 1
        noi = NoiMay.tatCa.indices.contains(x) ? x : 1
        danhSach = [DsNhac(id: Self.goc, ten: "Băng Mochi", phu: "3 bài có sẵn")]
    }

    // MARK: Vòng theo dõi (chỉ chạy khi đang mở máy)

    func chay(mock m: Bool) async {
        mock = m
        if mock { dungMau(); return }
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized:
            quyen = .duoc
            if danhSach.count < 2 { napThuVien() }
        case .notDetermined: quyen = .chuaHoi
        default: quyen = .khong
        }
        while !Task.isCancelled {
            doc()
            try? await Task.sleep(for: .milliseconds(120))
        }
        // rời máy: băng có sẵn thì dừng, nhạc Apple Music cứ phát tiếp để vừa học vừa nghe
        if dangBang, dangPhat { batTat() }
        if dangBang { AmThanh.shared.traPhien() }
    }

    private var may: MPMusicPlayerController { MPMusicPlayerController.systemMusicPlayer }

    private func doc() {
        if dangBang {
            if dangPhat, let b = bang, !b.isPlaying {
                // hết bài thì sang bài sau; dừng giữa chừng là do có cuộc gọi hoặc app khác giành loa
                if b.currentTime > 0.3 { dangPhat = false; moc = b.currentTime } else { sau() }
                return
            }
            if let b = bang { moc = b.currentTime; mocLuc = Date() }
        } else if quyen == .duoc, Date().timeIntervalSince(docLuc) > 0.9 {
            docLuc = Date()
            let m = may
            let chay = m.playbackState == .playing
            if chay != dangPhat { dangPhat = chay }
            let t = m.currentPlaybackTime
            moc = t.isFinite ? max(0, t) : 0
            mocLuc = Date()
            if let i = m.nowPlayingItem {
                let b = Self.doi(i)
                if b != hienTai {
                    bpm = i.beatsPerMinute > 40 ? Double(i.beatsPerMinute) : 112
                    hienTai = b
                    timLoi(b, trongMay: i.lyrics)
                }
            }
        }
        let c = LoiBaiHat.viTri(loi, giay())
        if c != cau { cau = c }
    }

    /// Giây đang phát, nội suy giữa hai lần hỏi.
    func giay(_ luc: Date = Date()) -> Double {
        let t = dangPhat ? moc + luc.timeIntervalSince(mocLuc) : moc
        guard let d = hienTai?.dai, d > 0 else { return max(0, t) }
        return min(d, max(0, t))
    }

    // MARK: Thư viện

    func xinQuyen() async {
        let ok = await Self.hoiQuyen()
        quyen = ok ? .duoc : .khong
        if ok { napThuVien() }
    }

    private nonisolated static func hoiQuyen() async -> Bool {
        await withCheckedContinuation { c in
            MPMediaLibrary.requestAuthorization { s in c.resume(returning: s == .authorized) }
        }
    }

    private static func doi(_ i: MPMediaItem) -> BaiNhac {
        BaiNhac(id: i.persistentID, ten: i.title ?? "Không tên", caSi: i.artist ?? "", dai: i.playbackDuration)
    }

    private func napThuVien() {
        var ds = [DsNhac(id: Self.goc, ten: "Băng Mochi", phu: "3 bài có sẵn")]
        let tat = MPMediaQuery.songs().items ?? []
        if !tat.isEmpty {
            bo["tat"] = tat
            bo["moi"] = Array(tat.sorted { $0.dateAdded > $1.dateAdded }.prefix(100))
            ds.append(DsNhac(id: "moi", ten: "Mới thêm", phu: "\(min(100, tat.count)) bài"))
            ds.append(DsNhac(id: "tat", ten: "Tất cả bài hát", phu: "\(tat.count) bài"))
        }
        for c in MPMediaQuery.playlists().collections ?? [] where c.count > 0 {
            guard let p = c as? MPMediaPlaylist else { continue }
            let id = "p\(p.persistentID)"
            bo[id] = p.items
            ds.append(DsNhac(id: id, ten: p.name ?? "Playlist", phu: "\(p.count) bài"))
        }
        danhSach = ds
    }

    func mo(_ d: DsNhac) {
        dangMo = d
        if d.id == Self.goc { bai = Self.bangMochi.map { $0.bai } } else if !mock { bai = (bo[d.id] ?? []).map(Self.doi) }
    }

    func dong() {
        dangMo = nil
        bai = []
    }

    // MARK: Điều khiển

    func phat(_ b: BaiNhac) {
        if dangMo?.id == Self.goc { return phatBang(Int(b.id) - 1) }
        guard !mock, let ds = bo[dangMo?.id ?? ""], let k = ds.firstIndex(where: { $0.persistentID == b.id }) else { return }
        boBang()
        // xếp bài được chọn lên đầu hàng đợi, các bài sau nối theo vòng
        let hang = Array((ds[k...] + ds[..<k]).prefix(300))
        let m = may
        m.shuffleMode = .off
        m.repeatMode = .all
        m.setQueue(with: MPMediaItemCollection(items: hang))
        m.play()
        dangPhat = true
        moc = 0
        mocLuc = Date()
        docLuc = Date()
    }

    func batTat() {
        guard !mock else { return }
        if dangBang {
            guard let b = bang else { return }
            if dangPhat { b.pause() } else { vePhienBang(); b.play() }
            dangPhat.toggle()
        } else if quyen == .duoc, hienTai != nil {
            if dangPhat { may.pause() } else { may.play() }
            moc = giay()
            mocLuc = Date()
            dangPhat.toggle()
            docLuc = Date()
        } else {
            phatBang(0)
        }
    }

    func sau() { doiBai(1) }
    func truoc() { doiBai(-1) }

    private func doiBai(_ d: Int) {
        guard !mock else { return }
        if dangBang, let h = hienTai {
            phatBang((Int(h.id) - 1 + d + 3) % 3)
        } else if quyen == .duoc, hienTai != nil {
            if d > 0 { may.skipToNextItem() } else { may.skipToPreviousItem() }
            docLuc = Date.distantPast
        } else {
            phatBang(0)
        }
    }

    func tua(den t: Double) {
        let t = max(0, min(t, (hienTai?.dai ?? t) - 0.5))
        moc = t
        mocLuc = Date()
        guard !mock else { return }
        if dangBang { bang?.currentTime = t } else if quyen == .duoc { may.currentPlaybackTime = t; docLuc = Date() }
    }

    private func vePhienBang() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
    }

    private func boBang() {
        guard dangBang else { return }
        bang?.stop()
        bang = nil
        dangBang = false
        dangPhat = false
        hienTai = nil
        AmThanh.shared.traPhien()
    }

    private func phatBang(_ k: Int) {
        let b = Self.bangMochi[k]
        guard !mock, let u = KhoGiaoDien.shared.tep("mn_bang\(k)", "m4a"), let p = try? AVAudioPlayer(contentsOf: u) else { return }
        vePhienBang()   // phiên riêng: nhạc đang phát ở app khác dừng lại, như mọi máy nghe nhạc
        bang = p
        dangBang = true
        p.volume = 0.8
        p.play()
        bpm = b.bpm
        hienTai = b.bai
        dangPhat = true
        moc = 0
        mocLuc = Date()
        viecLoi?.cancel()
        datLoiBang(k)
    }

    private func datLoiBang(_ k: Int) {
        let b = Self.bangMochi[k]
        let d = 60 / b.bpm * 8
        loi = (b.loi + b.loi).enumerated().map { CauHat(t: Double($0.offset) * d, chu: $0.element) }
        loiTT = .co
        cau = -1
    }

    // MARK: Lời bài hát

    private func timLoi(_ b: BaiNhac, trongMay: String?) {
        viecLoi?.cancel()
        loi = []
        cau = -1
        let khoa = b.ten + "|" + b.caSi
        if let s = nhoLoi[khoa] ?? Self.docDia(khoa) { return dat(s, khoa) }
        loiTT = .dangTim
        viecLoi = Task { [weak self] in
            // chuyển bài liên tục thì chỉ hỏi bài dừng lại
            try? await Task.sleep(for: .milliseconds(700))
            if Task.isCancelled { return }
            do {
                let s = try await Self.hoiLoi(b)
                if Task.isCancelled { return }
                if let s {
                    Self.ghiDia(khoa, s)
                    self?.dat(s, khoa)
                } else {
                    self?.dat(trongMay ?? "", khoa)
                }
            } catch {
                if Task.isCancelled { return }
                if let trongMay, !trongMay.isEmpty { self?.dat(trongMay, khoa) } else { self?.loiTT = .matMang }
            }
        }
    }

    func timLai() {
        guard let h = hienTai, !dangBang, !mock else { return }
        nhoLoi[h.ten + "|" + h.caSi] = nil
        timLoi(h, trongMay: nil)
    }

    private func dat(_ s: String, _ khoa: String) {
        nhoLoi[khoa] = s
        loi = LoiBaiHat.doc(s)
        loiTT = loi.isEmpty ? .khongCo : .co
    }

    private struct KetQua: Decodable, Sendable {
        let duration: Double?
        let syncedLyrics: String?
        let plainLyrics: String?
        var chu: String? { [syncedLyrics, plainLyrics].compactMap { $0 }.first { !$0.isEmpty } }
    }

    /// Kho lời LRCLIB (miễn phí, không cần khóa). Chỉ gửi tên bài, ca sĩ, độ dài; hỏi lần lượt, không song song.
    private nonisolated static func hoiLoi(_ b: BaiNhac) async throws -> String? {
        if let d = try await goi("get", ["track_name": b.ten, "artist_name": b.caSi, "duration": String(Int(b.dai.rounded()))]),
           let k = try? JSONDecoder().decode(KetQua.self, from: d), let s = k.chu { return s }
        try await Task.sleep(for: .milliseconds(400))
        guard let d = try await goi("search", ["track_name": LoiBaiHat.gonTen(b.ten), "artist_name": b.caSi]),
              let ds = try? JSONDecoder().decode([KetQua].self, from: d) else { return nil }
        let gan = ds.filter { abs(($0.duration ?? 0) - b.dai) <= 4 && $0.chu != nil }
            .sorted { abs(($0.duration ?? 0) - b.dai) < abs(($1.duration ?? 0) - b.dai) }
        if let k = gan.first(where: { !($0.syncedLyrics ?? "").isEmpty }) ?? gan.first { return k.chu }
        // không bản nào khớp độ dài: chỉ lấy chữ, vì thời gian sẽ lệch
        return ds.compactMap(\.plainLyrics).first { !$0.isEmpty }
    }

    private nonisolated static func goi(_ duong: String, _ q: [String: String]) async throws -> Data? {
        var c = URLComponents(string: "https://lrclib.net/api/\(duong)")!
        c.queryItems = q.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let u = c.url else { return nil }
        var r = URLRequest(url: u, timeoutInterval: 15)
        r.setValue("MayNhacPixel/1.0", forHTTPHeaderField: "User-Agent")
        let (d, p) = try await URLSession.shared.data(for: r)
        let ma = (p as? HTTPURLResponse)?.statusCode ?? 0
        if ma == 200 { return d }
        if ma == 404 { return nil }
        throw URLError(.badServerResponse)
    }

    private nonisolated static func tep(_ khoa: String) -> URL? {
        guard let g = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let t = SHA256.hash(data: Data(khoa.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        return g.appendingPathComponent("loi", isDirectory: true).appendingPathComponent(t + ".lrc")
    }

    private nonisolated static func docDia(_ khoa: String) -> String? {
        tep(khoa).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    private nonisolated static func ghiDia(_ khoa: String, _ s: String) {
        guard let u = tep(khoa) else { return }
        try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? s.write(to: u, atomically: true, encoding: .utf8)
    }

    // MARK: Sân khấu

    func moi(_ i: Int) {
        if nhom.contains(i) {
            if nhom.count > 1 { nhom.removeAll { $0 == i } }
        } else {
            if nhom.count == 3 { nhom.removeFirst() }
            nhom.append(i)
        }
        if !mock { UserDefaults.standard.set(nhom, forKey: "mayNhacNhom") }
    }

    func den(_ i: Int) {
        let n = NoiMay.tatCa.count
        noi = (i % n + n) % n
        if !mock { UserDefaults.standard.set(noi, forKey: "mayNhacNoi") }
    }

    /// Dữ liệu mẫu cho CI chụp ảnh: không đụng tới trình phát nhạc của máy.
    private func dungMau() {
        quyen = .duoc
        danhSach = [DsNhac(id: Self.goc, ten: "Băng Mochi", phu: "3 bài có sẵn"), DsNhac(id: "moi", ten: "Mới thêm", phu: "24 bài"),
                    DsNhac(id: "tat", ten: "Tất cả bài hát", phu: "312 bài"), DsNhac(id: "p1", ten: "Nhạc học bài", phu: "40 bài")]
        hienTai = Self.bangMochi[0].bai
        datLoiBang(0)
        moc = 5.2
        mocLuc = Date()
        cau = LoiBaiHat.viTri(loi, 5.2)
        noi = 1
        nhom = [0, 8, 10]
    }
}

// MARK: - Nhân vật và nơi chốn

struct NhanVat {
    enum Dieu { case nhun, nhay, lac, xoay, bay, dung }
    let ten: String
    let vo: UInt32
    let toi: UInt32
    let sang: UInt32
    let dieu: Dieu

    init(_ ten: String, _ vo: UInt32, _ toi: UInt32, _ sang: UInt32, _ dieu: Dieu) {
        self.ten = ten
        self.vo = vo
        self.toi = toi
        self.sang = sang
        self.dieu = dieu
    }

    static let tatCa: [NhanVat] = [
        .init("Mochi", 0xF0705F, 0xC44C45, 0xFF9C86, .nhun), .init("Bông", 0xE9B7C6, 0xC48A9F, 0xFBDBE5, .nhay),
        .init("Gấu Mọt", 0xB07C52, 0x85583A, 0xCFA077, .lac), .init("Cú Mèo", 0x8378C4, 0x5F559C, 0xAAA1E2, .xoay),
        .init("Cáo Con", 0xE8743B, 0xB95427, 0xFF9D68, .nhay), .init("Ếch Ộp", 0x5FA582, 0x417D60, 0x8FCFAE, .nhay),
        .init("Chuột Nhắt", 0x717A96, 0x51597A, 0x98A1BB, .lac), .init("Trúc", 0x5A5566, 0x3D3848, 0x857F93, .lac),
        .init("Buốt", 0x4A68A8, 0x34497A, 0x7A97D3, .lac), .init("Quạc", 0xF0BF3C, 0xC4922A, 0xFFDF83, .nhun),
        .init("Kẹo", 0xF09CC2, 0xC96F9A, 0xFFC9E0, .bay), .init("Rồng Ớt", 0x3FA898, 0x2B7D74, 0x78D3C5, .bay),
        .init("Ma Ú", 0xA49BDC, 0x7D73B8, 0xC9C2F2, .bay), .init("Capy", 0xA8784F, 0x7D5639, 0xC79A70, .dung),
        .init("Bíp Bíp", 0x8FA1B7, 0x6B7C93, 0xB9C8D8, .xoay),
    ]
}

struct NoiMay {
    enum Troi: String { case hoa, mua, chim, la, cat, den, tuyet, sao }
    let ten: String
    let troi: Troi

    init(_ ten: String, _ troi: Troi) {
        self.ten = ten
        self.troi = troi
    }

    @MainActor static var tatCa: [NoiMay] { KhoGiaoDien.shared.noi ?? macDinh }

    static let macDinh: [NoiMay] = [
        .init("Làng Mochi", .hoa), .init("Núi Phú Sĩ, Nhật", .hoa), .init("Tokyo, Nhật", .mua), .init("Maine, Mỹ", .chim),
        .init("New York, Mỹ", .la), .init("Paris, Pháp", .hoa), .init("London, Anh", .mua), .init("Santorini, Hy Lạp", .chim),
        .init("Giza, Ai Cập", .cat), .init("Cối xay gió, Hà Lan", .hoa), .init("Lâu đài Bayern, Đức", .la), .init("Vịnh Hạ Long", .chim),
        .init("Hội An", .den), .init("Sydney, Úc", .chim), .init("Iceland", .tuyet), .init("Vạn Lý Trường Thành", .la), .init("Mặt Trăng", .sao),
    ]
}

/// Ảnh của máy nhạc (Resources/May, sinh từ scripts/may_nhac/xuat.py).
@MainActor
enum AnhMay {
    private static var khung: [Int: UIImage] = [:]
    private static var tam: CGImage? { KhoGiaoDien.shared.anh("mn_nhanvat")?.cgImage }

    static func xoaNho() {
        khung = [:]
    }

    /// Khung hình 0, 1: mở mắt · 2, 3: cười · 4: ngủ.
    static func nhanVat(_ i: Int, _ f: Int) -> UIImage {
        if let a = khung[i * 5 + f] { return a }
        guard let c = tam?.cropping(to: CGRect(x: f * 32, y: i * 40, width: 32, height: 40)) else { return UIImage() }
        let a = UIImage(cgImage: c)
        khung[i * 5 + f] = a
        return a
    }

    static func noi(_ i: Int, dem: Bool) -> UIImage {
        let ten = "mn_noi\(i)_\(dem ? "toi" : "ngay")"
        return KhoGiaoDien.shared.anh(ten) ?? UIImage()
    }
}
