import Foundation
import Observation
import OnCore
import SwiftUI

/// Điểm đến khi đẩy màn con từ ngăn kéo hoặc từ thẻ trong chat.
enum Route: Hashable {
    case job(String), mucLuc
    case luyen, matran, de, nap, caidat, taoDe
    case chuong(String)
    case tomTat(String)
    case dang(String)
    case cau(String)
    case lamBai(String)
    case ngoaiNgu
    case nnBai(String, String)
    case nnLuyen(String, String?)
}

enum Connection { case unknown, online, offline }

/// Trạng thái toàn app: gói dữ liệu, kết nối, điều hướng, tiến độ.
@MainActor @Observable
final class AppModel {
    let options: LaunchOptions
    let settings: AppSettings
    private(set) var transport: any OnTransport
    let chat = ChatController()

    var goi: GoiDuLieu?
    var health: Health?
    var modelOptions: ModelsResponse?
    var chats: [ChatSummary] = []
    var connection: Connection = .unknown
    var path: [Route] = []
    var drawerOpen = false
    private(set) var attemptTimes: [Int64]
    /// Tiến độ theo dạng (độ thành thạo, dạng yếu nhất).
    var tienDo = TienDo()
    let luyen = LuyenStore()
    /// Ngoại ngữ (Nhật, Đức, Anh): bài, audio, tiến độ ôn lặp lại.
    let nn = NgoaiNguStore()

    @ObservationIgnored private let store = BundleStore()
    @ObservationIgnored private let queue: AttemptQueue
    @ObservationIgnored private var eventsTask: Task<Void, Never>?
    @ObservationIgnored private var flushTask: Task<Void, Never>?
    @ObservationIgnored private let defaults: UserDefaults

    init(options: LaunchOptions) {
        self.options = options
        let defaults = options.mock ? (UserDefaults(suiteName: "on-mock") ?? .standard) : UserDefaults.standard
        let settings = AppSettings(defaults: defaults, persist: !options.mock)
        let transport: any OnTransport
        let times: [Int64]
        if options.mock {
            transport = MockTransport()
            settings.host = "mytv:8080"
            let now = Int64(Date().timeIntervalSince1970 * 1000)
            // Mẫu: học liên tục 5 ngày gần nhất để màn chào "chuỗi ngày" có số liệu.
            times = (0..<5).map { now - Int64($0) * 86_400_000 }
        } else {
            times = (defaults.array(forKey: "attemptTimes") as? [NSNumber])?.map { $0.int64Value } ?? []
            transport = HTTPTransport(base: settings.baseURL ?? URL(string: "http://mytv:8080")!)
        }
        self.defaults = defaults
        self.settings = settings
        self.transport = transport
        self.attemptTimes = times
        self.queue = AttemptQueue(persist: !options.mock)
        self.tienDo = options.mock ? TienDoStore.mau() : TienDoStore.load()
        chat.model = self
        luyen.model = self
    }

    // MARK: Khởi động

    func start() async {
        if !options.mock, goi == nil, let raw = await store.loadRaw(mon: "toan") {
            goi = await BundleStore.decode(raw)
        }
        Task { await refreshHealth() }
        Task { await refreshModels() }
        Task { await refreshChats() }
        Task { await refreshAttempts() }
        await refreshBundle()
        startEvents()
    }

    /// Đổi host trong Cài đặt: dựng lại transport rồi tải lại.
    func hostChanged() {
        guard !options.mock, let base = settings.baseURL else { return }
        transport = HTTPTransport(base: base)
        connection = .unknown
        eventsTask?.cancel()
        eventsTask = nil
        Task { await start() }
    }

    func sceneChanged(_ phase: ScenePhase) {
        switch phase {
        case .active:
            // Không cần chờ có gói dữ liệu: lần đầu mở khi mất mạng thì goi nil, nhưng kênh sự kiện vẫn phải tự nối lại được.
            if eventsTask == nil { startEvents() }
            // Quay lại app: làm mới, đồng thời đẩy tiến độ còn kẹt trong hàng đợi (lần trước mất mạng).
            Task { await refreshHealth(); await refreshBundle(); await flushAttempts() }
        case .background:
            eventsTask?.cancel()
            eventsTask = nil
            Task { await flushAttempts() }
        default:
            break
        }
    }

    private func startEvents() {
        guard eventsTask == nil else { return }
        let stream = transport.globalEvents()
        eventsTask = Task { [weak self] in
            for await ev in stream {
                guard let self else { return }
                switch ev.event {
                case "bundle": await self.refreshBundle()
                case "claude": await self.refreshHealth()
                default: break
                }
            }
        }
    }

    // MARK: Làm mới dữ liệu

    func refreshBundle() async {
        do {
            let result = try await transport.fetchBundle(mon: "toan", etag: goi?.etag)
            guard case .data(let data) = result, let g = await BundleStore.decode(data) else { return }
            goi = g
            if !options.mock { await store.save(data, mon: "toan") }
        } catch {
            // Giữ bản trên đĩa; trạng thái mạng do health báo.
        }
    }

    func refreshHealth() async {
        do {
            health = try await transport.health()
            connection = .online
        } catch {
            connection = .offline
        }
    }

    func refreshModels() async {
        if let m = try? await transport.models() { modelOptions = m }
    }

    func refreshChats() async {
        if let list = try? await transport.chats() { chats = list.sorted { $0.capNhat > $1.capNhat } }
    }

    private func refreshAttempts() async {
        guard !options.mock, let page = try? await transport.pullAttempts(since: 0) else { return }
        let merged = Set(attemptTimes).union(page.attempts.map(\.ts))
        attemptTimes = Array(merged.sorted().suffix(3000))
        persistAttemptTimes()
        tienDo.gop(page.attempts)
        TienDoStore.save(tienDo)
    }

    // MARK: Tiến độ

    func record(_ attempt: Attempt) {
        attemptTimes.append(attempt.ts)
        if attemptTimes.count > 3000 { attemptTimes.removeFirst(attemptTimes.count - 3000) }
        persistAttemptTimes()
        tienDo.them(attempt)
        if !options.mock { TienDoStore.save(tienDo) }
        Task {
            await queue.add(attempt)
            scheduleFlush()
        }
    }

    private func persistAttemptTimes() {
        guard !options.mock else { return }
        defaults.set(attemptTimes.map { NSNumber(value: $0) }, forKey: "attemptTimes")
    }

    private func scheduleFlush() {
        flushTask?.cancel()
        flushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if Task.isCancelled { return }
            await self?.flushAttempts()
        }
    }

    func flushAttempts() async {
        await queue.flush(using: transport)
    }

    var streak: Int { Streak.dem(ts: attemptTimes, now: Date()) }
    var tuanNay: [Bool] { Streak.tuanNay(ts: attemptTimes, now: Date()) }

    // MARK: Ngày thi và màn chào

    static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    var kyThi: Date? {
        let s = goi?.meta.kyThi ?? health?.kyThi ?? "2027-01-05"
        return Self.dayFormat.date(from: s)
    }

    var ngayConLai: Int? {
        SplashContext(now: Date(), kyThi: kyThi, streak: streak, lanTruoc: nil).ngayConLai
    }

    func chooseSplash() -> SplashKind {
        let last = SplashKind(rawValue: settings.lastSplash)
        let ctx = SplashContext(now: Date(), kyThi: kyThi, streak: streak, lanTruoc: last)
        let kind = SplashPicker.chon(ctx)
        settings.lastSplash = kind.rawValue
        return kind
    }

    /// Chương nhắc trong màn chào: "Hôm nay ôn C5 nhé".
    var chuongHomNay: String { goi?.chuongTrongTam ?? "C5" }

    // MARK: Chat: model và gợi ý

    var chatModels: [ModelOption] { modelOptions?.chat ?? [] }

    var chatModelID: String? {
        let list = chatModels
        if list.contains(where: { $0.id == settings.modelChat }) { return settings.modelChat }
        return (list.first(where: { $0.macDinh == true }) ?? list.first)?.id
    }

    var chatModelName: String {
        chatModels.first(where: { $0.id == chatModelID })?.ten ?? "Model"
    }

    func chooseChatModel(_ id: String) { settings.modelChat = id }

    struct Suggestion: Identifiable {
        enum Action { case ask(String, BoiCanh?), open(Route) }
        let id: String
        let symbol: String
        let title: String
        let subtitle: String
        let action: Action
    }

    /// Ba gợi ý trên màn trống, dựa trên gói dữ liệu và tiến độ.
    var suggestions: [Suggestion] {
        var out: [Suggestion] = []
        if let g = goi, let yeu = DangYeu.chon(goi: g, tienDo: tienDo).first {
            let ten = g.tenDang(yeu.ma) ?? yeu.ma
            let st = tienDo.thongKe(yeu.ma)
            let why = st.lan == 0 ? "chưa luyện" : "\(Int((st.tiLeDung * 100).rounded()))% đúng gần đây"
            out.append(Suggestion(id: "dang", symbol: g.laVang(yeu.ma) ? "star.fill" : "function",
                                  title: "Ôn dạng yếu nhất: \(yeu.ma)", subtitle: "\(ten) · \(why)",
                                  action: .open(.dang(yeu.ma))))
        } else if let ma = goi?.dangNhieuNhat {
            let ten = goi?.tenDang(ma) ?? ma
            out.append(Suggestion(id: "dang", symbol: "function", title: "Ôn dạng hay ra: \(ma)", subtitle: ten,
                                  action: .ask("Mình muốn ôn dạng \(ma) (\(ten)). Giải thích ngắn gọn rồi cho mình một câu luyện nhé.",
                                               BoiCanh(ma: ma, cheDo: "dang"))))
        } else {
            out.append(Suggestion(id: "dang", symbol: "function", title: "Ôn một dạng trọng tâm", subtitle: "Chọn từ danh sách dạng",
                                  action: .open(.luyen)))
        }
        out.append(Suggestion(id: "tong", symbol: "doc.text", title: "Làm đề tổng 90 phút", subtitle: "12 TN · 2 Đ/S · 4 TLN · 3 TL",
                              action: .open(.taoDe)))
        out.append(Suggestion(id: "loi", symbol: "arrow.uturn.backward", title: "Giải thích lại lỗi hôm qua", subtitle: "Hỏi bot về các câu sai",
                              action: .ask("Giải thích lại các lỗi mình hay sai hôm qua giúp mình nhé.", nil)))
        return out
    }

    func perform(_ s: Suggestion) {
        switch s.action {
        case .ask(let text, let ctx): chat.send(text, boiCanh: ctx)
        case .open(let route): open(route)
        }
    }

    // MARK: Điều hướng

    func open(_ route: Route) {
        withAnimation(Motion.smooth) { drawerOpen = false }
        if path.last != route { path.append(route) }
    }

    func handleCard(kind: String, id: String) {
        switch kind {
        case "dang": open(.dang(id))
        case "de": open(.lamBai(id))
        default: open(.cau(id))
        }
    }

    func titleForCard(kind: String, id: String) -> String {
        switch kind {
        case "dang": return goi?.tenDang(id).map { "\(id) · \($0)" } ?? id
        case "de": return goi?.de.first(where: { $0.id == id })?.ten ?? id
        default: return goi?.cauThat.first(where: { $0.id == id }).map { String($0.tomTat.prefix(60)) } ?? "Câu \(id)"
        }
    }

    func newChat() {
        chat.newChat()
        withAnimation(Motion.smooth) { drawerOpen = false }
        path.removeAll()
    }

    func openChat(_ summary: ChatSummary) {
        withAnimation(Motion.smooth) { drawerOpen = false }
        path.removeAll()
        Task { await chat.open(summary) }
    }

    func deleteChat(_ summary: ChatSummary) {
        Task {
            try? await transport.deleteChat(id: summary.id)
            if chat.chatID == summary.id { chat.newChat() }
            await refreshChats()
        }
    }
}
