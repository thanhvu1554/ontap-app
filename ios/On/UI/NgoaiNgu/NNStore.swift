import AVFoundation
import Foundation
import OnCore
import SwiftUI

// MARK: Dữ liệu (server: /web/data/ngoaingu.json, do Ontap/hethong/ngoaingu/build.py sinh)

struct NNViDu: Codable, Hashable, Sendable {
    var chu: String
    var doc: String?
    var nghia: String
    var en: String?
    var au: String?
    var auEn: String?
    /// Câu ngữ pháp có ô trống (＿＿), đáp án và các lựa chọn sai.
    var trong: String?
    var dap: String?
    var nhieu: [String]?
    /// Người nói (bài nghe).
    var ai: String?
}

/// Băng nghe trọn bài.
struct NNNghe: Codable, Hashable, Sendable { var au: String? }

/// Một đề nói tự do.
struct NNNoi: Codable, Hashable, Sendable {
    var loai: String
    var giay: Int
    var de: String
    var deVi: String
    var goiY: [String]
    var mau: String
    var au: String?
}

/// Một giai đoạn của lộ trình; `vang` là các bài 80/20 nên học trước, `canh` là số cảnh nền (mn_noi).
struct NNGiaiDoan: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var noi: String
    var ten: String
    var cap: String
    var canh: Int
    var mucTieu: String
    var chot: String
    var bai: [String]
    var vang: [String]
}

struct NNMuc: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var chu: String
    var doc: String?
    var ghiChu: String?
    var au: String?
    var viDu: [NNViDu]?
    var capDoi: [NNViDu]?
}

struct NNBai: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var ngonNgu: String
    var cap: String
    var nhom: String
    var dang: String
    var ten: String
    var gioiThieu: String?
    var muc: [NNMuc]
    var nghe: NNNghe?
    var cau: [Cau]?
    var noi: [NNNoi]?
}

struct NNLang: Codable, Hashable, Sendable {
    var ten: String
    var bai: [NNBai]
    var giaiDoan: [NNGiaiDoan]?
}

/// Một thứ để luyện: một chữ kana, một từ ví dụ, hoặc một cặp âm dễ nhầm.
struct NNUnit: Hashable, Sendable {
    enum Loai: Hashable, Sendable { case chu, tu, cap }
    let key: String
    let loai: Loai
    let chu: String
    var doc: String?
    var nghia: String?
    var en: String?
    var au: String?
    var auEn: String?
    var cap: [NNViDu] = []
    var trong: String?
    var dap: String?
    var nhieu: [String] = []
}

/// Hộp Leitner: đúng thì lên hộp (ôn thưa dần 1-3-7-14-30 ngày), sai về hộp 0.
struct NNTheo: Codable, Sendable {
    var b = 0
    var d: Double = 0
    var n = 0
    var s = 0
}

/// Thông tin cố định của từng ngôn ngữ: tên, cờ chữ, màu nền hero, giọng nhận diện.
struct NNLangStyle {
    let code: String
    let glyph: String
    let locale: String
    let colors: [Color]

    static func of(_ code: String) -> NNLangStyle {
        switch code {
        case "ja": return NNLangStyle(code: code, glyph: "あ", locale: "ja-JP",
                                      colors: [Color(hex: 0x2B2D6E), Color(hex: 0x8E2C48), Color(hex: 0xE0603F)])
        case "de": return NNLangStyle(code: code, glyph: "Ä", locale: "de-DE",
                                      colors: [Color(hex: 0x1E1E24), Color(hex: 0x9E2A2B), Color(hex: 0xE3A72F)])
        default: return NNLangStyle(code: code, glyph: "Aa", locale: "en-US",
                                    colors: [Color(hex: 0x1D3557), Color(hex: 0x457B9D), Color(hex: 0xA8DADC)])
        }
    }
}

// MARK: Kho

@MainActor @Observable
final class NgoaiNguStore {
    var data: [String: NNLang] = [:] {
        didSet { nhoBai = [:]; nhoTat = [:] }
    }
    var loading = false
    var loi: String?
    var lang: String {
        didSet { UserDefaults.standard.set(lang, forKey: "nn_lang") }
    }
    /// Tốc độ phát: 1 → 0,75 → 0,5.
    var rate: Float {
        didSet { UserDefaults.standard.set(rate, forKey: "nn_rate") }
    }
    private(set) var theo: [String: NNTheo]
    /// Điểm cao nhất của bài nghe, bài nói (0…1), theo id bài.
    private(set) var diem: [String: Double] = UserDefaults.standard.dictionary(forKey: "nn_diem") as? [String: Double] ?? [:]
    /// Tên mp3 đang phát (để nút ▶ đổi dạng).
    var playing: String?

    @ObservationIgnored private var base: URL?
    /// Mục luyện đã tách sẵn (cả ngàn từ, tách lại mỗi lần vẽ thì giật).
    @ObservationIgnored private var nhoBai: [String: [NNUnit]] = [:]
    @ObservationIgnored private var nhoTat: [String: [NNUnit]] = [:]
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var stopTask: Task<Void, Never>?

    init() {
        let d = UserDefaults.standard
        lang = d.string(forKey: "nn_lang") ?? "en"
        let r = d.float(forKey: "nn_rate")
        rate = r > 0 ? r : 1
        if let raw = d.data(forKey: "nn_theo"), let t = try? JSONDecoder().decode([String: NNTheo].self, from: raw) {
            theo = t
        } else {
            theo = [:]
        }
    }

    var langs: [String] { ["en", "ja", "de"].filter { data[$0] != nil } }
    var current: NNLang? { data[lang] }

    func bai(_ lang: String, _ id: String) -> NNBai? { data[lang]?.bai.first { $0.id == id } }

    // MARK: Tải dữ liệu (mạng → bộ nhớ đệm; mất mạng thì dùng bản đệm)

    private static var cacheDir: URL {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ngoaingu", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Dữ liệu mẫu cho ảnh chụp.
    func dungMau() {
        for (ma, ten) in [("ja", "Tiếng Nhật"), ("de", "Tiếng Đức"), ("en", "Tiếng Anh")] {
            let bai = (1...4).map { i in
                NNBai(id: "\(ma)-0\(i)", ngonNgu: ma, cap: "Cấp 1", nhom: "Mở đầu", dang: "tu", ten: "Bài mẫu \(i)", gioiThieu: nil,
                      muc: [NNMuc(id: "m\(i)", chu: "あ", doc: "a", ghiChu: nil, au: nil, viDu: nil, capDoi: nil)])
            }
            let gd = [("Làng Mochi", "Biết mặt chữ", 0, 1...3), ("Núi Phú Sĩ", "Sống sót ở Nhật", 1, 4...4)].map { noi, ten, canh, so in
                NNGiaiDoan(id: "g\(canh)", noi: noi, ten: ten, cap: "N5", canh: canh, mucTieu: "Chào hỏi, giới thiệu, hỏi giá.",
                           chot: "Học 46 chữ hiragana trước là đọc được phần lớn câu.", bai: so.map { "\(ma)-0\($0)" },
                           vang: so.prefix(2).map { "\(ma)-0\($0)" })
            }
            data[ma] = NNLang(ten: ten, bai: bai + (ma == "en" ? Self.mauAnh : []), giaiDoan: gd)
        }
        lang = "ja"
    }

    private static var mauAnh: [NNBai] {
        let loi = [NNMuc(id: "m1", chu: "Lời", viDu: [
            NNViDu(chu: "Why are your hands pink?", nghia: "Sao tay cậu hồng thế?", au: "a", ai: "Ben"),
            NNViDu(chu: "Don't laugh. I did the laundry.", nghia: "Đừng cười. Tớ giặt đồ.", au: "b", ai: "Mia"),
        ])]
        let cau = [
            Cau(id: "1", loai: .TN, dang: "C1.n1", muc: "TH", de: "What turned pink?",
                pa: ["a doctor's coat", "some football socks", "a school uniform", "Dad's shirts"], dapAn: "A"),
            Cau(id: "2", loai: .TLN, dang: "C1.n1", muc: "TH", de: "The whole family makes pizza every …….", dapAn: "Friday"),
        ]
        let nghe = NNBai(id: "mau-nghe", ngonNgu: "en", cap: "Unit 1", nhom: "Nghe", dang: "nghe", ten: "Vòng quay việc nhà",
                         gioiThieu: "**Dạng đề:** nghe hội thoại, chọn A, B, C, D.", muc: loi, nghe: NNNghe(au: "x"), cau: cau)
        let de = NNNoi(loai: "Nói một phút", giay: 60, de: "Talk about a person in your family you admire.",
                       deVi: "Kể về một người trong nhà mà bạn ngưỡng mộ.", goiY: ["Who it is", "What they are like"],
                       mau: "I'd like to talk about my grandmother.", au: "y")
        let noi = NNBai(id: "mau-noi", ngonNgu: "en", cap: "Unit 1", nhom: "Nói", dang: "noi", ten: "Nói về gia đình bạn",
                        gioiThieu: "Trả lời **3 câu**: ý chính, lý do, ví dụ.", muc: loi, noi: [de])
        return [nghe, noi]
    }

    private static func decode(_ raw: Data) throws -> [String: NNLang] {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        return try dec.decode([String: NNLang].self, from: raw)
    }

    func load(base: URL?) async {
        self.base = base
        let file = Self.cacheDir.appendingPathComponent("ngoaingu.json")
        if data.isEmpty, let raw = try? Data(contentsOf: file), let d = try? Self.decode(raw) {
            data = d
        }
        guard let base else { return }
        loading = true
        defer { loading = false }
        do {
            let url = base.appendingPathComponent("web/data/ngoaingu.json")
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 15
            for (k, v) in CuaMayChu.header(base) { req.setValue(v, forHTTPHeaderField: k) }
            let (raw, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200, CuaMayChu.dung(http) else { throw URLError(.badServerResponse) }
            let d = try Self.decode(raw)
            data = d
            loi = nil
            try? raw.write(to: file, options: .atomic)
            if data[lang] == nil, let first = langs.first { lang = first }
        } catch {
            if data.isEmpty { loi = "Không tải được bài học. Kiểm tra mạng và máy chủ trong Cài đặt." }
        }
    }

    // MARK: Âm thanh

    private func audioFile(_ lang: String, _ name: String) -> URL {
        let d = Self.cacheDir.appendingPathComponent("audio/\(lang)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d.appendingPathComponent(name + ".mp3")
    }

    private func fetchAudio(_ lang: String, _ name: String) async -> URL? {
        let f = audioFile(lang, name)
        if FileManager.default.fileExists(atPath: f.path) { return f }
        guard let base else { return nil }
        let url = base.appendingPathComponent("web/audio/\(lang)/\(name).mp3")
        var req = URLRequest(url: url)
        for (k, v) in CuaMayChu.header(base) { req.setValue(v, forHTTPHeaderField: k) }
        guard let res = try? await URLSession.shared.data(for: req),
              let http = res.1 as? HTTPURLResponse, http.statusCode == 200, CuaMayChu.dung(http) else { return nil }
        try? res.0.write(to: f, options: .atomic)
        return f
    }

    /// Gửi bản ghi âm lên box để chấm phát âm (box chuyển sang Space ZeroGPU).
    func cham(cau: String, mau: String?, file: URL) async -> NNKQCham {
        guard let base, let data = try? Data(contentsOf: file) else { return NNKQCham(loi: "Chưa kết nối máy chủ") }
        var c = URLComponents(url: base.appendingPathComponent("api/v1/cham"), resolvingAgainstBaseURL: false)
        c?.queryItems = [URLQueryItem(name: "cau", value: cau), URLQueryItem(name: "lang", value: "en"), URLQueryItem(name: "duoi", value: "m4a")]
            + (mau.map { [URLQueryItem(name: "mau", value: "\($0).mp3")] } ?? [])
        guard let url = c?.url else { return NNKQCham(loi: "Câu lỗi") }
        var req = URLRequest(url: url, timeoutInterval: 150)
        req.httpMethod = "POST"
        req.httpBody = data
        req.setValue("audio/mp4", forHTTPHeaderField: "Content-Type")
        for (k, v) in CuaMayChu.header(base) { req.setValue(v, forHTTPHeaderField: k) }
        guard let (d, r) = try? await URLSession.shared.data(for: req), let http = r as? HTTPURLResponse else {
            return NNKQCham(loi: "Không gửi được, kiểm tra mạng")
        }
        guard http.statusCode == 200, let kq = try? JSONDecoder().decode(NNKQCham.self, from: d) else {
            return NNKQCham(loi: "Máy chủ lỗi (\(http.statusCode))")
        }
        return kq
    }

    /// Tải băng nghe (đề Anh mở được khi chưa vào màn Ngoại ngữ lần nào).
    func taiBang(_ lang: String, _ name: String, base: URL?) async -> URL? {
        if self.base == nil { self.base = base }
        return await fetchAudio(lang, name)
    }

    func dungPhat() {
        stopTask?.cancel()
        player?.stop()
        playing = nil
    }

    /// Phát một mp3; nghe được cả khi gạt nút im lặng (phiên .playback), không dừng nhạc người dùng đang nghe.
    func play(_ lang: String, _ name: String?) {
        guard let name else { return }
        Task {
            guard let f = await fetchAudio(lang, name) else { Haptics.fail(); return }
            guard let p = try? AVAudioPlayer(contentsOf: f) else { return }
            player?.stop()
            AmThanh.shared.dangDoc = true
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            p.enableRate = true
            p.rate = rate
            p.play()
            player = p
            playing = name
            stopTask?.cancel()
            let dur = p.duration / Double(rate)
            stopTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(dur + 0.1))
                guard !Task.isCancelled else { return }
                self?.playing = nil
                // đang thu giọng nói thì phiên là của micro, đừng giành lại
                if AVAudioSession.sharedInstance().category != .playAndRecord { AmThanh.shared.traPhien() }
            }
        }
    }

    /// Tải trước audio của một bài (4 luồng) để bấm là nghe ngay.
    func prefetch(_ bai: NNBai) {
        var names: [(String, String)] = []
        for n in bai.noi ?? [] { if let a = n.au { names.append(("en", a)) } }
        for m in bai.muc {
            if let a = m.au { names.append((bai.ngonNgu, a)) }
            for v in (m.viDu ?? []) + (m.capDoi ?? []) {
                if let a = v.au { names.append((bai.ngonNgu, a)) }
                if let a = v.auEn { names.append(("en", a)) }
            }
        }
        Task {
            await withTaskGroup(of: Void.self) { g in
                var i = 0
                for (l, n) in names {
                    if i >= 4 { await g.next() }
                    g.addTask { _ = await self.fetchAudio(l, n) }
                    i += 1
                }
            }
        }
    }

    func doiTocDo() {
        rate = rate == 1 ? 0.75 : (rate == 0.75 ? 0.5 : 1)
        Haptics.select()
    }

    // MARK: Tiến độ

    func cham(_ key: String, dung: Bool) {
        PetHoc.shared.traLoi(dung, ngoaiNgu: true)
        let hop: [Double] = [0, 1, 3, 7, 14, 30]
        var t = theo[key] ?? NNTheo()
        t.n += 1
        if dung { t.s += 1; t.b = min(5, t.b + 1) } else { t.b = 0 }
        t.d = Date().timeIntervalSince1970 + hop[t.b] * 86400
        theo[key] = t
        if let raw = try? JSONEncoder().encode(theo) { UserDefaults.standard.set(raw, forKey: "nn_theo") }
    }

    func units(_ bai: NNBai) -> [NNUnit] {
        if let co = nhoBai["\(bai.ngonNgu)/\(bai.id)"] { return co }
        let l = bai.ngonNgu
        var u: [NNUnit] = []
        for m in bai.muc {
            if let cap = m.capDoi {
                u.append(NNUnit(key: "\(l):\(m.chu)", loai: .cap, chu: m.chu, cap: cap))
                continue
            }
            if bai.dang == "chu_cai", m.au != nil {
                u.append(NNUnit(key: "\(l):\(m.chu)", loai: .chu, chu: m.chu, doc: m.doc, au: m.au))
            }
            for v in m.viDu ?? [] {
                u.append(NNUnit(key: "\(l):\(v.chu)", loai: .tu, chu: v.chu, doc: v.doc, nghia: v.nghia, en: v.en, au: v.au, auEn: v.auEn,
                                trong: v.trong, dap: v.dap, nhieu: v.nhieu ?? []))
            }
        }
        nhoBai["\(l)/\(bai.id)"] = u
        return u
    }

    func allUnits(_ lang: String) -> [NNUnit] {
        if let co = nhoTat[lang] { return co }
        _ = data
        var seen = Set<String>()
        let u = (data[lang]?.bai ?? []).flatMap(units).filter { seen.insert($0.key).inserted }
        nhoTat[lang] = u
        return u
    }

    func ghiDiem(_ bai: NNBai, _ t: Double) {
        PetHoc.shared.traLoi(t >= 0.5, ngoaiNgu: true)
        guard t > (diem[bai.id] ?? 0) else { return }
        diem[bai.id] = t
        UserDefaults.standard.set(diem, forKey: "nn_diem")
    }

    func tienDo(_ bai: NNBai) -> Double {
        if bai.cau != nil || bai.noi != nil { return diem[bai.id] ?? 0 }
        let u = units(bai)
        guard !u.isEmpty else { return 0 }
        return Double(u.filter { (theo[$0.key]?.b ?? 0) >= 2 }.count) / Double(u.count)
    }

    func denHan(_ lang: String) -> [NNUnit] {
        let now = Date().timeIntervalSince1970
        return allUnits(lang).filter { u in theo[u.key].map { $0.d <= now } ?? false }
    }

    func soThuoc(_ lang: String) -> (Int, Int) {
        let all = allUnits(lang)
        return (all.filter { (theo[$0.key]?.b ?? 0) >= 2 }.count, all.count)
    }
}
