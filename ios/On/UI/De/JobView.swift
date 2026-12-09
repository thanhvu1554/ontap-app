import OnCore
import SwiftUI

/// Theo dõi một job (sinh đề hoặc nạp kiến thức): thanh mực loang, bước đang làm, chip suy nghĩ mờ dần, kết quả.
struct JobView: View {
    let model: AppModel
    let jobID: String
    private let kit = DeKit.shared

    var body: some View {
        Group {
            if let run = kit.run(id: jobID) {
                JobBody(model: model, run: run)
            } else {
                VStack(spacing: Space.m) {
                    Image(systemName: "questionmark.circle").font(.system(size: 34)).foregroundStyle(Ink.tertiary)
                        .accessibilityHidden(true)
                    Text("Không còn theo dõi job này.").font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    Button("Về Đề của tôi") {
                        model.path.removeAll { $0 == .job(jobID) }
                        model.open(.de)
                    }
                    .buttonStyle(QuietButtonStyle(compact: true))
                }
                .padding(Space.xl)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("Đang làm")
        .deScreen()
    }
}

private struct JobBody: View {
    let model: AppModel
    let run: JobRun

    private var tieuDe: String {
        switch run.state {
        case .xong: return run.loai == "ra_de" ? "Đề đã sẵn sàng" : "Đã nạp xong"
        case .loi: return "Chưa xong"
        default: return run.loai == "ra_de" ? "Đang sinh đề" : "Đang nạp kiến thức"
        }
    }

    var body: some View {
        // Nội dung căn giữa theo chiều dọc (không dồn lên đầu rồi để trống phía dưới).
        GeometryReader { geo in
            ScrollView {
                content
                    .padding(.horizontal, Space.xl)
                    .padding(.vertical, Space.xxl)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollIndicators(.hidden)
            .animation(Motion.smooth, value: run.state)
        }
    }

    private var content: some View {
        VStack(spacing: Space.xl) {
                badge
                VStack(spacing: Space.xs) {
                    Text(tieuDe)
                        .font(TypeScale.largeTitle)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .contentTransition(.opacity)
                        .accessibilityAddTraits(.isHeader)
                    Text(run.ten)
                        .font(TypeScale.callout)
                        .foregroundStyle(Ink.secondary)
                        .multilineTextAlignment(.center)
                }
                switch run.state {
                case .cho, .chay: progress
                case .xong: done
                case .loi: failed
                }
        }
    }

    // MARK: Dấu hiệu

    private var badge: some View {
        ZStack {
            Circle().fill(color.opacity(0.12))
            switch run.state {
            case .xong:
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Palette.dung)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            case .loi:
                Image(systemName: "exclamationmark")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Palette.sai)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            default:
                ParabolaMark(lineWidth: 3.5)
                    .frame(width: 40, height: 32)
                    .transition(.opacity)
            }
        }
        .frame(width: 84, height: 84)
        .accessibilityHidden(true)
    }

    private var color: Color {
        switch run.state {
        case .xong: return Palette.dung
        case .loi: return Palette.sai
        default: return Palette.accent
        }
    }

    // MARK: Đang chạy

    private var progress: some View {
        VStack(spacing: Space.l) {
            VStack(spacing: Space.s) {
                InkBar(value: run.phanTram, active: true, height: 10)
                HStack {
                    Text(run.state == .cho ? waiting : run.buoc)
                        .font(TypeScale.caption)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(1)
                        .contentTransition(.opacity)
                    Spacer()
                    Text("\(Int(run.phanTram))%")
                        .font(TypeScale.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Ink.secondary)
                        .contentTransition(.numericText(value: run.phanTram))
                }
            }
            if !run.thinks.isEmpty {
                VStack(spacing: 6) {
                    ForEach(Array(run.thinks.enumerated()), id: \.offset) { i, t in
                        let age = run.thinks.count - 1 - i
                        Text(t)
                            .font(TypeScale.caption)
                            .foregroundStyle(Ink.secondary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 26)
                            .background(Ink.wash, in: Capsule())
                            .opacity(max(0.25, 1 - Double(age) * 0.35))
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .animation(Motion.smooth, value: run.thinks)
            }
            TimelineView(.periodic(from: run.batDau, by: 1)) { tl in
                let s = Int(max(0, tl.date.timeIntervalSince(run.batDau)))
                Text("Đã chạy \(s / 60):\(String(format: "%02d", s % 60))")
                    .font(TypeScale.caption.monospacedDigit())
                    .foregroundStyle(Ink.tertiary)
            }
            Text("Có thể thoát ra: job vẫn chạy trên máy chủ và hiện ở đầu \"Đề của tôi\".")
                .font(TypeScale.caption)
                .foregroundStyle(Ink.tertiary)
                .multilineTextAlignment(.center)
        }
    }

    private var waiting: String {
        if let n = run.viTri, n > 0 { return "Đang xếp hàng · trước bạn còn \(n)" }
        return "Đang chờ máy chủ"
    }

    // MARK: Xong, lỗi

    private var done: some View {
        VStack(spacing: Space.m) {
            if let t = run.tomTat {
                Text(t)
                    .font(TypeScale.body)
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .deCard()
            }
            if let g = run.giay {
                Text("Mất \(Int(g.rounded())) giây")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
            }
            if let id = run.deID {
                Button {
                    replace(with: .lamBai(id))
                } label: { Label("Làm bài ngay", systemImage: "play.fill") }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Xem trong Đề của tôi") { replace(with: .de) }
                    .buttonStyle(QuietButtonStyle())
            } else {
                Button("Xong") { leave() }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var failed: some View {
        VStack(spacing: Space.m) {
            Text(run.loi ?? "Có lỗi không rõ.")
                .font(TypeScale.callout)
                .foregroundStyle(Palette.sai)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .deCard()
            Button("Quay lại") { leave() }
                .buttonStyle(QuietButtonStyle())
        }
    }

    /// Rời màn: job lỗi hoặc đã xong mà không có đề thì gỡ khỏi "Đang làm" cho gọn.
    private func leave() {
        model.path.removeAll { $0 == .job(run.id) }
        let r = run
        // Gỡ sau khi màn đã trượt đi, tránh nháy màn "Không còn theo dõi".
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            DeKit.shared.dismiss(r)
        }
    }

    private func replace(with route: Route) {
        model.path.removeAll { $0 == .job(run.id) }
        model.open(route)
    }
}
