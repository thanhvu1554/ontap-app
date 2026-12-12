import Foundation
import OnCore

enum TransportError: Error, LocalizedError, Sendable {
    case noHost
    case http(status: Int, loi: String?)
    case dropped
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noHost: return "Chưa đặt địa chỉ máy chủ."
        case .http(let status, let loi): return loi ?? "Máy chủ trả lỗi \(status)."
        case .dropped: return "Mất kết nối giữa chừng."
        case .badResponse: return "Phản hồi không hợp lệ."
        }
    }
}

enum BundleFetch: Sendable {
    case notModified
    case data(Data)
}

/// Mọi thứ app cần từ server (docs/PROTOCOL.md). `HTTPTransport` là thật, `MockTransport` cho CI.
protocol OnTransport: Sendable {
    func health() async throws -> Health
    func models() async throws -> ModelsResponse
    func fetchBundle(mon: String, etag: String?) async throws -> BundleFetch
    func de(id: String, mon: String) async throws -> De
    func luyen(ma: String, mon: String) async throws -> [Cau]
    func chats() async throws -> [ChatSummary]
    func chat(id: String) async throws -> ChatChiTiet
    func deleteChat(id: String) async throws
    /// Một lượt chat: stream sự kiện; tự nối lại khi rớt mạng (Last-Event-ID).
    func sendTurn(chatID: String?, _ request: TurnRequest) -> AsyncThrowingStream<StreamEvent, Error>
    func cancel(turnID: String) async
    /// Làm ấm Claude trên server trước lượt chat (không chờ kết quả, lỗi bỏ qua). chatID nil = chat mới.
    func warm(chatID: String?, modelID: String?, mon: String) async
    /// Job dài (ra_de, luyen, nap): POST /jobs rồi theo dõi SSE (start, queue, progress, done, error); tự nối lại.
    func startJob(_ request: JobRequest) -> AsyncThrowingStream<StreamEvent, Error>
    func upload(jpeg: Data) async throws -> String
    /// Ảnh, PDF hoặc Word (.docx); máy chủ nhận theo nội dung tệp.
    func upload(_ data: Data, contentType: String) async throws -> String
    func pushAttempts(_ attempts: [Attempt]) async throws
    func pullAttempts(since: Int64) async throws -> TienDoPage
    /// SSE toàn cục `/api/v1/events` (bundle đổi, job xong…); tự nối lại cho tới khi hủy.
    func globalEvents() -> AsyncStream<SSEEvent>
}
