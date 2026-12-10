import SwiftUI

/// Bọc một màn con: kiểu Vườn thì thêm nút lùi pixel và cảnh pet đang học ở trên.
struct CanhHocKhung<C: View>: View {
    let model: AppModel
    let noi: NoiHoc?
    @ViewBuilder let content: C

    var body: some View {
        if ThemeState.shared.laVuon {
            VStack(spacing: 0) {
                if let noi, model.settings.canhHoc { CanhHoc(noi: noi) }
                content
            }
            .background(Palette.paper.ignoresSafeArea())
            .nutLuiPixel()
        } else {
            content
        }
    }
}

/// Dải cảnh 92pt: pet làm đúng việc của nơi đang học (viết bảng, ngắm sao, pha hóa chất, đọc sách, luyện nghe);
/// trả lời đúng thì cả hai nhảy mừng, sai thì động viên.
struct CanhHoc: View {
    let noi: NoiHoc
    @State private var kho = PetKho.shared
    @State private var hoc = PetHoc.shared
    @State private var vuiTu: Double = -100
    @Environment(\.colorScheme) private var scheme
    @State private var loi: String?
    @State private var hen: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let noi = noi
        let pet = kho.cauHinh
        let vuiTu = vuiTu
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 92)
            .overlay {
        ZStack {
            VuonAnh.anh("canh_\(noi.rawValue)_\(VuonAnh.dem(scheme) ? "toi" : "ngay")", 220, 46)
            TimelineView(.animation(minimumInterval: 1.0 / 15, paused: reduceMotion)) { tl in
                let now = tl.date.timeIntervalSinceReferenceDate
                let t: Double = reduceMotion ? 7 : now.truncatingRemainder(dividingBy: 10_000)
                let vui = now - vuiTu < 1.5
                let hd: PetHanhDong = vui ? .vui(moc: vuiTu) : .thuong
                Canvas { ctx, _ in
                    Self.dong(ctx, noi, t: t)
                    PetVe.pet(ctx, khung: CGRect(x: 60, y: 8, width: 64, height: 80), pet, hd, t: t, now: now, viec: vui ? nil : noi.rawValue)
                    PetVe.pet(ctx, khung: CGRect(x: 332, y: 8, width: 64, height: 80), noi.cuDan, hd, t: t + 1.3, now: now)
                }
            }
            .frame(width: 440, height: 92)
        }
        .frame(width: 440, height: 92)
            }
        .clipped()
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.vienPixel).frame(height: 3) }
        .overlay(alignment: .top) {
            if let loi {
                Text(loi)
                    .font(TypeScale.calloutStrong)
                    .foregroundStyle(PetVe.muc)
                    .padding(.horizontal, Space.m)
                    .frame(minHeight: 30)
                    .background { NenPixel(nen: Color.white) }
                    .padding(.top, 8)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            Haptics.tap()
            vui()
            noiLoi(["Cố lên nha!", "Tớ \(noi.viec) cùng cậu.", "Từng câu một thôi."].randomElement() ?? "")
        }
        .onChange(of: hoc.lan) { phanUng() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pet.ten) đang \(noi.viec) ở \(noi.ten)")
    }

    private func phanUng() {
        guard let dung = hoc.dung else {
            noiLoi("Ghi lại rồi nè.")
            return
        }
        if dung {
            vui()
            noiLoi(["Đúng rồi!", "Giỏi ghê!", "Chuẩn luôn!"].randomElement() ?? "")
        } else {
            noiLoi("Không sao, xem lời giải nha.")
        }
    }

    private func vui() { vuiTu = Date().timeIntervalSinceReferenceDate }

    private func noiLoi(_ s: String) {
        withAnimation(Motion.pop) { loi = s }
        hen?.cancel()
        hen = Task {
            try? await Task.sleep(for: .seconds(2.2))
            if Task.isCancelled { return }
            withAnimation(Motion.snappy) { loi = nil }
        }
    }

    // MARK: Phần cử động của từng cảnh (toạ độ điểm ảnh 220×46, mỗi điểm 2pt)

    private static func o(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ m: UInt32, mo: Double = 1, w: CGFloat = 1, h: CGFloat = 1) {
        c.fill(Path(CGRect(x: x * 2, y: y * 2, width: w * 2, height: h * 2)), with: .color(Color(hex: m, opacity: mo)))
    }

    private static func chu(_ c: GraphicsContext, _ s: String, _ x: CGFloat, _ y: CGFloat, _ m: UInt32, mo: Double = 1) {
        var d = c
        d.opacity = mo
        let t = Text(s).font(.custom("Handjet-Bold", fixedSize: 20)).foregroundStyle(Color(hex: m))
        d.draw(t, at: CGPoint(x: x * 2, y: y * 2))
    }

    private static func dong(_ c: GraphicsContext, _ n: NoiHoc, t: Double) {
        switch n {
        case .toan: viet(c, t)
        case .ly: sao(c, t)
        case .hoa: bot(c, t)
        case .anh: bay(c, ["A", "b", "C"], [0xFFD95A, 0xFFFFFF, 0xF8C6D8], t)
        case .nn: bay(c, ["♪", "Hallo", "♫", "Hi"], [0xF2698C, 0xFFFFFF, 0x7C6BE0, 0xFFFFFF], t)
        }
    }

    /// Vẽ dần trục và parabol lên bảng, viết công thức, rồi xoá viết lại.
    private static func viet(_ c: GraphicsContext, _ t: Double) {
        let b = Int(t * 9) % 80
        if b > 2 { o(c, 72, 25, 0xFFFFFF, mo: 0.7, w: CGFloat(min(28, b))) }
        if b > 6 { o(c, 85, 7, 0xFFFFFF, mo: 0.7, h: CGFloat(min(21, b))) }
        let den = max(0, min(25, b - 14))
        for i in 0..<den {
            let x = CGFloat(i - 12)
            let y = 25 - (x * x / 9).rounded()
            o(c, 85 + x, 33 - y, 0xFFD95A)
        }
        if b > 40 { chu(c, "y = x²", 116, 12, 0xFFFFFF) }
        if b > 52 { chu(c, "Δ > 0", 116, 22, 0xF8C6D8) }
    }

    /// Sao nhấp nháy, thỉnh thoảng có sao băng.
    private static func sao(_ c: GraphicsContext, _ t: Double) {
        let q = t.truncatingRemainder(dividingBy: 4)
        if q < 0.8 {
            for i in 0..<7 {
                let x = CGFloat(Int(q * 75)) - CGFloat(i) * 2
                o(c, 128 + x, 3 + (x / 2).rounded(), 0xFFF6D6, mo: 1 - Double(i) / 7)
            }
        }
        for i in 0..<6 {
            let mo = 0.3 + 0.7 * abs(sin(t * 1.4 + Double(i)))
            let x = CGFloat(98 + i * 19), y = CGFloat(24 + (i * 7) % 9)
            o(c, x, y, 0xFFF6D6, mo: mo)
            if i % 2 == 0 {
                o(c, x - 1, y, 0xFFF6D6, mo: mo * 0.5, w: 3)
                o(c, x, y - 1, 0xFFF6D6, mo: mo * 0.5, h: 3)
            }
        }
    }

    /// Bọt khí bay lên từ hai bình.
    private static func bot(_ c: GraphicsContext, _ t: Double) {
        for i in 0..<5 {
            let q = (t * 0.7 + Double(i) * 0.21).truncatingRemainder(dividingBy: 1)
            let trai = i % 2 == 0
            let lech: CGFloat = sin(q * 9 + Double(i)) > 0 ? 1 : 0
            let x: CGFloat = (trai ? 78 : 101) + lech + CGFloat(i % 3)
            let y: CGFloat = (trai ? 25 : 21) - CGFloat(Int(q * 22))
            o(c, x, y, trai ? 0xB892F0 : 0x6FD08C, mo: 1 - q * 0.7, w: 2, h: 2)
        }
    }

    /// Chữ bay lên cạnh pet.
    private static func bay(_ c: GraphicsContext, _ ds: [String], _ mau: [UInt32], _ t: Double) {
        for (i, s) in ds.enumerated() {
            let q = (t * 0.28 + Double(i) / Double(ds.count)).truncatingRemainder(dividingBy: 1)
            let x: CGFloat = 70 + CGFloat(i % 3) * 10
            chu(c, s, x, 32 - CGFloat(Int(q * 26)), mau[i], mo: sin(q * .pi))
        }
    }
}
