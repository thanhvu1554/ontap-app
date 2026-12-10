import Foundation

// Tiến độ theo dạng, độ thành thạo và chọn "dạng yếu nhất". Thuần logic, có test.

/// Một lần làm câu đã chấm (bản gọn của `Attempt` để lưu cục bộ và tính thành thạo).
public struct LanLam: Codable, Sendable, Hashable {
    public var ts: Int64
    public var ma: String
    public var cauId: String
    public var dung: Bool?

    public init(ts: Int64, ma: String, cauId: String, dung: Bool?) {
        self.ts = ts; self.ma = ma; self.cauId = cauId; self.dung = dung
    }
}

public enum MucThanhThao: Int, Sendable, Comparable {
    case chuaHoc, dangHoc, kha, thanhThao

    public static func < (a: MucThanhThao, b: MucThanhThao) -> Bool { a.rawValue < b.rawValue }

    public var ten: String {
        switch self {
        case .chuaHoc: return "Chưa luyện"
        case .dangHoc: return "Đang học"
        case .kha: return "Khá"
        case .thanhThao: return "Thành thạo"
        }
    }
}

/// Thống kê một dạng trong cửa sổ các lần làm gần nhất.
public struct DangStat: Sendable, Equatable {
    /// Số lần làm (đã chấm) trong cửa sổ.
    public var lan: Int
    public var dung: Int
    /// Tổng số lần làm từ trước đến nay.
    public var tong: Int

    public init(lan: Int, dung: Int, tong: Int) { self.lan = lan; self.dung = dung; self.tong = tong }

    public var tiLeDung: Double { lan == 0 ? 0 : Double(dung) / Double(lan) }

    /// 0...1: tỉ lệ đúng, nhân hệ số tin cậy (làm ít thì chưa tính là chắc): đủ 5 lần mới tính trọn.
    public var thanhThao: Double { lan == 0 ? 0 : tiLeDung * min(1, Double(lan) / 5) }

    public var muc: MucThanhThao {
        if lan == 0 { return .chuaHoc }
        if lan >= 4 && thanhThao >= 0.8 { return .thanhThao }
        if thanhThao >= 0.5 { return .kha }
        return .dangHoc
    }

    public var daThanhThao: Bool { muc == .thanhThao }
}

public struct TienDo: Codable, Sendable, Equatable {
    public private(set) var ghi: [LanLam]
    /// Thống kê sẵn từng dạng: màn chính hỏi hàng trăm lần mỗi lượt vẽ, không quét lại cả lịch sử.
    private var chiMuc: [String: DangStat] = [:]

    private enum CodingKeys: String, CodingKey { case ghi }

    public static let toiDa = 4000
    public static let cuaSo = 10

    public init(ghi: [LanLam] = []) {
        self.ghi = ghi
        lapChiMuc()
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(ghi: try c.decode([LanLam].self, forKey: .ghi))
    }

    private mutating func lapChiMuc() {
        var m: [String: DangStat] = [:]
        for l in ghi.reversed() {
            guard let d = l.dung else { continue }
            var s = m[l.ma] ?? DangStat(lan: 0, dung: 0, tong: 0)
            s.tong += 1
            if s.lan < Self.cuaSo {
                s.lan += 1
                if d { s.dung += 1 }
            }
            m[l.ma] = s
        }
        chiMuc = m
    }

    public var isEmpty: Bool { ghi.isEmpty }

    public mutating func them(_ a: Attempt) {
        them(LanLam(ts: a.ts, ma: a.ma, cauId: a.cauId, dung: a.dung))
    }

    public mutating func them(_ l: LanLam) {
        ghi.append(l)
        if ghi.count > Self.toiDa { ghi.removeFirst(ghi.count - Self.toiDa) }
        lapChiMuc()
    }

    /// Gộp lần làm từ máy chủ, bỏ trùng theo (ts, cauId).
    public mutating func gop(_ attempts: [Attempt]) {
        var co = Set(ghi.map { "\($0.ts)|\($0.cauId)" })
        var moi = false
        for a in attempts {
            let key = "\(a.ts)|\(a.cauId)"
            if co.insert(key).inserted {
                ghi.append(LanLam(ts: a.ts, ma: a.ma, cauId: a.cauId, dung: a.dung))
                moi = true
            }
        }
        guard moi else { return }
        ghi.sort { $0.ts < $1.ts }
        if ghi.count > Self.toiDa { ghi.removeFirst(ghi.count - Self.toiDa) }
        lapChiMuc()
    }

    public func thongKe(_ ma: String) -> DangStat {
        chiMuc[ma] ?? DangStat(lan: 0, dung: 0, tong: 0)
    }

    public func thanhThao(_ ma: String) -> Double { thongKe(ma).thanhThao }

    /// Thành thạo trung bình của các dạng trong danh sách (0...1).
    public func trungBinh(_ maDang: [String]) -> Double {
        guard !maDang.isEmpty else { return 0 }
        return maDang.reduce(0) { $0 + thanhThao($1) } / Double(maDang.count)
    }

    public func soThanhThao(_ maDang: [String]) -> Int {
        maDang.filter { thongKe($0).daThanhThao }.count
    }
}

/// Chọn dạng cần ôn trước: ưu tiên dạng vàng, trong phạm vi thi, chưa thành thạo.
public enum DangYeu {
    public struct Ung: Sendable, Equatable {
        public var ma: String
        public var diem: Double
    }

    /// Điểm ưu tiên = (1 − thành thạo) × hệ số hạng × hệ số phạm vi × (1 + 0,1 × số lần ra đề thật, tối đa 5).
    public static func diemUuTien(goi: GoiDuLieu, tienDo: TienDo, ma: String) -> Double? {
        let pv: Double
        switch goi.phamViDang(ma) {
        case "ngoai": return nil
        case "cu": pv = 0.45
        default: pv = 1
        }
        let st = tienDo.thongKe(ma)
        if st.daThanhThao { return nil }
        let dt = goi.tomTatDang(ma)
        var hangW = 0.8
        if let h = dt?.hangToanDe { hangW = h.trongSo }
        if dt?.hangTrongChuong == .vang { hangW = max(hangW, 2) }
        let tanSuat = 1 + 0.1 * Double(min(5, goi.soLanRaDeThat(ma)))
        return (1 - st.thanhThao) * hangW * pv * tanSuat
    }

    /// Các dạng cần ôn nhất, điểm giảm dần (đồng điểm: theo mã dạng).
    public static func chon(goi: GoiDuLieu, tienDo: TienDo, gioiHan: Int = 1) -> [Ung] {
        var out: [Ung] = []
        for cd in goi.chuongSapXep {
            for d in goi.taxonomy[cd]?.dang ?? [] {
                if let diem = diemUuTien(goi: goi, tienDo: tienDo, ma: d.ma) { out.append(Ung(ma: d.ma, diem: diem)) }
            }
        }
        out.sort { $0.diem != $1.diem ? $0.diem > $1.diem : $0.ma < $1.ma }
        return Array(out.prefix(max(0, gioiHan)))
    }
}
