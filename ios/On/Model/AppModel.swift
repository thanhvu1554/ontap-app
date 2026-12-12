import Foundation
import Observation
import OnCore
import SwiftUI

/// Điểm đến khi đẩy màn con từ ngăn kéo hoặc từ thẻ trong chat.
enum Route: Hashable {
    case chat
    case job(String), mucLuc
    case luyen, onLai, matran, de, nap, caidat, taoDe
    case chuong(String)
    case tomTat(String)
    case dang(String)
    case cau(String)
    case lamBai(String)
    case mayNhac
    case ngoaiNgu
    case nnBai(String, String)
    case nnLuyen(String, String?)
    case nnVe(String, String)

    /// Màn thuộc module Ngoại ngữ (đổi màu nhấn sang tím).
    var laNgoaiNgu: Bool {
        switch self {
        case .ngoaiNgu, .nnBai, .nnLuyen, .nnVe: return true
        default: return false
        }
    }
}

enum Connection { case unknown, online, offline }

/// Trạng thái dữ liệu của một môn trên máy.
enum MonTrangThai: Equatable, Sendable {
    /// Chưa hỏi máy chủ, cũng chưa có bản trên đĩa.
    case chuaTai
    case dangTai
    case coDuLieu
    /// Máy chủ chưa có môn này (404) hoặc gói chưa có chương nào: chờ upload đề/vở.
    case trong
    /// Không tải được (mất mạng, lỗi) và chưa có bản trên đĩa.
    case loi
}

/// Trạng thái toàn app: gói dữ liệu, kết nối, điều hướng, tiến độ.
@MainActor @Observable
final class AppModel {
    let options: LaunchOptions
    let settings: AppSettings
    private(set) var transport: any OnTransport
    let chat = ChatController()

    /// Môn đang học (lưu lại giữa các lần mở app). Đổi bằng `chonMon(_:)`.
    private(set) var mon: MonHoc
    /// Gói dữ liệu theo môn; `goi` là gói của môn đang chọn.
    private(set) var goiMon: [MonHoc: GoiDuLieu] = [:]
    private(set) var trangThaiMon: [MonHoc: MonTrangThai] = [:]
    var goi: GoiDuLieu? { goiMon[mon] }
    var health: Health?
    var modelOptions: ModelsResponse?
    var chats: [ChatSummary] = []
    var connection: Connection = .unknown
    var path: [Route] = [] {
        didSet {
            capNhatSac()
            AmThanh.shared.im = path.contains(.mayNhac)
        }
    }
    var drawerOpen = false
    /// Thẻ "tải đề" của bot đang mở (tấm XuatSheet).
    var xuatDe: XuatYeuCau?
    /// Tải file Word từ thẻ `[[card:tai:<de>.de|.dapan]]`: tải từ máy chủ rồi mở bảng Lưu/Chia sẻ.
    let taiWord = DePDFXuat()
    private(set) var attemptTimes: [Int64]
    /// Tiến độ theo dạng, tách theo môn (mã dạng Cx.n trùng nhau giữa các môn).
    private(set) var tienDoMon: [MonHoc: TienDo] = [:]
    /// Tiến độ của môn đang chọn.
    var tienDo: TienDo { tienDoMon[mon] ?? TienDo() }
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
            settings.kieu = options.kieu ?? KieuGiaoDien.gon.rawValue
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
        if options.mock {
            self.mon = options.mon ?? .toan
            self.tienDoMon = [.toan: TienDoStore.mau()]
        } else {
            self.mon = MonHoc(rawValue: settings.mon) ?? .toan
            var td: [MonHoc: TienDo] = [:]
            for m in MonHoc.allCases { td[m] = TienDoStore.load(mon: m) }
            self.tienDoMon = td
        }
        chat.model = self
        luyen.model = self
        capNhatSac()
    }

    // MARK: Môn

    /// Đổi môn: màu nhấn, gói dữ liệu, ma trận/mục lục, ngân hàng câu đều theo môn mới.
    func chonMon(_ m: MonHoc) {
        guard m != mon else { return }
        Haptics.select()
        withAnimation(Motion.swap) {
            mon = m
            capNhatSac()
        }
        settings.mon = m.rawValue
        if !path.isEmpty { path.removeAll() }
        // Hội thoại gắn cố định với môn lúc tạo: sang môn khác thì mở hội thoại mới.
        if !chat.busy { chat.newChat() }
        DeKit.shared.doiMon()
        Task { await refreshBundle(mon: m) }
    }

    func trangThai(_ m: MonHoc) -> MonTrangThai {
        if let g = goiMon[m] { return g.taxonomy.isEmpty || g.coDuLieu == false ? .trong : .coDuLieu }
        return trangThaiMon[m] ?? .chuaTai
    }

    func tienDoCua(_ m: MonHoc) -> TienDo { tienDoMon[m] ?? TienDo() }

    /// Màu nhấn: tím khi đang ở Ngoại ngữ, còn lại theo môn.
    private func capNhatSac() {
        let sac: SacMon = path.contains(where: \.laNgoaiNgu) ? .ngoaiNgu : SacMon(mon)
        if ThemeState.shared.sac != sac { ThemeState.shared.sac = sac }
    }

    // MARK: Khởi động

    func start() async {
        if !options.mock { AmThanh.shared.hien(true) }   // simulator CI không có loa: gọi âm thanh là treo
        if !options.mock {
            // Môn đang chọn trước để màn chính có nội dung ngay; các môn khác sau.
            let thuTu = [mon] + MonHoc.allCases.filter { $0 != mon }
            for m in thuTu where goiMon[m] == nil {
                if let raw = await store.loadRaw(mon: m.rawValue), let g = await BundleStore.decode(raw) { goiMon[m] = g }
            }
        }
        taiGiaoDien()
        Task { await refreshHealth() }
        Task { await refreshModels() }
        Task { await refreshChats() }
        Task { await refreshAttempts() }
        await refreshBundle()
        startEvents()
        Task { await refreshCacMonKhac() }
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

    /// Hỏi máy chủ xem có hình, bố cục mới không.
    private func taiGiaoDien() {
        guard !options.mock, let base = settings.baseURL else { return }
        Task { await KhoGiaoDien.shared.capNhat(base) }
    }

    func sceneChanged(_ phase: ScenePhase) {
        if !options.mock { AmThanh.shared.hien(phase == .active) }
        switch phase {
        case .active:
            // Không cần chờ có gói dữ liệu: lần đầu mở khi mất mạng thì goi nil, nhưng kênh sự kiện vẫn phải tự nối lại được.
            if eventsTask == nil { startEvents() }
            taiGiaoDien()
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
                case "bundle": await self.refreshBundle(mon: Self.monTrongSuKien(ev.data))
                case "claude": await self.refreshHealth()
                case "chat":
                    if let obj = try? JSONSerialization.jsonObject(with: Data(ev.data.utf8)) as? [String: Any],
                       let id = obj["chat_id"] as? String {
                        await self.chat.reloadIfShowing(id)
                        await self.refreshChats()
                    }
                default: break
                }
            }
        }
    }

    // MARK: Làm mới dữ liệu

    /// Tải lại gói của một môn (mặc định môn đang chọn). Giữ bản trên đĩa khi lỗi; 404 nghĩa là máy chủ chưa có môn này.
    func refreshBundle(mon m0: MonHoc? = nil) async {
        let m = m0 ?? mon
        if goiMon[m] == nil { trangThaiMon[m] = .dangTai }
        do {
            let result = try await transport.fetchBundle(mon: m.rawValue, etag: goiMon[m]?.etag)
            switch result {
            case .notModified:
                trangThaiMon[m] = .coDuLieu
            case .data(let data):
                guard let g = await BundleStore.decode(data) else {
                    // Gói rỗng của môn chưa có dữ liệu có thể thiếu trường bắt buộc (meta.ten…): coi là "chờ dữ liệu".
                    if goiMon[m] == nil { trangThaiMon[m] = Self.goiRong(data) ? .trong : .loi }
                    return
                }
                goiMon[m] = g
                trangThaiMon[m] = .coDuLieu
                if !options.mock { await store.save(data, mon: m.rawValue) }
            }
        } catch TransportError.http(let status, _) where status == 404 {
            if goiMon[m] == nil { trangThaiMon[m] = .trong }
        } catch {
            if goiMon[m] == nil { trangThaiMon[m] = .loi }
        }
    }

    /// Các môn khác (để thẻ môn ở màn chính biết môn nào đã có dữ liệu).
    func refreshCacMonKhac() async {
        for m in MonHoc.allCases where m != mon { await refreshBundle(mon: m) }
    }

    nonisolated static func goiRong(_ data: Data) -> Bool {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        if let co = obj["co_du_lieu"] as? Bool { return !co }
        return (obj["taxonomy"] as? [String: Any])?.isEmpty ?? false
    }

    /// Sự kiện `bundle` của server mang `{"etag":…, "mon":…}`; thiếu thì coi là môn đang chọn.
    nonisolated static func monTrongSuKien(_ data: String) -> MonHoc? {
        guard let obj = try? JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any],
              let s = obj["mon"] as? String else { return nil }
        return MonHoc(rawValue: s)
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
        let theoMon = Dictionary(grouping: page.attempts, by: MonHoc.cua)
        for (m, ds) in theoMon {
            var td = tienDoMon[m] ?? TienDo()
            td.gop(ds)
            tienDoMon[m] = td
            TienDoStore.save(td, mon: m)
        }
    }

    // MARK: Tiến độ

    func record(_ attempt0: Attempt) {
        var attempt = attempt0
        let m = attempt.mon.flatMap(MonHoc.init(rawValue:)) ?? attempt.deId.flatMap(MonHoc.tuIdDe) ?? mon
        attempt.mon = m.rawValue
        attemptTimes.append(attempt.ts)
        PetHoc.shared.traLoi(attempt.dung)
        if attemptTimes.count > 3000 { attemptTimes.removeFirst(attemptTimes.count - 3000) }
        persistAttemptTimes()
        var td = tienDoMon[m] ?? TienDo()
        td.them(attempt)
        tienDoMon[m] = td
        if !options.mock { TienDoStore.save(td, mon: m) }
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
                                               BoiCanh(ma: ma, cheDo: "dang", mon: mon.rawValue))))
        } else {
            out.append(Suggestion(id: "dang", symbol: "function", title: "Ôn một dạng trọng tâm", subtitle: "Chọn từ danh sách dạng",
                                  action: .open(.luyen)))
        }
        out.append(Suggestion(id: "tong", symbol: "doc.text", title: "Làm đề tổng \(mon.tenNgan)",
                              subtitle: mon == .anh ? "Theo cấu trúc đề cuối kỳ" : "12 TN · 2 Đ/S · 4 TLN · 3 TL",
                              action: .open(.taoDe)))
        out.append(Suggestion(id: "loi", symbol: "arrow.uturn.backward", title: "Giải thích lại lỗi hôm qua", subtitle: "Hỏi bot về các câu sai",
                              action: .ask("Giải thích lại các lỗi mình hay sai hôm qua giúp mình nhé.", nil)))
        return out
    }

    func perform(_ s: Suggestion) {
        switch s.action {
        case .ask(let text, let ctx): ask(text, boiCanh: ctx)
        case .open(let route): open(route)
        }
    }

    // MARK: Điều hướng

    func open(_ route: Route) {
        withAnimation(Motion.smooth) { drawerOpen = false }
        if path.last != route { path.append(route) }
    }

    /// Thẻ hành động bot gửi trong chat (`[[card:kind:id]]`).
    func handleCard(kind: String, id: String) {
        switch kind {
        case "dang": open(.dang(id))
        case "de": open(.lamBai(id))
        case "xuat": xuatDe = XuatYeuCau(id: id)
        case "tai":
            let (de, kieu) = Self.tachTai(id)
            Task { await taiWord.xuatWord(kieu, deID: de, model: self) }
        case "luyen":
            luyen.startJob(id)
            open(.dang(id))
        case "mo": if let r = Self.manTheoTen[id] { open(r) }
        default: open(.cau(id))
        }
    }

    private static let manTheoTen: [String: Route] = [
        "nap": .nap, "taoDe": .taoDe, "onLai": .onLai, "matran": .matran, "ngoaiNgu": .ngoaiNgu,
        "luyen": .luyen, "de": .de, "mucLuc": .mucLuc,
    ]
    private static let tenMan: [String: String] = [
        "nap": "Nạp vở, đề mới (ảnh, PDF, Word)", "taoDe": "Tạo đề mới", "onLai": "Ôn lại câu sai",
        "matran": "Ma trận đề", "ngoaiNgu": "Ngoại ngữ", "luyen": "Luyện dạng", "de": "Đề của tôi", "mucLuc": "Mục lục kiến thức",
    ]

    /// "toan-d02.dapan" -> ("toan-d02", .dapAn); không có đuôi thì là đề.
    static func tachTai(_ id: String) -> (String, DePDFKieu) {
        if id.hasSuffix(".dapan") { return (String(id.dropLast(6)), .dapAn) }
        if id.hasSuffix(".de") { return (String(id.dropLast(3)), .de) }
        return (id, .de)
    }

    func titleForCard(kind: String, id: String) -> String {
        switch kind {
        case "tai":
            let (de, kieu) = Self.tachTai(id)
            let ten = goi?.de.first(where: { $0.id == de })?.ten ?? de
            return (kieu == .dapAn ? "Đáp án + lời giải · " : "Đề · ") + ten
        case "dang": return goi?.tenDang(id).map { "\(id) · \($0)" } ?? id
        case "de", "xuat": return goi?.de.first(where: { $0.id == id })?.ten ?? id
        case "luyen": return goi?.tenDang(id).map { "\(id) · \($0)" } ?? id
        case "mo": return Self.tenMan[id] ?? id
        default: return goi?.cauThat.first(where: { $0.id == id }).map { String($0.tomTat.prefix(60)) } ?? "Câu \(id)"
        }
    }

    func newChat() {
        chat.newChat()
        withAnimation(Motion.smooth) { drawerOpen = false }
        path = [.chat]
    }

    func openChat(_ summary: ChatSummary) {
        withAnimation(Motion.smooth) { drawerOpen = false }
        if let m = summary.mon.flatMap(MonHoc.init(rawValue:)), m != mon {
            withAnimation(Motion.swap) { mon = m; capNhatSac() }
            settings.mon = m.rawValue
            DeKit.shared.doiMon()
            Task { await refreshBundle(mon: m) }
        }
        path = [.chat]
        Task { await chat.open(summary) }
    }

    /// Hỏi bot từ chỗ khác (màn chính, kết quả đề…): mở màn chat rồi gửi.
    func ask(_ text: String, boiCanh: BoiCanh? = nil) {
        withAnimation(Motion.smooth) { drawerOpen = false }
        if path.last != .chat { path.append(.chat) }
        chat.send(text, boiCanh: boiCanh)
    }

    func deleteChat(_ summary: ChatSummary) {
        Task {
            try? await transport.deleteChat(id: summary.id)
            if chat.chatID == summary.id { chat.newChat() }
            await refreshChats()
        }
    }
}
