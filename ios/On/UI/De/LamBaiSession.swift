import Foundation
import Observation
import OnCore
import UIKit

/// Một phiên làm bài: tải đề, đồng hồ đếm ngược, lưu nháp, nộp và chấm, ghi `Attempt` (che_do "de").
@MainActor @Observable
final class LamBaiSession {
    enum Phase { case tai, loi, batDau, lam, phieu, ketQua }

    let deID: String
    private(set) var phase: Phase = .tai
    private(set) var loiTai: String?
    private(set) var de: De?
    private(set) var tenDe: String
    var state: LamBaiState?
    private(set) var ketQua: DeKQ?
    /// Bản nháp trên đĩa (chưa tiếp tục).
    private(set) var nhap: LamBaiState?
    private(set) var hetGio = false

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var lastSave = Date()
    private var persist: Bool { !(model?.options.mock ?? true) }

    init(deID: String, tenDe: String, model: AppModel) {
        self.deID = deID
        self.tenDe = tenDe
        self.model = model
    }

    // MARK: Tải đề

    func tai() async {
        guard let model else { return }
        phase = .tai
        loiTai = nil
        do {
            de = try await Self.layDe(deID, model: model)
        } catch {
            // Màn bị đóng/ẩn giữa chừng (task hủy): không coi là lỗi, lần hiện sau sẽ tải lại.
            if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled { return }
            loiTai = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            phase = .loi
            return
        }
        guard let de else { return }
        tenDe = de.ten
        if persist, let saved = LamBaiStore.load(deID) {
            if saved.daNop {
                state = saved
                ketQua = DeScoring.cham(de, saved)
                phase = .ketQua
                return
            }
            nhap = saved
        }
        phase = .batDau
        await chayMock()
    }

    static func layDe(_ id: String, model: AppModel) async throws -> De {
        let mon = (MonHoc.tuIdDe(id) ?? model.mon).rawValue
        if model.options.mock { return try await model.transport.de(id: id, mon: mon) }
        let api = DeKit.shared.api(for: model)
        do {
            let data = try await api.deData(id: id, mon: mon)
            let de = try OnJSON.decode(De.self, from: data)
            LamBaiStore.cacheDe(id, data)
            return de
        } catch {
            if let cached = LamBaiStore.cachedDe(id), let de = try? OnJSON.decode(De.self, from: cached) { return de }
            throw error
        }
    }

    // MARK: Bắt đầu, tiếp tục

    func batDau(tiepTuc: Bool) {
        guard let de else { return }
        if tiepTuc, let nhap {
            state = nhap
        } else {
            state = .moi(deID: deID, phut: de.thoiGian)
        }
        hetGio = false
        ketQua = nil
        don = 0
        phase = .lam
        startTicker()
        luu(force: true)
    }

    /// Làm trên giấy: mở phiếu đáp án, không chạy đồng hồ. Có nháp thì giữ đáp án đã nhập.
    func batDauGiay() {
        guard let de else { return }
        var s = nhap ?? .moi(deID: deID, phut: de.thoiGian)
        s.lamGiay = true
        state = s
        hetGio = false
        ketQua = nil
        phase = .phieu
        luu(force: true)
    }

    func lamLai() {
        LamBaiStore.delete(deID)
        nhap = nil
        batDau(tiepTuc: false)
    }

    /// Giây đã trôi chưa gộp vào `state` (gộp mỗi 5 giây): `state` đổi là cả màn vẽ lại, nên không đổi theo từng nhịp.
    private var don: Double = 0
    var conLai: Double { (state?.conLai ?? 0) - don }

    private func gopGio() {
        guard don > 0, var s = state else { don = 0; return }
        s.conLai -= don
        if let c = cauHienTai { s.giay[c.khoa, default: 0] += don }
        don = 0
        state = s
    }
    var viTri: Int {
        get { min(max(state?.viTri ?? 0, 0), max((de?.cau.count ?? 1) - 1, 0)) }
        set {
            gopGio()   // giờ đã trôi tính cho câu đang rời đi
            state?.viTri = newValue
        }
    }

    var cauHienTai: Cau? {
        guard let de, !de.cau.isEmpty else { return nil }
        return de.cau[viTri]
    }

    var soDaLam: Int {
        guard let de, let state else { return 0 }
        return de.cau.filter { c in state.dap[c.khoa].map { !$0.trong } ?? false }.count
    }

    func daLam(_ c: Cau) -> Bool { state?.dap[c.khoa].map { !$0.trong } ?? false }
    func danhDau(_ c: Cau) -> Bool { state?.danhDau.contains(c.khoa) ?? false }

    // MARK: Đồng hồ

    private func startTicker() {
        ticker?.cancel()
        lastTick = Date()
        guard model?.options.mock != true else { return }
        UIApplication.shared.isIdleTimerDisabled = true   // đang làm bài thì màn không tự tắt
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                self?.tick()
            }
        }
    }

    private func tick() {
        guard phase == .lam, state != nil else { return }
        let now = Date()
        let dt = min(now.timeIntervalSince(lastTick), 5)
        lastTick = now
        don += dt
        if conLai <= 0 {
            hetGio = true
            nop()
        } else if now.timeIntervalSince(lastSave) > 5 {
            luu(force: true)
        }
    }

    /// Rời màn: dừng đồng hồ và lưu nháp (đồng hồ tạm dừng khi không ở trong bài).
    func roiMan() {
        ticker?.cancel()
        ticker = nil
        UIApplication.shared.isIdleTimerDisabled = false
        luu(force: true)
    }

    func trolaiMan() {
        if phase == .lam, ticker == nil { startTicker() }
    }

    private func luu(force: Bool) {
        gopGio()
        guard persist, let state else { return }
        lastSave = Date()
        LamBaiStore.save(state)
    }

    // MARK: Trả lời

    /// Đáp án hiện tại của một câu, ở dạng `QuestionAnswer` của QuestionView.
    func tra(_ c: Cau) -> QuestionAnswer {
        var a = QuestionAnswer()
        switch state?.dap[c.khoa] {
        case .tn(let s)?: a.tn = s
        case .ds(let v)?:
            for i in 0..<min(4, v.count) { a.ds[i] = v[i] == 0 ? nil : (v[i] == 1) }
        case .tln(let s)?: a.tln = s
        default: break
        }
        return a
    }

    func datTra(_ c: Cau, _ a: QuestionAnswer) {
        switch c.loai {
        case .TN:
            if let t = a.tn { state?.dap[c.khoa] = .tn(t) }
        case .DS:
            if a.ds.allSatisfy({ $0 == nil }) {
                state?.dap[c.khoa] = nil
            } else {
                state?.dap[c.khoa] = .ds(a.ds.map { $0 == nil ? 0 : ($0 == true ? 1 : 2) })
            }
        case .TLN:
            state?.dap[c.khoa] = a.tln.trimmingCharacters(in: .whitespaces).isEmpty ? nil : .tln(a.tln)
        case .TL:
            break
        }
        luu(force: true)
    }

    func doiDauCo(_ c: Cau) {
        guard var s = state else { return }
        if let i = s.danhDau.firstIndex(of: c.khoa) { s.danhDau.remove(at: i) } else { s.danhDau.append(c.khoa) }
        state = s
        luu(force: true)
    }

    // MARK: Nộp và chấm

    func nop() {
        gopGio()
        guard let de, var s = state, !s.daNop else { return }
        ticker?.cancel()
        ticker = nil
        UIApplication.shared.isIdleTimerDisabled = false
        s.nopLuc = Date().timeIntervalSince1970
        let kq = DeScoring.cham(de, s)
        s.diem = kq.tong
        s.toiDa = kq.toiDa
        state = s
        ketQua = kq
        phase = .ketQua
        luu(force: true)
        ghiTienDo(kq)
    }

    private func ghiTienDo(_ kq: DeKQ) {
        guard let model, let s = state else { return }
        let ts = Int64(Date().timeIntervalSince1970 * 1000)
        for k in kq.cau where k.cau.loai != .TL {
            model.record(Attempt(ts: ts, deId: deID, ma: k.cau.dang, cauId: "\(deID):\(k.cau.khoa)", loai: k.cau.loai,
                                 dung: k.dung, diem: k.dat, giay: s.giay[k.cau.khoa] ?? 0, cheDo: "de"))
        }
        Haptics.ok()
    }

    /// Tự chấm tự luận: `tiLe` 0, 0,5 hoặc 1 của điểm câu. Ghi `Attempt` lần đầu cho câu đó.
    func tuCham(_ c: Cau, tiLe: Double) {
        guard let de, var s = state else { return }
        s.tuCham[c.khoa] = tiLe
        let kq = DeScoring.cham(de, s)
        s.diem = kq.tong
        s.toiDa = kq.toiDa
        let lanDau = !s.daGhiTL.contains(c.khoa)
        if lanDau { s.daGhiTL.append(c.khoa) }
        state = s
        ketQua = kq
        luu(force: true)
        if lanDau, let model, let k = kq.cau.first(where: { $0.cau.khoa == c.khoa }) {
            model.record(Attempt(ts: Int64(Date().timeIntervalSince1970 * 1000), deId: deID, ma: c.dang,
                                 cauId: "\(deID):\(c.khoa)", loai: .TL, dung: tiLe >= 0.999, diem: k.dat,
                                 giay: s.giay[c.khoa] ?? 0, cheDo: "de"))
        }
    }

    // MARK: Chế độ mock (CI chụp ảnh)

    private func chayMock() async {
        guard let model, model.options.mock, let de else { return }
        switch model.options.screen {
        case .lambai?:
            batDau(tiepTuc: false)
            state?.conLai = 41 * 60 + 20
            let chon = ["B", "A", "D"]
            for (i, c) in de.cau.enumerated() where c.loai == .TN && i < 5 { state?.dap[c.khoa] = .tn(chon[i % 3]) }
            if let ds = de.cau.first(where: { $0.loai == .DS }) {
                state?.dap[ds.khoa] = .ds([1, 1, 2, 0])
                if let i = de.cau.firstIndex(where: { $0.khoa == ds.khoa }) { state?.viTri = i }
                state?.danhDau = [ds.khoa]
            }
        case .phieu?:
            batDauGiay()
            let chon = ["B", "A", "D", "C"]
            for (i, c) in de.cau.enumerated() where c.loai == .TN && i < 7 { state?.dap[c.khoa] = .tn(chon[i % 4]) }
        case .ketqua?:
            batDau(tiepTuc: false)
            state?.conLai = 32 * 60 + 5
            for (i, c) in de.cau.enumerated() {
                switch c.loai {
                case .TN:
                    let dung = c.dapAn ?? "A"
                    let sai = ["A", "B", "C", "D"].first { $0 != dung } ?? "A"
                    state?.dap[c.khoa] = .tn(i % 3 == 2 ? sai : dung)
                case .DS:
                    let ys = c.y ?? []
                    let chon = ys.enumerated().map { j, y in (j == ys.count - 1 && i % 2 == 1) ? (y.d ? 2 : 1) : (y.d ? 1 : 2) }
                    state?.dap[c.khoa] = .ds(chon)
                case .TLN:
                    state?.dap[c.khoa] = .tln(i % 2 == 0 ? (c.dapAn ?? "0") : "0")
                case .TL:
                    state?.dap[c.khoa] = .tl("")
                }
            }
            nop()
            if let tl = de.cau.first(where: { $0.loai == .TL }) { tuCham(tl, tiLe: 0.5) }
        default:
            break
        }
    }
}
