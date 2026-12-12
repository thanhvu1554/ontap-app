import OnCore
import SwiftUI

/// Yêu cầu xuất một đề (từ thẻ `[[card:xuat:<id>]]` của bot).
struct XuatYeuCau: Identifiable, Equatable {
    let id: String
}

/// Tấm "Tải đề": chọn PDF/Word và Đề/Đáp án rồi bấm một nút là ra share sheet (In, Lưu vào Tệp, Zalo).
struct XuatSheet: View {
    let model: AppModel
    let deID: String
    @Environment(\.dismiss) private var dismiss
    @State private var xuat = DePDFXuat()
    @AppStorage("xuat_dinh_dang") private var dinhDang = "pdf"
    @State private var noiDung = DePDFKieu.de

    private var ten: String { model.titleForCard(kind: "de", id: deID) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Tải đề").font(TypeScale.title)
                Text(ten).font(TypeScale.callout).foregroundStyle(Ink.secondary).lineLimit(2)
            }
            ChonDoan(nhan: "Định dạng", muc: [("pdf", "PDF"), ("word", "Word")], chon: $dinhDang)
            Text(dinhDang == "pdf" ? "Tạo ngay trên máy, in hoặc gửi Zalo luôn." : "Máy chủ dựng, mở bằng Word sửa được, công thức chuẩn.")
                .font(TypeScale.caption).foregroundStyle(Ink.secondary)
            ChonDoan(nhan: "Nội dung", muc: DePDFKieu.allCases.map { ($0, $0.nhan) }, chon: $noiDung)
            Spacer(minLength: 0)
            Button {
                Haptics.tap()
                Task {
                    if dinhDang == "pdf" {
                        await xuat.xuat(noiDung, deID: deID, de: nil, model: model)
                    } else {
                        await xuat.xuatWord(noiDung, deID: deID, model: model)
                    }
                }
            } label: {
                HStack(spacing: Space.s) {
                    if xuat.dangTao { ProgressView().tint(Palette.onAccent) }
                    Text(xuat.dangTao ? xuat.dangLam : "Tạo và chia sẻ")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(xuat.dangTao)
        }
        .padding(Space.l)
        .dePDF(xuat)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .kieuGiaoDien()
    }
}
