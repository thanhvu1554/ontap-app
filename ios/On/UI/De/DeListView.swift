import OnCore
import SwiftUI

/// Đề của tôi: job đang chạy ở đầu, rồi danh sách đề (đề mẫu và đề do Claude sinh).
struct DeListView: View {
    let model: AppModel
    private let kit = DeKit.shared
    @State private var tinhTrang: [String: Status] = [:]
    @State private var pdf = DePDFXuat()

    enum Status {
        case dangLam(daLam: Int, conLai: Double)
        case daNop(diem: Double, toiDa: Double)
    }

    private var ds: [DeTomTat] {
        (model.goi?.de ?? []).sorted { ($0.taoLuc ?? 0, $0.id) > ($1.taoLuc ?? 0, $1.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Đề của tôi")
                        .font(TypeScale.largeTitle)
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    Button {
                        Haptics.tap()
                        model.open(.taoDe)
                    } label: { Label("Tạo đề", systemImage: "plus") }
                        .buttonStyle(PrimaryButtonStyle(compact: true))
                }

                if !kit.runs.isEmpty {
                    VStack(alignment: .leading, spacing: Space.s) {
                        SectionLabel(text: "Đang làm")
                        ForEach(kit.runs) { run in jobCard(run) }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                VStack(alignment: .leading, spacing: Space.s) {
                    SectionLabel(text: "Đề · \(ds.count)")
                    if ds.isEmpty {
                        HStack(spacing: Space.s) {
                            if model.goi == nil && model.connection != .offline { ProgressView() }
                            Text(emptyText)
                                .font(TypeScale.callout)
                                .foregroundStyle(Ink.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .deCard()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(ds.enumerated()), id: \.element.id) { i, d in
                                if i > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline).padding(.leading, 56) }
                                deRow(d)
                            }
                        }
                        .deCard(padding: 0)
                    }
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xl)
            .animation(Motion.smooth, value: kit.runs.count)
        }
        .scrollIndicators(.hidden)
        .refreshable { await model.refreshBundle() }
        .navigationTitle("Đề của tôi")
        .deScreen()
        .task {
            await kit.adoptRunning(model: model)
            napTinhTrang()
        }
        .onChange(of: model.goi?.de.count) { _, _ in napTinhTrang() }
        .dePDF(pdf)
    }

    private var emptyText: String {
        if model.goi != nil { return "Chưa có đề nào. Bấm \"Tạo đề\" để sinh đề đầu tiên." }
        return model.connection == .offline
            ? "Không kết nối được máy chủ. Kéo xuống để thử lại."
            : "Đang tải…"
    }

    private func napTinhTrang() {
        guard !model.options.mock else { return }
        var out: [String: Status] = [:]
        for d in model.goi?.de ?? [] {
            guard let s = LamBaiStore.load(d.id) else { continue }
            if s.daNop, let diem = s.diem, let td = s.toiDa {
                out[d.id] = .daNop(diem: diem, toiDa: td)
            } else if !s.daNop {
                out[d.id] = .dangLam(daLam: s.dap.values.filter { !$0.trong }.count, conLai: s.conLai)
            }
        }
        tinhTrang = out
    }

    // MARK: Phần tử

    private func jobCard(_ run: JobRun) -> some View {
        Button {
            Haptics.tap()
            model.open(.job(run.id))
        } label: {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack {
                    Text(run.ten).font(TypeScale.headline).foregroundStyle(Palette.ink).lineLimit(1)
                    Spacer()
                    switch run.state {
                    case .xong: Label("Xong", systemImage: "checkmark").font(TypeScale.caption.weight(.semibold)).foregroundStyle(Palette.dung)
                    case .loi: Label("Lỗi", systemImage: "exclamationmark").font(TypeScale.caption.weight(.semibold)).foregroundStyle(Palette.sai)
                    default:
                        Text("\(Int(run.phanTram))%")
                            .font(TypeScale.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Ink.secondary)
                            .contentTransition(.numericText(value: run.phanTram))
                    }
                }
                if run.dangChay {
                    InkBar(value: run.phanTram, active: true, height: 6)
                    Text(run.state == .cho ? "Đang chờ máy chủ" : run.buoc)
                        .font(TypeScale.caption).foregroundStyle(Ink.secondary).lineLimit(1)
                } else if run.state == .xong {
                    Text(run.deID != nil ? "Chạm để làm bài" : (run.tomTat ?? "Đã xong")).font(TypeScale.caption).foregroundStyle(Ink.secondary).lineLimit(1)
                } else {
                    Text(run.loi ?? "").font(TypeScale.caption).foregroundStyle(Palette.sai).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .deCard()
        }
        .buttonStyle(PressScaleStyle(scale: 0.985))
        .contextMenu {
            if !run.dangChay {
                Button(role: .destructive) { kit.dismiss(run) } label: { Label("Ẩn khỏi danh sách", systemImage: "eye.slash") }
            }
        }
    }

    private func deRow(_ d: DeTomTat) -> some View {
        HStack(spacing: 0) {
            Button {
                Haptics.tap()
                model.open(.lamBai(d.id))
            } label: {
                HStack(spacing: Space.m) {
                    ZStack {
                        RoundedRectangle(cornerRadius: Radius.m, style: .continuous).fill(Palette.accent.opacity(0.12))
                        Image(systemName: d.nguon == "tay" ? "doc.text" : "sparkles")
                            .font(.system(size: 17, weight: .regular))
                            .foregroundStyle(Palette.accent)
                    }
                    .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(d.ten)
                            .font(TypeScale.body.weight(.medium))
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(3)
                        HStack(spacing: 6) {
                            Text("\(d.soCau) câu · \(d.thoiGian) phút")
                            if let ts = d.taoLuc, ts > 0 { Text("·"); Text(Self.ngay(ts)) } else { Text("·"); Text("Đề mẫu") }
                        }
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                        if let st = tinhTrang[d.id] { statusLine(st) }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Ink.tertiary)
                }
                .padding(.vertical, Space.m)
                .padding(.leading, Space.m)
                .padding(.trailing, Space.s)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            XuatPDFMenu(xuat: pdf, model: model, deID: d.id)
                .foregroundStyle(Ink.secondary)
                .frame(width: 44, height: 44)
                .padding(.trailing, Space.xs)
        }
        .contextMenu {
            ForEach(DePDFKieu.allCases) { k in
                Button {
                    Task { await pdf.xuat(k, deID: d.id, de: nil, model: model) }
                } label: { Label("Xuất PDF: \(k.nhan)", systemImage: "square.and.arrow.up") }
            }
        }
    }

    @ViewBuilder
    private func statusLine(_ st: Status) -> some View {
        switch st {
        case .dangLam(let n, let conLai):
            Text("Đang làm dở · \(n) câu · còn \(SoVN.dongHo(conLai))")
                .font(TypeScale.caption.weight(.semibold)).foregroundStyle(Palette.accent).monospacedDigit()
        case .daNop(let diem, let toiDa):
            Text("Đã làm · \(SoVN.diem(diem))/\(SoVN.diem(toiDa)) điểm")
                .font(TypeScale.caption.weight(.semibold)).foregroundStyle(Palette.dung).monospacedDigit()
        }
    }

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.dateFormat = "d/M"
        return f
    }()

    private static func ngay(_ ts: Int64) -> String {
        dayFormat.string(from: Date(timeIntervalSince1970: Double(ts) / 1000))
    }
}
