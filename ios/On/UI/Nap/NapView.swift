import OnCore
import PhotosUI
import SwiftUI
import UIKit

private struct NapImage: Identifiable {
    let id = UUID()
    let thumb: UIImage
    let jpeg: Data
}

/// Nạp kiến thức: chụp/chọn nhiều ảnh vở hoặc đề → tải từng ảnh lên → job `nap` → theo dõi.
struct NapView: View {
    let model: AppModel
    private let kit = DeKit.shared

    @State private var kieu = "vo"
    @State private var anh: [NapImage] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var ghiChu = ""
    @State private var showPhotos = false
    @State private var showCamera = false
    @State private var hoiXoaHet = false
    @State private var dangGui = false
    @State private var daTai = 0
    @State private var loi: String?
    @State private var khoiTao = false
    /// Ảnh đã tải lên (theo id ảnh): gửi lại sau lỗi mạng thì không tải lại từ đầu.
    @State private var daUp: [UUID: String] = [:]

    private static let toiDa = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Chụp vở hoặc đề mới. Bot sẽ chép lại nguyên văn, tự giải lại và xếp vào đúng dạng bài.")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Picker("Loại", selection: $kieu) {
                    Text("Vở ghi").tag("vo")
                    Text("Đề thi").tag("de")
                }
                .pickerStyle(.segmented)

                anhCard
                ghiChuCard
                modelRow
                if let loi { ErrorLine(text: loi) }

                muclucCard
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle("Nạp đề, vở")
        .deScreen(large: true)
        .photosPicker(isPresented: $showPhotos, selection: $picked, maxSelectionCount: max(1, Self.toiDa - anh.count), matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in Task { await them(data) } }
                .ignoresSafeArea()
        }
        .onChange(of: picked) { _, items in loadPicked(items) }
        .task {
            await kit.loadMucLuc(model: model)
            guard !khoiTao else { return }
            khoiTao = true
            if model.options.mock { seedMock() }
        }
    }

    // MARK: Ảnh

    private var anhCard: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                SectionLabel(text: "Ảnh: \(anh.count)/\(Self.toiDa)")
                Spacer()
                if !anh.isEmpty {
                    Button("Xóa hết") { hoiXoaHet = true }
                        .font(TypeScale.caption.weight(.semibold))
                        .foregroundStyle(Ink.secondary)
                        .frame(minHeight: Size.tap)
                        .contentShape(Rectangle())
                        .confirmationDialog("Xóa hết \(anh.count) ảnh đã chọn?", isPresented: $hoiXoaHet, titleVisibility: .visible) {
                            Button("Xóa hết", role: .destructive) {
                                withAnimation(Motion.smooth) { anh = []; daUp = [:] }
                            }
                            Button("Giữ lại", role: .cancel) {}
                        }
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: Space.s)], spacing: Space.s) {
                ForEach(anh) { a in
                    Image(uiImage: a.thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 118)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                withAnimation(Motion.snappy) { anh.removeAll { $0.id == a.id } }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(Palette.paper, Palette.ink.opacity(0.75))
                            }
                            .frame(width: Size.tap, height: Size.tap)
                            .contentShape(Rectangle())
                            .accessibilityLabel("Bỏ ảnh")
                        }
                        .transition(.scale.combined(with: .opacity))
                }
                if anh.count < Self.toiDa { addTile }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deCard()
        .animation(Motion.smooth, value: anh.count)
    }

    private var addTile: some View {
        Menu {
            Button { showCamera = true } label: { Label("Chụp ảnh", systemImage: "camera") }
            Button { showPhotos = true } label: { Label("Chọn từ thư viện", systemImage: "photo.on.rectangle") }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "plus").font(.system(size: 22, weight: .regular)).accessibilityHidden(true)
                Text(anh.isEmpty ? "Thêm ảnh" : "Thêm").font(TypeScale.caption)
            }
            .foregroundStyle(Palette.accent)
            .frame(maxWidth: .infinity)
            .frame(height: 118)
            .background(Palette.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                .strokeBorder(Palette.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
        }
        .accessibilityLabel("Thêm ảnh")
    }

    private var ghiChuCard: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            SectionLabel(text: "Ghi chú (không bắt buộc)")
            TextField(kieu == "vo" ? "Ví dụ: vở bài 17, hàm số bậc hai" : "Ví dụ: đề giữa kỳ trường khác", text: $ghiChu, axis: .vertical)
                .font(TypeScale.body)
                .lineLimit(1...4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deCard()
    }

    private var modelRow: some View {
        HStack {
            Text("Xử lý bằng").font(TypeScale.body)
            Spacer()
            Menu {
                ForEach(model.napModels) { m in
                    Button {
                        model.settings.modelNap = m.id
                        Haptics.select()
                    } label: {
                        if m.id == model.napModelID { Label(m.ten, systemImage: "checkmark") } else { Text(m.ten) }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(model.napModels.first(where: { $0.id == model.napModelID })?.ten ?? "Model")
                        .font(TypeScale.caption.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(Ink.secondary)
                .padding(.horizontal, Space.m)
                .frame(height: Size.send)
                .background(Ink.wash, in: Capsule())
                .frame(minHeight: Size.tap)
                .contentShape(Rectangle())
            }
            .disabled(model.napModels.isEmpty)
        }
        .deCard(padding: Space.m)
    }

    // MARK: Mục lục kiến thức thi

    private var muclucCard: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Mục lục kiến thức thi")
            Button {
                Haptics.tap()
                model.open(.mucLuc)
            } label: {
                HStack(spacing: Space.m) {
                    VStack(alignment: .leading, spacing: 3) {
                        if let d = kit.mucluc {
                            Text("\(d.chuong.count) chương, \(d.soDang) dạng")
                                .font(TypeScale.headline)
                                .foregroundStyle(Palette.ink)
                            HStack(spacing: 5) {
                                VangStar()
                                Text("\(d.soVang) dạng vàng đáng ôn trước")
                                    .font(TypeScale.callout)
                                    .foregroundStyle(Palette.accent)
                            }
                        } else {
                            Text(kit.muclucLoi ?? "Đang tải…")
                                .font(TypeScale.callout)
                                .foregroundStyle(Ink.secondary)
                        }
                        Text("Đây là phần bot dùng để biết chương, dạng và phạm vi thi.")
                            .font(TypeScale.caption)
                            .foregroundStyle(Ink.tertiary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.tertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .deCard()
            }
            .buttonStyle(PressScaleStyle(scale: 0.985))
        }
    }

    private var bottomBar: some View {
        Button { Task { await gui() } } label: {
            HStack(spacing: Space.s) {
                if dangGui { ProgressView().tint(Palette.onAccent) }
                Text(dangGui ? "Đang tải ảnh \(daTai)/\(anh.count)" : "Gửi \(anh.count) ảnh")
                    .contentTransition(.numericText())
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(anh.isEmpty || dangGui)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
        .background(Palette.paper.opacity(0.94).ignoresSafeArea(edges: .bottom))
    }

    // MARK: Hành động

    private func loadPicked(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        picked = []
        Task {
            for item in items {
                guard anh.count < Self.toiDa, let data = try? await item.loadTransferable(type: Data.self) else { continue }
                await them(data)
            }
        }
    }

    private func them(_ data: Data) async {
        guard anh.count < Self.toiDa else { return }
        let prepared = await Task.detached(priority: .userInitiated) { ImageTools.prepare(data) }.value
        guard let prepared, let thumb = UIImage(data: prepared.thumbJPEG) else { return }
        withAnimation(Motion.smooth) { anh.append(NapImage(thumb: thumb, jpeg: prepared.jpeg)) }
    }

    private func gui() async {
        guard !anh.isEmpty else { return }
        dangGui = true
        daTai = 0
        loi = nil
        defer { dangGui = false }
        do {
            var ids: [String] = []
            for a in anh {
                if let id = daUp[a.id] {
                    ids.append(id)
                } else {
                    let id = try await model.transport.upload(jpeg: a.jpeg)
                    daUp[a.id] = id
                    ids.append(id)
                }
                withAnimation(Motion.snappy) { daTai += 1 }
            }
            let ten = (kieu == "vo" ? "Nạp vở" : "Nạp đề") + ", \(ids.count) ảnh"
            let run = try await kit.start(.nap(model: model.napModelID, anh: ids, ghiChu: ghiChu, kieu: kieu), ten: ten, model: model)
            Haptics.tap()
            anh = []
            daUp = [:]
            ghiChu = ""
            model.open(.job(run.id))
        } catch {
            withAnimation { loi = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
        }
    }

    /// Chụp ảnh mock: ba trang vở giả.
    private func seedMock() {
        for i in 0..<3 {
            let size = CGSize(width: 240, height: 300)
            let img = UIGraphicsImageRenderer(size: size).image { ctx in
                UIColor(red: 0.98, green: 0.97, blue: 0.93, alpha: 1).setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                UIColor(red: 0.45, green: 0.55, blue: 0.75, alpha: 0.5).setStroke()
                for y in stride(from: 40, to: 300, by: 22) {
                    let p = UIBezierPath()
                    p.move(to: CGPoint(x: 14, y: y)); p.addLine(to: CGPoint(x: 226, y: y)); p.lineWidth = 1; p.stroke()
                }
                UIColor(red: 0.12, green: 0.2, blue: 0.5, alpha: 0.8).setStroke()
                let sc = UIBezierPath()
                sc.move(to: CGPoint(x: 24, y: 70 + CGFloat(i) * 6))
                sc.addCurve(to: CGPoint(x: 210, y: 70 + CGFloat(i) * 6), controlPoint1: CGPoint(x: 80, y: 20), controlPoint2: CGPoint(x: 150, y: 120))
                sc.lineWidth = 2; sc.stroke()
                for k in 0..<5 {
                    let l = UIBezierPath()
                    l.move(to: CGPoint(x: 24, y: 110 + CGFloat(k) * 22))
                    l.addLine(to: CGPoint(x: 24 + CGFloat(120 + (k * 37 + i * 23) % 80), y: 110 + CGFloat(k) * 22))
                    l.lineWidth = 1.6; l.stroke()
                }
            }
            if let jpeg = img.jpegData(compressionQuality: 0.7) { anh.append(NapImage(thumb: img, jpeg: jpeg)) }
        }
        ghiChu = "Vở bài 17: hàm số bậc hai"
    }
}
