import OnCore
import SwiftUI

/// Khung ngoài: ngăn kéo trái nằm dưới màn chính (Bàn học); kéo từ mép trái hoặc bấm ≡ để mở.
/// Màn con (kể cả chat) đẩy trong NavigationStack; màn chào phủ lên trên lúc mở app.
struct RootView: View {
    @Bindable var model: AppModel
    @State private var drag: CGFloat = 0
    @State private var splash: SplashKind?
    @State private var launched = false
    @Namespace private var zoomNS

    private let edge: CGFloat = 28

    var body: some View {
        GeometryReader { geo in
            let width = min(344, geo.size.width * 0.84)
            let base: CGFloat = model.drawerOpen ? width : 0
            let x = min(max(base + drag, 0), width)
            let p = x / width
            let khung = KhungMan(bo: 30 * p, tren: geo.safeAreaInsets.top, duoi: geo.safeAreaInsets.bottom)
            ZStack(alignment: .leading) {
                Palette.paper.ignoresSafeArea()
                DrawerView(model: model)
                    .id(model.settings.kieu)
                    .frame(width: width)
                    .offset(x: (p - 1) * 36)
                    .opacity(0.55 + 0.45 * p)
                    .allowsHitTesting(model.drawerOpen)
                    .accessibilityHidden(!model.drawerOpen)   // đóng thì VoiceOver không đọc ngăn kéo nằm sau màn chính
                    .accessibilityAction(.escape) { setDrawer(false) }
                content
                    .clipShape(khung)
                    .shadow(color: .black.opacity(0.14 * p), radius: ThemeState.shared.laVuon ? 0 : 18, x: -2, y: 0)
                    .overlay {
                        khung.fill(Color.black.opacity(0.10 * p))
                            .allowsHitTesting(model.drawerOpen)
                            .onTapGesture { setDrawer(false) }
                            .accessibilityHidden(true)
                    }
                    .offset(x: x)
                    .accessibilityHidden(model.drawerOpen)   // mở ngăn kéo thì VoiceOver chỉ đọc ngăn kéo
            }
            .simultaneousGesture(dragGesture(width: width))
            .animation(Motion.smooth, value: model.drawerOpen)
        }
        .kieuGiaoDien()
        .sheet(item: $model.xuatDe) { r in XuatSheet(model: model, deID: r.id) }
        .dePDF(model.taiWord)
        .overlay {
            if let kind = splash {
                SplashHost(data: splashData(kind), hold: model.options.splash != nil ? (model.options.splashProgress ?? 1) : nil) {
                    withAnimation(.easeOut(duration: 0.2)) { splash = nil }
                }
                .transition(.opacity)
            }
        }
        .onAppear { launchIfNeeded() }
        .task { await applyMockScreen() }
    }

    private var content: some View {
        NavigationStack(path: $model.path) {
            HomeView(model: model)
                .navigationDestination(for: Route.self) { route in
                    RouteView(model: model, route: route)
                }
        }
        .id(model.settings.kieu)
        .tint(Palette.accent)
        .environment(\.zoomNamespace, zoomNS)
    }

    private func setDrawer(_ open: Bool) {
        withAnimation(Motion.smooth) { model.drawerOpen = open }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { v in
                guard model.path.isEmpty else { return }
                if !model.drawerOpen && v.startLocation.x > edge { return }
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                drag = v.translation.width
            }
            .onEnded { v in
                defer { drag = 0 }
                guard model.path.isEmpty, drag != 0 else { return }
                let base: CGFloat = model.drawerOpen ? width : 0
                let projected = base + v.predictedEndTranslation.width
                let open = projected > width / 2
                let target: CGFloat = open ? width : 0
                withAnimation(Motion.release(velocity: v.velocity.width, distance: target - (base + drag))) {
                    model.drawerOpen = open
                    drag = 0
                }
                if open != (base > 0) { Haptics.select() }
            }
    }

    // MARK: Màn chào

    private func splashData(_ kind: SplashKind) -> SplashData {
        SplashData(kind: kind, ngayConLai: model.ngayConLai, streak: model.streak, tuanNay: model.tuanNay,
                   chuong: model.chuongHomNay, buoi: BuoiTrongNgay(date: Date()))
    }

    private func launchIfNeeded() {
        guard !launched else { return }
        launched = true
        if let n = model.options.splash, let kind = SplashKind(rawValue: n) {
            splash = kind
        } else if !model.options.mock, model.settings.splashEnabled {
            splash = model.chooseSplash()
        }
    }

    // MARK: Chế độ mock (CI chụp ảnh)

    private func applyMockScreen() async {
        guard model.options.mock else { return }
        guard let screen = model.options.screen else {
            await signalReady(after: 1.2)
            return
        }
        switch screen {
        case .home:
            await signalReady(after: 1.4)
        case .chat:
            model.path = [.chat]
            await signalReady(after: 1.2)
        case .drawer:
            model.drawerOpen = true
            await signalReady(after: 1.2)
        case .chathist:
            model.path = [.chat]
            await model.refreshChats()
            if let first = model.chats.first { await model.chat.open(first) }
            await waitForPage()
            await signalReady(after: 1.2)
        case .chatstream:
            model.path = [.chat]
            await waitForPage()
            try? await Task.sleep(for: .milliseconds(500))
            model.chat.send("Giải thích dạng C5.3 giúp mình")
            await signalReady(after: 5.5)
        case .chatdone:
            model.path = [.chat]
            await waitForPage()
            try? await Task.sleep(for: .milliseconds(500))
            model.chat.send("Giải thích dạng C5.3 giúp mình")
            for _ in 0..<200 {
                try? await Task.sleep(for: .milliseconds(150))
                if !model.chat.busy && model.chat.items.count >= 2 { break }
            }
            await signalReady(after: 1.0)
        case .chuong: model.path = [.luyen]; await signalReady(after: 1.2)
        case .chuongds: model.path = [.luyen, .chuong("C5")]; await signalReady(after: 1.2)
        case .tomtat: model.path = [.luyen, .chuong("C5"), .tomTat("C5")]; await signalReady(after: 1.8)
        case .dang: await mockDang(tab: "kienthuc", ma: "C5.3", preset: nil, wait: 1.8)
        case .dang8020: await mockDang(tab: "8020", ma: "C5.6", preset: nil, wait: 1.8)
        case .dangthat: await mockDang(tab: "dethat", ma: "C5.3", preset: nil, wait: 1.8)
        case .luyen: await mockDang(tab: "luyen", ma: "C5.3", preset: "tn", wait: 2.0)
        case .luyentln: await mockDang(tab: "luyen", ma: "C5.3", preset: "tln", wait: 2.0)
        case .luyends: await mockDang(tab: "luyen", ma: "C5.3", preset: "ds", wait: 2.0)
        case .luyentl: await mockDang(tab: "luyen", ma: "C5.3", preset: "tl", wait: 2.0)
        case .luyenxong: await mockDang(tab: "luyen", ma: "C5.3", preset: "xong", wait: 0.7)
        case .luyenjob: await mockDang(tab: "luyen", ma: "C5.3", preset: "job", wait: 2.0)
        case .onlai: model.path = [.onLai]; await signalReady(after: 2.2)
        case .matran: model.path = [.matran]; await signalReady(after: 2.2)
        case .taode: model.path = [.taoDe]; await signalReady(after: 2.2)
        case .khung: model.path = [.taoDe]; await signalReady(after: 2.6)
        case .job: _ = DeKit.shared.seedMockJob(); model.path = [.job("j_mock_seed")]; await signalReady(after: 1.8)
        case .de: _ = DeKit.shared.seedMockJob(); model.path = [.de]; await signalReady(after: 1.8)
        case .lambai: model.path = [.lamBai("toan-d01")]; await signalReady(after: 2.4)
        case .ketqua: model.path = [.lamBai("toan-d01")]; await signalReady(after: 3.4)
        case .phieu: model.path = [.lamBai("toan-d01")]; await signalReady(after: 2.4)
        case .ngoaingu: model.nn.dungMau(); model.path = [.ngoaiNgu]; await signalReady(after: 1.8)
        case .nghe: model.nn.dungMau(); model.path = [.nnBai("en", "mau-nghe")]; await signalReady(after: 1.8)
        case .noi, .cham: model.nn.dungMau(); model.path = [.nnBai("en", "mau-noi")]; await signalReady(after: 1.8)
        case .maynhac, .maynhacloi, .maynhacnv, .maynhacnoi: model.path = [.mayNhac]; await signalReady(after: 2.0)
        case .pet: await signalReady(after: 3.0)
        case .botem: await signalReady(after: 3.0)
        case .nap: model.path = [.nap]; await signalReady(after: 2.2)
        case .xuat: model.path = [.de]; try? await Task.sleep(for: .seconds(0.8)); model.xuatDe = XuatYeuCau(id: "toan-d01"); await signalReady(after: 1.6)
        case .mucluc: model.path = [.mucLuc]; await signalReady(after: 2.2)
        case .caidat: model.path = [.caidat]; await signalReady(after: 1.2)
        }
    }

    /// Mở thẳng màn dạng ở một tab (và một tình huống mẫu) để chụp ảnh.
    private func mockDang(tab: String, ma: String, preset: String?, wait: Double) async {
        model.luyen.startTab = tab
        model.luyen.mockPreset = preset
        model.path = [.luyen, .chuong(GoiDuLieu.chuongCua(ma)), .dang(ma)]
        await signalReady(after: wait)
    }

    private func waitForPage() async {
        for _ in 0..<80 {
            if model.chat.page.ready { return }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Script chụp ảnh đợi file này trước khi chụp.
    private func signalReady(after seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("shot-ready")
        try? Data("ok".utf8).write(to: url)
    }
}

/// Khung cắt màn chính khi mở ngăn kéo, kéo dài ra cả vùng an toàn trên và dưới.
private struct KhungMan: Shape {
    var bo: CGFloat
    let tren: CGFloat
    let duoi: CGFloat

    nonisolated var animatableData: CGFloat {
        get { bo }
        set { bo = newValue }
    }

    nonisolated func path(in r: CGRect) -> Path {
        let to = CGRect(x: r.minX, y: r.minY - tren, width: r.width, height: r.height + tren + duoi)
        return RoundedRectangle(cornerRadius: bo).path(in: to)
    }
}
