import Foundation
import Observation
import OnCore
import PhotosUI
import SwiftUI
import UIKit

/// Nhịp theo khung hình (CADisplayLink) để nhả chữ đều.
@MainActor
final class FrameClock: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var handler: (@MainActor (Double) -> Void)?

    var running: Bool { link != nil }

    func start(_ handler: @escaping @MainActor (Double) -> Void) {
        guard link == nil else { return }
        self.handler = handler
        last = 0
        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    func stop() {
        link?.invalidate()
        link = nil
        handler = nil
    }

    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp
        let dt = last == 0 ? 1.0 / 60 : min(0.1, now - last)
        last = now
        handler?(dt)
    }
}

struct Attachment: Identifiable {
    let id = UUID()
    let thumb: UIImage
    let prepared: PreparedImage
}

private struct WebImage: Encodable { var src: String? }
private struct WebCard: Encodable { var kind: String; var id: String; var title: String }
private struct WebItem: Encodable {
    var id: String
    var role: String
    var text: String
    var images: [WebImage]?
    var cards: [WebCard]?
}

/// Một hội thoại với bot: giữ trạng thái, gửi lượt, nhả chữ mượt vào transcript (WKWebView).
@MainActor @Observable
final class ChatController {
    enum Phase { case idle, sending, streaming }

    struct Item: Identifiable, Equatable {
        var id: String
        var isBot: Bool
        var text: String
    }

    @ObservationIgnored weak var model: AppModel?
    let page = WebPage(name: "chat")
    private(set) var items: [Item] = []
    private(set) var phase: Phase = .idle
    private(set) var chatID: String?
    private(set) var lastError: String?
    var draft = ""
    var attachments: [Attachment] = []
    var pickedItems: [PhotosPickerItem] = [] {
        didSet { if !pickedItems.isEmpty { loadPicked() } }
    }

    @ObservationIgnored private var pacer = StreamPacer()
    @ObservationIgnored private let clock = FrameClock()
    @ObservationIgnored private var streamTask: Task<Void, Never>?
    @ObservationIgnored private var botID = ""
    @ObservationIgnored private var turnID: String?
    @ObservationIgnored private var streamDone = false
    @ObservationIgnored private var streamError: String?
    @ObservationIgnored private var pendingCards: [(kind: String, id: String)] = []
    @ObservationIgnored private var counter = 0

    init() {
        page.onMessage = { [weak self] body in self?.handleWeb(body) }
        page.onReload = { [weak self] in self?.restoreWeb() }
    }

    var isEmpty: Bool { items.isEmpty }
    var busy: Bool { phase != .idle }

    // MARK: Phiên

    func newChat() {
        cancelStream()
        items = []
        chatID = nil
        lastError = nil
        draft = ""
        attachments = []
        page.call("chat.clear()")
    }

    func open(_ summary: ChatSummary) async {
        guard let model else { return }
        cancelStream()
        do {
            let detail = try await model.transport.chat(id: summary.id)
            chatID = summary.id
            items = detail.tin.map { Item(id: $0.id, isBot: $0.laBot, text: $0.noiDung) }
            lastError = nil
            restoreWeb(history: detail.tin)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Máy chủ báo hội thoại có tin mới (vd việc ra đề chạy ngầm đã xong): đang mở và rảnh thì tải lại.
    func reloadIfShowing(_ id: String) async {
        guard let model, id == chatID, phase == .idle else { return }
        do {
            let detail = try await model.transport.chat(id: id)
            guard id == chatID, phase == .idle else { return }
            items = detail.tin.map { Item(id: $0.id, isBot: $0.laBot, text: $0.noiDung) }
            restoreWeb(history: detail.tin)
            if model.settings.haptics { Haptics.ok() }
        } catch {}
    }

    /// Vẽ lại transcript từ `items` (sau khi tiến trình web bị giết, hoặc mở hội thoại).
    func restoreWeb(history: [ChatTin]? = nil) {
        let list: [WebItem] = items.map { it in
            let tin = history?.first(where: { $0.id == it.id })
            let imgs = tin?.anh?.map { _ in WebImage(src: nil) }
            let cards = tin?.the?.map { c in
                WebCard(kind: c.kind, id: c.id, title: model?.titleForCard(kind: c.kind, id: c.id) ?? c.id)
            }
            return WebItem(id: it.id, role: it.isBot ? "bot" : "user", text: it.text, images: imgs,
                           cards: (cards?.isEmpty ?? true) ? nil : cards)
        }
        page.call("chat.load(\(WebPage.literal(list)))")
    }

    // MARK: Ảnh đính kèm

    private func loadPicked() {
        let picked = pickedItems
        pickedItems = []
        Task {
            for item in picked {
                guard attachments.count < 4,
                      let data = try? await item.loadTransferable(type: Data.self) else { continue }
                await add(imageData: data)
            }
        }
    }

    func add(imageData: Data) async {
        let prepared = await Task.detached(priority: .userInitiated) { ImageTools.prepare(imageData) }.value
        guard let prepared, let thumb = UIImage(data: prepared.thumbJPEG) else { return }
        attachments.append(Attachment(thumb: thumb, prepared: prepared))
    }

    /// Tệp PDF/Word/ảnh chọn từ app Tệp.
    func add(files urls: [URL]) async {
        for url in urls where attachments.count < 4 {
            let prepared = await Task.detached(priority: .userInitiated) { ImageTools.prepareFile(url) }.value
            guard let prepared, let thumb = UIImage(data: prepared.thumbJPEG) else { continue }
            attachments.append(Attachment(thumb: thumb, prepared: prepared))
        }
    }

    func removeAttachment(_ id: UUID) {
        attachments.removeAll { $0.id == id }
    }

    // MARK: Gửi một lượt

    @ObservationIgnored private var lastWarm: (key: String, at: Date)?

    /// Gọi khi chạm ô soạn / đổi model: server mở sẵn Claude để chữ đầu đến sau ~1 s thay vì ~6 s.
    func warmUp() {
        guard phase == .idle, let model else { return }
        let modelID = model.chatModelID
        let mon = model.mon.rawValue
        let key = "\(chatID ?? "new")|\(modelID ?? "")|\(mon)"
        if let w = lastWarm, w.key == key, Date().timeIntervalSince(w.at) < 60 { return }
        lastWarm = (key, Date())
        let transport = model.transport, id = chatID
        Task.detached(priority: .utility) { await transport.warm(chatID: id, modelID: modelID, mon: mon) }
    }

    func send(_ raw: String? = nil, boiCanh: BoiCanh? = nil) {
        guard phase == .idle, let model else { return }
        let text = (raw ?? draft).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !attachments.isEmpty else { return }
        let sending = attachments
        attachments = []
        if raw == nil { draft = "" }
        counter += 1
        let userID = "u_\(counter)_\(Int(Date().timeIntervalSince1970))"
        items.append(Item(id: userID, isBot: false, text: text))
        let web = WebItem(id: userID, role: "user", text: text,
                          images: sending.isEmpty ? nil : sending.map { WebImage(src: $0.prepared.thumbDataURL) }, cards: nil)
        page.call("chat.addUser(\(WebPage.literal(web)))")
        lastError = nil
        phase = .sending
        if model.settings.haptics { Haptics.tap() }

        pacer = StreamPacer()
        streamDone = false
        streamError = nil
        pendingCards = []
        turnID = nil
        botID = "b_\(userID)"
        let modelID = model.chatModelID
        let transport = model.transport
        let currentChat = chatID
        // Luôn ghi môn đang học để server lấy đúng ngữ cảnh kiến thức.
        var boiCanh = boiCanh ?? BoiCanh()
        if boiCanh.mon == nil { boiCanh.mon = model.mon.rawValue }
        let mon = boiCanh.mon
        let tep = sending.map(\.prepared)
        streamTask = Task { [weak self] in
            await self?.run(transport: transport, chatID: currentChat, text: text, images: tep,
                            modelID: modelID, boiCanh: boiCanh, mon: mon)
        }
    }

    func stop() {
        guard busy else { return }
        let id = turnID
        let transport = model?.transport
        cancelStream()
        if let id, let transport { Task { await transport.cancel(turnID: id) } }
    }

    private func cancelStream() {
        streamTask?.cancel()
        streamTask = nil
        if phase != .idle {
            finalize(stopped: true)
        }
    }

    private func run(transport: any OnTransport, chatID: String?, text: String, images: [PreparedImage],
                     modelID: String?, boiCanh: BoiCanh?, mon: String?) async {
        do {
            var ids: [String] = []
            for p in images {
                ids.append(p.kieu == "image/jpeg" ? try await transport.upload(jpeg: p.jpeg)
                                                  : try await transport.upload(p.jpeg, contentType: p.kieu))
            }
            page.call("chat.think(\"\")")
            let req = TurnRequest(text: text, model: modelID, anh: ids.isEmpty ? nil : ids, boiCanh: boiCanh, mon: mon)
            for try await ev in transport.sendTurn(chatID: chatID, req) {
                if Task.isCancelled { return }
                handle(ev)
            }
            if Task.isCancelled { return }
            if !streamDone {
                streamDone = true
                pacer.finish()
                startClock()
            }
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            streamError = error.localizedDescription
            streamDone = true
            pacer.finish()
            startClock()
        }
    }

    private func handle(_ ev: StreamEvent) {
        switch ev {
        case .start(let turn, let chat, _):
            if let turn { turnID = turn }
            if let chat, chatID == nil {
                chatID = chat
                Task { await model?.refreshChats() }
            }
        case .queue(let n):
            page.call("chat.think(\(WebPage.literal("Đang xếp hàng (\(n))…")))")
        case .think(let t):
            page.call("chat.think(\(WebPage.literal(t)))")
        case .delta(let t):
            if phase != .streaming {
                phase = .streaming
                items.append(Item(id: botID, isBot: true, text: ""))
            }
            pacer.push(t)
            startClock()
        case .card(let kind, let id):
            pendingCards.append((kind, id))
        case .progress, .other:
            break
        case .done:
            streamDone = true
            pacer.finish()
            startClock()
        case .error(let loi, _):
            streamError = loi
            streamDone = true
            pacer.finish()
            startClock()
        }
    }

    @ObservationIgnored private var choVe = false
    @ObservationIgnored private var veLuc: CFTimeInterval = 0

    private func startClock() {
        guard !clock.running else { return }
        clock.start { [weak self] dt in self?.tick(dt) }
    }

    private func tick(_ dt: Double) {
        let chunk = pacer.tick(dt: dt)
        choVe = choVe || !chunk.isEmpty
        let now = CACurrentMediaTime()
        // Mỗi lần vẽ là dựng lại cả đoạn trong WebView: 15 lần mỗi giây là đủ mượt; `finalize` vẽ bản cuối.
        if choVe, now - veLuc >= 1.0 / 15 {
            veLuc = now
            choVe = false
            page.call("chat.bot(\(WebPage.literal(botID)),\(WebPage.literal(pacer.revealed)),true)")
        }
        if streamDone && pacer.isDrained { finalize(stopped: false) }
    }

    /// Kết thúc lượt: vẽ bản cuối, thẻ bấm được, hàng nút; trả composer về trạng thái rảnh.
    private func finalize(stopped: Bool) {
        clock.stop()
        if stopped, !pacer.isDrained { _ = pacer.flushAll() }
        let hasBot = items.contains { $0.id == botID }
        let text = pacer.revealed
        if hasBot || streamError != nil {
            if !hasBot { items.append(Item(id: botID, isBot: true, text: "")) }
            page.call("chat.bot(\(WebPage.literal(botID)),\(WebPage.literal(text)),false)")
            if let i = items.firstIndex(where: { $0.id == botID }) { items[i].text = text }
            if !stopped {
                for c in pendingCards {
                    let title = model?.titleForCard(kind: c.kind, id: c.id) ?? c.id
                    let card = WebCard(kind: c.kind, id: c.id, title: title)
                    page.call("chat.addCard(\(WebPage.literal(botID)),\(WebPage.literal(card)))")
                }
            }
            var info: [String: String] = [:]
            if let e = streamError { info["error"] = e }
            if stopped { info["stopped"] = "1" }
            page.call("chat.finish(\(WebPage.literal(botID)),\(WebPage.literal(info)))")
        } else {
            page.call("chat.think(null)")
        }
        pendingCards = []
        if streamError != nil { lastError = streamError }
        phase = .idle
        streamTask = nil
        if model?.settings.haptics == true, streamError == nil, !stopped { Haptics.ok() }
        Task { await model?.refreshChats() }
    }

    // MARK: Tin từ trang web

    private func handleWeb(_ body: [String: Any]) {
        switch body["type"] as? String {
        case "card":
            // Đợi chuỗi chạm trong WKWebView xong rồi mới mở màn/sheet: trình bày sheet giữa lúc UIKit còn hoãn
            // chạm làm văng app (-[UIGestureRecognizer _delayTouchesForEvent:] insertObject nil).
            if let kind = body["kind"] as? String, let id = body["id"] as? String {
                Task { @MainActor [weak model] in
                    try? await Task.sleep(for: .milliseconds(250))
                    model?.handleCard(kind: kind, id: id)
                }
            }
        case "copy":
            if let t = body["text"] as? String { UIPasteboard.general.string = t }
            if model?.settings.haptics == true { Haptics.tap() }
        case "open_url":
            if let s = body["url"] as? String, let url = URL(string: s) { UIApplication.shared.open(url) }
        default:
            break
        }
    }
}
