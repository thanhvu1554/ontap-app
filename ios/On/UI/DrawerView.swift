import OnCore
import SwiftUI

/// Ngăn kéo trái: chọn môn, các màn học của môn đang chọn, Ngoại ngữ, hội thoại gần đây, cài đặt.
struct DrawerView: View {
    @Bindable var model: AppModel
    /// Hội thoại đang chờ xác nhận xóa.
    @State private var xoaChat: ChatSummary?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    sectionLabel("Môn")
                    ForEach(MonHoc.allCases) { m in
                        MonDrawerRow(model: model, mon: m)
                    }

                    sectionLabel("Học \(model.mon.tenNgan)")
                    DrawerRow(symbol: "house", title: "Bàn học") {
                        withAnimation(Motion.smooth) { model.drawerOpen = false }
                        model.path.removeAll()
                    }
                    DrawerRow(symbol: "bubble.left.and.text.bubble.right", title: "Hỏi bot") { model.open(.chat) }
                    DrawerRow(symbol: "book.closed", title: "Mục lục kiến thức") { model.open(.mucLuc) }
                    DrawerRow(symbol: "scope", title: "Luyện theo dạng") { model.open(.luyen) }
                    DrawerRow(symbol: "doc.text", title: "Đề của tôi") { model.open(.de) }
                    DrawerRow(symbol: "square.grid.3x3", title: "Ma trận đề thật") { model.open(.matran) }
                    DrawerRow(symbol: "camera.viewfinder", title: "Nạp đề, vở") { model.open(.nap) }

                    sectionLabel("Khác")
                    Button {
                        Haptics.tap()
                        model.open(.ngoaiNgu)
                    } label: {
                        HStack(spacing: Space.m) {
                            MonBadge(sac: .ngoaiNgu, size: 26)
                            Text("Ngoại ngữ").font(TypeScale.body).foregroundStyle(Palette.ink)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Space.m)
                        .frame(minHeight: Size.tap)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowPressStyle())

                    sectionLabel("Gần đây")
                    if model.chats.isEmpty {
                        Text("Chưa có hội thoại nào.")
                            .font(TypeScale.callout)
                            .foregroundStyle(Ink.tertiary)
                            .padding(.horizontal, Space.l)
                            .padding(.vertical, Space.s)
                    }
                    ForEach(model.chats) { c in
                        ChatRow(summary: c, current: c.id == model.chat.chatID) { model.openChat(c) }
                            .contextMenu {
                                Button(role: .destructive) { xoaChat = c } label: { Label("Xóa", systemImage: "trash") }
                            }
                            .accessibilityAction(named: "Xóa") { xoaChat = c }
                    }
                }
                .padding(.horizontal, Space.s)
                .padding(.bottom, Space.l)
            }
            .scrollIndicators(.hidden)
            Rectangle().fill(Palette.rule).frame(height: Stroke.hairline)
            DrawerRow(symbol: "gearshape", title: "Cài đặt") { model.open(.caidat) }
                .padding(.horizontal, Space.s)
                .padding(.vertical, Space.s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.paper.ignoresSafeArea())
        .confirmationDialog(
            "Xóa hội thoại này?",
            isPresented: Binding(get: { xoaChat != nil }, set: { if !$0 { xoaChat = nil } }),
            titleVisibility: .visible,
            presenting: xoaChat
        ) { c in
            Button("Xóa", role: .destructive) { model.deleteChat(c) }
            Button("Giữ lại", role: .cancel) {}
        } message: { c in
            Text(c.tieuDe.isEmpty ? "Hội thoại mới" : c.tieuDe)
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(TypeScale.micro)
            .foregroundStyle(Ink.tertiary)
            .padding(.horizontal, Space.m)
            .padding(.top, Space.l)
            .padding(.bottom, Space.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private var header: some View {
        HStack(spacing: Space.m) {
            ParabolaMark(lineWidth: 3)
                .frame(width: 30, height: 24)
            Text("Ôn").font(TypeScale.largeTitle).accessibilityAddTraits(.isHeader)
            Spacer()
            if let d = model.ngayConLai {
                Text(d == 0 ? "Hôm nay thi" : "\(d) ngày nữa thi")
                    .font(TypeScale.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.accent)
                    .padding(.horizontal, Space.m)
                    .padding(.vertical, 5)
                    .background(Palette.accentWash, in: Capsule())
                    .fixedSize()
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.m)
        .padding(.bottom, Space.s)
    }
}

/// Một môn trong ngăn kéo: huy hiệu màu môn, tên, tình trạng (thạo bao nhiêu / chờ dữ liệu).
struct MonDrawerRow: View {
    let model: AppModel
    let mon: MonHoc

    var body: some View {
        let on = mon == model.mon
        Button {
            withAnimation(Motion.smooth) { model.drawerOpen = false }
            model.chonMon(mon)
        } label: {
            HStack(spacing: Space.m) {
                MonBadge(sac: SacMon(mon), size: 26)
                Text(mon.ten)
                    .font(TypeScale.body.weight(on ? .semibold : .regular))
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: Space.s)
                Text(trangThai)
                    .font(TypeScale.caption)
                    .monospacedDigit()
                    .foregroundStyle(Ink.tertiary)
                if on {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(SacMon(mon).mau)
                }
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.tap)
            .background(on ? SacMon(mon).mau.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
        .accessibilityLabel("Môn \(mon.ten), \(trangThai)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var trangThai: String {
        switch model.trangThai(mon) {
        case .coDuLieu:
            guard let g = model.goiMon[mon] else { return "" }
            let all = g.chuongSapXep.flatMap { g.taxonomy[$0]?.dang.map(\.ma) ?? [] }
            return "\(Int((model.tienDoCua(mon).trungBinh(all) * 100).rounded()))%"
        case .trong: return "chờ dữ liệu"
        case .loi: return "chưa tải"
        case .chuaTai, .dangTai: return "…"
        }
    }
}

struct DrawerRow: View {
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Ink.secondary)
                    .frame(width: 26)
                    .accessibilityHidden(true)
                Text(title)
                    .font(TypeScale.body)
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.tap)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
    }
}

struct ChatRow: View {
    let summary: ChatSummary
    let current: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: Space.s) {
                Text(summary.tieuDe.isEmpty ? "Hội thoại mới" : summary.tieuDe)
                    .font(TypeScale.callout.weight(current ? .semibold : .regular))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                Spacer(minLength: Space.s)
                Text(Self.relative(summary.capNhat))
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.tap)
            .background(current ? Ink.wash : .clear, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
        .accessibilityAddTraits(current ? .isSelected : [])
    }

    private static let formatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.unitsStyle = .short
        return f
    }()

    static func relative(_ ms: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

/// Hàng bấm: nền xám nhạt khi chạm.
struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(configuration.isPressed ? Ink.wash : .clear, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}
