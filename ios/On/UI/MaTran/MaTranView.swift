import OnCore
import SwiftUI

/// Ma trận đề: chương × (TN, Đ/S, TLN, TL) theo số lần ra trong ĐỀ THẬT, tô đậm theo tần suất.
struct MaTranView: View {
    let model: AppModel
    private let kit = DeKit.shared
    @State private var expanded: Set<String> = []
    @State private var chiTrongTam = false
    @State private var applied = false
    @State private var thatBai = false
    /// Bề rộng ô số: co giãn theo cỡ chữ để số không bị cắt.
    @ScaledMetric(relativeTo: .subheadline) private var cellW: CGFloat = 40

    private var matran: MaTran? { kit.matran }
    private var vang: Set<String> { kit.vang(model.goi) }

    private var hang: [MaTranHang] {
        guard let m = matran else { return [] }
        return chiTrongTam ? m.hang.filter { $0.phamVi == "trong_tam" } : m.hang
    }

    private var cot: [String] { matran?.cot ?? MaTran.cotMacDinh }

    private var maxCell: Int {
        max(1, hang.flatMap { h in h.dang.flatMap { d in cot.map { d.dem($0) } } }.max() ?? 1)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                intro
                Picker("Phạm vi", selection: $chiTrongTam.animation(Motion.smooth)) {
                    Text("Tất cả chương").tag(false)
                    Text("Chỉ trọng tâm").tag(true)
                }
                .pickerStyle(.segmented)

                if matran == nil {
                    if thatBai {
                        VStack(spacing: Space.m) {
                            ErrorLine(text: "Không tải được ma trận. Kiểm tra kết nối tới máy chủ.")
                            Button("Thử lại") { Task { await tai() } }
                                .buttonStyle(QuietButtonStyle(compact: true))
                        }
                        .padding(.top, Space.l)
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, Space.xxl)
                    }
                } else {
                    grid
                    legend
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle("Ma trận đề")
        .deScreen()
        .task {
            await tai()
            if !applied {
                applied = true
                if model.options.mock, model.options.screen == .matran { expanded = ["C5"] }
            }
        }
    }

    private func tai() async {
        thatBai = false
        await kit.loadMaTran(model: model)
        await kit.loadMucLuc(model: model)
        thatBai = kit.matran == nil
    }

    // MARK: Phần tử

    private var intro: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Dạng nào hay ra?")
                .font(TypeScale.largeTitle)
                .foregroundStyle(Palette.ink)
            Text("Số câu của mỗi dạng trong đề kiểm tra thật, chia theo loại câu. Chạm một chương để xem từng dạng.")
                .font(TypeScale.callout)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var grid: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Chương")
                    .font(TypeScale.micro)
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(Ink.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(cot, id: \.self) { l in
                    Text(l == "DS" ? "Đ/S" : l)
                        .font(TypeScale.micro)
                        .foregroundStyle(Ink.secondary)
                        .frame(width: cellW)
                }
                Color.clear.frame(width: 16)
            }
            .padding(.bottom, Space.s)
            Rectangle().fill(Palette.rule).frame(height: Stroke.hairline)

            ForEach(Array(hang.enumerated()), id: \.element.id) { i, h in
                if i > 0 { Rectangle().fill(Palette.rule.opacity(0.6)).frame(height: Stroke.hairline) }
                row(h)
                if expanded.contains(h.cd) { dangList(h) }
            }

            Rectangle().fill(Palette.rule).frame(height: Stroke.hairline)
            totals
        }
        .deCard(padding: Space.m)
        .animation(Motion.smooth, value: expanded)
    }

    private func row(_ h: MaTranHang) -> some View {
        let open = expanded.contains(h.cd)
        return Button {
            Haptics.select()
            withAnimation(Motion.smooth) {
                if open { expanded.remove(h.cd) } else { expanded.insert(h.cd) }
            }
        } label: {
            HStack(spacing: 4) {
                scopeDot(h.phamVi)
                    .padding(.trailing, 4)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(h.cd).font(TypeScale.headline).foregroundStyle(Palette.ink)
                        let n = h.dang.filter { vang.contains($0.ma) }.count
                        if n > 0 {
                            HStack(spacing: 2) { VangStar(size: 9); Text("\(n)").font(TypeScale.micro).foregroundStyle(Palette.accent) }
                        }
                    }
                    Text(h.ten)
                        .font(.caption2)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(cot, id: \.self) { l in heat(h.dem(l), height: 34, max: maxCell * 4) }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Ink.tertiary)
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .frame(width: 16)
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(h.cd) \(h.ten), \(PhamViTen.ten(h.phamVi))")
        .accessibilityValue(cot.map { "\($0 == "DS" ? "Đ/S" : $0) \(h.dem($0)) câu" }.joined(separator: ", "))
        .accessibilityHint(open ? "Thu gọn" : "Xem từng dạng")
    }

    private func dangList(_ h: MaTranHang) -> some View {
        VStack(spacing: 0) {
            ForEach(h.dang) { d in
                Button {
                    Haptics.tap()
                    model.open(.dang(d.ma))
                } label: {
                    HStack(spacing: 4) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(d.ma)
                                    .font(TypeScale.mono)
                                    .foregroundStyle(Palette.accent)
                                if vang.contains(d.ma) { VangStar() }
                                if let pv = d.phamVi, pv != h.phamVi { PhamViChip(phamVi: pv) }
                            }
                            Text(d.ten)
                                .font(TypeScale.caption)
                                .foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 14)
                        ForEach(cot, id: \.self) { l in heat(d.dem(l), height: 26, max: maxCell) }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Ink.faint)
                            .frame(width: 16)
                    }
                    .padding(.vertical, 5)
                    .frame(minHeight: Size.tap)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle(scale: 0.99))
                .accessibilityLabel("\(d.ma) \(d.ten)")
                .accessibilityHint("Mở dạng này")
            }
        }
        .padding(.bottom, Space.s)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var totals: some View {
        HStack(spacing: 4) {
            Text("Tổng số câu")
                .font(TypeScale.calloutStrong)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(cot, id: \.self) { l in
                let n = hang.reduce(0) { $0 + $1.dem(l) }
                Text("\(n)")
                    .font(TypeScale.number)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: Double(n)))
                    .animation(Motion.smooth, value: n)
                    .frame(width: cellW)
            }
            Color.clear.frame(width: 16)
        }
        .padding(.top, Space.s)
        .padding(.bottom, 2)
    }

    /// Ô nhiệt: màu nhấn đậm dần theo căn bậc hai của số câu.
    private func heat(_ n: Int, height: CGFloat, max top: Int) -> some View {
        let t = n == 0 ? 0 : Swift.min(1, sqrt(Double(n) / Double(Swift.max(top, 1))))
        let alpha = n == 0 ? 0.0 : 0.14 + 0.78 * t
        return ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(n == 0 ? Ink.wash : Palette.accent.opacity(alpha))
            Text(n == 0 ? "·" : "\(n)")
                .font(TypeScale.number)
                .foregroundStyle(n == 0 ? Ink.tertiary : (alpha > 0.55 ? Palette.onAccent : Palette.ink))
                .contentTransition(.numericText(value: Double(n)))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(width: cellW, height: height)
        .animation(Motion.smooth, value: n)
        .accessibilityHidden(true)
    }

    private func scopeDot(_ pv: String) -> some View {
        Group {
            switch pv {
            case "trong_tam": Circle().fill(Palette.accent)
            case "cu": Circle().strokeBorder(Ink.secondary, lineWidth: 1.5)
            default: Circle().strokeBorder(Ink.faint, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
            }
        }
        .frame(width: 10, height: 10)
        .accessibilityHidden(true)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.l) {
                HStack(spacing: 6) { scopeDot("trong_tam"); legendText("Trọng tâm") }
                HStack(spacing: 6) { scopeDot("cu"); legendText("Đã thi giữa kỳ") }
                HStack(spacing: 5) { VangStar(); legendText("Dạng vàng 80/20") }
            }
            HStack(spacing: 6) {
                legendText("Ít")
                LinearGradient(colors: [Palette.accent.opacity(0.14), Palette.accent.opacity(0.92)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 72, height: 8)
                    .clipShape(Capsule())
                legendText("Nhiều câu")
            }
        }
        .padding(.horizontal, Space.xs)
    }

    private func legendText(_ s: String) -> some View {
        Text(s).font(TypeScale.caption).foregroundStyle(Ink.secondary)
    }

    private var bottomBar: some View {
        Button {
            Haptics.tap()
            model.open(.taoDe)
        } label: {
            Label("Tạo đề", systemImage: "wand.and.stars")
        }
        .buttonStyle(PrimaryButtonStyle())
        .padding(.horizontal, Space.l)
        .padding(.top, Space.s)
        .padding(.bottom, Space.s)
        .background(Palette.paper.opacity(0.94).ignoresSafeArea(edges: .bottom))
    }
}
