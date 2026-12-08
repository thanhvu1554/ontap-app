import Foundation
import OnCore

/// Bản gói dữ liệu trên đĩa (`Application Support/bundle-<mon>.json`): mở app là có nội dung ngay, không chờ mạng.
actor BundleStore {
    private let dir: URL

    init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        dir = base
    }

    private func file(_ mon: String) -> URL { dir.appendingPathComponent("bundle-\(mon).json") }

    func loadRaw(mon: String) -> Data? {
        try? Data(contentsOf: file(mon))
    }

    func save(_ data: Data, mon: String) {
        try? data.write(to: file(mon), options: .atomic)
    }

    /// Giải mã ngoài luồng chính (gói vài trăm KB tới vài MB).
    static func decode(_ data: Data) async -> GoiDuLieu? {
        await Task.detached(priority: .userInitiated) {
            try? OnJSON.decode(GoiDuLieu.self, from: data)
        }.value
    }
}
