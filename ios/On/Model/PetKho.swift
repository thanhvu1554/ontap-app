import Foundation
import Observation
import SwiftUI

/// Một món trong tủ đồ: có tên và cấp mở khóa.
protocol PetMon: Codable, CaseIterable, Hashable, Sendable {
    var ten: String { get }
    var cap: Int { get }
}

struct PetCauHinh: Codable, Equatable, Sendable {
    enum Loai: String, PetMon {
        case meo, tho, gau, cu
        var ten: String {
            switch self {
            case .meo: return "Mèo"
            case .tho: return "Thỏ"
            case .gau: return "Gấu"
            case .cu: return "Cú"
            }
        }
        var cap: Int { 1 }
    }

    enum Long: String, PetMon {
        case cam, kem, nau, khoi, hong, tim, xanh, troi
        var ten: String {
            switch self {
            case .cam: return "Cam"
            case .kem: return "Kem"
            case .nau: return "Nâu"
            case .khoi: return "Khói"
            case .hong: return "Hồng"
            case .tim: return "Tím"
            case .xanh: return "Bạc hà"
            case .troi: return "Trời"
            }
        }
        var cap: Int { 1 }
        var mau: Color {
            switch self {
            case .cam: return Color(hex: 0xF6B26B)
            case .kem: return Color(hex: 0xF7F3EE)
            case .nau: return Color(hex: 0xB98A63)
            case .khoi: return Color(hex: 0x5A5F73)
            case .hong: return Color(hex: 0xF4B8C4)
            case .tim: return Color(hex: 0x8E86C9)
            case .xanh: return Color(hex: 0x79B79B)
            case .troi: return Color(hex: 0x7FB2E5)
            }
        }
        /// Màu bụng, mặt nạ.
        var sang: Color {
            switch self {
            case .cam: return Color(hex: 0xFFF1DD)
            case .kem: return Color(hex: 0xFFFFFF)
            case .nau: return Color(hex: 0xF0DCC2)
            case .khoi: return Color(hex: 0xE9EAF1)
            case .hong: return Color(hex: 0xFFF1F3)
            case .tim: return Color(hex: 0xEDEAFB)
            case .xanh: return Color(hex: 0xF0FAF2)
            case .troi: return Color(hex: 0xEDF5FD)
            }
        }
    }

    enum HoaVan: String, PetMon {
        case tron, van, mang, matNa
        var ten: String {
            switch self {
            case .tron: return "Trơn"
            case .van: return "Vằn"
            case .mang: return "Nửa mặt"
            case .matNa: return "Mặt nạ"
            }
        }
        var cap: Int { 1 }
    }

    enum Doi: String, PetMon {
        case khong, mam, no, len, cuNhan, vuongMien
        var ten: String {
            switch self {
            case .khong: return "Không"
            case .mam: return "Mầm cây"
            case .no: return "Nơ"
            case .len: return "Mũ len"
            case .cuNhan: return "Mũ cử nhân"
            case .vuongMien: return "Vương miện"
            }
        }
        var cap: Int {
            switch self {
            case .khong, .mam, .no: return 1
            case .len: return 2
            case .cuNhan: return 4
            case .vuongMien: return 6
            }
        }
    }

    enum Deo: String, PetMon {
        case khong, khan, noCo, kinh
        var ten: String {
            switch self {
            case .khong: return "Không"
            case .khan: return "Khăn len"
            case .noCo: return "Nơ cổ"
            case .kinh: return "Kính"
            }
        }
        var cap: Int {
            switch self {
            case .khong, .khan: return 1
            case .noCo: return 2
            case .kinh: return 3
            }
        }
    }

    enum Canh: String, PetMon {
        case phong, dongCo, bien, dem
        var ten: String {
            switch self {
            case .phong: return "Phòng học"
            case .dongCo: return "Đồng cỏ"
            case .bien: return "Bãi biển"
            case .dem: return "Đêm sao"
            }
        }
        var cap: Int {
            switch self {
            case .phong, .dongCo: return 1
            case .bien: return 2
            case .dem: return 3
            }
        }
    }

    var ten = "Mochi"
    var loai = Loai.meo
    var long = Long.cam
    var hoaVan = HoaVan.van
    var doi = Doi.mam
    var deo = Deo.khan
    var canh = Canh.dongCo
}

/// Pet của người học, lưu trên máy. Làm một câu được một con cá; cho ăn thì lên cấp và mở đồ mới.
/// Pet không bao giờ ốm hay giận: nghỉ học mấy hôm thì nó chỉ ngủ.
@MainActor
@Observable
final class PetKho {
    static let shared = PetKho()

    /// Mỗi ngày tặng sẵn vài con để hôm chưa học vẫn có cái cho ăn.
    static let caTang = 3

    var cauHinh: PetCauHinh { didSet { luu() } }
    /// Số cá đã ăn từ trước tới nay.
    private(set) var xp: Int
    private var daAn: Int
    private var ngay: String
    @ObservationIgnored private var khongLuu = false

    private init() {
        let d = UserDefaults.standard
        var c = PetCauHinh()
        if let data = d.data(forKey: "petCauHinh"), let cu = try? JSONDecoder().decode(PetCauHinh.self, from: data) { c = cu }
        cauHinh = c
        xp = d.integer(forKey: "petXP")
        daAn = d.integer(forKey: "petDaAn")
        ngay = d.string(forKey: "petNgay") ?? ""
    }

    /// Dữ liệu mẫu cho ảnh chụp CI, không ghi xuống máy.
    func dungMau() {
        khongLuu = true
        xp = 17
        daAn = 0
        ngay = Self.homNay
    }

    private static var homNay: String { AppModel.dayFormat.string(from: Date()) }

    // MARK: Cấp

    /// Số cá cần để đạt `cap` (cấp 2: 5, cấp 3: 15, cấp 4: 30, cấp 5: 50…).
    static func can(_ cap: Int) -> Int { 5 * cap * (cap - 1) / 2 }

    var cap: Int {
        var c = 1
        while Self.can(c + 1) <= xp { c += 1 }
        return c
    }

    /// Phần đã đi được tới cấp sau, 0…1.
    var tienCap: Double {
        let a = Self.can(cap), b = Self.can(cap + 1)
        return Double(xp - a) / Double(b - a)
    }

    var conLenCap: Int { Self.can(cap + 1) - xp }

    // MARK: Cá

    func soCa(_ attemptTimes: [Int64]) -> Int {
        let dau = Int64(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 * 1000)
        let lam = attemptTimes.filter { $0 >= dau }.count
        let an = ngay == Self.homNay ? daAn : 0
        return max(0, Self.caTang + lam - an)
    }

    /// Cho ăn một con. Trả về true nếu vừa lên cấp.
    func choAn() -> Bool {
        let cu = cap
        if ngay != Self.homNay {
            ngay = Self.homNay
            daAn = 0
        }
        daAn += 1
        xp += 1
        luu()
        return cap > cu
    }

    private func luu() {
        guard !khongLuu else { return }
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(cauHinh) { d.set(data, forKey: "petCauHinh") }
        d.set(xp, forKey: "petXP")
        d.set(daAn, forKey: "petDaAn")
        d.set(ngay, forKey: "petNgay")
    }
}
