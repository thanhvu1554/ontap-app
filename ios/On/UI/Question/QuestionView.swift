import OnCore
import SwiftUI

// MARK: - API công khai (ổn định; màn Luyện và màn Làm đề cùng dùng)
//
//  QuestionAnswer     câu trả lời của học sinh cho MỘT câu (cả bốn loại trong một kiểu).
//                       .tn   "A"…"D" hoặc nil · .ds  [Bool?] x4 (true = Đúng) · .tln  chuỗi đã gõ · .tl  TL tự chấm (nil = chưa)
//                       .daTraLoi(cau) → đã đủ để nộp (TN chọn rồi, Đ/S đủ ý, TLN không rỗng, TL luôn true)
//                       .traLoi(cho:)  → Grader.TraLoi? để chấm (TL: nil)
//  QuestionOutcome    kết quả chấm: .dung (Bool?, nil = TL chưa tự chấm), .tiLe 0…1 (Đ/S có điểm từng phần), .ghiChu
//                       QuestionGrading.cham(cau, answer) → QuestionOutcome
//
//  QuestionView(cau:, answer: $a, reveal:, locked:, number:, showHeader:, onEdit:)
//                     Vẽ đề + vùng trả lời bản địa (TN chọn A–D; Đ/S bật 4 ý; TLN bàn phím số có dấu phẩy, dấu trừ, "/";
//                     TL chỉ có đề). KHÔNG chấm, KHÔNG hiện lời giải. `reveal: true` tô đúng/sai, hiện đáp án đúng và
//                     giải thích từng ý Đ/S; reveal tự khóa. `locked: true` khóa nhưng không tô (đang làm đề, hết giờ…).
//                     Gọi `onEdit` mỗi lần đáp án đổi. Dùng cho màn Làm đề: giữ `[String: QuestionAnswer]` theo `cau.id`,
//                     nộp xong thì truyền reveal: true. Đề đọc từ `cau.de`, hình mô tả từ `cau.hinh`.
//
//  SolutionView(cau)  Khung "Lời giải" (markdown + LaTeX, mỗi dòng một đoạn), hiện khi đã chấm.
//
//  PracticeQuestion(cau:, answer: $a, outcome: $o, number:, nextTitle:, onGraded:, onNext:)
//                     Một câu luyện đủ vòng: làm → chấm tức thì (TN chạm là chấm; Đ/S, TLN bấm "Kiểm tra"; TL bấm
//                     "Xem lời giải" rồi tự chấm) → banner đúng/sai (vòng lan xanh, rung ngang khi sai, haptic) → lời giải
//                     → nút "Câu tiếp". `onGraded(outcome, giây)` gọi đúng một lần mỗi câu.
//
//  MathView(text, style:)  đoạn markdown + LaTeX tự đo chiều cao (MathView.swift).
//  RippleView / ConfettiView / .shake(trigger:reduceMotion:)  hiệu ứng (QuestionEffects.swift).
//  QuestionChip(text:, tone:)  chip nhỏ (mức NB/TH/VD/VDC, loại câu).

struct QuestionAnswer: Equatable, Sendable {
    var tn: String?
    var ds: [Bool?] = [nil, nil, nil, nil]
    var tln = ""
    var tl: Bool?

    init() {}

    func daTraLoi(_ cau: Cau) -> Bool {
        switch cau.loai {
        case .TN: return tn != nil
        case .DS: return ds.prefix(cau.y?.count ?? 4).allSatisfy { $0 != nil }
        case .TLN: return !tln.trimmingCharacters(in: .whitespaces).isEmpty
        case .TL: return true
        }
    }

    func traLoi(cho cau: Cau) -> Grader.TraLoi? {
        switch cau.loai {
        case .TN: return tn.map { Grader.TraLoi.tn($0) }
        case .DS: return .ds(ds)
        case .TLN: return .tln(tln)
        case .TL: return nil
        }
    }
}

struct QuestionOutcome: Equatable, Sendable {
    var dung: Bool?
    var tiLe: Double
    var ghiChu: String?
}

enum QuestionGrading {
    static func cham(_ cau: Cau, _ answer: QuestionAnswer) -> QuestionOutcome {
        if cau.loai == .TL {
            return QuestionOutcome(dung: answer.tl, tiLe: answer.tl == true ? 1 : 0, ghiChu: nil)
        }
        guard let t = answer.traLoi(cho: cau) else { return QuestionOutcome(dung: false, tiLe: 0, ghiChu: nil) }
        let r = Grader.cham(cau, t)
        var note: String?
        if cau.loai == .DS, let chiTiet = r.chiTietDS {
            note = "Đúng \(chiTiet.filter { $0 == true }.count)/\(chiTiet.count) ý"
        }
        return QuestionOutcome(dung: r.dung ?? false, tiLe: r.tiLe, ghiChu: note)
    }
}

// MARK: - Chip

struct QuestionChip: View {
    enum Tone { case neutral, muc(String), accent }
    let text: String
    var tone: Tone = .neutral

    var body: some View {
        Text(text)
            .font(TypeScale.micro)
            .tracking(0.3)
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(bg, in: Capsule())
    }

    private var fg: Color {
        switch tone {
        case .neutral: return Ink.secondary
        case .muc(let m): return Muc.bac(m) >= 2 ? Palette.onAccent : Palette.accent
        case .accent: return Palette.accent
        }
    }

    private var bg: Color {
        switch tone {
        case .neutral: return Ink.wash
        case .muc(let m): return Palette.mucDo(m).opacity(Muc.bac(m) >= 2 ? 1 : 0.45)
        case .accent: return Palette.accent.opacity(0.14)
        }
    }
}

// MARK: - QuestionView

struct QuestionView: View {
    let cau: Cau
    @Binding var answer: QuestionAnswer
    var reveal = false
    var locked = false
    var number: String?
    var showHeader = true
    var onEdit: (() -> Void)?

    private var frozen: Bool { reveal || locked }
    private var result: Grader.KetQua? {
        guard reveal, let t = answer.traLoi(cho: cau) else { return nil }
        return Grader.cham(cau, t)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if showHeader { header }
            MathView(cau.de, style: .body)
            if let hinh = cau.hinh, !hinh.isEmpty { hinhNote(hinh) }
            switch cau.loai {
            case .TN: tnArea
            case .DS: dsArea
            case .TLN: tlnArea
            case .TL: tlArea
            }
        }
    }

    // MARK: Đầu câu

    private var header: some View {
        HStack(spacing: Space.s) {
            if let number {
                Text(number).font(TypeScale.calloutStrong).foregroundStyle(Palette.ink)
            }
            QuestionChip(text: cau.loai.rawValue)
            QuestionChip(text: cau.muc, tone: .muc(cau.muc))
            Spacer(minLength: 0)
        }
    }

    private func hinhNote(_ hinh: String) -> some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "photo").font(.system(size: 14)).foregroundStyle(Ink.tertiary).padding(.top, 2)
            Text(hinh).font(TypeScale.caption).foregroundStyle(Ink.secondary)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.wash, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
    }

    // MARK: TN

    private static let letters = ["A", "B", "C", "D"]

    private var tnArea: some View {
        VStack(spacing: Space.s) {
            ForEach(Array((cau.pa ?? []).prefix(4).enumerated()), id: \.offset) { i, pa in
                tnRow(letter: Self.letters[i], text: pa)
            }
        }
    }

    private func tnRow(letter: String, text: String) -> some View {
        let chosen = answer.tn == letter
        let right = reveal && Grader.chamTN(chon: letter, dapAn: cau.dapAn ?? "")
        let wrong = reveal && chosen && !right
        let tint: Color = right ? Palette.dung : (wrong ? Palette.sai : (chosen ? Palette.accent : Palette.rule))
        return Button {
            guard !frozen, answer.tn != letter else { return }
            Haptics.select()
            answer.tn = letter
            onEdit?()
        } label: {
            HStack(alignment: .top, spacing: Space.m) {
                badge(letter, chosen: chosen, right: right, wrong: wrong)
                MathView(text, style: .body)
                    .padding(.top, 3)
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m - 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(rowFill(chosen: chosen, right: right, wrong: wrong), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(tint, lineWidth: (chosen || right) ? Stroke.thin : Stroke.hairline))
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .animation(Motion.snappy, value: chosen)
        .accessibilityLabel("Phương án \(letter)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func rowFill(chosen: Bool, right: Bool, wrong: Bool) -> Color {
        if right { return Palette.dung.opacity(0.10) }
        if wrong { return Palette.sai.opacity(0.09) }
        if chosen { return Palette.accent.opacity(0.08) }
        return Palette.card
    }

    private func badge(_ letter: String, chosen: Bool, right: Bool, wrong: Bool) -> some View {
        ZStack {
            Circle().fill(right ? Palette.dung : (wrong ? Palette.sai : (chosen ? Palette.accent : Ink.wash)))
            if right {
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
            } else if wrong {
                Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
            } else {
                Text(letter)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(chosen ? Palette.onAccent : Ink.secondary)
            }
        }
        .frame(width: 28, height: 28)
    }

    // MARK: Đ/S

    private var dsArea: some View {
        VStack(spacing: Space.m) {
            ForEach(Array((cau.y ?? []).prefix(4).enumerated()), id: \.offset) { i, y in
                dsRow(index: i, y: y)
            }
        }
    }

    private func dsRow(index i: Int, y: YDS) -> some View {
        let chon: Bool? = i < answer.ds.count ? answer.ds[i] : nil
        let dungY: Bool? = reveal ? (chon.map { $0 == y.d }) : nil
        return VStack(alignment: .leading, spacing: Space.s + 2) {
            MathView(y.t, style: .body)
            HStack(spacing: Space.s) {
                dsButton("Đúng", value: true, index: i, chon: chon, y: y)
                dsButton("Sai", value: false, index: i, chon: chon, y: y)
            }
            if reveal {
                HStack(alignment: .top, spacing: Space.s) {
                    Image(systemName: dungY == true ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(dungY == true ? Palette.dung : Palette.sai)
                        .padding(.top, 3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Đáp án: \(y.d ? "Đúng" : "Sai")")
                            .font(TypeScale.caption.weight(.semibold))
                            .foregroundStyle(Ink.secondary)
                        if let gt = y.gt, !gt.isEmpty { MathView(gt, style: .muted) }
                    }
                }
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            .stroke(dungY == nil ? Palette.rule : (dungY == true ? Palette.dung.opacity(0.5) : Palette.sai.opacity(0.5)), lineWidth: Stroke.hairline))
    }

    private func dsButton(_ title: String, value: Bool, index i: Int, chon: Bool?, y: YDS) -> some View {
        let picked = chon == value
        let isRightOption = reveal && y.d == value
        let isWrongPick = reveal && picked && y.d != value
        let tint: Color = isRightOption ? Palette.dung : (isWrongPick ? Palette.sai : (picked ? Palette.accent : Ink.secondary))
        let fill: Color = isRightOption && picked ? Palette.dung.opacity(0.14)
            : (isWrongPick ? Palette.sai.opacity(0.12) : (picked ? Palette.accent.opacity(0.12) : Color.clear))
        return Button {
            guard !frozen, chon != value else { return }
            Haptics.select()
            while answer.ds.count <= i { answer.ds.append(nil) }
            answer.ds[i] = value
            onEdit?()
        } label: {
            Text(title)
                .font(TypeScale.calloutStrong)
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Size.tap)
                .background(fill, in: Capsule())
                .overlay(Capsule().stroke(picked || isRightOption ? tint : Palette.rule, lineWidth: picked || isRightOption ? Stroke.thin : Stroke.hairline))
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle(scale: 0.97))
        .animation(Motion.snappy, value: picked)
        .accessibilityLabel(title)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    // MARK: TLN

    private var tlnArea: some View {
        VStack(spacing: Space.m) {
            tlnDisplay
            if !frozen {
                NumericPad(text: $answer.tln, onChange: onEdit)
            }
        }
    }

    private var tlnDisplay: some View {
        let tint: Color = {
            guard reveal else { return answer.tln.isEmpty ? Palette.rule : Palette.accent }
            return result?.dung == true ? Palette.dung : Palette.sai
        }()
        let shown = answer.tln.replacingOccurrences(of: "-", with: "−")
        return VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                if shown.isEmpty {
                    Text(frozen ? "Chưa trả lời" : "Nhập đáp số")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(Ink.tertiary)
                } else {
                    Text(shown)
                        .font(.system(size: 26, weight: .medium).monospacedDigit())
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                if reveal {
                    Image(systemName: result?.dung == true ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(tint)
                }
            }
            .padding(.horizontal, Space.l)
            .frame(height: 56)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(tint, lineWidth: Stroke.thin))
            .animation(Motion.snappy, value: answer.tln)
            if reveal && result?.dung != true, let da = cau.dapAn, !da.isEmpty {
                HStack(spacing: Space.xs) {
                    Text("Đáp án:").foregroundStyle(Ink.secondary)
                    Text(Self.hienDapAn(da)).foregroundStyle(Palette.dung).fontWeight(.semibold)
                }
                .font(TypeScale.callout)
                .padding(.horizontal, Space.xs)
            }
        }
    }

    /// "1,5|3/2" → "1,5  hoặc  3/2".
    static func hienDapAn(_ s: String) -> String {
        s.split(separator: "|").map { String($0).replacingOccurrences(of: "$", with: "") }.joined(separator: "   hoặc   ")
    }

    // MARK: TL

    private var tlArea: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "pencil.and.list.clipboard").foregroundStyle(Palette.accent)
            Text("Tự luận: làm ra giấy rồi đối chiếu với lời giải.")
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.wash, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
    }
}

// MARK: - Lời giải

struct SolutionView: View {
    let cau: Cau
    var title = "Lời giải"

    var body: some View {
        if let giai = cau.loiGiai, !giai.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.xs + 2) {
                    Image(systemName: "lightbulb").font(.system(size: 13, weight: .semibold))
                    Text(title).font(TypeScale.micro).textCase(.uppercase).tracking(0.6)
                }
                .foregroundStyle(Palette.accent)
                MathView(giai, style: .solution)
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
        }
    }
}
