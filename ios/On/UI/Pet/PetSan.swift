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
        PetView(cauHinh: kho.cauHinh, hanhDong: hanhDong, coCanh: true, tiLe: 0.56)
            .frame(height: 320)
            .contentShape(Rectangle())
            .onTapGesture { xoa() }
            .overlay(alignment: .top) { bongBong }
            .overlay(alignment: .bottom) { thanhNut }
            .clipShape(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(kho.cauHinh.ten), cấp \(kho.cap)")
            .accessibilityAction(named: "Xoa đầu") { xoa() }
            .onAppear {
                if model.options.mock { kho.dungMau() }
                hanhDong = khuya ? .ngu : .thuong
                if loi == nil { loi = cauChao }
                if model.options.screen == .pet { moTu = true }
            }
            .sheet(isPresented: $moTu) { PetTuDo(kho: kho) }
    }

    // MARK: Lời nói

    private var bongBong: some View {
        ZStack {
            if let loi {
                Text(loi)
                    .font(.system(.callout, design: .rounded, weight: .semibold))
                    .foregroundStyle(PetVe.muc)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, 10)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: Radius.l, style: .continuous))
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
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .foregroundStyle(PetVe.muc)
                    .lineLimit(1)
                Capsule().fill(PetVe.muc.opacity(0.15))
                    .frame(width: 84, height: 6)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color(hex: 0xF0506E)).frame(width: max(6, 84 * CGFloat(kho.tienCap)))
                    }
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Size.tap)
            .background(Color.white.opacity(0.88), in: Capsule())
            .animation(Motion.pop, value: kho.xp)
            Spacer(minLength: 0)
            Button { choAn() } label: {
                HStack(spacing: 6) {
                    CaIcon().frame(width: 26, height: 18)
                    Text("\(soCa)")
                        .font(TypeScale.calloutStrong.monospacedDigit())
                        .contentTransition(.numericText())
                }
                .foregroundStyle(PetVe.muc)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Size.tap)
                .background(Color.white.opacity(0.88), in: Capsule())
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
                    .background(Color.white.opacity(0.88), in: Circle())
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

/// Mũi nhọn của bong bóng nói.
private struct MuiNhon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// Con cá nhỏ trên nút cho ăn.
private struct CaIcon: View {
    var body: some View {
        Canvas { ctx, size in
            var c = ctx
            let k = size.width / 54
            c.translateBy(x: size.width * 0.46, y: size.height / 2)
            c.scaleBy(x: k, y: k)
            c.fill(PetHinh.ca, with: .color(Color(hex: 0x6FB7E9)))
            c.stroke(PetHinh.ca, with: .color(PetVe.muc), style: PetVe.net(5))
        }
        .accessibilityHidden(true)
    }
}
