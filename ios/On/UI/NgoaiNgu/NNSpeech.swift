import AVFoundation
import Foundation
import Speech

/// Nhận diện giọng nói gốc của iOS (Speech framework) cho phần "Đọc to".
/// Callback âm thanh/nhận diện chạy trên luồng riêng: dựng chúng trong hàm `nonisolated` để không kế thừa MainActor.
@MainActor @Observable
final class NNSpeech {
    enum State: Equatable { case idle, listening, denied, unavailable }

    var state: State = .idle
    /// Các cách máy nghe được (tốt nhất trước).
    var heard: [String] = []

    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var timeout: Task<Void, Never>?
    @ObservationIgnored private var stopTask: Task<Void, Never>?
    @ObservationIgnored private var starting = false
    @ObservationIgnored private var onFinal: (([String]) -> Void)?

    /// Nói dài: máy hay xoá chữ cũ sau mỗi lần ngắt hơi, nên cất phần đã nghe vào đây.
    @ObservationIgnored private var truoc = ""
    @ObservationIgnored private var vua = ""
    @ObservationIgnored private var dai = false

    func toggle(locale: String, giay: Double = 6, onFinal: @escaping ([String]) -> Void) {
        if state == .listening { stop(); return }
        Task { await start(locale: locale, giay: giay, onFinal: onFinal) }
    }

    private func start(locale: String, giay: Double, onFinal: @escaping ([String]) -> Void) async {
        // Bấm liên tiếp trong lúc đang xin quyền: chỉ chạy một lần, tránh dựng hai engine.
        guard !starting else { return }
        starting = true
        defer { starting = false }
        guard await Self.authorize() else { state = .denied; return }
        guard let rec = SFSpeechRecognizer(locale: Locale(identifier: locale)), rec.isAvailable else {
            state = .unavailable; return
        }
        heard = []
        truoc = ""; vua = ""; dai = giay > 10
        self.onFinal = onFinal
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothA2DP])
            try s.setActive(true, options: .notifyOthersOnDeactivation)
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            req.taskHint = .dictation
            req.addsPunctuation = giay > 10
            let eng = AVAudioEngine()
            // Không có micro hoặc phiên âm thanh bị chiếm: định dạng đầu vào rỗng làm installTap ném NSException (crash).
            guard Self.installTap(eng.inputNode, req) else {
                cleanup()
                state = .unavailable
                return
            }
            eng.prepare()
            try eng.start()
            engine = eng
            request = req
            task = Self.recognize(rec, req) { [weak self] texts, isFinal, failed in
                Task { @MainActor in self?.update(texts, isFinal: isFinal, failed: failed) }
            }
            state = .listening
            Haptics.tap()
            timeout?.cancel()
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(giay))
                guard !Task.isCancelled else { return }
                self?.stop()
            }
        } catch {
            cleanup()
            state = .unavailable
        }
    }

    private func update(_ texts: [String], isFinal: Bool, failed: Bool) {
        guard state == .listening else { return }
        if dai {
            if let moi = texts.first, !moi.isEmpty {
                let a = vua.split(separator: " ").count, b = moi.split(separator: " ").count
                if a >= 3, b * 2 < a { truoc += (truoc.isEmpty ? "" : " ") + vua }
                vua = moi
                heard = [truoc.isEmpty ? moi : truoc + " " + moi]
            }
        } else if !texts.isEmpty {
            heard = texts
        }
        if isFinal || failed { finish() }
    }

    /// Dừng nghe: gửi kết quả cuối (nếu có) rồi dọn.
    func stop() {
        guard state == .listening else { return }
        request?.endAudio()
        // chờ kết quả cuối một nhịp ngắn
        stopTask?.cancel()
        stopTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    /// Rời màn: dừng nghe ngay, bỏ kết quả (không gọi callback).
    func cancel() {
        guard state == .listening else { return }
        onFinal = nil
        cleanup()
        state = .idle
    }

    private func finish() {
        guard state == .listening else { return }
        let cb = onFinal
        onFinal = nil
        cleanup()
        state = .idle
        cb?(heard)
    }

    private func cleanup() {
        timeout?.cancel()
        stopTask?.cancel()
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        task?.cancel()
        engine = nil; task = nil; request = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        AmThanh.shared.traPhien()
    }

    // MARK: Phần chạy ngoài MainActor

    private struct Box<T>: @unchecked Sendable { let v: T }

    nonisolated private static func installTap(_ node: AVAudioInputNode, _ req: SFSpeechAudioBufferRecognitionRequest) -> Bool {
        let box = Box(v: req)
        let fmt = node.outputFormat(forBus: 0)
        guard fmt.sampleRate > 0, fmt.channelCount > 0 else { return false }
        node.installTap(onBus: 0, bufferSize: 1024, format: fmt) { buf, _ in
            box.v.append(buf)
        }
        return true
    }

    nonisolated private static func recognize(_ rec: SFSpeechRecognizer, _ req: SFSpeechAudioBufferRecognitionRequest,
                                              _ cb: @escaping @Sendable ([String], Bool, Bool) -> Void) -> SFSpeechRecognitionTask {
        rec.recognitionTask(with: req) { result, error in
            let texts = result?.transcriptions.map(\.formattedString) ?? []
            cb(texts, result?.isFinal ?? false, error != nil)
        }
    }

    nonisolated private static func authorize() async -> Bool {
        let speech: Bool = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}

/// So khớp lời nói với từ đích: bỏ dấu câu, khoảng trắng; katakana → hiragana; không phân biệt hoa thường.
enum NNMatch {
    static func chuan(_ s: String) -> String {
        var out = ""
        for u in s.lowercased().precomposedStringWithCompatibilityMapping.unicodeScalars {
            if CharacterSet.punctuationCharacters.contains(u) || CharacterSet.whitespaces.contains(u) || CharacterSet.symbols.contains(u) { continue }
            if (0x30A1...0x30F6).contains(u.value), let h = Unicode.Scalar(u.value - 0x60) {
                out.unicodeScalars.append(h)
            } else {
                out.unicodeScalars.append(u)
            }
        }
        return out
    }

    /// Chấm chép chính tả: khớp chữ gốc hoặc cách đọc; tiếng Đức chấp nhận ae/oe/ue/ss thay ä/ö/ü/ß.
    static func khopViet(_ typed: String, _ u: NNUnit) -> Bool {
        func gap(_ s: String) -> String {
            chuan(s).replacingOccurrences(of: "ä", with: "ae").replacingOccurrences(of: "ö", with: "oe")
                .replacingOccurrences(of: "ü", with: "ue").replacingOccurrences(of: "ß", with: "ss")
        }
        let t = gap(typed)
        guard !t.isEmpty else { return false }
        return [u.chu, u.doc].compactMap { $0 }.contains { gap($0) == t }
    }

    static func khop(_ heard: [String], _ target: String) -> Bool {
        let t = chuan(target)
        guard !t.isEmpty else { return false }
        return heard.contains { h in
            let c = chuan(h)
            return c == t || c.contains(t) || (t.count > 3 && t.contains(c) && c.count >= t.count - 1)
        }
    }
}
