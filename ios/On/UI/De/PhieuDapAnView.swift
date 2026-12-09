import OnCore
import SwiftUI

/// Phiếu đáp án: làm đề trên giấy rồi tô lại đáp án vào đây, giống phiếu tô trắc nghiệm.
/// Số câu đánh theo từng phần như bản in (Câu 1… của Phần I, Câu 1… của Phần II…).
/// Tự luận không nhập ở đây: chấm xong thì tự chấm theo lời giải ở màn kết quả.
struct PhieuDapAnView: View {
    let de: De
    let session: LamBaiSession
    var onCham: () -> Void

    private func cau(_ l: LoaiCau) -> [Cau] { de.cau.filter { $0.loai == l } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                dauPhieu
                let tn = cau(.TN), ds = cau(.DS), tln = cau(.TLN), tl = cau(.TL)
                if !tn.isEmpty {
                    phan("Phần I", "Bấm phương án đã chọn trên giấy. Bấm lại để bỏ.") {
                        VStack(spacing: 0) {
                            ForEach(Array(tn.enumerated()), id: \.element.khoa) { i, c in
                                dongTN(c)
                                if i < tn.count - 1 { Rectangle().fill(Ink.wash).frame(height: 1) }
                            }
                        }
                    }
                }
                if !ds.isEmpty {
                    phan("Phần II", "Mỗi ý chọn Đ hoặc S.") {
                        VStack(alignment: .leading, spacing: Space.l) {
                            ForEach(ds, id: \.khoa) { c in khoiDS(c) }
                        }
                    }
                }
                if !tln.isEmpty {
                    phan("Phần III", "Gõ đúng số đã ghi trên giấy.") {
                        VStack(spacing: Space.s) {
                            ForEach(tln, id: \.khoa) { c in dongTLN(c) }
                        }
                    }
                }
                if !tl.isEmpty {
                    phan("Phần IV", "\(tl.count) câu tự luận: chấm xong bạn tự chấm theo lời giải.") { EmptyView() }
                }
                Button(action: onCham) { Text("Chấm bài") }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, Space.s)
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.m)
            .padding(.bottom, Space.xxxl)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var dauPhieu: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Phiếu đáp án").font(TypeScale.largeTitle)
            Text(de.ten).font(TypeScale.callout).foregroundStyle(Ink.secondary)
            Text("Đã nhập \(session.soDaLam)/\(de.cau.filter { $0.loai != .TL }.count) câu")
                .font(TypeScale.number)
                .foregroundStyle(Ink.tertiary)
                .contentTransition(.numericText())
                .animation(Motion.snappy, value: session.soDaLam)
        }
    }

    private func phan<C: View>(_ ten: String, _ goiY: String, @ViewBuilder _ noiDung: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ten).font(TypeScale.section)
                Text(goiY).font(TypeScale.caption).foregroundStyle(Ink.tertiary)
            }
            noiDung()
        }
    }

    // MARK: Phần I

    private func dongTN(_ c: Cau) -> some View {
        let chon = session.tra(c).tn
        return HStack(spacing: Space.s) {
            soCau(c)
            Spacer(minLength: 0)
            ForEach(["A", "B", "C", "D"], id: \.self) { p in
                OTo(chu: p, to: chon == p) {
                    var a = session.tra(c)
                    a.tn = chon == p ? nil : p
                    datTN(c, a.tn)
                }
            }
        }
        .padding(.vertical, Space.s)
    }

    /// `datTra` không xóa được câu TN (nil bị bỏ qua) nên bỏ chọn ghi thẳng vào state.
    private func datTN(_ c: Cau, _ p: String?) {
        Haptics.select()
        if let p {
            var a = QuestionAnswer(); a.tn = p
            session.datTra(c, a)
        } else {
            session.state?.dap[c.khoa] = nil
            session.datTra(c, QuestionAnswer())
        }
    }

    // MARK: Phần II

    private func khoiDS(_ c: Cau) -> some View {
        let a = session.tra(c)
        let soY = max(1, min(4, c.y?.count ?? 4))
        return VStack(alignment: .leading, spacing: Space.xs) {
            soCau(c)
            ForEach(0..<soY, id: \.self) { j in
                HStack(spacing: Space.s) {
                    Text(["a)", "b)", "c)", "d)"][j])
                        .font(TypeScale.callout)
                        .foregroundStyle(Ink.secondary)
                        .frame(width: 28, alignment: .leading)
                    Spacer(minLength: 0)
                    OTo(chu: "Đ", to: a.ds[j] == true) { datDS(c, j, true) }
                    OTo(chu: "S", to: a.ds[j] == false) { datDS(c, j, false) }
                }
            }
        }
        .padding(Space.m)
        .background(RoundedRectangle(cornerRadius: Radius.m, style: .continuous).fill(Palette.card))
    }

    private func datDS(_ c: Cau, _ j: Int, _ v: Bool) {
        Haptics.select()
        var a = session.tra(c)
        a.ds[j] = a.ds[j] == v ? nil : v
        session.datTra(c, a)
    }

    // MARK: Phần III

    private func dongTLN(_ c: Cau) -> some View {
        HStack(spacing: Space.m) {
            soCau(c)
            TextField("Đáp số", text: Binding(
                get: { session.tra(c).tln },
                set: { var a = session.tra(c); a.tln = $0; session.datTra(c, a) }))
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(TypeScale.headline.monospacedDigit())
                .padding(.horizontal, Space.m)
                .frame(height: Size.tap)
                .background(RoundedRectangle(cornerRadius: Radius.m, style: .continuous).fill(Palette.card))
        }
    }

    private func soCau(_ c: Cau) -> some View {
        Text("Câu \(c.id)")
            .font(TypeScale.calloutStrong.monospacedDigit())
            .foregroundStyle(session.daLam(c) ? Palette.ink : Ink.tertiary)
            .frame(minWidth: 64, alignment: .leading)
    }
}

/// Ô tròn để tô, như trên phiếu trắc nghiệm: rỗng có chữ, tô thì đặc mực.
private struct OTo: View {
    let chu: String
    let to: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(to ? Color.clear : Palette.rule, lineWidth: 1.5)
                Circle().fill(Palette.ink).scaleEffect(to ? 1 : 0.2).opacity(to ? 1 : 0)
                Text(chu)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(to ? Palette.paper : Ink.secondary)
            }
            .frame(width: 38, height: 38)
            .frame(width: Size.tap, height: Size.tap)
            .contentShape(Circle())
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: to)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(chu)
        .accessibilityAddTraits(to ? .isSelected : [])
    }
}
