import Foundation
import Observation
import SwiftUI

/// Cài đặt người dùng, lưu trong UserDefaults.
@MainActor @Observable
final class AppSettings {
    var host: String { didSet { save("host", host) } }
    /// "system" | "light" | "dark"
    var theme: String { didSet { save("theme", theme) } }
    /// Kiểu giao diện (`KieuGiaoDien`): "gon" | "vuon".
    var kieu: String { didSet { save("kieu", kieu); apKieu() } }
    /// Kiểu Vườn: hiện cảnh pet học cùng ở đầu màn học.
    var canhHoc: Bool { didSet { save("canhHoc", canhHoc) } }
    /// Kiểu Vườn: tiếng động khi chạm, nhạc nền làng.
    var tieng: Bool { didSet { save("tieng", tieng); AmThanh.shared.tiengOn = tieng } }
    var nhacNen: Bool { didSet { save("nhacNen", nhacNen); AmThanh.shared.nhacOn = nhacNen } }
    var splashEnabled: Bool { didSet { save("splashEnabled", splashEnabled) } }
    var haptics: Bool { didSet { save("haptics", haptics); Haptics.enabled = haptics } }
    var modelChat: String { didSet { save("modelChat", modelChat) } }
    var modelRaDe: String { didSet { save("modelRaDe", modelRaDe) } }
    var modelNap: String { didSet { save("modelNap", modelNap) } }
    var lastSplash: Int { didSet { save("lastSplash", lastSplash) } }
    /// Mã môn đang học (`toan`, `ly`, `hoa`, `anh`).
    var mon: String { didSet { save("mon", mon) } }

    private let defaults: UserDefaults
    private let persist: Bool

    init(defaults: UserDefaults = .standard, persist: Bool = true) {
        self.defaults = defaults
        self.persist = persist
        let bundled = (Bundle.main.object(forInfoDictionaryKey: "OnDefaultHost") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        // Bản ký có địa chỉ internet: bỏ địa chỉ Tailscale cũ đã lưu (một lần; sau đó vẫn đổi lại được trong Cài đặt).
        if persist, bundled.hasPrefix("https://"), !defaults.bool(forKey: "hostInternet") {
            defaults.removeObject(forKey: "host")
            defaults.set(true, forKey: "hostInternet")
        }
        host = defaults.string(forKey: "host") ?? (bundled.isEmpty ? "mytv:8080" : bundled)
        theme = defaults.string(forKey: "theme") ?? "system"
        splashEnabled = defaults.object(forKey: "splashEnabled") as? Bool ?? true
        haptics = defaults.object(forKey: "haptics") as? Bool ?? true
        modelChat = defaults.string(forKey: "modelChat") ?? ""
        modelRaDe = defaults.string(forKey: "modelRaDe") ?? ""
        modelNap = defaults.string(forKey: "modelNap") ?? ""
        lastSplash = defaults.integer(forKey: "lastSplash")
        mon = defaults.string(forKey: "mon") ?? "toan"
        kieu = defaults.string(forKey: "kieu") ?? KieuGiaoDien.gon.rawValue
        canhHoc = defaults.object(forKey: "canhHoc") as? Bool ?? true
        tieng = defaults.object(forKey: "tieng") as? Bool ?? true
        nhacNen = defaults.object(forKey: "nhacNen") as? Bool ?? true
        Haptics.enabled = haptics
        AmThanh.shared.tiengOn = tieng
        AmThanh.shared.nhacOn = nhacNen
        apKieu()
    }

    private func apKieu() {
        let k = KieuGiaoDien(rawValue: kieu) ?? .gon
        if ThemeState.shared.kieu != k { ThemeState.shared.kieu = k }
        KieuUIKit.ap()
    }

    var colorScheme: ColorScheme? {
        switch theme {
        case "light": return .light
        case "dark": return .dark
        // Vườn pixel: trời tối thì cả app chuyển sang đêm
        default: return kieu == KieuGiaoDien.vuon.rawValue && VuonAnh.gioToi ? .dark : nil
        }
    }

    /// `mytv`, `mytv:8080`, `http://mytv:8080/` đều được (mặc định cổng 8080); `https://…` giữ nguyên.
    var baseURL: URL? {
        var h = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let https = h.lowercased().hasPrefix("https://")
        for p in ["http://", "https://"] where h.lowercased().hasPrefix(p) { h.removeFirst(p.count) }
        if let slash = h.firstIndex(of: "/") { h = String(h[..<slash]) }
        guard !h.isEmpty else { return nil }
        if !https, !h.contains(":") { h += ":8080" }
        return URL(string: "\(https ? "https" : "http")://\(h)")
    }

    private func save(_ key: String, _ value: Any) {
        guard persist else { return }
        defaults.set(value, forKey: key)
    }
}
