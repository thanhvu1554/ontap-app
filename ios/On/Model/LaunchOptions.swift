import Foundation
import OnCore

/// Màn mock cho CI chụp ảnh: `-mock 1 -mockScreen <tên> [-mockMon ly]`, `-mockSplash 1..6 [-mockSplashP 0..1]`.
enum MockScreen: String, CaseIterable, Sendable {
    case onlai
    case home, chat, chathist, chatstream, chatdone, drawer
    case dang, luyen, matran, taode, de, lambai, nap, caidat
    case chuong, chuongds, dang8020, dangthat, luyentln, luyends, luyentl, luyenxong, luyenjob, tomtat
    case khung, job, ketqua, mucluc, phieu, botem, pet, ngoaingu, nghe, noi, cham, xuat, maynhac, maynhacloi, maynhacnv, maynhacnoi
}

struct LaunchOptions: Sendable {
    var mock = false
    var screen: MockScreen?
    var splash: Int?
    var splashProgress: Double?
    /// Môn mở sẵn (mock chỉ có dữ liệu Toán: môn khác hiện màn chờ dữ liệu).
    var mon: MonHoc?
    /// Kiểu giao diện cho ảnh chụp: `-mockKieu vuon`.
    var kieu: String?

    static func current() -> LaunchOptions {
        let d = UserDefaults.standard
        var o = LaunchOptions()
        o.mock = d.integer(forKey: "mock") == 1
        if let s = d.string(forKey: "mockScreen") { o.screen = MockScreen(rawValue: s) }
        let sp = d.integer(forKey: "mockSplash")
        if sp >= 1 && sp <= 6 { o.splash = sp }
        if d.object(forKey: "mockSplashP") != nil { o.splashProgress = d.double(forKey: "mockSplashP") }
        if let m = d.string(forKey: "mockMon") { o.mon = MonHoc(rawValue: m) }
        o.kieu = d.string(forKey: "mockKieu")
        return o
    }
}
