import Foundation
import OnCore

/// Transport giả cho `-mock 1`: dữ liệu mẫu trong bundle (Resources/mock-bundle.json, sinh từ dữ liệu Ontap thật)
/// và luồng chữ giả có nhịp dồn cục như server thật.
final class MockTransport: OnTransport {
    private struct Extra: Decodable {
        var de: [String: De]
        var luyen: [String: [Cau]]
    }

    private struct Wrapper: Decodable {
        var mock: Extra
        enum CodingKeys: String, CodingKey { case mock = "_mock" }
    }

    private let bundleData: Data
    private let extra: Extra?

    init() {
        let url = Bundle.main.url(forResource: "mock-bundle", withExtension: "json")
        bundleData = url.flatMap { try? Data(contentsOf: $0) } ?? Data()
        extra = (try? OnJSON.decode(Wrapper.self, from: bundleData))?.mock
    }

    /// Đọc gói mẫu (dùng cho chế độ mock khi khởi động).
    func rawBundle() -> Data { bundleData }

    func health() async throws -> Health {
        Health(ok: true, ver: "1.0.0", bundleEtag: "\"mock-1\"",
               claude: .init(ok: true, busy: false, queue: 0, warm: 1),
               memMb: .init(free: 410, total: 787), kyThi: "2027-01-05")
    }

    func models() async throws -> ModelsResponse {
        ModelsResponse(
            chat: [ModelOption(id: "sonnet-medium", ten: "Sonnet · vừa", model: "sonnet", effort: "medium", macDinh: true),
                   ModelOption(id: "haiku-high", ten: "Haiku · nhanh", model: "haiku", effort: "high", macDinh: nil)],
            raDe: [ModelOption(id: "haiku-high", ten: "Haiku · high", model: nil, effort: nil, macDinh: true),
                   ModelOption(id: "sonnet-medium", ten: "Sonnet · medium", model: nil, effort: nil, macDinh: nil)],
            nap: [ModelOption(id: "sonnet-medium", ten: "Sonnet · medium", model: nil, effort: nil, macDinh: true),
                  ModelOption(id: "haiku-xhigh", ten: "Haiku · xhigh", model: nil, effort: nil, macDinh: nil)])
    }

    func fetchBundle(mon: String, etag: String?) async throws -> BundleFetch {
        // Mock chỉ có Toán: môn khác giống máy chủ chưa có dữ liệu (để chụp màn chờ upload).
        guard mon == "toan" else { throw TransportError.http(status: 404, loi: "Chưa có môn \(mon)") }
        if etag == "\"mock-1\"" { return .notModified }
        return .data(bundleData)
    }

    func de(id: String, mon: String) async throws -> De {
        guard let d = extra?.de[id] else { throw TransportError.http(status: 404, loi: "Không có đề \(id)") }
        return d
    }

    func luyen(ma: String, mon: String) async throws -> [Cau] { mon == "toan" ? (extra?.luyen[ma] ?? []) : [] }

    // MARK: Hội thoại mẫu

    static let answer = #"""
    Chào bạn! Mình giải thích **dạng C5.3** nhé: xác định dấu của $a$, $b$, $c$ từ đồ thị parabol $y=ax^2+bx+c$.

    Đồ thị cho ba manh mối:

    1. **Bề lõm** quyết định dấu của $a$: lõm lên thì $a>0$, lõm xuống thì $a<0$.
    2. **Giao với trục $Oy$** tại $(0;c)$, nên dấu của $c$ là dấu của tung độ giao điểm.
    3. **Trục đối xứng** $x=-\dfrac{b}{2a}$: biết trục nằm bên nào của $Oy$ và dấu của $a$ thì suy ra dấu của $b$.

    Ví dụ: bề lõm xuống, cắt $Oy$ ở phía trên, trục đối xứng bên phải $Oy$. Khi đó

    $$a<0,\quad c>0,\quad -\frac{b}{2a}>0 \;\Rightarrow\; b>0.$$

    Bẫy hay gặp: quên đổi chiều bất đẳng thức khi nhân hai vế với $a<0$. Mình gợi ý hai thẻ bên dưới để luyện tiếp nhé.
    """#

    private func sampleChats() -> [(ChatSummary, [ChatTin])] {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let minute: Int64 = 60_000
        return [
            (ChatSummary(id: "c_mock1", tieuDe: "Dạng C5.3 là gì?", capNhat: now - 5 * minute, model: "sonnet-medium",
                         boiCanh: BoiCanh(ma: "C5.3")),
             [ChatTin(id: "m1", vai: "user", noiDung: "Giải thích dạng C5.3 giúp mình", ts: now - 6 * minute),
              ChatTin(id: "m2", vai: "bot", noiDung: Self.answer, ts: now - 5 * minute)]),
            (ChatSummary(id: "c_mock2", tieuDe: "Làm đề tổng 90 phút", capNhat: now - 3 * 60 * minute),
             [ChatTin(id: "m1", vai: "user", noiDung: "Tạo cho mình đề tổng 90 phút", ts: now - 190 * minute),
              ChatTin(id: "m2", vai: "bot", noiDung: "Mình đã lập khung 12 TN · 2 Đ/S · 4 TLN · 3 TL.", ts: now - 180 * minute)]),
            (ChatSummary(id: "c_mock3", tieuDe: "Lỗi hôm qua: tích vô hướng", capNhat: now - 26 * 60 * minute),
             [ChatTin(id: "m1", vai: "user", noiDung: "Sao câu tích vô hướng mình sai?", ts: now - 27 * 60 * minute),
              ChatTin(id: "m2", vai: "bot", noiDung: "Bạn quên đổi dấu khi hai vectơ ngược hướng.", ts: now - 26 * 60 * minute)]),
            (ChatSummary(id: "c_mock4", tieuDe: "Hàm số bậc hai: đỉnh và trục", capNhat: now - 3 * 24 * 60 * minute),
             [ChatTin(id: "m1", vai: "user", noiDung: "Tìm đỉnh của parabol", ts: now - 3 * 24 * 60 * minute)]),
        ]
    }

    func chats() async throws -> [ChatSummary] { sampleChats().map(\.0) }

    func chat(id: String) async throws -> ChatChiTiet {
        guard let c = sampleChats().first(where: { $0.0.id == id }) else {
            throw TransportError.http(status: 404, loi: "Không có hội thoại \(id)")
        }
        return ChatChiTiet(id: id, tin: c.1)
    }

    func deleteChat(id: String) async throws {}

    // MARK: Một lượt chat giả

    func sendTurn(chatID: String?, _ request: TurnRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let text = Self.answer
                continuation.yield(.start(turnID: "t_mock", chatID: chatID ?? "c_mock_new", model: request.model))
                try? await Task.sleep(for: .milliseconds(250))
                continuation.yield(.think("Đang đọc kiến thức C5…"))
                try? await Task.sleep(for: .milliseconds(900))
                var i = text.startIndex
                while i < text.endIndex, !Task.isCancelled {
                    let n = Int.random(in: 3...14)
                    let j = text.index(i, offsetBy: n, limitedBy: text.endIndex) ?? text.endIndex
                    continuation.yield(.delta(String(text[i..<j])))
                    i = j
                    try? await Task.sleep(for: .milliseconds(Int.random(in: 60...120)))
                }
                continuation.yield(.card(kind: "dang", id: "C5.3"))
                continuation.yield(.card(kind: "cau", id: "L-C5.3-1"))
                continuation.yield(.done(tinID: "m_mock", giay: 4.2, ketQua: nil))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func startJob(_ request: JobRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                continuation.yield(.start(turnID: "j_mock", chatID: nil, model: request.model))
                let steps: [(String, Int)] = [("Đang đọc kiến thức của dạng", 12), ("Đang soạn câu hỏi", 38),
                                              ("Đang kiểm đáp số bằng Python", 66), ("Đang ghi vào ngân hàng câu", 90)]
                for (buoc, pct) in steps {
                    if Task.isCancelled { break }
                    continuation.yield(.progress(buoc: buoc, phanTram: pct))
                    try? await Task.sleep(for: .milliseconds(Self.jobStepMs))
                }
                let ketQua = JSONValue.object(["ma": .string(request.ma ?? ""), "them": .number(Double(request.soCau ?? 0))])
                continuation.yield(.done(tinID: nil, giay: 3.1, ketQua: ketQua))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Nhịp giả của job mock (chụp ảnh có thể kéo dài bằng `-mockJobMs`).
    static let jobStepMs: Int = {
        let v = UserDefaults.standard.integer(forKey: "mockJobMs")
        return v > 0 ? v : 900
    }()

    func cancel(turnID: String) async {}
    func warm(chatID: String?, modelID: String?, mon: String) async {}
    func upload(jpeg: Data) async throws -> String { "u_mock.jpg" }
    func upload(_ data: Data, contentType: String) async throws -> String { "u_mock.jpg" }
    func pushAttempts(_ attempts: [Attempt]) async throws {}
    func pullAttempts(since: Int64) async throws -> TienDoPage { TienDoPage(attempts: [], now: since) }
    func globalEvents() -> AsyncStream<SSEEvent> { AsyncStream { _ in } }
}
