import Foundation

/// Nhả chữ mượt: chữ từ server đến theo cục (cửa sổ 30 ms, đôi khi dồn), `StreamPacer` đệm lại rồi nhả đều theo
/// từng khung hình. Tốc độ thích ứng: đệm càng dài nhả càng nhanh, sao cho đệm luôn cạn trong ~`catchUp` giây;
/// khi server báo xong thì xả hết trong ~`flush` giây. Thuần logic, thời gian do người gọi đưa vào (dễ test).
public struct StreamPacer: Sendable {
    /// Tốc độ nền (ký tự/giây) khi đệm ngắn.
    public var baseRate: Double
    /// Đệm dài tới đâu cũng được xả hết trong chừng này giây.
    public var catchUp: Double
    /// Sau `finish()` xả hết trong chừng này giây.
    public var flush: Double

    private var pending: [Character] = []
    private var head = 0
    private var carry = 0.0
    private var finished = false
    private var flushRate = 0.0
    public private(set) var revealed = ""

    public init(baseRate: Double = 60, catchUp: Double = 0.5, flush: Double = 0.25) {
        self.baseRate = baseRate
        self.catchUp = catchUp
        self.flush = flush
    }

    /// Số ký tự còn đợi nhả.
    public var pendingCount: Int { pending.count - head }
    /// Hết chữ để nhả (có thể còn nhận thêm nếu chưa `finish`).
    public var isDrained: Bool { pendingCount == 0 }
    /// Đã báo xong và đã nhả hết.
    public var isComplete: Bool { finished && isDrained }
    public var isFinished: Bool { finished }

    public mutating func push(_ text: String) {
        guard !text.isEmpty else { return }
        pending.append(contentsOf: text)
    }

    public mutating func finish() {
        finished = true
        flushRate = Double(pendingCount) / flush
    }

    /// Bỏ qua hiệu ứng: nhả hết ngay.
    public mutating func flushAll() -> String {
        let rest = String(pending[head...])
        revealed += rest
        pending.removeAll(keepingCapacity: true)
        head = 0
        carry = 0
        return rest
    }

    /// Tốc độ hiện tại (ký tự/giây) ứng với đệm hiện tại.
    public var currentRate: Double {
        let backlog = Double(pendingCount)
        var rate = max(baseRate, backlog / catchUp)
        if finished { rate = max(rate, flushRate) }
        return rate
    }

    /// Gọi mỗi khung hình với `dt` giây kể từ lần trước; trả về đoạn chữ mới được hiện (có thể rỗng).
    public mutating func tick(dt: Double) -> String {
        guard pendingCount > 0, dt > 0 else { return "" }
        carry += currentRate * dt
        var n = Int(carry)
        if n <= 0 { return "" }
        n = min(n, pendingCount)
        carry -= Double(n)
        // Ưu tiên dừng ở cuối từ nếu khoảng trắng (hoặc hết đệm) ở rất gần: tối đa 4 ký tự, trừ khi đệm đang dồn.
        if n < pendingCount, pendingCount < 160 {
            var extra = 0
            while extra < 4 {
                let i = head + n + extra
                if i >= pending.count || pending[i].isWhitespace {
                    n += extra
                    carry = max(0, carry - Double(extra))
                    break
                }
                extra += 1
            }
        }
        let slice = String(pending[head ..< head + n])
        head += n
        if head > 4096 {
            pending.removeFirst(head)
            head = 0
        }
        if pendingCount == 0 { carry = 0 }
        revealed += slice
        return slice
    }
}
