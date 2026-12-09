import Foundation
import Observation
import OnCore

// MARK: - Câu trả lời và bài làm dở (lưu cục bộ)

enum Dap: Codable, Sendable, Hashable {
    case tn(String)
    case ds([Int])     // 0 = chưa chọn, 1 = Đúng, 2 = Sai (theo thứ tự ý)
    case tln(String)
    case tl(String)

    var trong: Bool {
        switch self {
        case .tn(let s), .tln(let s), .tl(let s): return s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .ds(let a): return a.allSatisfy { $0 == 0 }
        }
    }
}

struct LamBaiState: Codable, Sendable {
    var deID: String
    var batDau: Double
    var conLai: Double
    var dap: [String: Dap] = [:]
    var danhDau: [String] = []
    var giay: [String: Double] = [:]
    var viTri: Int = 0
    var nopLuc: Double?
    /// Tự chấm tự luận: tỉ lệ điểm 0...1 của từng câu TL.
    var tuCham: [String: Double] = [:]
    var diem: Double?
    var toiDa: Double?
    var daGhiTL: [String] = []
    /// Làm trên giấy rồi nhập đáp án vào phiếu (không có đồng hồ).
    var lamGiay: Bool?

    var daNop: Bool { nopLuc != nil }

    static func moi(deID: String, phut: Int) -> LamBaiState {
        LamBaiState(deID: deID, batDau: Date().timeIntervalSince1970, conLai: Double(phut) * 60)
    }
}

enum LamBaiStore {
    static func file(_ deID: String) -> String { "lambai-\(deID).json" }

    static func load(_ deID: String) -> LamBaiState? {
        guard let d = DeFiles.read(file(deID)) else { return nil }
        return try? JSONDecoder().decode(LamBaiState.self, from: d)
    }

    static func save(_ s: LamBaiState) {
        if let d = try? JSONEncoder().encode(s) { DeFiles.write(file(s.deID), d) }
    }

    static func delete(_ deID: String) { DeFiles.remove(file(deID)) }

    static func cacheDe(_ id: String, _ data: Data) { DeFiles.write("de-\(id).json", data) }
    static func cachedDe(_ id: String) -> Data? { DeFiles.read("de-\(id).json") }
}

// MARK: - Chấm điểm

extension Cau {
    /// Mã câu trong một đề: id đánh lại từ 1 ở mỗi phần nên phải ghép với loại.
    var khoa: String { "\(loai.rawValue)\(id)" }
}

struct CauKQ: Identifiable {
    var id: String { cau.khoa }
    let stt: Int
    let cau: Cau
    let dap: Dap?
    /// nil: chưa chấm được (TL chưa tự chấm).
    let dung: Bool?
    let tiLe: Double
    let toiDa: Double
    let chiTietDS: [Bool?]?
    var dat: Double { tiLe * toiDa }
    var boTrong: Bool { dap?.trong ?? true }
}

struct PhanKQ: Identifiable {
    var id: String { loai }
    let loai: String
    let dat: Double
    let toiDa: Double
    let soCau: Int
    let soDung: Int
    let chuaCham: Int
}

struct DangKQ: Identifiable {
    var id: String { ma }
    let ma: String
    let soCau: Int
    let soSai: Int
    let dat: Double
    let toiDa: Double
    var mat: Double { toiDa - dat }
}

struct DeKQ {
    let cau: [CauKQ]
    let phan: [PhanKQ]
    let dang: [DangKQ]
    var tong: Double { cau.reduce(0) { $0 + $1.dat } }
    var toiDa: Double { cau.reduce(0) { $0 + $1.toiDa } }
    var soTLChuaCham: Int { cau.filter { $0.cau.loai == .TL && $0.dung == nil }.count }
}

enum DeScoring {
    static func toiDa(_ de: De, _ cau: Cau) -> Double { cau.diem ?? de.diemCau(cau.loai) }

    static func cham(_ de: De, _ st: LamBaiState) -> DeKQ {
        var kq: [CauKQ] = []
        for (i, cau) in de.cau.enumerated() {
            let dap = st.dap[cau.khoa]
            let td = toiDa(de, cau)
            switch (cau.loai, dap) {
            case (.TN, .tn(let c)?):
                let r = Grader.cham(cau, .tn(c))
                kq.append(CauKQ(stt: i + 1, cau: cau, dap: dap, dung: r.dung, tiLe: r.tiLe, toiDa: td, chiTietDS: nil))
            case (.DS, .ds(let a)?):
                let chon: [Bool?] = a.map { $0 == 1 ? true : ($0 == 2 ? false : nil) }
                let r = Grader.cham(cau, .ds(chon))
                kq.append(CauKQ(stt: i + 1, cau: cau, dap: dap, dung: r.dung, tiLe: r.tiLe, toiDa: td, chiTietDS: r.chiTietDS))
            case (.TLN, .tln(let t)?):
                let r = Grader.cham(cau, .tln(t))
                kq.append(CauKQ(stt: i + 1, cau: cau, dap: dap, dung: r.dung, tiLe: r.tiLe, toiDa: td, chiTietDS: nil))
            case (.TL, _):
                if let f = st.tuCham[cau.khoa] {
                    kq.append(CauKQ(stt: i + 1, cau: cau, dap: dap, dung: f >= 0.999, tiLe: f, toiDa: td, chiTietDS: nil))
                } else {
                    kq.append(CauKQ(stt: i + 1, cau: cau, dap: dap, dung: nil, tiLe: 0, toiDa: td, chiTietDS: nil))
                }
            default:
                // Bỏ trống: sai, không có chi tiết.
                let chiTiet: [Bool?]? = cau.loai == .DS ? Array(repeating: nil, count: cau.y?.count ?? 0) : nil
                kq.append(CauKQ(stt: i + 1, cau: cau, dap: nil, dung: false, tiLe: 0, toiDa: td, chiTietDS: chiTiet))
            }
        }
        let phan = LoaiCau.allCases.compactMap { l -> PhanKQ? in
            let ds = kq.filter { $0.cau.loai == l }
            guard !ds.isEmpty else { return nil }
            return PhanKQ(loai: l.rawValue, dat: ds.reduce(0) { $0 + $1.dat }, toiDa: ds.reduce(0) { $0 + $1.toiDa },
                          soCau: ds.count, soDung: ds.filter { $0.dung == true }.count,
                          chuaCham: ds.filter { $0.dung == nil }.count)
        }
        var theoDang: [String: (n: Int, sai: Int, dat: Double, td: Double)] = [:]
        for k in kq where k.dung != nil {
            var x = theoDang[k.cau.dang] ?? (0, 0, 0, 0)
            x.n += 1
            if k.tiLe < 0.999 { x.sai += 1 }
            x.dat += k.dat
            x.td += k.toiDa
            theoDang[k.cau.dang] = x
        }
        let dang = theoDang.map { DangKQ(ma: $0.key, soCau: $0.value.n, soSai: $0.value.sai, dat: $0.value.dat, toiDa: $0.value.td) }
            .sorted { ($0.mat, $0.soSai, $1.ma) > ($1.mat, $1.soSai, $0.ma) }
        return DeKQ(cau: kq, phan: phan, dang: dang)
    }

    /// Làm tròn điểm tới 0,05 để hiển thị gọn ("7,25").
    static func lamTron(_ x: Double) -> Double { (x * 20).rounded() / 20 }
}

enum SoVN {
    /// 7,25 / 10 / 0,5 (dấu phẩy thập phân kiểu Việt).
    static func diem(_ x: Double) -> String {
        let v = DeScoring.lamTron(x)
        var s = String(format: "%.2f", v)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s.replacingOccurrences(of: ".", with: ",")
    }

    static func dongHo(_ giay: Double) -> String {
        let s = max(0, Int(giay.rounded(.up)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
