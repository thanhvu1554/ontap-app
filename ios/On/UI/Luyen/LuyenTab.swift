import OnCore
import SwiftUI

/// Tab Luyện: bậc thang NB→VDC (từ kiến thức) rồi câu trong ngân hàng; chấm tức thì; ghi tiến độ; sinh thêm câu.
struct LuyenTab: View {
    @Bindable var model: AppModel
    let ma: String
    @Bindable var session: PracticeSession

    private var store: LuyenStore { model.luyen }

    var body: some View {
        let items = store.questions(ma)
        VStack(alignment: .leading, spacing: Space.l) {
            if items.isEmpty {
                LuyenCard {
                    Text("Chưa có câu luyện cho dạng này. Bấm \"Sinh thêm câu\" để bot soạn.")
                        .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                }
            } else if session.finished || session.index >= items.count {
                summary(items)
            } else {
                progressDots(items)
                let cau = items[session.index]
                PracticeHost(
                    cau: cau,
                    session: session,
                    number: "Câu \(session.index + 1)/\(items.count)",
                    nextTitle: session.index + 1 < items.count ? "Câu tiếp" : "Xem kết quả",
                    onGraded: { o, giay in record(cau, o, giay) },
                    onNext: { next(items) }
                )
                .id("\(cau.id)#\(session.epoch)")
                .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .trailing)), removal: .opacity))
            }
            generator
        }
        .overlay(alignment: .top) {
            ConfettiView(trigger: session.confetti).frame(height: 420)
        }
        .animation(Motion.smooth, value: session.index)
        .animation(Motion.smooth, value: session.finished)
        .task { await applyPreset() }
    }

    // MARK: Chấm và chuyển câu

    private func record(_ cau: Cau, _ o: QuestionOutcome, _ giay: Double) {
        guard o.dung != nil || cau.loai != .TL else { return }
        model.record(Attempt(ts: Int64(Date().timeIntervalSince1970 * 1000), deId: nil, ma: ma, cauId: cau.id,
                             loai: cau.loai, dung: o.dung, diem: nil, giay: giay, cheDo: "dang"))
    }

    private func next(_ items: [Cau]) {
        if session.index + 1 < items.count {
            session.index += 1
        } else {
            session.finished = true
            session.confetti += 1
            Haptics.ok()
        }
    }

    // MARK: Chấm điểm các chấm tiến độ

    private func progressDots(_ items: [Cau]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, c in
                let o = session.outcomes[c.id]
                Capsule()
                    .fill(o?.dung == true ? Palette.dung : (o != nil ? Palette.sai : (i == session.index ? Palette.accent : Ink.faint)))
                    .frame(height: 4)
                    .frame(maxWidth: .infinity)
            }
        }
        .animation(Motion.snappy, value: session.outcomes)
        .accessibilityHidden(true)
    }

    // MARK: Tổng kết

    private func summary(_ items: [Cau]) -> some View {
        let dung = session.soDung(items)
        return LuyenCard {
            VStack(spacing: Space.m) {
                ZStack {
                    Circle().fill(Palette.dung.opacity(0.14))
                    Image(systemName: "checkmark").font(.system(size: 24, weight: .bold)).foregroundStyle(Palette.dung)
                }
                .frame(width: 64, height: 64)
                Text("Xong bộ câu!").font(TypeScale.title)
                Text("Đúng \(dung)/\(items.count) câu")
                    .font(.system(size: 17, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.secondary)
                    .contentTransition(.numericText())
                HStack(spacing: Space.s) {
                    Button {
                        Haptics.tap()
                        session.reset()
                    } label: {
                        Text("Làm lại").font(TypeScale.calloutStrong).foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(Ink.wash, in: Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                    Button {
                        model.askBot(ma: ma, text: "Mình vừa luyện dạng \(ma), đúng \(dung)/\(items.count) câu. Chỉ giúp mình chỗ còn yếu nhé.")
                    } label: {
                        Text("Hỏi bot").font(TypeScale.calloutStrong).foregroundStyle(Palette.accent)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(Palette.accent.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Sinh thêm câu

    @ViewBuilder
    private var generator: some View {
        let job = store.jobs[ma]
        VStack(alignment: .leading, spacing: Space.s) {
            if let job, job.running {
                HStack {
                    Text(job.buoc).font(TypeScale.callout).foregroundStyle(Ink.secondary).lineLimit(1)
                    Spacer(minLength: Space.s)
                    Text("\(Int(job.phanTram * 100))%")
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(Ink.secondary)
                        .contentTransition(.numericText())
                }
                InkProgressBar(progress: job.phanTram)
            } else {
                if let job, let loi = job.loi {
                    Label(loi, systemImage: "exclamationmark.triangle").font(TypeScale.caption).foregroundStyle(Palette.sai)
                } else if let job, let them = job.them {
                    Label("Đã thêm \(them) câu mới vào ngân hàng.", systemImage: "checkmark.circle")
                        .font(TypeScale.caption).foregroundStyle(Palette.dung)
                }
                Button {
                    store.startJob(ma)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                        Text("Sinh thêm câu").font(TypeScale.calloutStrong)
                    }
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .overlay(Capsule().stroke(Palette.accent.opacity(0.5), lineWidth: Stroke.thin))
                    .contentShape(Capsule())
                }
                .buttonStyle(PressScaleStyle())
                if store.bankCount(ma) > 0 {
                    Text("Ngân hàng hiện có \(store.bankCount(ma)) câu cho dạng này.")
                        .font(TypeScale.caption).foregroundStyle(Ink.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .animation(Motion.smooth, value: job?.running)
    }

    // MARK: Mock (CI chụp ảnh)

    private func applyPreset() async {
        guard model.options.mock, let preset = store.mockPreset else { return }
        store.mockPreset = nil
        for _ in 0..<40 where model.goi == nil { try? await Task.sleep(for: .milliseconds(100)) }
        await store.loadBank(ma)
        let items = store.questions(ma)
        switch preset {
        case "tn":
            guard items.count > 4 else { return }
            session.index = 4
            var a = QuestionAnswer(); a.tn = "B"
            session.answers[items[4].id] = a
            session.outcomes[items[4].id] = QuestionGrading.cham(items[4], a)
        case "tln":
            guard items.count > 5 else { return }
            session.index = 5
            var a = QuestionAnswer(); a.tln = "-1,5"
            session.answers[items[5].id] = a
        case "ds":
            guard items.count > 6 else { return }
            session.index = 6
            var a = QuestionAnswer(); a.ds = [true, true, false, nil]
            session.answers[items[6].id] = a
        case "tl":
            session.index = min(2, max(0, items.count - 1))
        case "xong":
            for c in items where c.loai == .TL { session.outcomes[c.id] = QuestionOutcome(dung: true, tiLe: 1, ghiChu: nil) }
            for (i, c) in items.enumerated() where c.loai != .TL {
                session.outcomes[c.id] = QuestionOutcome(dung: i % 3 != 1, tiLe: 1, ghiChu: nil)
            }
            session.finished = true
            session.confetti += 1
        case "job":
            store.startJob(ma)
        default: break
        }
        session.epoch += 1
    }
}

/// Giữ trạng thái làm của một câu trong `PracticeSession` (sống qua đổi tab) và nối vào `PracticeQuestion`.
struct PracticeHost: View {
    let cau: Cau
    let session: PracticeSession
    var number: String?
    var nextTitle: String?
    var onGraded: (QuestionOutcome, Double) -> Void
    var onNext: () -> Void
    @State private var answer: QuestionAnswer
    @State private var outcome: QuestionOutcome?

    init(cau: Cau, session: PracticeSession, number: String?, nextTitle: String?,
         onGraded: @escaping (QuestionOutcome, Double) -> Void, onNext: @escaping () -> Void) {
        self.cau = cau
        self.session = session
        self.number = number
        self.nextTitle = nextTitle
        self.onGraded = onGraded
        self.onNext = onNext
        _answer = State(initialValue: session.answers[cau.id] ?? QuestionAnswer())
        _outcome = State(initialValue: session.outcomes[cau.id])
    }

    var body: some View {
        PracticeQuestion(cau: cau, answer: $answer, outcome: $outcome, number: number, nextTitle: nextTitle,
                         onGraded: onGraded, onNext: onNext)
            .onChange(of: answer) { session.answers[cau.id] = answer }
            .onChange(of: outcome) { session.outcomes[cau.id] = outcome }
    }
}
