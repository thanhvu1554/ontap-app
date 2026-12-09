import OnCore
import SwiftUI

/// Một câu luyện đủ vòng (xem mô tả API ở đầu QuestionView.swift).
struct PracticeQuestion: View {
    let cau: Cau
    @Binding var answer: QuestionAnswer
    @Binding var outcome: QuestionOutcome?
    var number: String?
    /// Có tiêu đề thì hiện nút "tiếp" sau khi chấm.
    var nextTitle: String?
    var onGraded: (QuestionOutcome, Double) -> Void = { _, _ in }
    var onNext: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = Date()
    @State private var shake = 0
    @State private var ripple = 0
    @State private var solutionOpen = false

    private var graded: Bool {
        if cau.loai == .TL { return outcome != nil }
        return outcome != nil
    }

    private var showSolution: Bool {
        cau.loai == .TL ? solutionOpen || outcome != nil : outcome != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            QuestionView(cau: cau, answer: $answer, reveal: graded, number: number) {
                if cau.loai == .TN { gradeTN() }
            }
            .shake(trigger: shake, reduceMotion: reduceMotion)

            if graded, let o = outcome { banner(o).transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top))) }
            if !graded { actions }
            if showSolution {
                SolutionView(cau: cau)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                if cau.loai == .TL && outcome == nil { selfGrade }
            }
            if graded, let nextTitle {
                Button {
                    onNext()
                } label: {
                    Text(nextTitle)
                        .font(TypeScale.headline)
                        .foregroundStyle(Palette.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: Size.button)
                        .background(Palette.accent, in: Capsule())
                }
                .buttonStyle(PressScaleStyle())
                .transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: graded)
        .animation(Motion.smooth, value: showSolution)
        .onAppear { appeared = Date() }
    }

    // MARK: Hành động

    @ViewBuilder
    private var actions: some View {
        switch cau.loai {
        case .TN:
            EmptyView()
        case .DS, .TLN:
            primary("Kiểm tra", enabled: answer.daTraLoi(cau)) { grade() }
        case .TL:
            if !solutionOpen {
                primary("Xem lời giải", enabled: true) { solutionOpen = true; Haptics.tap() }
            }
        }
    }

    private func primary(_ title: String, enabled: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(title)
                .font(TypeScale.headline)
                .foregroundStyle(enabled ? Palette.onAccent : Ink.tertiary)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Size.button)
                .background(enabled ? Palette.accent : Ink.wash, in: Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .disabled(!enabled)
        .animation(Motion.snappy, value: enabled)
    }

    private var selfGrade: some View {
        VStack(spacing: Space.s) {
            Text("Bài làm của bạn đúng chứ?")
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
            HStack(spacing: Space.s) {
                selfButton("Mình làm đúng", ok: true)
                selfButton("Chưa đúng", ok: false)
            }
        }
    }

    private func selfButton(_ title: String, ok: Bool) -> some View {
        Button {
            answer.tl = ok
            grade()
        } label: {
            Text(title)
                .font(TypeScale.calloutStrong)
                .foregroundStyle(ok ? Palette.dung : Palette.sai)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Size.tap)
                .background((ok ? Palette.dung : Palette.sai).opacity(0.12), in: Capsule())
                .overlay(Capsule().stroke(ok ? Palette.dung : Palette.sai, lineWidth: Stroke.thin))
        }
        .buttonStyle(PressScaleStyle())
    }

    // MARK: Chấm

    private func gradeTN() {
        guard outcome == nil, answer.tn != nil else { return }
        grade()
    }

    private func grade() {
        guard outcome == nil else { return }
        let o = QuestionGrading.cham(cau, answer)
        outcome = o
        if o.dung == true {
            Haptics.ok()
            ripple += 1
        } else {
            Haptics.fail()
            shake += 1
        }
        onGraded(o, max(1, Date().timeIntervalSince(appeared)))
    }

    private func banner(_ o: QuestionOutcome) -> some View {
        let ok = o.dung == true
        let partial = !ok && o.tiLe > 0
        let tint: Color = ok ? Palette.dung : (partial ? Palette.accent : Palette.sai)
        let title = ok ? "Chính xác!" : (partial ? "Đúng một phần" : "Chưa đúng")
        return HStack(spacing: Space.m) {
            ZStack {
                RippleView(trigger: ripple, color: Palette.dung).frame(width: 40, height: 40)
                Circle().fill(tint.opacity(0.14))
                Image(systemName: ok ? "checkmark" : (partial ? "minus" : "xmark"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(TypeScale.headline).foregroundStyle(tint)
                if let n = o.ghiChu {
                    Text(n).font(TypeScale.caption).foregroundStyle(Ink.secondary)
                } else if !ok && cau.loai == .TN, let da = cau.dapAn {
                    Text("Đáp án đúng: \(da)").font(TypeScale.caption).foregroundStyle(Ink.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
