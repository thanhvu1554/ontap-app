import Foundation
import OnCore

/// Hàng đợi tiến độ: ghi vào đĩa trước (UI phản hồi tức thì), đẩy theo lô; lỗi thì giữ lại đẩy sau.
actor AttemptQueue {
    private var items: [Attempt] = []
    private let fileURL: URL
    private let persist: Bool
    private var flushing = false

    init(persist: Bool = true) {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        fileURL = base.appendingPathComponent("attempt-queue.json")
        self.persist = persist
        if persist, let data = try? Data(contentsOf: fileURL),
           let saved = try? OnJSON.decode([Attempt].self, from: data) {
            items = saved
        }
    }

    var count: Int { items.count }

    func add(_ a: Attempt) {
        items.append(a)
        save()
    }

    /// Đẩy lô hiện có; trả về true nếu hết hàng đợi.
    @discardableResult
    func flush(using transport: any OnTransport) async -> Bool {
        guard !flushing, !items.isEmpty else { return items.isEmpty }
        flushing = true
        defer { flushing = false }
        let batch = items
        do {
            try await transport.pushAttempts(batch)
            items.removeFirst(min(batch.count, items.count))
            save()
        } catch {
            return false
        }
        return items.isEmpty
    }

    private func save() {
        guard persist, let data = try? OnJSON.encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
