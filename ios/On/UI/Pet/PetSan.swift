import SwiftUI

/// Sân của pet ở đầu trang chủ: cảnh nền, pet cử động, bong bóng nói, nút cho ăn và trang trí.
/// Chạm vào pet để xoa đầu.
struct PetSan: View {
    let model: AppModel
    @State private var kho = PetKho.shared
    @State private var hanhDong = PetHanhDong.thuong
    @State private var loi: String?
    @State private var thuTu = Int.random(in: 0..<100)
    @State private var moTu = false
    @State private var hen: Task<Void, Never>?

    private var khuya: Bool {
        let g = Calendar.current.component(.hour, from: Date())
        return (g >= 23 || g < 5) && !model.options.mock
    }

    private var soCa: Int { kho.soCa(model.attemptTimes) }

    var body: some View {
        PetView(cauHinh: kho.cauHinh, hanhDong: hanhDong, coCanh: true, tiLe: 0.64)
            .frame(height: 320)
            .contentShape(Rectangle())
            .onTapGesture { xoa() }
            .overlay(alignment: .top) { bongBong }
            .overlay(alignment: .bottom) { thanhNut }
            .clipShape(KhungPixel(p: 5, bac: 3))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(kho.cauHinh.ten), cấp \(kho.cap)")
            .accessibilityAction(named: "Xoa đầu") { xoa() }
            .onAppear {
                if model.options.mock { kho.dungMau() }
                hanhDong = khuya ? .ngu : .thuong
                if loi == nil { loi = cauChao }
                if model.options.screen == .pet { moTu = true }
            }
            .sheet(isPresented: $moTu) {
            Group { PetTuDo(kho: kho)
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
    }

    // MARK: Lời nói

    private var bongBong: some View {
        ZStack {
            if let loi {
                Text(loi)
                    .font(.on(.callout, design: .monospaced, weight: .bold))
                    .foregroundStyle(PetVe.muc)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, 10)
                    .background(Color.white, in: KhungPixel())
                    .overlay(alignment: .bottom) {
                        MuiNhon().fill(Color.white).frame(width: 18, height: 10).offset(y: 9)
                    }
                    .id(loi)
                    .transition(.scale(scale: 0.7, anchor: .bottom).combined(with: .opacity))
            }
        }
        .padding(.top, Space.l)
        .padding(.horizontal, Space.xl)
        .allowsHitTesting(false)
    }

    private var cauChao: String {
        if khuya { return "Khuya rồi, mai học tiếp nha." }
        let ds = cacCau
        return ds[thuTu % ds.count]
    }

    private var cacCau: [String] {
        var ds = ["Hôm nay ôn gì đây?", "In đề ra làm đi, tớ ngồi canh cho.", "Làm một câu là tớ có một con cá.", "Câu nào khó thì hỏi bot nha."]
        if let n = model.ngayConLai, n > 0 { ds.append("Còn \(n) ngày nữa thi.") }
        if soCa > PetKho.caTang { ds.append("Nay làm nhiều ghê, có \(soCa) con cá kìa.") }
        return ds
    }

    // MARK: Nút

    private var thanhNut: some View {
        HStack(spacing: Space.s) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(kho.cauHinh.ten), cấp \(kho.cap)")
                    .font(.on(.footnote, design: .monospaced, weight: .bold))
                    .foregroundStyle(PetVe.muc)
                    .lineLimit(1)
                Rectangle().fill(PetVe.muc.opacity(0.15))
                    .frame(width: 84, height: 6)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Color(hex: 0xF0506E)).frame(width: max(6, 84 * CGFloat(kho.tienCap)))
                    }
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.tap)
            .background(Color.white.opacity(0.88), in: KhungPixel())
            .animation(Motion.pop, value: kho.xp)
            Spacer(minLength: 0)
            Button { choAn() } label: {
                HStack(spacing: 6) {
                    PetVat(ten: "vat_ca", px: 1.5).frame(width: 24, height: 15)
                    Text("\(soCa)")
                        .font(TypeScale.calloutStrong.monospacedDigit())
                        .contentTransition(.numericText())
                }
                .foregroundStyle(PetVe.muc)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Size.tap)
                .background(Color.white.opacity(0.88), in: KhungPixel())
            }
            .buttonStyle(PressScaleStyle(scale: 0.9))
            .accessibilityLabel("Cho ăn, còn \(soCa) con cá")
            Button {
                Haptics.tap()
                moTu = true
            } label: {
                Ico(.wand, size: 20, weight: .semibold)
                    .foregroundStyle(PetVe.muc)
                    .frame(width: Size.tap, height: Size.tap)
                    .background(Color.white.opacity(0.88), in: KhungPixel())
            }
            .buttonStyle(PressScaleStyle(scale: 0.9))
            .accessibilityLabel("Trang trí")
        }
        .padding(Space.m)
    }

    // MARK: Hành động

    private func xoa() {
        Haptics.tap()
        thuTu += 1
        dien(.vui(moc: Date().timeIntervalSinceReferenceDate), cauChao)
    }

    private func choAn() {
        guard soCa > 0 else {
            Haptics.fail()
            noi("Hết cá rồi, làm một câu là có thêm.")
            return
        }
        Haptics.select()
        let len = withAnimation(Motion.pop) { kho.choAn() }
        let cau = len ? "Lên cấp \(kho.cap)! Xem đồ mới đi." : "Măm măm. Còn \(kho.conLenCap) con nữa lên cấp."
        dien(.an(moc: Date().timeIntervalSinceReferenceDate), cau)
        if len { Haptics.ok() }
    }

    private func noi(_ s: String) {
        withAnimation(Motion.pop) { loi = s }
    }

    /// Diễn một hành động rồi về lại bình thường (hoặc ngủ tiếp nếu khuya).
    private func dien(_ h: PetHanhDong, _ s: String) {
        hanhDong = h
        noi(s)
        hen?.cancel()
        hen = Task {
            try? await Task.sleep(for: .seconds(1.6))
            if Task.isCancelled { return }
            hanhDong = khuya ? .ngu : .thuong
        }
    }
}

/// Mũi của bong bóng nói: bậc thang nhỏ dần.
private struct MuiNhon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let b = r.height / 3
        for i in 0..<3 {
            let nua = r.width / 2 * (1 - CGFloat(i) / 3)
            p.addRect(CGRect(x: r.midX - nua, y: r.minY + CGFloat(i) * b, width: nua * 2, height: b + 0.2))
        }
        return p
    }
}
