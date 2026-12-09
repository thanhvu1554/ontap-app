import Foundation
import OnCore

// Kiểu dữ liệu cho Ma trận đề, Tạo đề, Đề của tôi, Nạp kiến thức (docs/PROTOCOL.md §5, §6).
// Không đặt trong OnCore vì OnCore do agent khác sở hữu ở giai đoạn này; chuyển vào sau khi gộp nhánh.

// MARK: - Ma trận

struct MaTranDang: Codable, Sendable, Hashable, Identifiable {
    var ma: String
    var ten: String
    var bai: Int?
    var deThat: Int
    var theoLoai: [String: Int]
    var coKienThuc: Bool?
    var soLuyen: Int?
    var phamVi: String?

    var id: String { ma }
    func dem(_ loai: String) -> Int { theoLoai[loai] ?? 0 }
}

struct MaTranHang: Codable, Sendable, Hashable, Identifiable {
    var cd: String
    var ten: String
    var phamVi: String
    var trongSo: Double?
    var dang: [MaTranDang]

    var id: String { cd }
    var tongDeThat: Int { dang.reduce(0) { $0 + $1.deThat } }
    func dem(_ loai: String) -> Int { dang.reduce(0) { $0 + $1.dem(loai) } }
}

struct MaTran: Codable, Sendable, Hashable {
    var hang: [MaTranHang]
    var cot: [String]

    static let cotMacDinh = ["TN", "DS", "TLN", "TL"]

    /// Dựng ngay từ gói dữ liệu (offline, và cho chế độ mock). Cùng nội dung với `GET /matran`.
    static func build(from g: GoiDuLieu) -> MaTran {
        let hang = g.chuongSapXep.compactMap { cd -> MaTranHang? in
            guard let c = g.taxonomy[cd] else { return nil }
            let pv = g.phamVi.chuong[cd]
            let dang = c.dang.map { x -> MaTranDang in
                let ts = g.tanSuat[x.ma]
                let coKT = g.kienthuc[cd]?.dang.contains { $0.id == x.ma && !($0.cachLam ?? []).isEmpty } ?? false
                return MaTranDang(ma: x.ma, ten: x.ten, bai: x.bai, deThat: ts?.deThat ?? 0,
                                  theoLoai: ts?.theoLoai ?? [:], coKienThuc: coKT, soLuyen: g.luyen[x.ma]?.soCau ?? 0,
                                  phamVi: g.phamVi.ngoaiKhung?[x.ma] ?? pv?.muc ?? "trong_tam")
            }
            return MaTranHang(cd: cd, ten: c.ten, phamVi: pv?.muc ?? "trong_tam", trongSo: pv?.trongSo, dang: dang)
        }
        return MaTran(hang: hang, cot: cotMacDinh)
    }
}

enum PhamViTen {
    static func ten(_ pv: String?) -> String {
        switch pv {
        case "trong_tam": return "Trọng tâm"
        case "cu": return "Đã thi giữa kỳ"
        case "ngoai": return "Không thi"
        default: return pv ?? ""
        }
    }

    static func ngan(_ pv: String?) -> String {
        switch pv {
        case "trong_tam": return "Trọng tâm"
        case "cu": return "Cũ"
        case "ngoai": return "Ngoài"
        default: return pv ?? ""
        }
    }
}

enum LoaiTen {
    static func ten(_ l: String) -> String {
        switch l {
        case "TN": return "Trắc nghiệm"
        case "DS": return "Đúng/Sai"
        case "TLN": return "Trả lời ngắn"
        case "TL": return "Tự luận"
        default: return l
        }
    }

    static func phan(_ l: String) -> String {
        switch l {
        case "TN": return "Phần I"
        case "DS": return "Phần II"
        case "TLN": return "Phần III"
        case "TL": return "Phần IV"
        default: return l
        }
    }

    static let thuTu = ["TN", "DS", "TLN", "TL"]
}

// MARK: - Mục lục kiến thức thi (markdown do server sinh)

struct MucLucDang: Hashable, Identifiable, Sendable {
    var ma: String
    var ten: String
    var vang: Bool
    var phamViRieng: String?
    var bai: String?
    var deThat: Int
    var tong: Int
    var id: String { ma }
}

struct MucLucChuong: Hashable, Identifiable, Sendable {
    var cd: String
    var ten: String
    var phamVi: String
    var sgk: String
    var dang: [MucLucDang]
    var id: String { cd }
}

struct MucLucDoc: Hashable, Sendable {
    var tieuDe: String = ""
    var ghiChu: String = ""
    var chuong: [MucLucChuong] = []

    var soDang: Int { chuong.reduce(0) { $0 + $1.dang.count } }
    var soVang: Int { chuong.reduce(0) { $0 + $1.dang.filter(\.vang).count } }
    var vangSet: Set<String> { Set(chuong.flatMap { $0.dang.filter(\.vang).map(\.ma) }) }

    /// Đọc đúng định dạng `Hoc._mucluc` của server; dòng lạ bị bỏ qua (không làm hỏng cả màn).
    static func parse(_ text: String) -> MucLucDoc {
        var doc = MucLucDoc()
        var cur: MucLucChuong?
        func flush() { if let c = cur { doc.chuong.append(c); cur = nil } }
        for raw in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = String(raw).trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("## ") {
                flush()
                let parts = line.dropFirst(3).components(separatedBy: " · ")
                let head = parts.first ?? ""
                let cd = String(head.prefix(while: { !$0.isWhitespace }))
                let ten = head.dropFirst(cd.count).trimmingCharacters(in: .whitespaces)
                let pv = parts.count > 1 ? parts[1] : ""
                let sgk = parts.count > 2 ? parts[2].replacingOccurrences(of: "SGK bài ", with: "") : ""
                cur = MucLucChuong(cd: cd, ten: ten, phamVi: pv, sgk: sgk, dang: [])
            } else if line.hasPrefix("# ") {
                doc.tieuDe = String(line.dropFirst(2))
            } else if cur == nil {
                doc.ghiChu += (doc.ghiChu.isEmpty ? "" : " ") + line
            } else if let d = parseDang(line) {
                cur?.dang.append(d)
            }
        }
        flush()
        return doc
    }

    private static func parseDang(_ line: String) -> MucLucDang? {
        var s = Substring(line)
        var vang = false
        if s.hasPrefix("★") { vang = true; s = s.dropFirst() }
        let ma = String(s.prefix(while: { !$0.isWhitespace }))
        guard ma.first == "C", ma.contains(".") else { return nil }
        var rest = s.dropFirst(ma.count).trimmingCharacters(in: .whitespaces)
        var bai: String?
        var deThat = 0, tong = 0
        if let open = rest.lastIndex(of: "["), rest.hasSuffix("]") {
            let inside = rest[rest.index(after: open)..<rest.index(before: rest.endIndex)]
            let seg = inside.components(separatedBy: " · ")
            if let b = seg.first, b.hasPrefix("b") { bai = String(b.dropFirst()) }
            if seg.count > 1 {
                let n = seg[1].split(separator: "/")
                if n.count == 2 { deThat = Int(n[0]) ?? 0; tong = Int(n[1]) ?? 0 }
            }
            rest = String(rest[..<open]).trimmingCharacters(in: .whitespaces)
        }
        var pvRieng: String?
        if rest.hasSuffix(")"), let o = rest.lastIndex(of: "(") {
            pvRieng = String(rest[rest.index(after: o)..<rest.index(before: rest.endIndex)])
            rest = String(rest[..<o]).trimmingCharacters(in: .whitespaces)
        }
        return MucLucDang(ma: ma, ten: rest, vang: vang, phamViRieng: pvRieng, bai: bai, deThat: deThat, tong: tong)
    }

    /// Chế độ mock: dựng văn bản giống server từ gói mẫu; ★ cho các dạng ra nhiều nhất trong chương trọng tâm.
    static func makeText(from g: GoiDuLieu) -> String {
        let vang = vangMau(g)
        var out = ["# Mục lục kiến thức thi (\(g.mon)) · \(g.phamVi.kyThi ?? "")",
                   "Mỗi dạng: mã Tên [bài SGK · số lần ra trong ĐỀ THẬT/tổng câu đã chép]. Phạm vi: trọng tâm = học sau giữa kỳ (vào cả tự luận); cũ = đã thi giữa kỳ (chủ yếu TN); ngoài = không thi. ★ = dạng vàng theo 80/20: ưu tiên khi gợi ý ôn."]
        for cd in g.chuongSapXep {
            guard let c = g.taxonomy[cd] else { continue }
            let pv = g.phamVi.chuong[cd]?.muc ?? "trong_tam"
            let bai = (c.bai ?? []).map(String.init).joined(separator: ",")
            out.append("## \(cd) \(c.ten) · \(PhamViTen.ten(pv)) · SGK bài \(bai)")
            for x in c.dang {
                let ts = g.tanSuat[x.ma]
                var rieng = ""
                if let pr = g.phamVi.ngoaiKhung?[x.ma], pr != pv { rieng = " (\(PhamViTen.ten(pr)))" }
                out.append("\(vang.contains(x.ma) ? "★" : "")\(x.ma) \(x.ten)\(rieng) [b\(x.bai ?? 0) · \(ts?.deThat ?? 0)/\(ts?.tong ?? 0)]")
            }
        }
        return out.joined(separator: "\n") + "\n"
    }

    /// Một phần năm số dạng trọng tâm, ưu tiên dạng ra nhiều trong đề thật.
    static func vangMau(_ g: GoiDuLieu) -> Set<String> {
        let trongTam = Set(g.phamVi.chuong.filter { $0.value.muc == "trong_tam" }.keys)
        let ds = g.taxonomy.values.flatMap(\.dang).filter { x in
            x.ngoaiKhung != true && trongTam.contains(String(x.ma.prefix(while: { $0 != "." })))
        }
        let sorted = ds.sorted { (g.tanSuat[$0.ma]?.deThat ?? 0, $1.ma) > (g.tanSuat[$1.ma]?.deThat ?? 0, $0.ma) }
        return Set(sorted.prefix(max(3, ds.count / 5)).map(\.ma))
    }
}

// MARK: - Job

struct JobHandle: Codable, Sendable, Hashable {
    var jobId: String
    var stream: String
}

struct JobSummary: Codable, Sendable, Hashable, Identifiable {
    var id: String
    var loai: String
    var model: String?
    var trangThai: String
    var taoLuc: Int64?
    var stream: String?
    var ketQua: JSONValue?
    var loi: String?
}

/// Thân yêu cầu `POST /api/v1/jobs`. Dựng bằng từ điển vì khóa "TN/DS…" không được bị đổi snake_case.
enum DeJob: Sendable {
    case raDe(model: String?, khung: Khung)
    case nap(model: String?, anh: [String], ghiChu: String, kieu: String)

    var loai: String {
        switch self {
        case .raDe: return "ra_de"
        case .nap: return "nap"
        }
    }

    func body(mon: String) throws -> Data {
        var d: [String: Any] = ["loai": loai, "mon": mon]
        switch self {
        case .raDe(let model, let khung):
            if let model { d["model"] = model }
            d["mon"] = khung.mon
            d["khung"] = try Self.khungObject(khung)
        case .nap(let model, let anh, let ghiChu, let kieu):
            if let model { d["model"] = model }
            d["anh"] = anh
            d["ghi_chu"] = ghiChu
            d["kieu"] = kieu
        }
        return try JSONSerialization.data(withJSONObject: d)
    }

    static func khungObject(_ k: Khung) throws -> [String: Any] {
        var plain = k
        plain.diem = nil
        let data = try OnJSON.encode(plain)
        var obj = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        if let diem = k.diem { obj["diem"] = any(diem) }
        return obj
    }

    static func any(_ v: JSONValue) -> Any {
        switch v {
        case .null: return NSNull()
        case .bool(let b): return b
        case .number(let n): return n
        case .string(let s): return s
        case .array(let a): return a.map(any)
        case .object(let o): return o.mapValues(any)
        }
    }
}

// MARK: - Khung: chỉnh ô

extension KhungO {
    /// Đổi dạng của ô: cập nhật mọi trường phụ thuộc dạng (tên, chương, bài, phạm vi, câu mẫu) từ gói dữ liệu.
    func doiDang(_ ma: String, goi g: GoiDuLieu) -> KhungO {
        var o = self
        o.dang = ma
        o.tenDang = g.tenDang(ma)
        let cd = String(ma.prefix(while: { $0 != "." }))
        o.cd = cd
        if let x = g.taxonomy[cd]?.dang.first(where: { $0.ma == ma }) { o.baiSgk = x.bai }
        o.phamVi = g.phamVi.ngoaiKhung?[ma] ?? g.phamVi.chuong[cd]?.muc ?? "trong_tam"
        let mau = g.cauThat.filter { $0.ma == ma && $0.phan == loai }.map(\.id)
        let chung = g.cauThat.filter { $0.ma == ma }.map(\.id)
        o.mau = Array((mau.isEmpty ? chung : mau).prefix(3))
        return o
    }
}

extension Khung {
    var tongDiem: Double { o.reduce(0) { $0 + ($1.diem ?? 0) } }

    /// Các ô theo phần, giữ chỉ số gốc để sửa đúng ô.
    var theoPhan: [KhungPhan] {
        LoaiTen.thuTu.compactMap { l in
            let ds = o.enumerated().filter { $0.element.loai == l }.map { KhungOItem(index: $0.offset, o: $0.element) }
            return ds.isEmpty ? nil : KhungPhan(loai: l, ds: ds)
        }
    }
}

struct KhungOItem: Identifiable {
    let index: Int
    let o: KhungO
    var id: Int { index }
}

struct KhungPhan: Identifiable {
    let loai: String
    let ds: [KhungOItem]
    var id: String { loai }
}

// MARK: - Chọn model

extension AppModel {
    var raDeModels: [ModelOption] { modelOptions?.raDe ?? [] }
    var napModels: [ModelOption] { modelOptions?.nap ?? [] }

    var raDeModelID: String? {
        let list = raDeModels
        if list.contains(where: { $0.id == settings.modelRaDe }) { return settings.modelRaDe }
        return (list.first(where: { $0.macDinh == true }) ?? list.first)?.id
    }

    var napModelID: String? {
        let list = napModels
        if list.contains(where: { $0.id == settings.modelNap }) { return settings.modelNap }
        return (list.first(where: { $0.macDinh == true }) ?? list.first)?.id
    }
}
