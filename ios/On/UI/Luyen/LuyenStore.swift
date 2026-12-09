import Foundation
import Observation
import OnCore
import SwiftUI

private struct ZoomNamespaceKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    /// Không gian tên dùng chung cho zoom transition thẻ dạng → màn dạng (RootView đặt, màn con đọc).
    var zoomNamespace: Namespace.ID? {
        get { self[ZoomNamespaceKey.self] }
        set { self[ZoomNamespaceKey.self] = newValue }
    }
}

/// Trạng thái một job "sinh thêm câu".
struct LuyenJob: Equatable {
    var running = true
    var phanTram: Double = 0
    var buoc = "Đang gửi yêu cầu…"
    var loi: String?
    /// Số câu đã thêm khi xong.
    var them: Int?
}

/// Ngân hàng câu luyện theo dạng, job sinh thêm và tuỳ chọn màn Luyện.
@MainActor @Observable
final class LuyenStore {
    @ObservationIgnored weak var model: AppModel?

    /// Bộ lọc "★ Chỉ dạng vàng (80/20)".
    var onlyGold: Bool {
        didSet { UserDefaults.standard.set(onlyGold, forKey: "luyenOnlyGold") }
    }
    /// Khóa `"<mon>/<ma>"`: mã dạng Cx.n trùng nhau giữa các môn.
    private var bank: [String: [Cau]] = [:]
    private var jobs: [String: LuyenJob] = [:]
    @ObservationIgnored private var jobTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var loading: Set<String> = []

    /// Chế độ mock (CI chụp ảnh): mở sẵn tab/câu.
    var startTab: String?
    var mockPreset: String?

    init() {
        onlyGold = UserDefaults.standard.bool(forKey: "luyenOnlyGold")
    }

    private func key(_ ma: String, _ mon: MonHoc? = nil) -> String {
        "\((mon ?? model?.mon ?? .toan).rawValue)/\(ma)"
    }

    /// Job sinh câu của dạng `ma` ở môn đang chọn.
    func job(_ ma: String) -> LuyenJob? { jobs[key(ma)] }

    // MARK: Ngân hàng câu

    func loadBank(_ ma: String) async {
        guard let model else { return }
        await loadBank(ma, mon: model.mon)
    }

    private func loadBank(_ ma: String, mon: MonHoc) async {
        guard let model else { return }
        let k = key(ma, mon)
        guard !loading.contains(k) else { return }
        loading.insert(k)
        defer { loading.remove(k) }
        if let cau = try? await model.transport.luyen(ma: ma, mon: mon.rawValue) { bank[k] = cau }
    }

    func bankCount(_ ma: String) -> Int {
        bank[key(ma)]?.count ?? model?.goi?.luyen[ma]?.soCau ?? 0
    }

    /// Bậc thang NB→VDC (từ kiến thức) rồi câu trong ngân hàng xếp theo mức.
    func questions(_ ma: String) -> [Cau] {
        let ladder = model?.goi?.bacThangCau(ma) ?? []
        let extra = (bank[key(ma)] ?? []).enumerated()
            .sorted { a, b in
                let ba = Muc.bac(a.element.muc), bb = Muc.bac(b.element.muc)
                return ba != bb ? ba < bb : a.offset < b.offset
            }
            .map(\.element)
        return ladder + extra
    }

    // MARK: Job sinh thêm câu

    func startJob(_ ma: String, soCau: Int = 6) {
        guard let model else { return }
        let mon = model.mon
        let k = key(ma, mon)
        guard jobs[k]?.running != true else { return }
        jobs[k] = LuyenJob()
        Haptics.tap()
        let stream = model.transport.startJob(JobRequest.luyen(ma: ma, model: nil, soCau: soCau, mon: mon.rawValue))
        jobTasks[k] = Task { [weak self] in
            do {
                for try await ev in stream {
                    guard let self else { return }
                    self.apply(ev, ma: ma, mon: mon)
                }
            } catch {
                self?.jobs[k]?.running = false
                self?.jobs[k]?.loi = error.localizedDescription
            }
            if self?.jobs[k]?.running == true {
                self?.jobs[k]?.running = false
                if self?.jobs[k]?.them == nil { self?.jobs[k]?.loi = "Mất kết nối giữa chừng." }
            }
        }
    }

    private func apply(_ ev: StreamEvent, ma: String, mon: MonHoc) {
        let ma = key(ma, mon)   // trong hàm này `ma` là khóa của jobs
        switch ev {
        case .queue(let viTri):
            jobs[ma]?.buoc = viTri > 0 ? "Đang xếp hàng (còn \(viTri) việc trước)" : "Sắp bắt đầu…"
        case .think(let t):
            if !t.isEmpty { jobs[ma]?.buoc = t }
        case .progress(let buoc, let pct):
            if !buoc.isEmpty { jobs[ma]?.buoc = buoc }
            if let pct, var job = jobs[ma] {
                job.phanTram = max(job.phanTram, Double(pct) / 100)
                jobs[ma] = job
            }
        case .done(_, _, let ketQua):
            let them = Int(ketQua?["them"]?.number ?? 0)
            jobs[ma]?.running = false
            jobs[ma]?.phanTram = 1
            jobs[ma]?.them = them
            jobs[ma]?.buoc = "Xong"
            Haptics.ok()
            Task { await loadBank(String(ma.split(separator: "/").last ?? ""), mon: mon) }
        case .error(let loi, _):
            jobs[ma]?.running = false
            jobs[ma]?.loi = loi
            Haptics.fail()
        default:
            break
        }
    }

    func dismissJob(_ ma: String) { jobs[key(ma)] = nil }
}

/// Phiên làm một bộ câu của một dạng (giữ khi đổi tab).
@MainActor @Observable
final class PracticeSession {
    var index = 0
    var answers: [String: QuestionAnswer] = [:]
    var outcomes: [String: QuestionOutcome] = [:]
    var finished = false
    var confetti = 0
    /// Tăng khi trạng thái bị đặt lại từ ngoài (làm lại, tình huống mẫu) để dựng lại câu đang hiện.
    var epoch = 0

    func reset() {
        index = 0
        answers = [:]
        outcomes = [:]
        finished = false
        epoch += 1
    }

    func soDung(_ items: [Cau]) -> Int { items.filter { outcomes[$0.id]?.dung == true }.count }
}
