import OnCore
import SwiftUI

/// Môn chưa có dữ liệu (máy chủ chưa có đề/vở) hoặc chưa tải được: nói rõ đang chờ gì và làm gì tiếp,
/// thay vì để màn trống. Dùng trong màn chính (`embedded`) và thay cho các màn học của môn đó.
struct MonChoDuLieuView: View {
    let model: AppModel
    let mon: MonHoc
    var embedded = false
    @State private var dangThu = false

    private var sac: SacMon { SacMon(mon) }
    private var loi: Bool { model.trangThai(mon) == .loi }

    var body: some View {
        let content = VStack(alignment: .leading, spacing: Space.l) {
            ZStack(alignment: .topTrailing) {
                Text(sac.kyTu)
                    .font(.system(size: 120, weight: .bold, design: .serif))
                    .italic()
                    .foregroundStyle(sac.mau.opacity(0.12))
                    .rotationEffect(.degrees(-8))
                    .offset(x: 10, y: -24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.s) {
                    Image(systemName: loi ? "wifi.slash" : "tray.and.arrow.down")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(sac.mau)
                        .frame(width: 48, height: 48)
                        .background(sac.mau.opacity(0.13), in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                    Text(loi ? "Chưa tải được \(mon.ten)" : "\(mon.ten) đang chờ đề và vở")
                        .font(TypeScale.title)
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(loi
                         ? "Không kết nối được máy chủ và máy chưa có bản lưu của môn này. Kiểm tra Tailscale rồi thử lại."
                         : "Máy chủ chưa có đề hay vở \(mon.tenNgan) nào. Gửi ảnh đề/vở lên, bot sẽ chép, tự giải lại và gắn dạng; xong là môn tự mở ở đây.")
                        .font(TypeScale.callout)
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !loi {
                VStack(alignment: .leading, spacing: Space.m) {
                    buoc(1, "camera.viewfinder", "Chụp đề/vở \(mon.tenNgan)", "Nạp trong app, hoặc thả file vào inbox/ trên máy")
                    buoc(2, "wand.and.sparkles", "Bot chép, giải, gắn mã dạng", "Đáp án kiểm lại, không tin đáp án khoanh")
                    buoc(3, "scope", "Ôn theo dạng, làm đề chuẩn", "Tiến độ và \"Hôm nay nên ôn\" bật lên")
                }
            }
            HStack(spacing: Space.s) {
                if !loi {
                    Button {
                        Haptics.tap()
                        model.open(.nap)
                    } label: {
                        Label("Nạp đề/vở", systemImage: "camera.viewfinder").labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                }
                Button {
                    Haptics.tap()
                    dangThu = true
                    Task {
                        await model.refreshHealth()
                        await model.refreshBundle(mon: mon)
                        dangThu = false
                    }
                } label: {
                    HStack(spacing: Space.s) {
                        if dangThu { ProgressView().controlSize(.small) }
                        Text("Kiểm tra lại")
                    }
                }
                .buttonStyle(QuietButtonStyle(compact: true))
                .disabled(dangThu)
            }
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
                .fill(Palette.card)
            RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
                .strokeBorder(sac.mau.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.l, style: .continuous))

        if embedded {
            content
        } else {
            ScrollView {
                content
                    .padding(.horizontal, Space.l)
                    .padding(.top, Space.l)
            }
            .background(Palette.paper.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func buoc(_ so: Int, _ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Text("\(so)")
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 26, height: 26)
                .background(sac.mau, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Label(title, systemImage: symbol)
                    .labelStyle(.titleOnly)
                    .font(TypeScale.calloutStrong)
                    .foregroundStyle(Palette.ink)
                Text(detail)
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
