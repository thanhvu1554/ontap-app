import Foundation
import OnCore

/// Lưu tiến độ theo dạng trên đĩa (`Application Support/tien-do.json`) và dữ liệu mẫu cho chế độ mock.
enum TienDoStore {
    private static var fileURL: URL {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("tien-do.json")
    }

    static func load() -> TienDo {
        guard let data = try? Data(contentsOf: fileURL), let td = try? OnJSON.decode(TienDo.self, from: data) else { return TienDo() }
        return td
    }

    static func save(_ td: TienDo) {
        guard let data = try? OnJSON.encode(td) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    /// Mẫu cho mock: vài dạng thành thạo, vài dạng đang yếu, còn lại chưa luyện.
    static func mau() -> TienDo {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        var td = TienDo()
        var n: Int64 = 0
        func add(_ ma: String, _ ket: [Bool]) {
            for k in ket {
                n += 1
                td.them(LanLam(ts: now - n * 3_600_000, ma: ma, cauId: "mau-\(ma)-\(n)", dung: k))
            }
        }
        add("C5.2", [true, true, true, true, true, true])
        add("C5.1", [true, false, true, true, false])
        add("C5.3", [false, true, false, true])
        add("C5.6", [false, false, true])
        add("C4.1", [true, true, true, true, true])
        add("C8.1", [true, true, false])
        add("C9.1", [true, false, true, true])
        add("C1.1", [true, true, true, true])
        return td
    }
}
