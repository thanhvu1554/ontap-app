import Foundation
import OnCore

/// Phần API của giai đoạn 2B: ma trận, khung đề, job, mục lục thi (docs/PROTOCOL.md §5, §6).
/// Tách khỏi `OnTransport` để không đụng vào giao thức chung; sau khi gộp nhánh có thể dồn vào đó.
/// Mọi lời gọi theo môn mang `mon` (`toan`, `ly`, `hoa`, `anh`).
protocol DeAPI: Sendable {
    func matran(mon: String) async throws -> MaTran
    func khung(mon: String, cheDo: String, ma: [String], soCau: [String: Int], seed: Int?) async throws -> Khung
    func mucluc(mon: String) async throws -> String
    func startJob(_ request: DeJob, mon: String) async throws -> JobHandle
    func jobStream(_ handle: JobHandle) -> AsyncThrowingStream<StreamEvent, Error>
    func jobs() async throws -> [JobSummary]
    /// Thân JSON nguyên của đề (để lưu đĩa nguyên văn, tránh đổi khóa "TN/DS…" khi mã hóa lại).
    func deData(id: String, mon: String) async throws -> Data
    /// Bản Word của đề (máy chủ dựng bằng export_docx.py); kieu: "de" | "dapan".
    func docx(id: String, mon: String, kieu: String) async throws -> Data
}

// MARK: - Thật

final class DeHTTP: DeAPI {
    private let base: URL
    private let session: URLSession

    init(base: URL) {
        self.base = base
        let cfg = URLSessionConfiguration.default
        cfg.httpMaximumConnectionsPerHost = 4
        // Không chờ mạng vô hạn: mất mạng thì báo lỗi ngay để giao diện hiện trạng thái ngoại tuyến (SSE tự nối lại bằng vòng lặp).
        cfg.waitsForConnectivity = false
        cfg.timeoutIntervalForRequest = 35
        cfg.timeoutIntervalForResource = 24 * 3600
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.httpAdditionalHeaders = CuaMayChu.header(base)
        session = URLSession(configuration: cfg)
    }

    private func url(_ path: String) -> URL {
        (URL(string: "/api/v1" + path, relativeTo: base) ?? base).absoluteURL
    }

    private func make(_ path: String, method: String = "GET", body: Data? = nil, timeout: TimeInterval = 15) -> URLRequest {
        var r = URLRequest(url: url(path))
        r.httpMethod = method
        r.timeoutInterval = timeout
        r.httpBody = body
        if body != nil { r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        return r
    }

    private struct ErrorBody: Decodable { var loi: String? }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, resp) = try await session.data(for: request)
        guard let http = resp as? HTTPURLResponse, CuaMayChu.dung(http) else { throw TransportError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let loi = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.loi
            throw TransportError.http(status: http.statusCode, loi: loi)
        }
        return data
    }

    func matran(mon: String) async throws -> MaTran {
        try OnJSON.decode(MaTran.self, from: try await send(make("/matran?mon=\(mon)")))
    }

    func khung(mon: String, cheDo: String, ma: [String], soCau: [String: Int], seed: Int?) async throws -> Khung {
        var d: [String: Any] = ["mon": mon, "che_do": cheDo]
        if cheDo == "dang" {
            d["ma"] = ma
            if !soCau.isEmpty { d["so_cau"] = soCau }
        }
        if let seed { d["seed"] = seed }
        let body = try JSONSerialization.data(withJSONObject: d)
        return try OnJSON.decode(Khung.self, from: try await send(make("/khung", method: "POST", body: body)))
    }

    func mucluc(mon: String) async throws -> String {
        let data = try await send(make("/mucluc_thi?mon=\(mon)"))
        return String(decoding: data, as: UTF8.self)
    }

    func startJob(_ request: DeJob, mon: String) async throws -> JobHandle {
        let body = try request.body(mon: mon)
        return try OnJSON.decode(JobHandle.self, from: try await send(make("/jobs", method: "POST", body: body, timeout: 30)))
    }

    func jobs() async throws -> [JobSummary] {
        try OnJSON.decode([JobSummary].self, from: try await send(make("/jobs")))
    }

    func deData(id: String, mon: String) async throws -> Data {
        try await send(make("/de/\(id)?mon=\(mon)", timeout: 20))
    }

    func docx(id: String, mon: String, kieu: String) async throws -> Data {
        try await send(make("/xuat/\(id).docx?mon=\(mon)&kieu=\(kieu)", timeout: 200))
    }

    func jobStream(_ handle: JobHandle) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.run(handle, continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// SSE của job: tự nối lại bằng `Last-Event-ID` khi rớt mạng; lỗi 4xx (job không còn) thì dừng ngay.
    private func run(_ handle: JobHandle, _ out: AsyncThrowingStream<StreamEvent, Error>.Continuation) async throws {
        var parser = SSEParser()
        var attempt = 0
        var finished = false
        while !finished {
            guard let streamURL = URL(string: handle.stream, relativeTo: base) else { throw TransportError.badResponse }
            var req = URLRequest(url: streamURL.absoluteURL)
            req.timeoutInterval = 35
            req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
            if let last = parser.lastEventID { req.setValue(String(last), forHTTPHeaderField: "Last-Event-ID") }
            do {
                let (bytes, resp) = try await session.bytes(for: req)
                guard let http = resp as? HTTPURLResponse else { throw TransportError.badResponse }
                guard (200..<300).contains(http.statusCode) else {
                    throw TransportError.http(status: http.statusCode, loi: "Không còn theo dõi được job này (\(http.statusCode)).")
                }
                attempt = 0
                for try await byte in bytes {
                    guard let raw = parser.feed(byte: byte) else { continue }
                    let ev = StreamEvent.decode(raw)
                    out.yield(ev)
                    if ev.ketThuc { finished = true; break }
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError where error.code == .cancelled {
                throw error
            } catch let error as TransportError {
                throw error
            } catch {
                // rớt mạng: rơi xuống đoạn nối lại
            }
            if finished { break }
            attempt += 1
            guard attempt <= 8 else { throw TransportError.dropped }
            try await Task.sleep(for: .milliseconds(min(4000, 300 * (1 << min(attempt, 4)))))
            parser = SSEParser(lastEventID: parser.lastEventID)
        }
    }
}

// MARK: - Mock (CI chụp ảnh, không cần server)

final class MockDeAPI: DeAPI {
    private let goi: GoiDuLieu?

    init() {
        let url = Bundle.main.url(forResource: "mock-bundle", withExtension: "json")
        let data = url.flatMap { try? Data(contentsOf: $0) } ?? Data()
        goi = try? OnJSON.decode(GoiDuLieu.self, from: data)
    }

    /// Mock chỉ có gói Toán.
    private func goiCua(_ mon: String) throws -> GoiDuLieu {
        guard mon == "toan", let goi else { throw TransportError.http(status: 404, loi: "Chưa có môn \(mon)") }
        return goi
    }

    func matran(mon: String) async throws -> MaTran {
        MaTran.build(from: try goiCua(mon))
    }

    func mucluc(mon: String) async throws -> String {
        MucLucDoc.makeText(from: try goiCua(mon))
    }

    func jobs() async throws -> [JobSummary] { [] }
    func deData(id: String, mon: String) async throws -> Data { throw TransportError.http(status: 404, loi: "Mock không có thân JSON của đề") }
    func docx(id: String, mon: String, kieu: String) async throws -> Data { throw TransportError.http(status: 404, loi: "Mock không xuất Word") }

    func startJob(_ request: DeJob, mon: String) async throws -> JobHandle {
        JobHandle(jobId: "j_mock_\(request.loai)", stream: "/api/v1/stream/j_mock_\(request.loai)")
    }

    func jobStream(_ handle: JobHandle) -> AsyncThrowingStream<StreamEvent, Error> {
        let nap = handle.jobId.contains("nap")
        return AsyncThrowingStream { continuation in
            let task = Task {
                continuation.yield(.start(turnID: nil, chatID: nil, model: nil))
                continuation.yield(.queue(viTri: 1))
                try? await Task.sleep(for: .milliseconds(700))
                let steps: [(String, String, Int)] = nap
                    ? [("Đang đọc ảnh", "Đang dùng Read…", 25), ("Đang chép nguyên văn", "Đang dùng Write…", 55),
                       ("Đang gắn mã dạng", "Đang dùng Bash…", 80)]
                    : [("Đang chọn câu mẫu", "Đang dùng Read…", 20), ("Đang viết câu hỏi", "Đang dùng Write…", 45),
                       ("Đang kiểm đáp số bằng Python", "Đang dùng Bash…", 70), ("Đang chạy build", "Đang dùng Bash…", 90)]
                for s in steps {
                    if Task.isCancelled { break }
                    continuation.yield(.think(s.1))
                    continuation.yield(.progress(buoc: s.0, phanTram: s.2))
                    try? await Task.sleep(for: .milliseconds(1100))
                }
                let ketQua: JSONValue = nap
                    ? .object(["tom_tat": .string("Đã chép 3 ảnh vở, gắn mã C5.3, C5.4 và thêm 2 ví dụ vào kiến thức.")])
                    : .object(["de_id": .string("toan-d01")])
                continuation.yield(.progress(buoc: "Xong", phanTram: 100))
                continuation.yield(.done(tinID: nil, giay: 7.4, ketQua: ketQua))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Khung giả (cùng cấu trúc CV 7991, chọn dạng tất định theo seed)

    private struct Phan {
        var loai: String
        var soCau: Int
        var diem: Double
        var muc: [String]
        var mucY: [String]?
    }

    private static let cauTruc: [Phan] = [
        Phan(loai: "TN", soCau: 12, diem: 0.25, muc: Array(repeating: "NB", count: 8) + Array(repeating: "TH", count: 4)),
        Phan(loai: "DS", soCau: 2, diem: 1, muc: ["TH"], mucY: ["NB", "TH", "TH", "VD"]),
        Phan(loai: "TLN", soCau: 4, diem: 0.5, muc: ["TH", "TH", "VD", "VD"]),
        Phan(loai: "TL", soCau: 3, diem: 1, muc: ["TH", "VD", "VD"]),
    ]

    private struct LCG {
        var s: UInt64
        mutating func next() -> Double {
            s = s &* 6364136223846793005 &+ 1442695040888963407
            return Double(s >> 11) / Double(1 << 53)
        }
    }

    func khung(mon: String, cheDo: String, ma: [String], soCau: [String: Int], seed: Int?) async throws -> Khung {
        let g = try goiCua(mon)
        var rng = LCG(s: UInt64(truncatingIfNeeded: seed ?? 7))
        let dm: [(DangTaxo, String)] = g.chuongSapXep.flatMap { cd in
            (g.taxonomy[cd]?.dang ?? []).map { ($0, cd) }
        }
        func phamVi(_ x: DangTaxo, _ cd: String) -> String {
            g.phamVi.ngoaiKhung?[x.ma] ?? g.phamVi.chuong[cd]?.muc ?? "trong_tam"
        }
        func choPhep(_ cd: String, _ loai: String) -> Bool {
            g.phamVi.chuong[cd]?.loai?.contains(loai) ?? true
        }
        var o: [[String: Any]] = []
        var dung = Set<String>()
        func o1(_ idx: Int, _ p: Phan, _ muc: String?, _ x: DangTaxo, _ cd: String) -> [String: Any] {
            let mau = g.cauThat.filter { $0.ma == x.ma && $0.phan == p.loai }.map(\.id)
            var d: [String: Any] = ["id": String(idx + 1), "loai": p.loai, "diem": p.diem, "dang": x.ma, "ten_dang": x.ten,
                                    "cd": cd, "pham_vi": phamVi(x, cd), "ti_le_sai": 0.0, "mau": Array(mau.prefix(3))]
            if let y = p.mucY { d["muc_y"] = y } else if let muc { d["muc"] = muc }
            if let b = x.bai { d["bai_sgk"] = b }
            return d
        }
        if cheDo == "dang" {
            let chon = ma.compactMap { m in dm.first { $0.0.ma == m } }
            guard !chon.isEmpty else { throw TransportError.http(status: 400, loi: "Chưa chọn dạng nào hợp lệ") }
            var k = 0
            for p in Self.cauTruc {
                let n = soCau[p.loai] ?? (p.loai == "TN" ? max(chon.count, 5) : 0)
                for i in 0..<n {
                    let (x, cd) = chon[k % chon.count]
                    k += 1
                    o.append(o1(i, p, p.muc[i % p.muc.count], x, cd))
                }
            }
        } else {
            for p in Self.cauTruc {
                var cuDem = 0
                var mucs = p.muc
                for i in stride(from: mucs.count - 1, to: 0, by: -1) { mucs.swapAt(i, Int(rng.next() * Double(i + 1))) }
                for i in 0..<p.soCau {
                    let ung = dm.filter { x, cd in
                        let pv = phamVi(x, cd)
                        guard pv != "ngoai", !dung.contains(x.ma), choPhep(cd, p.loai) else { return false }
                        if pv == "cu" { return cuDem < (p.loai == "TN" ? 4 : (p.loai == "DS" ? 1 : 0)) }
                        return true
                    }
                    guard !ung.isEmpty else { continue }
                    let w = ung.map { x, cd -> Double in
                        let base = phamVi(x, cd) == "trong_tam" ? 3.0 : 1.0
                        return base * (1 + Double(g.tanSuat[x.ma]?.deThat ?? 0))
                    }
                    var r = rng.next() * w.reduce(0, +)
                    var pick = ung.count - 1
                    for (j, wj) in w.enumerated() {
                        if r < wj { pick = j; break }
                        r -= wj
                    }
                    let (x, cd) = ung[pick]
                    dung.insert(x.ma)
                    if phamVi(x, cd) == "cu" { cuDem += 1 }
                    o.append(o1(i, p, mucs[i % mucs.count], x, cd))
                }
            }
        }
        let diem = Dictionary(uniqueKeysWithValues: Self.cauTruc.map { ($0.loai, $0.diem) })
        let obj: [String: Any] = ["id": "\(mon)-d02", "mon": mon, "cau_truc": "bgd_ck", "ten": "Kiểm tra cuối kỳ I – chuẩn CV 7991",
                                  "thoi_gian": 90, "diem": diem, "luat": ["Không lặp dạng trong cùng phần"], "o": o]
        return try OnJSON.decode(Khung.self, from: try JSONSerialization.data(withJSONObject: obj))
    }
}
