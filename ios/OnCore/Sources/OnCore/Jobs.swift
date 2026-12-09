import Foundation

/// Yêu cầu tạo job dài (POST /api/v1/jobs). Mỗi loại dùng một phần trường; trường nil không được gửi.
public struct JobRequest: Codable, Sendable, Hashable {
    /// "ra_de" | "luyen" | "nap"
    public var loai: String
    public var model: String?
    public var ma: String?
    public var soCau: Int?
    public var muc: [String]?
    public var loaiCau: [String]?
    public var khung: Khung?
    public var anh: [String]?
    public var ghiChu: String?
    /// "vo" | "de"
    public var kieu: String?
    /// Mã môn; server mặc định `toan` khi thiếu.
    public var mon: String?

    public init(loai: String, model: String? = nil, ma: String? = nil, soCau: Int? = nil, muc: [String]? = nil,
                loaiCau: [String]? = nil, khung: Khung? = nil, anh: [String]? = nil, ghiChu: String? = nil,
                kieu: String? = nil, mon: String? = nil) {
        self.loai = loai; self.model = model; self.ma = ma; self.soCau = soCau; self.muc = muc
        self.loaiCau = loaiCau; self.khung = khung; self.anh = anh; self.ghiChu = ghiChu; self.kieu = kieu
        self.mon = mon
    }

    /// Job sinh thêm câu luyện cho một dạng.
    public static func luyen(ma: String, model: String?, soCau: Int = 6,
                             muc: [String] = ["TH", "VD"], loaiCau: [String] = ["TN", "TLN"],
                             mon: String? = nil) -> JobRequest {
        JobRequest(loai: "luyen", model: model, ma: ma, soCau: soCau, muc: muc, loaiCau: loaiCau, mon: mon)
    }
}
