import Foundation
import Observation
import OnCore
import SwiftUI
import UIKit

/// Nơi học trong làng: mỗi môn một chỗ, một cư dân trông coi.
enum NoiHoc: String, CaseIterable, Identifiable, Sendable {
    case ly, hoa, toan, anh, nn

    var id: String { rawValue }

    init(_ m: MonHoc) {
        switch m {
        case .toan: self = .toan
        case .ly: self = .ly
        case .hoa: self = .hoa
        case .anh: self = .anh
        }
    }

    var mon: MonHoc? {
        switch self {
        case .toan: return .toan
        case .ly: return .ly
        case .hoa: return .hoa
        case .anh: return .anh
        case .nn: return nil
        }
    }

    var sac: SacMon {
        guard let mon else { return .ngoaiNgu }
        return SacMon(mon)
    }

    var nhan: String { mon?.tenNgan ?? "Ngoại ngữ" }

    var ten: String {
        switch self {
        case .toan: return "lớp Toán"
        case .ly: return "đài thiên văn"
        case .hoa: return "nhà kính"
        case .anh: return "tiệm sách"
        case .nn: return "cổng đi xa"
        }
    }

    /// Pet đang làm gì ở đây.
    var viec: String {
        switch self {
        case .toan: return "viết bảng"
        case .ly: return "ngắm sao"
        case .hoa: return "pha hóa chất"
        case .anh: return "đọc sách"
        case .nn: return "luyện nghe"
        }
    }

    /// Cư dân trông coi nơi này.
    var cuDan: PetCauHinh {
        var c = PetCauHinh()
        c.hoaVan = .tron
        c.doi = .khong
        c.deo = .khong
        switch self {
        case .toan:
            c.ten = "Bông"
            c.loai = .tho
            c.long = .kem
            c.deo = .noCo
        case .ly:
            c.ten = "Đậu"
            c.loai = .gau
            c.long = .nau
            c.deo = .kinh
        case .hoa:
            c.ten = "Cốm"
            c.loai = .ech
            c.long = .xanh
            c.doi = .mam
        case .anh:
            c.ten = "Mun"
            c.loai = .cu
            c.long = .tim
            c.doi = .cuNhan
        case .nn:
            c.ten = "Quế"
            c.loai = .cao
            c.long = .cam
            c.deo = .khan
        }
        return c
    }

    // Toạ độ trên bản đồ 220×190 (điểm ảnh).

    /// Chỗ pet đứng.
    var chan: CGPoint {
        switch self {
        case .ly: return CGPoint(x: 92, y: 100)
        case .hoa: return CGPoint(x: 128, y: 100)
        case .toan: return CGPoint(x: 84, y: 157)
        case .anh: return CGPoint(x: 137, y: 157)
        case .nn: return CGPoint(x: 110, y: 185)
        }
    }

    var chanCuDan: CGPoint {
        switch self {
        case .ly: return CGPoint(x: 69, y: 100)
        case .hoa: return CGPoint(x: 152, y: 100)
        case .toan: return CGPoint(x: 60, y: 158)
        case .anh: return CGPoint(x: 161, y: 158)
        case .nn: return CGPoint(x: 146, y: 184)
        }
    }

    /// Ngã rẽ trên đường chính để đi vào.
    var nga: CGPoint {
        switch self {
        case .ly, .hoa: return CGPoint(x: 110, y: 101)
        case .toan, .anh: return CGPoint(x: 110, y: 150)
        case .nn: return CGPoint(x: 110, y: 172)
        }
    }

    /// Đầu luống hoa sáu chỗ.
    var luong: CGPoint {
        switch self {
        case .ly: return CGPoint(x: 64, y: 106)
        case .hoa: return CGPoint(x: 120, y: 106)
        case .toan: return CGPoint(x: 24, y: 163)
        case .anh: return CGPoint(x: 156, y: 163)
        case .nn: return CGPoint(x: 162, y: 176)
        }
    }

    /// Tâm biển tên.
    var bien: CGPoint {
        switch self {
        case .ly: return CGPoint(x: 53, y: 31)
        case .hoa: return CGPoint(x: 168, y: 31)
        case .toan: return CGPoint(x: 35, y: 153)
        case .anh: return CGPoint(x: 185, y: 153)
        case .nn: return CGPoint(x: 66, y: 180)
        }
    }

    /// Vùng chạm của ngôi nhà.
    var nha: CGRect {
        switch self {
        case .ly: return CGRect(x: 30, y: 36, width: 50, height: 54)
        case .hoa: return CGRect(x: 142, y: 36, width: 52, height: 54)
        case .toan: return CGRect(x: 18, y: 94, width: 54, height: 54)
        case .anh: return CGRect(x: 150, y: 96, width: 52, height: 52)
        case .nn: return CGRect(x: 84, y: 138, width: 50, height: 52)
        }
    }

    /// Lệch nhịp để các cư dân không cử động cùng lúc.
    var lechNhip: Double { Double(NoiHoc.allCases.firstIndex(of: self) ?? 0) * 1.7 }

    /// Đang ở màn này thì pet học ở đâu; nil là màn không phải để học.
    static func cua(_ r: Route, mon: MonHoc) -> NoiHoc? {
        switch r {
        case .dang, .onLai, .lamBai, .tomTat, .chuong: return NoiHoc(mon)
        case .nnBai, .nnLuyen, .nnVe: return .nn
        default: return nil
        }
    }
}

/// Tin "vừa trả lời một câu" để pet ở màn học phản ứng, và số câu ngoại ngữ làm hôm nay.
@MainActor @Observable
final class PetHoc {
    static let shared = PetHoc()

    /// Tăng mỗi lần trả lời; `dung` là kết quả lần cuối (nil: câu tự luận chưa chấm).
    private(set) var lan = 0
    private(set) var dung: Bool?
    private var nnNgay: String
    private var nnSo: Int

    private init() {
        nnNgay = UserDefaults.standard.string(forKey: "nnNgay") ?? ""
        nnSo = UserDefaults.standard.integer(forKey: "nnSo")
    }

    private static var homNay: String { AppModel.dayFormat.string(from: Date()) }

    var ngoaiNguHomNay: Int { nnNgay == Self.homNay ? nnSo : 0 }

    func traLoi(_ d: Bool?, ngoaiNgu: Bool = false) {
        dung = d
        lan += 1
        guard ngoaiNgu else { return }
        if nnNgay != Self.homNay {
            nnNgay = Self.homNay
            nnSo = 0
        }
        nnSo += 1
        UserDefaults.standard.set(nnNgay, forKey: "nnNgay")
        UserDefaults.standard.set(nnSo, forKey: "nnSo")
    }
}

// MARK: - Ảnh

/// Ảnh pixel trong gói và màu trời theo giờ thật.
@MainActor
enum VuonAnh {
    /// Cảnh đêm đi cùng chế độ tối, để thẻ, cỏ và thanh trạng thái luôn khớp với trời.
    static func dem(_ s: ColorScheme) -> Bool { s == .dark }

    /// Ngoài trời đang tối (theo giờ thật).
    static var gioToi: Bool {
        let g = Calendar.current.component(.hour, from: Date())
        return g >= 18 || g < 5
    }

    static func troi(_ s: ColorScheme) -> Color { Color(hex: dem(s) ? 0x0B1038 : 0x3F9AE8) }
    static func chuTroi(_ s: ColorScheme) -> Color { Color(hex: dem(s) ? 0xFFFDF3 : 0x43302B) }

    /// `w`, `h` là cỡ ảnh gốc; mỗi điểm ảnh phóng thành 2pt, không làm mượt.
    @MainActor static func anh(_ ten: String, _ w: CGFloat, _ h: CGFloat) -> some View {
        Image(uiImage: KhoGiaoDien.shared.anh(ten) ?? UIImage())
            .interpolation(.none)
            .resizable()
            .frame(width: w * 2, height: h * 2)
            .accessibilityHidden(true)
    }
}

/// Dải hoa lá lót cuối trang, lặp hết bề ngang.
struct VuonVien: View {
    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .overlay { VuonAnh.anh("vien", 220, 24) }
            .clipped()
            .accessibilityHidden(true)
    }
}

// MARK: - Học hôm nay

extension AppModel {
    /// Số câu làm hôm nay ở một nơi và số câu đúng.
    func homNay(_ n: NoiHoc) -> (lam: Int, dung: Int) {
        guard let m = n.mon else { return (PetHoc.shared.ngoaiNguHomNay, 0) }
        let dau = Int64(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 * 1000)
        let ds = tienDoCua(m).ghi.filter { $0.ts >= dau }
        return (ds.count, ds.filter { $0.dung == true }.count)
    }

    /// Luống hoa sáu chỗ: hoa nở theo phần dạng đã thạo, mầm theo phần dạng đã đụng tới.
    func luongHoa(_ n: NoiHoc) -> (no: Int, mam: Int) {
        guard let m = n.mon else {
            let so = PetHoc.shared.ngoaiNguHomNay
            let no = min(6, so / 5)
            return (no, so > 0 && no < 6 ? 1 : 0)
        }
        guard let g = goiMon[m] else { return (0, 0) }
        let all = g.chuongSapXep.flatMap { g.taxonomy[$0]?.dang.map(\.ma) ?? [] }
        guard !all.isEmpty else { return (0, 0) }
        let td = tienDoCua(m)
        let tong = Double(all.count)
        func cho(_ k: Int) -> Int { k == 0 ? 0 : min(6, Int((Double(k) / tong * 6).rounded(.up))) }
        let no = cho(td.soThanhThao(all))
        let daDung = all.filter { td.thongKe($0).tong > 0 }.count
        return (no, max(0, cho(daDung) - no))
    }
}
