import Foundation

public struct SSEEvent: Sendable, Equatable {
    public var id: Int?
    public var event: String
    public var data: String

    public init(id: Int? = nil, event: String = "message", data: String) {
        self.id = id; self.event = event; self.data = data
    }
}

/// Bộ parse `text/event-stream` theo byte (URLSession.AsyncBytes bỏ dòng trống nên không dùng `.lines`).
/// Giữ `lastEventID` để nối lại bằng header `Last-Event-ID`.
public struct SSEParser: Sendable {
    public private(set) var lastEventID: Int?
    /// Số byte đã nhận (kể cả dòng `: ping`), để phát hiện kết nối chết.
    public private(set) var bytesSeen = 0

    private var line: [UInt8] = []
    private var eventName = ""
    private var dataLines: [String] = []
    private var pendingID: Int?
    private var sawCR = false

    public init(lastEventID: Int? = nil) {
        self.lastEventID = lastEventID
    }

    /// Đưa vào một cụm byte; trả về các sự kiện đã đủ.
    public mutating func feed(_ data: Data) -> [SSEEvent] {
        var out: [SSEEvent] = []
        for b in data { if let e = feed(byte: b) { out.append(e) } }
        return out
    }

    public mutating func feed(_ text: String) -> [SSEEvent] {
        feed(Data(text.utf8))
    }

    /// Trả về sự kiện nếu byte này kết thúc một sự kiện.
    public mutating func feed(byte b: UInt8) -> SSEEvent? {
        bytesSeen += 1
        if b == 0x0A {
            if sawCR { sawCR = false; return nil }   // phần \n của \r\n đã xử lý ở \r
            return endLine()
        }
        if b == 0x0D {
            sawCR = true
            return endLine()
        }
        sawCR = false
        line.append(b)
        return nil
    }

    private mutating func endLine() -> SSEEvent? {
        defer { line.removeAll(keepingCapacity: true) }
        if line.isEmpty { return dispatch() }
        let text = String(decoding: line, as: UTF8.self)
        if text.hasPrefix(":") { return nil }     // bình luận / ping
        let name: String
        var value: String
        if let colon = text.firstIndex(of: ":") {
            name = String(text[..<colon])
            value = String(text[text.index(after: colon)...])
            if value.hasPrefix(" ") { value.removeFirst() }
        } else {
            name = text
            value = ""
        }
        switch name {
        case "event": eventName = value
        case "data": dataLines.append(value)
        case "id":
            if let n = Int(value) { pendingID = n }
        default: break
        }
        return nil
    }

    private mutating func dispatch() -> SSEEvent? {
        defer { eventName = ""; dataLines.removeAll(); pendingID = nil }
        if let id = pendingID { lastEventID = id }
        if dataLines.isEmpty && eventName.isEmpty { return nil }
        return SSEEvent(id: pendingID, event: eventName.isEmpty ? "message" : eventName, data: dataLines.joined(separator: "\n"))
    }
}

/// Sự kiện của một lượt chat hoặc một job (PROTOCOL §4, §5).
public enum StreamEvent: Sendable, Equatable {
    case start(turnID: String?, chatID: String?, model: String?)
    case queue(viTri: Int)
    case think(String)
    case delta(String)
    case card(kind: String, id: String)
    case progress(buoc: String, phanTram: Int?)
    case done(tinID: String?, giay: Double?, ketQua: JSONValue?)
    case error(loi: String, ma: String?)
    case other(name: String)

    fileprivate struct Payload: Decodable {
        var turnId: String? = nil
        var chatId: String? = nil
        var model: String? = nil
        var viTri: Int? = nil
        var t: String? = nil
        var kind: String? = nil
        var id: String? = nil
        var buoc: String? = nil
        var phanTram: Int? = nil
        var tinId: String? = nil
        var giay: Double? = nil
        var ketQua: JSONValue? = nil
        var loi: String? = nil
        var ma: String? = nil
    }

    public static func decode(_ e: SSEEvent) -> StreamEvent {
        let p = (try? OnJSON.decode(Payload.self, from: Data(e.data.utf8))) ?? Payload()
        switch e.event {
        case "start": return .start(turnID: p.turnId, chatID: p.chatId, model: p.model)
        case "queue": return .queue(viTri: p.viTri ?? 0)
        case "think": return .think(p.t ?? "")
        case "delta": return .delta(p.t ?? "")
        case "card": return .card(kind: p.kind ?? "", id: p.id ?? "")
        case "progress": return .progress(buoc: p.buoc ?? "", phanTram: p.phanTram)
        case "done": return .done(tinID: p.tinId, giay: p.giay, ketQua: p.ketQua)
        case "error": return .error(loi: p.loi ?? "Lỗi không rõ", ma: p.ma)
        default: return .other(name: e.event)
        }
    }

    public var ketThuc: Bool {
        switch self {
        case .done, .error: return true
        default: return false
        }
    }
}
