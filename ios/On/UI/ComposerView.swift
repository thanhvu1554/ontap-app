import OnCore
import PhotosUI
import SwiftUI
import UIKit

/// Ô soạn tin bo tròn ở đáy (kiểu app Claude): nút +, chọn model, nút gửi tròn màu nhấn.
struct ComposerView: View {
    @Bindable var chat: ChatController
    let models: [ModelOption]
    let selectedID: String?
    let selectedName: String
    var focus: FocusState<Bool>.Binding
    let onSelectModel: (String) -> Void

    @State private var showPhotos = false
    @State private var showCamera = false

    private var canSend: Bool {
        !chat.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !chat.attachments.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if !chat.attachments.isEmpty { attachmentRow }
            TextField("Hỏi về bài, dạng hay đề…", text: $chat.draft, axis: .vertical)
                .font(TypeScale.body)
                .lineLimit(1...6)
                .focused(focus)
                .padding(.horizontal, Space.xs)
                .padding(.top, Space.xs)
            HStack(spacing: Space.s) {
                plusMenu
                modelMenu
                Spacer(minLength: 0)
                sendButton
            }
        }
        .padding(Space.s)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.composer, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.composer, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 2)
        .photosPicker(isPresented: $showPhotos, selection: $chat.pickedItems, maxSelectionCount: 4, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in Task { await chat.add(imageData: data) } }
                .ignoresSafeArea()
        }
    }

    // MARK: Phần tử

    private var attachmentRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(chat.attachments) { a in
                    Image(uiImage: a.thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                withAnimation(Motion.snappy) { chat.removeAttachment(a.id) }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(Palette.paper, Palette.ink.opacity(0.75))
                            }
                            .contentShape(Rectangle().inset(by: -12))
                            .offset(x: 6, y: -6)
                            .accessibilityLabel("Bỏ ảnh")
                        }
                        .padding(.top, 6)
                        .padding(.trailing, 6)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, Space.xs)
        }
    }

    private var plusMenu: some View {
        Menu {
            Button { showCamera = true } label: { Label("Chụp ảnh", systemImage: "camera") }
            Button { showPhotos = true } label: { Label("Chọn ảnh", systemImage: "photo.on.rectangle") }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Palette.ink)
                .frame(width: Size.send, height: Size.send)
                .overlay(Circle().stroke(Palette.rule, lineWidth: Stroke.hairline))
                .contentShape(Circle().inset(by: -4))
        }
        .accessibilityLabel("Đính kèm")
    }

    private var modelMenu: some View {
        Menu {
            ForEach(models) { m in
                Button {
                    onSelectModel(m.id)
                    Haptics.select()
                } label: {
                    if m.id == selectedID { Label(m.ten, systemImage: "checkmark") } else { Text(m.ten) }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(selectedName)
                    .font(TypeScale.caption.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
            .foregroundStyle(Ink.secondary)
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.send)
            .background(Ink.wash, in: Capsule())
            .contentShape(Capsule().inset(by: -4))
        }
        .disabled(models.isEmpty)
        .accessibilityLabel("Chọn model")
    }

    private var sendButton: some View {
        Button {
            if chat.busy { chat.stop() } else { chat.send() }
        } label: {
            ZStack {
                Circle().fill(chat.busy || canSend ? Palette.accent : Ink.faint)
                Image(systemName: chat.busy ? "stop.fill" : "arrow.up")
                    .font(.system(size: chat.busy ? 13 : 16, weight: .bold))
                    .foregroundStyle(chat.busy || canSend ? Palette.onAccent : Ink.tertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: Size.send, height: Size.send)
            .contentShape(Circle().inset(by: -4))
        }
        .buttonStyle(PressScaleStyle(scale: 0.92))
        .disabled(!chat.busy && !canSend)
        .animation(Motion.snappy, value: canSend)
        .animation(Motion.snappy, value: chat.busy)
        .accessibilityLabel(chat.busy ? "Dừng" : "Gửi")
    }
}

/// Máy ảnh (hoặc thư viện khi chạy trên simulator không có camera).
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9) {
                parent.onImage(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
