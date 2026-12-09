import OnCore
import SwiftUI

/// Màn chat (đẩy từ màn chính). Trống thì lời chào serif lớn ở giữa + ba gợi ý; có tin thì transcript (WKWebView).
struct ChatScreen: View {
    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focused: Bool

    private var chat: ChatController { model.chat }

    var body: some View {
        VStack(spacing: 0) {
            if model.connection == .offline { offlineBanner }
            ZStack {
                if chat.isEmpty {
                    greeting
                        .transition(.opacity)
                }
                WebPageView(page: chat.page)
                    .opacity(chat.isEmpty ? 0 : 1)
                    .allowsHitTesting(!chat.isEmpty)
                    .accessibilityHidden(chat.isEmpty)
            }
            .animation(Motion.smooth, value: chat.isEmpty)
            if chat.isEmpty {
                suggestions
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            if let err = chat.lastError, chat.isEmpty || !chat.busy {
                Label(err, systemImage: "exclamationmark.circle")
                    .labelStyle(.titleAndIcon)
                    .font(TypeScale.caption)
                    .foregroundStyle(Palette.sai)
                    .padding(.horizontal, Space.xl)
                    .padding(.bottom, Space.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ComposerView(chat: chat, models: model.chatModels, selectedID: model.chatModelID,
                         selectedName: model.chatModelName, focus: $focused) { model.chooseChatModel($0) }
                .padding(.horizontal, Space.m)
                .padding(.bottom, Space.s)
                .padding(.top, Space.xs)
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { titleView }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    focused = false
                    model.newChat()
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("Cuộc trò chuyện mới")
            }
        }
        .onChange(of: scheme, initial: true) { _, new in chat.page.setTheme(dark: new == .dark) }
        .onChange(of: model.drawerOpen) { _, open in if open { focused = false } }
        .onChange(of: focused) { _, f in if f { chat.warmUp() } }
        .onChange(of: model.chatModelID) { _, _ in if focused { chat.warmUp() } }
    }

    // MARK: Thanh trên

    /// Tiêu đề: huy hiệu môn + "Hỏi bot · Toán" + chấm trạng thái máy chủ.
    private var titleView: some View {
        HStack(spacing: 7) {
            MonBadge(sac: SacMon(model.mon), size: 22)
            Text("Hỏi bot · \(model.mon.tenNgan)")
                .font(TypeScale.headline)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)
                .accessibilityElement()
                .accessibilityLabel(statusText)
        }
    }

    /// Mất kết nối tới máy chủ: nói rõ và cho thử lại ngay (không phải đợi lần thử tự động).
    private var offlineBanner: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "wifi.slash").accessibilityHidden(true)
            Text("Chưa kết nối được máy chủ. Kiểm tra Tailscale.")
                .lineLimit(2)
            Spacer(minLength: Space.s)
            Button("Thử lại") {
                Haptics.tap()
                Task { await model.refreshHealth() }
            }
            .font(TypeScale.calloutStrong)
            .frame(minHeight: Size.tap)
        }
        .font(TypeScale.caption)
        .foregroundStyle(Palette.sai)
        .padding(.horizontal, Space.l)
        .background(Palette.sai.opacity(0.08))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var statusColor: Color {
        switch model.connection {
        case .online: return model.health?.claude?.busy == true ? Palette.accent : Palette.dung
        case .offline: return Palette.sai
        case .unknown: return Ink.faint
        }
    }

    private var statusText: String {
        switch model.connection {
        case .online: return model.health?.claude?.busy == true ? "Máy chủ đang bận" : "Máy chủ sẵn sàng"
        case .offline: return "Không kết nối được máy chủ"
        case .unknown: return "Đang kết nối"
        }
    }

    // MARK: Lời chào

    private var greeting: some View {
        VStack(spacing: Space.l) {
            MonBadge(sac: SacMon(model.mon), size: 54)
            Text(BuoiTrongNgay(date: Date()).loiChao)
                .font(TypeScale.greeting)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
            if let d = model.ngayConLai {
                Text(d == 0 ? "Hôm nay thi rồi, cố lên!" : "Còn \(d) ngày nữa là thi.")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, Space.xl)
    }

    // MARK: Gợi ý

    private var suggestions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(model.suggestions) { s in
                    Button {
                        Haptics.tap()
                        model.perform(s)
                    } label: {
                        SuggestionCard(suggestion: s)
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.xs)
        }
        .scrollClipDisabled()
        .padding(.bottom, Space.xs)
    }
}

struct SuggestionCard: View {
    let suggestion: AppModel.Suggestion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Image(systemName: suggestion.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.title)
                    .font(TypeScale.calloutStrong)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(suggestion.subtitle)
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(1)
            }
        }
        .padding(Space.m)
        .frame(width: 214, alignment: .topLeading)
        .frame(minHeight: 98, alignment: .topLeading)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
    }
}
