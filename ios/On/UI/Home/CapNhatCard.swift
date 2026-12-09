import OnCore
import SwiftUI

/// Thẻ "Có bản mới": chỉ hiện khi máy chủ có bản build cao hơn bản đang chạy.
/// Bấm Cập nhật thì iOS hỏi cài đè (itms-services); app đóng lại trong lúc cài.
struct CapNhatCard: View {
    let ban: Health.BanMoi
    @Environment(\.openURL) private var openURL
    @State private var daBam = false

    /// Bản mới hơn bản đang chạy thì trả về, không thì nil.
    static func banMoi(_ h: Health?) -> Health.BanMoi? {
        guard let b = h?.capNhat, b.url.hasPrefix("itms-services://"),
              let moi = Int(b.build),
              let cu = Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""),
              moi > cu else { return nil }
        return b
    }

    var body: some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Có bản mới").font(TypeScale.headline)
                Text(daBam ? "Bấm Cài đặt trong hộp thoại, rồi ra màn hình chính chờ tải xong." : "Cài đè lên bản này, không mất dữ liệu.")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Cập nhật") {
                guard let u = URL(string: ban.url) else { return }
                Haptics.tap()
                openURL(u)
                daBam = true
            }
            .buttonStyle(PrimaryButtonStyle(compact: true))
        }
        .padding(Space.l)
        .surface()
    }
}
