import Foundation
import OnCore

/// Truyền tải thật: một `URLSession` duy nhất, keep-alive, gzip tự giải. SSE đọc bằng `bytes(for:)`.
final class HTTPTransport: OnTransport {
    private let base: URL
    private let session: URLSession

    init(base: URL) {
        self.base = base
        let cfg = URLSessionConfiguration.default
        cfg.httpMaximumConnectionsPerHost = 4
        // Không chờ mạng vô hạn: mất mạng thì báo lỗi ngay để giao diện hiện trạng thái ngoại tuyến (SSE tự nối lại bằng vòng lặp).
        cfg.waitsForConnectivity = false
        // Với luồng SSE đây là thời gian chờ thêm dữ liệu: heartbeat 15 s, quá 35 s coi như chết rồi nối lại.
        cfg.timeoutIntervalForRequest = 35
        cfg.timeoutIntervalForResource = 24 * 3600
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.httpAdditionalHeaders = CuaMayChu.header(base)
        session = URLSession(configuration: cfg)
    }

    // MARK: Yêu cầu thường

    private func url(_ path: String) -> URL {
        (URL(string: "/api/v1" + path, relativeTo: base) ?? base).absoluteURL
    }

    private func make(_ path: String, method: String = "GET", body: Data? = nil, contentType: String? = nil,
                      timeout: TimeInterval = 15) -> URLRequest {
        var r = URLRequest(url: url(path))
        r.httpMethod = method
        r.timeoutInterval = timeout
        r.httpBody = body
        if let contentType { r.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        return r
    }

    private struct ErrorBody: Decodable { var loi: String? }

    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, resp) = try await session.data(for: request)
        guard let http = resp as? HTTPURLResponse, CuaMayChu.dung(http) else { throw TransportError.badResponse }
        guard (200..<300).contains(http.statusCode) || http.statusCode == 304 else {
            let loi = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.loi
            throw TransportError.http(status: http.statusCode, loi: loi)
        }
        return (data, http)
    }

    private func get<T: Decodable>(_ type: T.Type, _ path: String) async throws -> T {
        let (data, _) = try await send(make(path))
        return try OnJSON.decode(type, from: data)
    }

    func health() async throws -> Health { try await get(Health.self, "/health") }
    func models() async throws -> ModelsResponse { try await get(ModelsResponse.self, "/models") }
    func chats() async throws -> [ChatSummary] { try await get([ChatSummary].self, "/chats") }
    func chat(id: String) async throws -> ChatChiTiet { try await get(ChatChiTiet.self, "/chats/\(id)") }

    func de(id: String, mon: String) async throws -> De { try await get(De.self, "/de/\(id)?mon=\(mon)") }

    func luyen(ma: String, mon: String) async throws -> [Cau] {
        struct Body: Decodable { var cau: [Cau] }
        return try await get(Body.self, "/luyen/\(ma)?mon=\(mon)").cau
    }

    func deleteChat(id: String) async throws {
        _ = try await send(make("/chats/\(id)", method: "DELETE"))
    }

    func fetchBundle(mon: String, etag: String?) async throws -> BundleFetch {
        var r = make("/bundle?mon=\(mon)", timeout: 30)
        if let etag { r.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        let (data, http) = try await send(r)
        return http.statusCode == 304 ? .notModified : .data(data)
    }

    func upload(jpeg: Data) async throws -> String {
        struct Up: Decodable { var id: String }
        let (data, _) = try await send(make("/upload", method: "POST", body: jpeg, contentType: "image/jpeg", timeout: 60))
        return try JSONDecoder().decode(Up.self, from: data).id
    }

    func upload(_ body: Data, contentType: String) async throws -> String {
        struct Up: Decodable { var id: String }
        let (data, _) = try await send(make("/upload", method: "POST", body: body, contentType: contentType, timeout: 180))
        return try JSONDecoder().decode(Up.self, from: data).id
    }

    func pushAttempts(_ attempts: [Attempt]) async throws {
        struct Body: Encodable { var attempts: [Attempt] }
        let body = try OnJSON.encode(Body(attempts: attempts))
        _ = try await send(make("/tiendo", method: "POST", body: body, contentType: "application/json"))
    }

    func pullAttempts(since: Int64) async throws -> TienDoPage {
        try await get(TienDoPage.self, "/tiendo?since=\(since)")
    }

    func cancel(turnID: String) async {
        _ = try? await send(make("/stream/\(turnID)/cancel", method: "POST", timeout: 8))
    }

    func warm(chatID: String?, modelID: String?, mon: String) async {
        var body: [String: String] = ["mon": mon]
        if let modelID { body["model"] = modelID }
        let data = try? JSONSerialization.data(withJSONObject: body)
        _ = try? await send(make("/chats/\(chatID ?? "new")/warm", method: "POST", body: data,
                                 contentType: "application/json", timeout: 8))
    }

    // MARK: Stream một lượt chat

    func sendTurn(chatID: String?, _ request: TurnRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.runTurn(chatID: chatID ?? "new", request, continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func runTurn(chatID: String, _ request: TurnRequest,
                         _ out: AsyncThrowingStream<StreamEvent, Error>.Continuation) async throws {
        let body = try OnJSON.encode(request)
        var req = make("/chats/\(chatID)/turn", method: "POST", body: body, contentType: "application/json", timeout: 35)
        req.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        var parser = SSEParser()
        var turnID: String?
        var attempt = 0
        var finished = false

        while !finished {
            do {
                let (bytes, resp) = try await session.bytes(for: req)
                guard let http = resp as? HTTPURLResponse else { throw TransportError.badResponse }
                guard (200..<300).contains(http.statusCode) else {
                    throw TransportError.http(status: http.statusCode, loi: nil)
                }
                attempt = 0
                for try await byte in bytes {
                    guard let raw = parser.feed(byte: byte) else { continue }
                    let ev = StreamEvent.decode(raw)
                    if case .start(let t, _, _) = ev, let t { turnID = t }
                    out.yield(ev)
                    if ev.ketThuc { finished = true; break }
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError where error.code == .cancelled {
                throw error
            } catch {
                if turnID == nil { throw error }   // chưa biết turn thì không nối lại được
            }
            if finished { break }
            // Luồng đứt giữa chừng: nối lại bằng GET /stream/<turn> với Last-Event-ID.
            guard let turnID, attempt < 8 else { throw TransportError.dropped }
            attempt += 1
            try await Task.sleep(for: .milliseconds(min(4000, 300 * (1 << min(attempt, 4)))))
            var again = make("/stream/\(turnID)", timeout: 35)
            again.setValue("text/event-stream", forHTTPHeaderField: "Accept")
            if let last = parser.lastEventID { again.setValue(String(last), forHTTPHeaderField: "Last-Event-ID") }
            req = again
            parser = SSEParser(lastEventID: parser.lastEventID)
        }
    }

    // MARK: Job dài

    func startJob(_ request: JobRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    struct Created: Decodable { var jobId: String }
                    let body = try OnJSON.encode(request)
                    let (data, _) = try await self.send(self.make("/jobs", method: "POST", body: body,
                                                                  contentType: "application/json", timeout: 20))
                    let created = try OnJSON.decode(Created.self, from: data)
                    try await self.follow(path: "/stream/\(created.jobId)", continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Đọc một luồng SSE tới khi có `done`/`error`; rớt giữa chừng thì nối lại bằng Last-Event-ID.
    private func follow(path: String, _ out: AsyncThrowingStream<StreamEvent, Error>.Continuation) async throws {
        var parser = SSEParser()
        var attempt = 0
        var finished = false
        while !finished {
            var req = make(path, timeout: 35)
            req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
            if let last = parser.lastEventID { req.setValue(String(last), forHTTPHeaderField: "Last-Event-ID") }
            do {
                let (bytes, resp) = try await session.bytes(for: req)
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw TransportError.badResponse
                }
                attempt = 0
                for try await byte in bytes {
                    guard let raw = parser.feed(byte: byte) else { continue }
                    let ev = StreamEvent.decode(raw)
                    out.yield(ev)
                    if ev.ketThuc { finished = true; break }
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError where error.code == .cancelled {
                throw error
            } catch {
                // rớt giữa chừng: nối lại bên dưới
            }
            if finished { break }
            attempt += 1
            if attempt > 8 { throw TransportError.dropped }
            try await Task.sleep(for: .milliseconds(min(4000, 300 * (1 << min(attempt, 4)))))
        }
    }

    // MARK: Sự kiện toàn cục

    func globalEvents() -> AsyncStream<SSEEvent> {
        AsyncStream { continuation in
            let task = Task {
                var delay = 1.0
                while !Task.isCancelled {
                    var req = self.make("/events", timeout: 35)
                    req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                    do {
                        let (bytes, resp) = try await self.session.bytes(for: req)
                        if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                            delay = 1
                            var parser = SSEParser()
                            for try await byte in bytes {
                                if let ev = parser.feed(byte: byte) { continuation.yield(ev) }
                            }
                        }
                    } catch {
                        if Task.isCancelled { break }
                    }
                    try? await Task.sleep(for: .seconds(delay))
                    delay = min(delay * 2, 15)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
