import Foundation

// Tóm tắt 80/20 (hethong/<mon>/tom_tat/Cx.json, kiểu TomTat trong SCHEMA.md) và các truy vấn trên gói dữ liệu.

/// Hạng của một dạng: vàng (20 % dạng đầu trên toàn đề), bạc, đồng.
public enum Hang: String, Sendable, CaseIterable {
    case vang, bac, dong

    /// Hệ số ưu tiên khi chọn dạng cần ôn (vàng cao nhất).
    public var trongSo: Double {
        switch self {
        case .vang: return 3
        case .bac: return 1.5
        case .dong: return 1
        }
    }

    public var ten: String {
        switch self {
        case .vang: return "Vàng"
        case .bac: return "Bạc"
        case .dong: return "Đồng"
        }
    }
}

public struct DangTomTat: Codable, Sendable, Hashable, Identifiable {
    public var ma: String
    public var hang: String?
    public var hangChuong: String?
    public var tiLe: Double?
    public var deThat: Int?
    public var chot: [String]?
    public var meo: String?
    public var bay: String?

    public var id: String { ma }
    public var hangToanDe: Hang? { hang.flatMap(Hang.init(rawValue:)) }
    public var hangTrongChuong: Hang? { hangChuong.flatMap(Hang.init(rawValue:)) }
}

public struct TomTat: Codable, Sendable, Hashable {
    public var cd: String
    public var ten: String?
    public var motCau: String?
    public var cotLoi: [String]?
    public var congThucVang: [String]?
    public var dang: [DangTomTat]?
    public var boQua: [String]?
}

extension GoiDuLieu {
    /// "C5.3" → "C5".
    public static func chuongCua(_ ma: String) -> String {
        String(ma.prefix(while: { $0 != "." }))
    }

    public func tomTatDang(_ ma: String) -> DangTomTat? {
        tomTat?[Self.chuongCua(ma)]?.dang?.first(where: { $0.ma == ma })
    }

    public func hang(_ ma: String) -> Hang? { tomTatDang(ma)?.hangToanDe }

    public func laVang(_ ma: String) -> Bool { hang(ma) == .vang }

    /// Số dạng vàng ★ của một chương.
    public func soDangVang(_ cd: String) -> Int {
        (taxonomy[cd]?.dang ?? []).filter { laVang($0.ma) }.count
    }

    /// Phạm vi thi của một dạng: ghi đè theo dạng (ngoài khung) rồi tới phạm vi chương. Mặc định "trong_tam".
    public func phamViDang(_ ma: String) -> String {
        if let v = phamVi.ngoaiKhung?[ma] { return v }
        return phamVi.chuong[Self.chuongCua(ma)]?.muc ?? "trong_tam"
    }

    public func soLanRaDeThat(_ ma: String) -> Int { tanSuat[ma]?.deThat ?? 0 }

    public func cauThatCuaDang(_ ma: String) -> [CauThat] { cauThat.filter { $0.ma == ma } }

    /// Câu hỏi "bậc thang" NB→VDC của một dạng, đổi sang `Cau` tự luận (học sinh tự chấm theo lời giải).
    public func bacThangCau(_ ma: String) -> [Cau] {
        guard let kt = kienthuc[Self.chuongCua(ma)]?.dang.first(where: { $0.id == ma }) else { return [] }
        return (kt.bacThang ?? []).map { b in
            var giai = b.giai
            if let da = b.dapAn, !da.isEmpty { giai += "\n\n**Đáp án:** " + da }
            return Cau(id: "bt-\(ma)-\(b.muc)", loai: .TL, dang: ma, muc: b.muc, de: b.de, loiGiai: giai)
        }
        .sorted { Muc.bac($0.muc) < Muc.bac($1.muc) }
    }
}
