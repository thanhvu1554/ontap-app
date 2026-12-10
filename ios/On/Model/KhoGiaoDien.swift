import CryptoKit
import Foundation
import Observation
import OnCore
import UIKit

/// Bố cục đọc từ máy chủ (`giaodien/bo_cuc.json`). Thiếu trường nào thì dùng mặc định trong app.
struct BoCuc: Decodable, Sendable, Equatable {
    struct Nut: Decodable, Sendable, Equatable {
        /// Tên icon trong `IcoTen`.
        var icon: String
        var ten: String
        /// kienthuc, luyen, de, taode, chat, matran, nap, tiendo, ngoaingu, maynhac, caidat
        var mo: String
        /// Màu icon (hex), bỏ trống thì theo chức năng.
        var mau: String?
    }
    struct Noi: Decodable, Sendable, Equatable {
        var ten: String
        var troi: String
    }
    struct TrangChu: Decodable, Sendable, Equatable {
        var langTop: Double?
        /// Thứ tự các khối ở dưới: pet, on, bang. Bỏ khối nào thì khối đó ẩn.
        var thuTu: [String]?
        var khoangCach: Double?
        var cot: Int?
        var nut: [Nut]?
        var caoNut: Double?
        var coChu: Double?
        var coIcon: Double?
        var nenNut: String?
        var moNut: Double?
        var chuNut: String?
        /// Độ đậm dải tối sau nút, 0...1.
        var nenToi: Double?
        var hatBay: Bool?
    }
    struct MayNhac: Decodable, Sendable, Equatable {
        var coNhanVat: Double?
        var den: Double?
        var coLoi: Double?
        var hoa: Bool?
        /// Danh sách nơi; phải đủ các nơi có sẵn trong app, thêm nơi mới thì nối vào cuối.
        var noi: [Noi]?
    }
    var trangChu: TrangChu?
    var mayNhac: MayNhac?
}

/// Hình, tiếng, bố cục tải từ máy chủ, dùng thay tệp có sẵn trong app nên chỉnh giao diện không phải build lại.
/// Máy chủ phát `giaodien/danh_sach.json` (tên tệp → SHA-256); hỏi lại mỗi lần mở app. Lỗi gì cũng quay về tệp trong app.
@MainActor @Observable
final class KhoGiaoDien {
    static let shared = KhoGiaoDien()

    private(set) var boCuc = BoCuc()
    /// Tăng mỗi lần có tệp mới, để màn đang mở vẽ lại.
    private(set) var lan = 0

    @ObservationIgnored private var ds: [String: String] = [:]
    @ObservationIgnored private var nho: [String: UIImage] = [:]
    @ObservationIgnored private var dangTai = false
    @ObservationIgnored private let thuMuc: URL

    private struct DanhSach: Codable {
        /// Bản build thấp nhất dùng được bộ tệp này.
        var tuBuild: Int?
        var tep: [String: String]
    }

    private init() {
        let g = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        thuMuc = g.appendingPathComponent("giaodien", isDirectory: true)
        if let d = try? Data(contentsOf: thuMuc.appendingPathComponent("danh_sach.json")),
           let x = try? JSONDecoder().decode(DanhSach.self, from: d) {
            ds = x.tep.filter { Self.hopLe($0.key) && FileManager.default.fileExists(atPath: thuMuc.appendingPathComponent($0.key).path) }
        }
        docBoCuc()
    }

    // MARK: Lấy tệp

    func anh(_ ten: String) -> UIImage? {
        _ = lan
        if let a = nho[ten] { return a }
        var a: UIImage?
        if ds[ten + ".png"] != nil, let d = try? Data(contentsOf: thuMuc.appendingPathComponent(ten + ".png")) { a = UIImage(data: d) }
        if a == nil { a = UIImage(named: ten) }
        if let a { nho[ten] = a }
        return a
    }

    func tep(_ ten: String, _ duoi: String) -> URL? {
        ds["\(ten).\(duoi)"] != nil ? thuMuc.appendingPathComponent("\(ten).\(duoi)") : Bundle.main.url(forResource: ten, withExtension: duoi)
    }

    /// Nơi của Máy nhạc khi máy chủ thêm nơi mới (không nhận danh sách ngắn hơn bản trong app).
    var noi: [NoiMay]? {
        guard let n = boCuc.mayNhac?.noi, n.count >= NoiMay.macDinh.count else { return nil }
        return n.map { NoiMay($0.ten, NoiMay.Troi(rawValue: $0.troi) ?? .hoa) }
    }

    // MARK: Cập nhật

    func capNhat(_ base: URL) async {
        guard !dangTai else { return }
        dangTai = true
        defer { dangTai = false }
        do {
            let c = URLSessionConfiguration.ephemeral
            c.httpAdditionalHeaders = CuaMayChu.header(base)
            c.timeoutIntervalForRequest = 20
            c.requestCachePolicy = .reloadIgnoringLocalCacheData
            let phien = URLSession(configuration: c)
            defer { phien.finishTasksAndInvalidate() }
            let goc = base.appendingPathComponent("giaodien", isDirectory: true)
            let moi = try JSONDecoder().decode(DanhSach.self, from: try await Self.lay(phien, goc.appendingPathComponent("danh_sach.json")))
            let build = Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0
            guard build >= (moi.tuBuild ?? 0) else { return }
            let can = moi.tep.filter { Self.hopLe($0.key) }
            guard can != ds else { return }
            // tải đủ và đúng hết rồi mới thay, rớt mạng giữa chừng thì giữ nguyên bản cũ
            var xong: [String: Data] = [:]
            for (ten, sha) in can where ds[ten] != sha {
                let d = try await Self.lay(phien, goc.appendingPathComponent(ten))
                guard SHA256.hash(data: d).map({ String(format: "%02x", $0) }).joined() == sha else { return }
                xong[ten] = d
            }
            let fm = FileManager.default
            try fm.createDirectory(at: thuMuc, withIntermediateDirectories: true)
            for (ten, d) in xong { try d.write(to: thuMuc.appendingPathComponent(ten), options: .atomic) }
            for ten in ds.keys where can[ten] == nil { try? fm.removeItem(at: thuMuc.appendingPathComponent(ten)) }
            ds = can
            try JSONEncoder().encode(DanhSach(tuBuild: moi.tuBuild, tep: can)).write(to: thuMuc.appendingPathComponent("danh_sach.json"), options: .atomic)
            nho = [:]
            AnhMay.xoaNho()
            GachCo.xoaNho()
            AmThanh.shared.xoaNho()
            docBoCuc()
            MayNhac.shared.den(MayNhac.shared.noi)   // danh sách nơi có thể vừa đổi
            lan += 1
        } catch {
            return
        }
    }

    private func docBoCuc() {
        guard ds["bo_cuc.json"] != nil, let d = try? Data(contentsOf: thuMuc.appendingPathComponent("bo_cuc.json")),
              let b = try? JSONDecoder().decode(BoCuc.self, from: d) else { boCuc = BoCuc(); return }
        boCuc = b
    }

    private nonisolated static func hopLe(_ ten: String) -> Bool {
        ten != "danh_sach.json" && ten.range(of: "^[A-Za-z0-9_]{1,60}\\.(png|wav|m4a|json)$", options: .regularExpression) != nil
    }

    private nonisolated static func lay(_ p: URLSession, _ u: URL) async throws -> Data {
        let (d, r) = try await p.data(from: u)
        guard let h = r as? HTTPURLResponse, h.statusCode == 200, CuaMayChu.dung(h), d.count < 8_000_000 else { throw URLError(.badServerResponse) }
        return d
    }
}
