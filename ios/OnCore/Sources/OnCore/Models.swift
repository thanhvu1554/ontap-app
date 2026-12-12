import Foundation

// Kiểu dữ liệu theo hethong/SCHEMA.md và docs/PROTOCOL.md.
// JSON snake_case được đổi sang camelCase bởi `OnJSON` (xem JSON.swift).

public enum LoaiCau: String, Codable, Sendable, CaseIterable {
    case TN, DS, TLN, TL
}

/// Mức độ: NB, TH, VD, VDC. Giữ chuỗi để dữ liệu lạ không làm hỏng cả gói.
public enum Muc {
    public static let thuTu = ["NB", "TH", "VD", "VDC"]
    public static func bac(_ muc: String) -> Int { thuTu.firstIndex(of: muc) ?? 0 }
}

// MARK: - Câu hỏi

public struct YDS: Codable, Sendable, Hashable {
    public var t: String
    public var d: Bool
    public var gt: String?
    public var dang: String?
}

/// Một câu (TN, Đ/S, TLN hoặc TL). Gộp một kiểu cho gọn: trường nào không thuộc loại thì nil.
public struct Cau: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var loai: LoaiCau
    public var dang: String
    public var muc: String
    public var de: String
    public var loiGiai: String?
    public var hinh: String?
    public var pa: [String]?
    public var dapAn: String?
    public var y: [YDS]?
    public var diem: Double?
    /// Câu nghe: tên mp3 trong web/audio/en (các câu chung băng thì cùng tên).
    public var nghe: String?

    public init(id: String, loai: LoaiCau, dang: String, muc: String, de: String, loiGiai: String? = nil,
                hinh: String? = nil, pa: [String]? = nil, dapAn: String? = nil, y: [YDS]? = nil, diem: Double? = nil, nghe: String? = nil) {
        self.id = id; self.loai = loai; self.dang = dang; self.muc = muc; self.de = de; self.loiGiai = loiGiai
        self.hinh = hinh; self.pa = pa; self.dapAn = dapAn; self.y = y; self.diem = diem; self.nghe = nghe
    }
}

public struct De: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var mon: String
    public var ten: String
    public var thoiGian: Int
    public var diem: [String: Double]?
    public var cauTruc: String?
    public var cau: [Cau]

    /// Điểm mỗi câu theo loại (mặc định theo CV 7991).
    public func diemCau(_ loai: LoaiCau) -> Double {
        if let d = diem?[loai.rawValue] { return d }
        switch loai {
        case .TN: return 0.25
        case .DS: return 1
        case .TLN: return 0.5
        case .TL: return 1
        }
    }
}

public struct DeTomTat: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var ten: String
    public var soCau: Int
    public var thoiGian: Int
    public var taoLuc: Int64?
    public var nguon: String?
}

// MARK: - Khung đề

public struct KhungO: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var loai: String
    public var muc: String?
    public var mucY: [String]?
    public var diem: Double?
    public var dang: String
    public var tenDang: String?
    public var cd: String?
    public var baiSgk: Int?
    public var phamVi: String?
    public var tiLeSai: Double?
    public var mau: [String]?
}

public struct Khung: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var mon: String
    public var cauTruc: String?
    public var ten: String
    public var thoiGian: Int
    public var diem: JSONValue?
    public var luat: [String]?
    public var o: [KhungO]
}

// MARK: - Tiến độ

public struct Attempt: Codable, Sendable, Hashable {
    public var ts: Int64
    public var deId: String?
    public var ma: String
    public var cauId: String
    public var loai: LoaiCau
    public var dung: Bool?
    public var diem: Double?
    public var giay: Double
    public var cheDo: String
    /// Mã môn (`toan`, `ly`…). Lần làm cũ không có: coi là Toán (`MonHoc.cua`).
    public var mon: String?

    public init(ts: Int64, deId: String? = nil, ma: String, cauId: String, loai: LoaiCau, dung: Bool?,
                diem: Double? = nil, giay: Double, cheDo: String, mon: String? = nil) {
        self.ts = ts; self.deId = deId; self.ma = ma; self.cauId = cauId; self.loai = loai
        self.dung = dung; self.diem = diem; self.giay = giay; self.cheDo = cheDo; self.mon = mon
    }
}

public struct TienDoPage: Codable, Sendable {
    public var attempts: [Attempt]
    public var now: Int64?

    public init(attempts: [Attempt], now: Int64? = nil) { self.attempts = attempts; self.now = now }
}

// MARK: - Gói dữ liệu (GET /api/v1/bundle)

public struct Meta: Codable, Sendable, Hashable {
    public var ten: String
    public var kyThi: String?
    public var mucTieuTuan: Int?
    public var ghiChu: String?
}

public struct DangTaxo: Codable, Sendable, Hashable, Identifiable {
    public var ma: String
    public var ten: String
    public var bai: Int?
    public var ngoaiKhung: Bool?
    public var id: String { ma }
}

public struct ChuongTaxo: Codable, Sendable, Hashable {
    public var ten: String
    public var bai: [Int]?
    public var dang: [DangTaxo]
}

public struct PVChuong: Codable, Sendable, Hashable {
    public var muc: String
    public var trongSo: Double?
    public var loai: [String]?
}

public struct PhamViThi: Codable, Sendable, Hashable {
    public var kyThi: String?
    public var ghiChu: String?
    public var chuong: [String: PVChuong]
    public var ngoaiKhung: [String: String]?
}

public struct BaiSGK: Sendable, Hashable, Codable {
    public var so: Int
    public var ten: String

    public init(so: Int, ten: String) { self.so = so; self.ten = ten }

    /// Trong JSON là mảng `[16, "Hàm số bậc hai"]`.
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        so = try c.decode(Int.self)
        ten = try c.decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(so)
        try c.encode(ten)
    }
}

public struct ChuongSGK: Codable, Sendable, Hashable {
    public var so: String
    public var tap: Int?
    public var ten: String
    public var bai: [BaiSGK]
}

public struct MucLuc: Codable, Sendable, Hashable {
    public var sach: String?
    public var chuong: [ChuongSGK]
}

public struct TanSuat: Codable, Sendable, Hashable {
    public var deThat: Int
    public var tong: Int
    public var theoLoai: [String: Int]?
}

public struct CauThat: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var ma: String
    public var phan: String
    public var mucDo: String?
    public var tomTat: String
    public var src: String?
    public var trang: Int?
}

public struct LuyenInfo: Codable, Sendable, Hashable {
    public var soCau: Int
}

// Kiến thức từng chương (hethong/<mon>/kienthuc/Cx.json)

public struct SoDo: Codable, Sendable, Hashable {
    public var nhom: String
    public var y: [String]?
    public var congThuc: [String]?
}

public struct ViDu: Codable, Sendable, Hashable {
    public var de: String
    public var giai: String
}

public struct BacThang: Codable, Sendable, Hashable {
    public var muc: String
    public var de: String
    public var giai: String
    public var dapAn: String?
}

public struct KienThucDang: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var ten: String
    public var nguon: String?
    public var coTrongVo: Bool?
    public var cachLam: [String]?
    public var viDu: ViDu?
    public var loiHaySai: [String]?
    public var tuDuy: [String]?
    public var bacThang: [BacThang]?
}

public struct KienThucChuong: Codable, Sendable, Hashable {
    public var cd: String
    public var ten: String
    public var soDo: [SoDo]?
    public var trongTam: [String]?
    public var tuDuyChung: [String]?
    public var dang: [KienThucDang]
}

public struct GoiDuLieu: Codable, Sendable {
    public var etag: String
    public var mon: String
    public var taoLuc: Int64?
    public var meta: Meta
    public var mucLuc: MucLuc
    public var phamVi: PhamViThi
    public var cauTruc: JSONValue?
    public var taxonomy: [String: ChuongTaxo]
    public var tanSuat: [String: TanSuat]
    public var kienthuc: [String: KienThucChuong]
    /// Tóm tắt 80/20 theo chương (có từ server bản mới; thiếu thì nil).
    public var tomTat: [String: TomTat]?
    public var cauThat: [CauThat]
    public var de: [DeTomTat]
    public var luyen: [String: LuyenInfo]
    /// Server đa môn: false khi môn chưa có dạng nào (gói rỗng hợp lệ). Server cũ không gửi.
    public var coDuLieu: Bool?
    /// Ghi chú khi môn chưa có cấu trúc đề riêng (dùng cấu trúc chung CV 7991).
    public var cauTrucGhiChu: String?

    /// Mã chương theo thứ tự số: C1, C2, … C12.
    public var chuongSapXep: [String] {
        taxonomy.keys.sorted { Self.soChuong($0) < Self.soChuong($1) }
    }

    public static func soChuong(_ cd: String) -> Int {
        Int(cd.drop(while: { !$0.isNumber })) ?? Int.max
    }

    public var soDang: Int {
        taxonomy.values.reduce(0) { $0 + $1.dang.count }
    }

    public func tenDang(_ ma: String) -> String? {
        for ch in taxonomy.values {
            if let d = ch.dang.first(where: { $0.ma == ma }) { return d.ten }
        }
        return nil
    }

    /// Chương trọng tâm đầu tiên (theo trọng số cao nhất) — dùng cho lời nhắc "Hôm nay ôn C5".
    public var chuongTrongTam: String? {
        phamVi.chuong
            .filter { $0.value.muc == "trong_tam" }
            .sorted { ($0.value.trongSo ?? 0, -Self.soChuong($0.key)) > ($1.value.trongSo ?? 0, -Self.soChuong($1.key)) }
            .first?.key
    }

    /// Dạng ra nhiều nhất trong đề thật trong các chương trọng tâm.
    public var dangNhieuNhat: String? {
        let trongTam = Set(phamVi.chuong.filter { $0.value.muc == "trong_tam" }.keys)
        return tanSuat
            .filter { trongTam.contains(String($0.key.prefix(while: { $0 != "." }))) }
            .max { ($0.value.deThat, $1.key) < ($1.value.deThat, $0.key) }?.key
    }
}

// MARK: - Sức khỏe, model

public struct Health: Codable, Sendable, Hashable {
    public struct ClaudeState: Codable, Sendable, Hashable {
        public var ok: Bool
        public var busy: Bool
        public var queue: Int
        public var warm: Int?
        public init(ok: Bool, busy: Bool, queue: Int, warm: Int? = nil) {
            self.ok = ok; self.busy = busy; self.queue = queue; self.warm = warm
        }
    }
    public struct Mem: Codable, Sendable, Hashable {
        public var free: Int
        public var total: Int
        public init(free: Int, total: Int) { self.free = free; self.total = total }
    }
    public var ok: Bool
    public var ver: String
    public var bundleEtag: String?
    public var claude: ClaudeState?
    public var memMb: Mem?
    public var kyThi: String?
    /// Các môn máy chủ đang có dữ liệu.
    public var mon: [String]?
    /// ETag gói theo môn.
    public var bundleEtags: [String: String]?
    /// Các môn máy chủ hỗ trợ (kể cả chưa có dữ liệu).
    public var monHoTro: [String]?
    /// Bản app mới nhất đã ký sẵn trên máy chủ (nếu có).
    public var capNhat: BanMoi?
    public struct BanMoi: Codable, Sendable, Hashable {
        public var build: String
        public var ten: String
        public var url: String
    }

    public init(ok: Bool, ver: String, bundleEtag: String? = nil, claude: ClaudeState? = nil, memMb: Mem? = nil, kyThi: String? = nil,
                mon: [String]? = nil, bundleEtags: [String: String]? = nil, monHoTro: [String]? = nil) {
        self.ok = ok; self.ver = ver; self.bundleEtag = bundleEtag; self.claude = claude; self.memMb = memMb; self.kyThi = kyThi
        self.mon = mon; self.bundleEtags = bundleEtags; self.monHoTro = monHoTro
    }
}

public struct ModelOption: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var ten: String
    public var model: String?
    public var effort: String?
    public var macDinh: Bool?

    public init(id: String, ten: String, model: String? = nil, effort: String? = nil, macDinh: Bool? = nil) {
        self.id = id; self.ten = ten; self.model = model; self.effort = effort; self.macDinh = macDinh
    }
}

public struct ModelsResponse: Codable, Sendable, Hashable {
    public var chat: [ModelOption]
    public var raDe: [ModelOption]
    public var nap: [ModelOption]

    public init(chat: [ModelOption], raDe: [ModelOption], nap: [ModelOption]) {
        self.chat = chat; self.raDe = raDe; self.nap = nap
    }
}

// MARK: - Chat

public struct BoiCanh: Codable, Sendable, Hashable {
    public var ma: String?
    public var cauId: String?
    public var cheDo: String?
    /// Môn đang học khi hỏi bot (server dùng để lấy đúng ngữ cảnh kiến thức).
    public var mon: String?

    public init(ma: String? = nil, cauId: String? = nil, cheDo: String? = nil, mon: String? = nil) {
        self.ma = ma; self.cauId = cauId; self.cheDo = cheDo; self.mon = mon
    }
}

public struct ChatSummary: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var tieuDe: String
    public var capNhat: Int64
    public var model: String?
    public var boiCanh: BoiCanh?
    /// Môn của hội thoại (cố định khi tạo).
    public var mon: String?

    public init(id: String, tieuDe: String, capNhat: Int64, model: String? = nil, boiCanh: BoiCanh? = nil, mon: String? = nil) {
        self.id = id; self.tieuDe = tieuDe; self.capNhat = capNhat; self.model = model; self.boiCanh = boiCanh; self.mon = mon
    }
}

public struct ChatTin: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var vai: String
    public var noiDung: String
    public var ts: Int64?
    public var anh: [String]?
    /// Thẻ hành động của tin bot (`[[card:kind:id]]`), để mở lại hội thoại vẫn còn nút.
    public var the: [ChatThe]?

    public init(id: String, vai: String, noiDung: String, ts: Int64? = nil, anh: [String]? = nil, the: [ChatThe]? = nil) {
        self.id = id; self.vai = vai; self.noiDung = noiDung; self.ts = ts; self.anh = anh; self.the = the
    }

    public var laBot: Bool { vai == "bot" }
}

public struct ChatThe: Codable, Sendable, Hashable {
    public var kind: String
    public var id: String
    public init(kind: String, id: String) { self.kind = kind; self.id = id }
}

public struct ChatChiTiet: Codable, Sendable, Hashable {
    public var id: String
    public var tin: [ChatTin]

    public init(id: String, tin: [ChatTin]) { self.id = id; self.tin = tin }
}

public struct TurnRequest: Codable, Sendable, Hashable {
    public var text: String
    public var model: String?
    public var anh: [String]?
    public var boiCanh: BoiCanh?
    /// Môn: tạo chat mới theo môn này; chat cũ giữ môn lúc tạo.
    public var mon: String?

    public init(text: String, model: String? = nil, anh: [String]? = nil, boiCanh: BoiCanh? = nil, mon: String? = nil) {
        self.text = text; self.model = model; self.anh = anh; self.boiCanh = boiCanh; self.mon = mon
    }
}
