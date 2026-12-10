import OnCore
import SwiftUI

private struct PhotoCredit: Decodable, Identifiable {
    var file: String
    var tacGia: String
    var link: String
    var id: String { file }

    static func load() -> [PhotoCredit] {
        guard let url = Bundle.main.url(forResource: "credits", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? OnJSON.decode([PhotoCredit].self, from: data) else { return [] }
        return list
    }

    var buoi: String {
        switch file {
        case "sang.jpg": return "Buổi sáng"
        case "chieu.jpg": return "Buổi chiều"
        case "toi.jpg": return "Buổi tối"
        case "khuya.jpg": return "Khuya"
        default: return file
        }
    }
}

/// Cài đặt: dữ liệu các môn, model mặc định, giao diện, tín dụng ảnh, nâng cao (máy chủ).
struct SettingsView: View {
    let model: AppModel
    @Bindable private var settings: AppSettings
    @State private var credits = PhotoCredit.load()
    @FocusState private var hostFocused: Bool
    /// Địa chỉ đã áp dụng cho kết nối; khác `settings.host` nghĩa là còn chữ gõ dở chưa áp dụng.
    @State private var appliedHost: String

    init(model: AppModel) {
        self.model = model
        self.settings = model.settings
        _appliedHost = State(initialValue: model.settings.host)
    }

    private func applyHost() {
        appliedHost = settings.host
        model.hostChanged()
    }

    @ViewBuilder
    private var cacMuc: some View {
            Section {
                ChonKieu(settings: settings)
                    .listRowInsets(EdgeInsets(top: Space.m, leading: Space.m, bottom: Space.m, trailing: Space.m))
                if ThemeState.shared.laVuon {
                    Toggle("Pet học cùng ở màn học", isOn: $settings.canhHoc)
                    Toggle("Tiếng động", isOn: $settings.tieng)
                    Toggle("Nhạc nền làng", isOn: $settings.nhacNen)
                }
                ChonMenu(nhan: "Sáng, tối", muc: [("system", "Theo hệ thống"), ("light", "Sáng"), ("dark", "Tối")], chon: $settings.theme)
            } header: { Text("Giao diện") } footer: {
                if ThemeState.shared.laVuon { Text("Đang nghe nhạc thì nhạc nền tự tắt, tiếng động nhỏ lại.") }
            }
            .listRowBackground(Palette.card)

            Section {
                ForEach(MonHoc.allCases) { m in
                    HStack(spacing: Space.m) {
                        MonBadge(sac: SacMon(m), size: 26)
                        Text(m.ten)
                        Spacer()
                        Text(trangThaiMon(m)).foregroundStyle(Ink.secondary).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: { Text("Dữ liệu các môn") } footer: {
                Text("Đổi môn ở màn chính hoặc ngăn kéo. Môn \"chờ dữ liệu\" sẽ tự mở khi máy chủ có đề/vở.")
            }
            .listRowBackground(Palette.card)

            Section {
                modelPicker("Chat", options: model.modelOptions?.chat ?? [], selection: $settings.modelChat)
                modelPicker("Ra đề", options: model.modelOptions?.raDe ?? [], selection: $settings.modelRaDe)
                modelPicker("Nạp đề, vở", options: model.modelOptions?.nap ?? [], selection: $settings.modelNap)
            } header: { Text("Model mặc định") } footer: {
                Text("Danh sách do máy chủ quyết định.")
            }
            .listRowBackground(Palette.card)

            Section {
                Toggle("Màn chào khi mở app", isOn: $settings.splashEnabled)
                Toggle("Rung nhẹ", isOn: $settings.haptics)
            } header: { Text("Khác") }
            .listRowBackground(Palette.card)

            Section {
                ForEach(credits) { c in
                    if let url = URL(string: c.link) {
                        Link(destination: url) {
                            HStack {
                                Text(c.buoi).foregroundStyle(Palette.ink)
                                Spacer()
                                Text(c.tacGia).foregroundStyle(Ink.secondary)
                                Ico(.arrowUpRight, size: 13.8, weight: .semibold).foregroundStyle(Ink.tertiary)
                            }
                        }
                    }
                }
            } header: { Text("Ảnh trên Unsplash") } footer: {
                Text("Ảnh màn chào do các nhiếp ảnh gia đăng trên Unsplash.")
            }
            .listRowBackground(Palette.card)

            Section {
                LabeledContent("Phiên bản") { Text(Self.version).monospacedDigit() }
                if let ban = CapNhatCard.banMoi(model.health), let u = URL(string: ban.url) {
                    Link("Cập nhật lên bản mới", destination: u)
                }
            } header: { Text("Về Ôn") }
            .listRowBackground(Palette.card)

            Section {
                HStack {
                    Text("Địa chỉ máy chủ")
                    TextField("mytv:8080", text: $settings.host)
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .focused($hostFocused)
                        .submitLabel(.done)
                        .onSubmit { applyHost() }
                        .foregroundStyle(Ink.secondary)
                }
                HStack(spacing: Space.s) {
                    Circle().fill(statusColor).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(statusText)
                        .foregroundStyle(Ink.secondary)
                    Spacer()
                    Button("Kết nối lại") {
                        hostFocused = false
                        applyHost()
                    }
                    .frame(minHeight: Size.tap)
                    .font(TypeScale.calloutStrong)
                }
                if let mem = model.health?.memMb {
                    LabeledContent("Bộ nhớ máy chủ") { Text("còn trống \(mem.free) trong \(mem.total) MB").monospacedDigit() }
                }
                if let c = model.health?.claude {
                    LabeledContent("Trợ lý") {
                        Text(c.busy ? (c.queue > 0 ? "Đang bận, \(c.queue) lượt đang chờ" : "Đang bận") : "Sẵn sàng")
                    }
                }
                if let v = model.health?.ver { LabeledContent("Phiên bản máy chủ") { Text(v).monospacedDigit() } }
            } header: { Text("Nâng cao") } footer: {
                Text("Chỉ cần đổi địa chỉ khi máy chủ chuyển sang chỗ khác.")
            }
            .listRowBackground(Palette.card)
    }

    var body: some View {
        Group {
            if ThemeState.shared.laVuon { List { cacMuc } } else { Form { cacMuc } }
        }
        .scrollContentBackground(.hidden)
        .background { NenVuon() }
        .navigationTitle("Cài đặt")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        // Gõ địa chỉ rồi bấm Quay lại mà chưa Xong: vẫn áp dụng, kẻo app dùng địa chỉ mới nhưng kết nối cũ.
        .onDisappear { if settings.host != appliedHost { applyHost() } }
    }

    private func modelPicker(_ title: String, options: [ModelOption], selection: Binding<String>) -> some View {
        let fallback = (options.first(where: { $0.macDinh == true }) ?? options.first)?.id ?? ""
        let current = options.contains(where: { $0.id == selection.wrappedValue }) ? selection.wrappedValue : fallback
        return ChonMenu(nhan: title, muc: options.map { ($0.id, $0.ten) },
                        chon: Binding(get: { current }, set: { selection.wrappedValue = $0 }))
        .disabled(options.isEmpty)
    }

    private func trangThaiMon(_ m: MonHoc) -> String {
        switch model.trangThai(m) {
        case .coDuLieu:
            let g = model.goiMon[m]
            return "\(g?.soDang ?? 0) dạng, \(g?.cauThat.count ?? 0) câu đề thật"
        case .trong: return "Chờ dữ liệu"
        case .loi: return "Chưa tải được"
        case .dangTai: return "Đang tải…"
        case .chuaTai: return "—"
        }
    }

    private var statusColor: Color {
        switch model.connection {
        case .online: return Palette.dung
        case .offline: return Palette.sai
        case .unknown: return Ink.faint
        }
    }

    private var statusText: String {
        switch model.connection {
        case .online: return "Đã kết nối"
        case .offline: return "Không kết nối được"
        case .unknown: return "Đang kiểm tra…"
        }
    }

    private static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        return "\(v) (\(b))"
    }
}
