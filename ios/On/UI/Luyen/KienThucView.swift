import OnCore
import SwiftUI

// MARK: - Tab Kiến thức

/// Tab Kiến thức của một dạng, đọc từ trên xuống theo thứ tự học:
/// Nhận dạng → Công thức dùng → Cách làm → Ví dụ (tự làm, hé lời giải từng bước) → Lỗi hay sai → Tư duy → Luyện bậc thang.
/// Mục lục ngang ở đầu nhảy tới từng phần (`onJump` cuộn ScrollView của DangScreen).
struct KienThucTab: View {
    let model: AppModel
    let ma: String
    var onJump: (String) -> Void = { _ in }
    var onLuyen: () -> Void = {}
    @State private var chungOpen = false

    enum Phan: String, CaseIterable, Identifiable {
        case nhan, cong, cach, viDu, loi, tuDuy
        var id: String { "kt-" + rawValue }
        var ten: String {
            switch self {
            case .nhan: return "Nhận dạng"
            case .cong: return "Công thức"
            case .cach: return "Cách làm"
            case .viDu: return "Ví dụ"
            case .loi: return "Lỗi hay sai"
            case .tuDuy: return "Tư duy"
            }
        }
        var symbol: String {
            switch self {
            case .nhan: return "eye"
            case .cong: return "function"
            case .cach: return "list.number"
            case .viDu: return "pencil.and.list.clipboard"
            case .loi: return "exclamationmark.triangle"
            case .tuDuy: return "lightbulb"
            }
        }
    }

    var body: some View {
        let cd = GoiDuLieu.chuongCua(ma)
        let kt = model.goi?.kienthuc[cd]
        let dang = kt?.dang.first(where: { $0.id == ma })
        VStack(alignment: .leading, spacing: Space.xl) {
            if model.goi == nil {
                HStack { Spacer(); ProgressView("Đang tải kiến thức…"); Spacer() }
                    .padding(.top, Space.xxl)
            } else if let dang {
                content(dang)
            } else {
                trong
            }
            if let kt, (kt.soDo?.isEmpty == false) || (kt.trongTam?.isEmpty == false) {
                chungCard(kt)
            }
        }
    }

    // MARK: Nội dung một dạng

    @ViewBuilder
    private func content(_ d: KienThucDang) -> some View {
        let nhan = KienThucTrinhBay.tuDuy(d, "Nhận dạng")
        let cong = KienThucTrinhBay.congThucNoiBat(d)
        let loi = Self.loiMarkdown(d)
        let tuDuy = Self.tuDuyMarkdown(d)
        let co: [Phan] = Phan.allCases.filter { m in
            switch m {
            case .nhan: return nhan != nil
            case .cong: return !cong.isEmpty
            case .cach: return d.cachLam?.isEmpty == false
            case .viDu: return d.viDu != nil
            case .loi: return !loi.isEmpty
            case .tuDuy: return !tuDuy.isEmpty
            }
        }

        VStack(alignment: .leading, spacing: Space.m) {
            if d.nguon == "sgk" {
                Label("Phần này lấp từ SGK, chờ thay bằng vở thật.", systemImage: "book.closed")
                    .font(.footnote).foregroundStyle(Ink.secondary)
            }
            if co.count > 2 { mucLuc(co) }
        }

        if let nhan {
            section(.nhan) {
                MathView(nhan, style: .body)
                    .padding(Space.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .overlay(alignment: .leading) {
                        UnevenRoundedRectangle(topLeadingRadius: Radius.card, bottomLeadingRadius: Radius.card, style: .continuous)
                            .fill(Palette.accent)
                            .frame(width: 4)
                    }
            }
        }
        if !cong.isEmpty {
            section(.cong) {
                MathView(cong.map(Self.trinhBay).joined(separator: "\n"), style: .formulaCards)
            }
        }
        if let cach = d.cachLam, !cach.isEmpty {
            section(.cach) {
                LuyenCard {
                    MathView(cach.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"),
                             style: MathStyle(steps: true))
                }
            }
        }
        if let v = d.viDu {
            section(.viDu) { ViDuCard(viDu: v) }
        }
        if !loi.isEmpty {
            section(.loi) { MathView(loi, style: MathStyle(size: "small", breaks: true)) }
        }
        if !tuDuy.isEmpty {
            section(.tuDuy) {
                LuyenCard { MathView(tuDuy, style: MathStyle(size: "small")) }
            }
        }
        if let bt = d.bacThang, !bt.isEmpty { luyenCTA(bt) }
    }

    private func section<C: View>(_ m: Phan, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Space.s + 2) {
            HStack(spacing: 6) {
                Image(systemName: m.symbol).font(.footnote.weight(.semibold)).foregroundStyle(Palette.accent)
                Text(m.ten).font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(Palette.ink)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            c()
        }
        .id(m.id)
    }

    private func mucLuc(_ co: [Phan]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.s) {
                ForEach(co) { m in
                    Button {
                        Haptics.select()
                        onJump(m.id)
                    } label: {
                        Label(m.ten, systemImage: m.symbol)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Palette.ink)
                            .padding(.horizontal, Space.m)
                            .frame(minHeight: 34)
                            .background(Palette.card, in: Capsule())
                            .overlay(Capsule().stroke(Palette.rule, lineWidth: Stroke.hairline))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityHint("Nhảy tới phần \(m.ten)")
                }
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private func luyenCTA(_ bt: [BacThang]) -> some View {
        Button {
            Haptics.tap()
            onLuyen()
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: "stairs").font(.title3).foregroundStyle(Palette.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Palette.accent, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Luyện bậc thang").font(.headline).foregroundStyle(Palette.ink)
                    Text(bt.map(\.muc).joined(separator: " → ") + " · \(bt.count) câu")
                        .font(.footnote).foregroundStyle(Ink.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Ink.tertiary)
            }
            .padding(Space.l)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .accessibilityHint("Mở tab Luyện")
    }

    private var trong: some View {
        ContentUnavailableView {
            Label("Chưa có kiến thức", systemImage: "book")
        } description: {
            Text("Dạng này chưa có phần kiến thức. Hỏi bot hoặc luyện thẳng ở tab Luyện.")
        } actions: {
            Button("Hỏi bot về dạng này") {
                Haptics.tap()
                model.askBot(ma: ma, text: "Giải thích dạng \(ma) (\(model.goi?.tenDang(ma) ?? ma)): nhận dạng, công thức, cách làm, một ví dụ.")
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.accent)
        }
    }

    // MARK: Kiến thức chung của chương

    private func chungCard(_ kt: KienThucChuong) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptics.select()
                withAnimation(Motion.smooth) { chungOpen.toggle() }
            } label: {
                HStack {
                    Image(systemName: "square.grid.2x2").foregroundStyle(Palette.accent)
                    Text("Kiến thức chung của chương").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Ink.tertiary)
                        .rotationEffect(.degrees(chungOpen ? 180 : 0))
                }
                .padding(Space.l)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(chungOpen ? "Đang mở" : "Đang đóng")
            if chungOpen {
                MathView(Self.chungMarkdown(kt), style: MathStyle(size: "small", breaks: true))
                    .padding(.horizontal, Space.l)
                    .padding(.bottom, Space.l)
                    .transition(.opacity)
            }
        }
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
    }

    // MARK: Markdown

    /// Công thức đứng một mình thì vẽ dạng trình bày (to, giữa thẻ).
    static func trinhBay(_ s: String) -> String { TomTatScreen.hienCongThuc(s) }

    /// Lỗi hay sai + ý "Bẫy" trong tư duy, mỗi ý một hộp bẫy.
    static func loiMarkdown(_ d: KienThucDang) -> String {
        var ds = d.loiHaySai ?? []
        if let bay = KienThucTrinhBay.tuDuy(d, "Bẫy"), !ds.contains(bay) { ds.append(bay) }
        return ds.map { "@trap " + $0 }.joined(separator: "\n")
    }

    /// Hướng nghĩ, Nâng cao và các ý không nhãn ("Nhận dạng", "Bẫy" đã có phần riêng).
    static func tuDuyMarkdown(_ d: KienThucDang) -> String {
        (d.tuDuy ?? []).map(KienThucTrinhBay.tachNhan)
            .filter { $0.nhan != "Nhận dạng" && $0.nhan != "Bẫy" }
            .map { (m: KienThucTrinhBay.TuDuyMuc) -> String in
                if let n = m.nhan { return "- **\(n):** " + m.noiDung }
                return "- " + m.noiDung
            }
            .joined(separator: "\n")
    }

    static func chungMarkdown(_ kt: KienThucChuong) -> String {
        var s = ""
        for g in kt.soDo ?? [] {
            s += "### \(g.nhom)\n"
            s += (g.y ?? []).map { "- " + $0 }.joined(separator: "\n") + "\n"
            if let cong = g.congThuc, !cong.isEmpty { s += cong.map { "@key " + $0 }.joined(separator: "\n") + "\n" }
        }
        if let t = kt.trongTam, !t.isEmpty { s += "### Trọng tâm\n" + t.map { "- " + $0 }.joined(separator: "\n") + "\n" }
        if let t = kt.tuDuyChung, !t.isEmpty { s += "### Tư duy chung\n" + t.map { "- " + $0 }.joined(separator: "\n") + "\n" }
        return s
    }
}

// MARK: - Ví dụ: tự làm rồi hé lời giải từng bước

struct ViDuCard: View {
    let viDu: ViDu
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let steps = KienThucTrinhBay.tachBuoc(viDu.giai)
        LuyenCard {
            VStack(alignment: .leading, spacing: Space.m) {
                SectionLabel(text: "Đề", symbol: "doc.text")
                MathView(viDu.de, style: .body)
                Divider().overlay(Palette.rule)
                if shown == 0 {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Image(systemName: "hand.raised").foregroundStyle(Palette.accent)
                        Text(steps.count > 1
                             ? "Thử tự làm trước, rồi hé lời giải từng bước (\(steps.count) bước)."
                             : "Thử tự làm trước, rồi xem lời giải.")
                            .font(.subheadline).foregroundStyle(Ink.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    SectionLabel(text: "Lời giải", symbol: "checkmark.seal")
                    MathView(Self.markdown(steps, shown), style: MathStyle(steps: true))
                        .transition(.opacity)
                }
                controls(steps.count)
            }
        }
    }

    @ViewBuilder
    private func controls(_ n: Int) -> some View {
        HStack(spacing: Space.s) {
            if shown < n {
                Button {
                    Haptics.select()
                    withAnimation(Motion.respecting(reduceMotion, Motion.smooth)) { shown += 1 }
                } label: {
                    Text(shown == 0 ? (n > 1 ? "Hé bước 1" : "Xem lời giải") : "Bước tiếp · \(shown + 1)/\(n)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.onAccent)
                        .padding(.horizontal, Space.l)
                        .frame(minHeight: 40)
                        .background(Palette.accent, in: Capsule())
                }
                .buttonStyle(PressScaleStyle())
                if n > 1 {
                    Button {
                        Haptics.tap()
                        withAnimation(Motion.respecting(reduceMotion, Motion.smooth)) { shown = n }
                    } label: {
                        Text("Hiện hết")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, Space.l)
                            .frame(minHeight: 40)
                            .background(Palette.accent.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                }
            } else {
                Label("Đã xem hết lời giải", systemImage: "checkmark.circle.fill")
                    .font(.footnote).foregroundStyle(Palette.dung)
                Spacer(minLength: 0)
                Button("Ẩn lại") {
                    Haptics.select()
                    withAnimation(Motion.respecting(reduceMotion, Motion.smooth)) { shown = 0 }
                }
                .font(.footnote.weight(.semibold))
                .tint(Palette.accent)
            }
        }
    }

    /// Các bước đã hé thành danh sách đánh số; bước kết luận (khi đã hé) thành hộp "Cốt lõi".
    static func markdown(_ steps: [String], _ shown: Int) -> String {
        let k = min(shown, steps.count)
        var list = Array(steps.prefix(k))
        var ket: String?
        if k == steps.count, steps.count > 1, let last = list.last, KienThucTrinhBay.laKetLuan(last) {
            ket = list.removeLast()
        }
        var s = list.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        if let ket { s += (s.isEmpty ? "" : "\n") + "@key " + ket }
        return s
    }
}

// MARK: - Dạng trước / dạng sau

struct DangKeBar: View {
    let goi: GoiDuLieu
    let ma: String
    var chiVang = false
    let onGo: (String) -> Void

    var body: some View {
        let k = goi.dangKe(ma, chiVang: chiVang)
        if k.truoc != nil || k.sau != nil {
            HStack(alignment: .top, spacing: Space.m) {
                nut(k.truoc, sau: false)
                nut(k.sau, sau: true)
            }
        }
    }

    @ViewBuilder
    private func nut(_ m: String?, sau: Bool) -> some View {
        if let m {
            Button {
                Haptics.select()
                onGo(m)
            } label: {
                VStack(alignment: sau ? .trailing : .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        if !sau { Image(systemName: "chevron.left") }
                        Text(sau ? "Dạng sau · \(m)" : "\(m) · Dạng trước")
                        if sau { Image(systemName: "chevron.right") }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                    Text(goi.tenDang(m) ?? m)
                        .font(.subheadline)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(sau ? .trailing : .leading)
                        .lineLimit(3)
                }
                .padding(Space.m)
                .frame(maxWidth: .infinity, alignment: sau ? .trailing : .leading)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Radius.m, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
                .contentShape(RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(sau ? "Dạng sau" : "Dạng trước"): \(m), \(goi.tenDang(m) ?? "")")
            .accessibilityAddTraits(.isButton)
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
        }
    }
}
