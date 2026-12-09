import OnCore
import SwiftUI

/// Ngăn kéo trái: các màn học, hội thoại gần đây, cài đặt.
struct DrawerView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    DrawerRow(symbol: "function", title: "Luyện theo dạng") { model.open(.luyen) }
                    DrawerRow(symbol: "square.grid.3x3", title: "Ma trận đề") { model.open(.matran) }
                    DrawerRow(symbol: "doc.text", title: "Đề của tôi") { model.open(.de) }
                    DrawerRow(symbol: "camera.viewfinder", title: "Nạp kiến thức") { model.open(.nap) }
                    DrawerRow(symbol: "globe.asia.australia", title: "Ngoại ngữ") { model.open(.ngoaiNgu) }

                    Text("Gần đây")
                        .font(TypeScale.micro)
                        .textCase(.uppercase)
                        .tracking(0.6)
                        .foregroundStyle(Ink.tertiary)
                        .padding(.horizontal, Space.l)
                        .padding(.top, Space.xl)
                        .padding(.bottom, Space.xs)
                        .accessibilityAddTraits(.isHeader)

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
                                Button(role: .destructive) { model.deleteChat(c) } label: { Label("Xóa", systemImage: "trash") }
                            }
                            .accessibilityAction(named: "Xóa") { model.deleteChat(c) }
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
                    .background(Palette.accent.opacity(0.12), in: Capsule())
                    .fixedSize()
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.m)
        .padding(.bottom, Space.l)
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
                    .lineLimit(1)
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
