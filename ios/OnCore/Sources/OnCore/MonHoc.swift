import Foundation

/// Bốn môn thi cuối kỳ. Mã (`rawValue`) trùng với thư mục `hethong/<mon>/` và tham số `?mon=` của server.
public enum MonHoc: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case toan, ly, hoa, anh

    public var id: String { rawValue }

    public var ten: String {
        switch self {
        case .toan: return "Toán"
        case .ly: return "Vật lí"
        case .hoa: return "Hóa học"
        case .anh: return "Tiếng Anh"
        }
    }

    /// Tên trên thanh chọn môn (ngắn để bốn môn vừa một hàng).
    public var tenNgan: String {
        switch self {
        case .toan: return "Toán"
        case .ly: return "Lí"
        case .hoa: return "Hóa"
        case .anh: return "Anh"
        }
    }

    /// Môn có công thức LaTeX (Hóa dùng `\ce{…}` của mhchem). Anh không có.
    public var coCongThuc: Bool { self != .anh }

    /// Đọc mã môn từ id đề (`toan-d01`, `hoa-d03`…); id không có tiền tố môn thì nil.
    public static func tuIdDe(_ id: String) -> MonHoc? {
        guard let dash = id.firstIndex(of: "-") else { return nil }
        return MonHoc(rawValue: String(id[..<dash]))
    }

    /// Lần làm cũ chưa ghi môn được coi là Toán (app chỉ có Toán trước bản đa môn).
    public static func cua(_ attempt: Attempt) -> MonHoc {
        attempt.mon.flatMap(MonHoc.init(rawValue:)) ?? .toan
    }
}
