import Foundation
import Observation
import OnCore

/// Lưu file nhỏ trong Application Support (bài làm dở, đề đã tải, mục lục thi). Chế độ mock không ghi.
enum DeFiles {
    private static var dir: URL {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return base
    }

    static func read(_ name: String) -> Data? { try? Data(contentsOf: dir.appendingPathComponent(name)) }
    static func write(_ name: String, _ data: Data) { try? data.write(to: dir.appendingPathComponent(name), options: .atomic) }
    static func remove(_ name: String) { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
}

// MARK: - Một job đang theo dõi

@MainActor @Observable
final class JobRun: Identifiable {
    enum State: Sendable { case cho, chay, xong, loi }

    nonisolated let id: String
    nonisolated let loai: String
    var ten: String
    var state: State = .cho
    var phanTram: Double = 0
    var buoc = "Đang chuẩn bị"
    var viTri: Int?
    var thinks: [String] = []
    var ketQua: JSONValue?
    var loi: String?
    var giay: Double?
    let batDau = Date()
    @ObservationIgnored var task: Task<Void, Never>?

    init(id: String, loai: String, ten: String) {
        self.id = id; self.loai = loai; self.ten = ten
    }

    var dangChay: Bool { state == .cho || state == .chay }
    var deID: String? { ketQua?["de_id"]?.string }
    var tomTat: String? { ketQua?["tom_tat"]?.string }

    func apply(_ ev: StreamEvent) {
        switch ev {
        case .start:
            break
        case .queue(let n):
            if state == .cho { viTri = n }
        case .think(let t):
            state = .chay
            viTri = nil
            if !t.isEmpty, thinks.last != t { thinks.append(t) }
            if thinks.count > 3 { thinks.removeFirst(thinks.count - 3) }
        case .progress(let b, let p):
            state = .chay
            viTri = nil
            if !b.isEmpty { buoc = b }
            if let p { phanTram = max(phanTram, Double(p)) }
        case .done(_, let giay, let kq):
            state = .xong
            phanTram = 100
            ketQua = kq
            self.giay = giay
        case .error(let l, _):
            state = .loi
            loi = l
        case .delta, .card, .other:
            break
        }
    }

    func fail(_ message: String) {
        guard dangChay else { return }
        state = .loi
        loi = message
    }

    func cancelTask() {
        task?.cancel()
        task = nil
    }
}

// MARK: - Trung tâm của giai đoạn 2B

/// Giữ danh sách job đang theo dõi (để "Đề của tôi" hiện job đang chạy), chọn API thật hoặc mock, mục lục thi.
@MainActor @Observable
final class DeKit {
    static let shared = DeKit()

    private(set) var runs: [JobRun] = []
    private(set) var mucluc: MucLucDoc?
    private(set) var muclucLoi: String?
    private(set) var matran: MaTran?
    /// Môn của `matran`/`mucluc` đang giữ (đổi môn thì bỏ, tải lại theo môn mới).
    @ObservationIgnored private var monDaTai: MonHoc?

    @ObservationIgnored private var mock: MockDeAPI?
    @ObservationIgnored private var https: [String: DeHTTP] = [:]
    @ObservationIgnored private var adopted = false

    var dangChay: [JobRun] { runs.filter { $0.dangChay } }
    func run(id: String) -> JobRun? { runs.first { $0.id == id } }

    func api(for model: AppModel) -> any DeAPI {
        if model.options.mock {
            if let mock { return mock }
            let m = MockDeAPI()
            mock = m
            return m
        }
        let base = model.settings.baseURL ?? URL(string: "http://mytv:8080")!
        if let h = https[base.absoluteString] { return h }
        let h = DeHTTP(base: base)
        https[base.absoluteString] = h
        return h
    }

    // MARK: Job

    func start(_ request: DeJob, ten: String, model: AppModel) async throws -> JobRun {
        let api = api(for: model)
        let handle = try await api.startJob(request, mon: model.mon.rawValue)
        if let old = run(id: handle.jobId) { old.cancelTask(); runs.removeAll { $0 === old } }
        let job = JobRun(id: handle.jobId, loai: request.loai, ten: ten)
        runs.insert(job, at: 0)
        attach(job, handle: handle, api: api, model: model)
        return job
    }

    private func attach(_ run: JobRun, handle: JobHandle, api: any DeAPI, model: AppModel) {
        run.task = Task { [weak run, weak model] in
            guard let run else { return }
            do {
                for try await ev in api.jobStream(handle) {
                    run.apply(ev)
                    if ev.ketThuc { break }
                }
                if Task.isCancelled { return }   // đã bị gỡ khỏi danh sách: không báo lỗi, không rung
                run.fail("Mất kết nối giữa chừng. Job có thể vẫn đang chạy trên máy chủ.")
            } catch {
                if Task.isCancelled { return }
                run.fail((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
            }
            guard let model else { return }
            if run.state == .xong {
                Haptics.ok()
                await model.refreshBundle()
            } else if run.state == .loi {
                Haptics.fail()
            }
        }
    }

    /// Mở app giữa lúc job đang chạy trên server: nối lại luồng để hiện ở "Đề của tôi".
    func adoptRunning(model: AppModel) async {
        guard !model.options.mock else { return }
        let api = api(for: model)
        guard let list = try? await api.jobs() else { return }
        for s in list where (s.trangThai == "cho" || s.trangThai == "chay") && run(id: s.id) == nil {
            let ten = s.loai == "ra_de" ? "Đề đang sinh" : (s.loai == "nap" ? "Nạp kiến thức" : "Sinh câu luyện")
            let job = JobRun(id: s.id, loai: s.loai, ten: ten)
            runs.append(job)
            attach(job, handle: JobHandle(jobId: s.id, stream: s.stream ?? "/api/v1/stream/\(s.id)"), api: api, model: model)
        }
    }

    func dismiss(_ run: JobRun) {
        run.cancelTask()
        runs.removeAll { $0 === run }
    }

    /// Chụp ảnh mock: một job đứng ở giữa chừng, không cần chạy luồng.
    func seedMockJob() -> JobRun {
        if let r = run(id: "j_mock_seed") { return r }
        let r = JobRun(id: "j_mock_seed", loai: "ra_de", ten: "Đề ôn tổng · cuối kỳ I")
        r.state = .chay
        r.phanTram = 62
        r.buoc = "Đang kiểm đáp số bằng Python"
        r.thinks = ["Đang dùng Read…", "Đang dùng Write…", "Đang dùng Bash…"]
        runs.insert(r, at: 0)
        return r
    }

    // MARK: Ma trận và mục lục thi

    /// Đổi môn: bỏ ma trận và mục lục của môn cũ (màn mở lại sẽ tải theo môn mới).
    func doiMon() {
        matran = nil
        mucluc = nil
        muclucLoi = nil
        monDaTai = nil
    }

    private func dungMon(_ model: AppModel) {
        if monDaTai != model.mon { doiMon(); monDaTai = model.mon }
    }

    func loadMaTran(model: AppModel) async {
        dungMon(model)
        let mon = model.mon
        if let goi = model.goi, matran == nil { matran = MaTran.build(from: goi) }
        if let m = try? await api(for: model).matran(mon: mon.rawValue), model.mon == mon { matran = m }
    }

    func loadMucLuc(model: AppModel) async {
        dungMon(model)
        let mon = model.mon
        let file = "mucluc-\(mon.rawValue).md"
        if mucluc == nil, !model.options.mock, let d = DeFiles.read(file) {
            mucluc = MucLucDoc.parse(String(decoding: d, as: UTF8.self))
        }
        do {
            let text = try await api(for: model).mucluc(mon: mon.rawValue)
            guard model.mon == mon else { return }
            mucluc = MucLucDoc.parse(text)
            muclucLoi = nil
            if !model.options.mock { DeFiles.write(file, Data(text.utf8)) }
        } catch {
            guard model.mon == mon else { return }
            muclucLoi = mucluc == nil ? ((error as? LocalizedError)?.errorDescription ?? "Không tải được mục lục.") : nil
        }
    }

    /// Dạng vàng (★): từ tóm tắt 80/20 trong gói (hang == "vang"); chưa có thì lấy ★ trong mục lục thi của server.
    func vang(_ goi: GoiDuLieu?) -> Set<String> {
        if let tt = goi?.tomTat, !tt.isEmpty {
            let s = Set(tt.values.flatMap { $0.dang ?? [] }.filter { $0.hang == "vang" }.map { $0.ma })
            if !s.isEmpty { return s }
        }
        return mucluc?.vangSet ?? []
    }
}
