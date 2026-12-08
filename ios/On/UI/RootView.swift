import OnCore
import SwiftUI

/// Khung ngoài: ngăn kéo trái (kiểu app Claude) nằm dưới màn chat; kéo từ mép trái hoặc bấm ≡ để mở.
/// Màn con đẩy (push) trong NavigationStack; màn chào phủ lên trên lúc mở app.
struct RootView: View {
    @Bindable var model: AppModel
    @State private var drag: CGFloat = 0
    @State private var splash: SplashKind?
    @State private var launched = false

    private let edge: CGFloat = 28

    var body: some View {
        GeometryReader { geo in
            let width = min(344, geo.size.width * 0.84)
            let base: CGFloat = model.drawerOpen ? width : 0
            let x = min(max(base + drag, 0), width)
            let p = x / width
            ZStack(alignment: .leading) {
                Palette.paper.ignoresSafeArea()
                DrawerView(model: model)
                    .frame(width: width)
                    .offset(x: (p - 1) * 36)
                    .opacity(0.55 + 0.45 * p)
                    .allowsHitTesting(model.drawerOpen)
                content
                    .clipShape(RoundedRectangle(cornerRadius: 30 * p, style: .continuous))
                    .shadow(color: .black.opacity(0.14 * p), radius: 18, x: -2, y: 0)
                    .overlay {
                        Color.black.opacity(0.10 * p)
                            .clipShape(RoundedRectangle(cornerRadius: 30 * p, style: .continuous))
                            .allowsHitTesting(model.drawerOpen)
                            .onTapGesture { setDrawer(false) }
                    }
                    .offset(x: x)
            }
            .simultaneousGesture(dragGesture(width: width))
            .animation(Motion.smooth, value: model.drawerOpen)
        }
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
            ChatScreen(model: model)
                .navigationDestination(for: Route.self) { route in
                    RouteView(model: model, route: route)
                }
        }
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
        case .chat:
            await signalReady(after: 1.2)
        case .drawer:
            model.drawerOpen = true
            await signalReady(after: 1.2)
        case .chathist:
            await model.refreshChats()
            if let first = model.chats.first { await model.chat.open(first) }
            await waitForPage()
            await signalReady(after: 1.2)
        case .chatstream:
            await waitForPage()
            try? await Task.sleep(for: .milliseconds(500))
            model.chat.send("Giải thích dạng C5.3 giúp mình")
            await signalReady(after: 5.5)
        case .chatdone:
            await waitForPage()
            try? await Task.sleep(for: .milliseconds(500))
            model.chat.send("Giải thích dạng C5.3 giúp mình")
            for _ in 0..<200 {
                try? await Task.sleep(for: .milliseconds(150))
                if !model.chat.busy && model.chat.items.count >= 2 { break }
            }
            await signalReady(after: 1.0)
        case .dang: model.path = [.dang("C5.3")]; await signalReady(after: 1.2)
        case .luyen: model.path = [.luyen]; await signalReady(after: 1.2)
        case .matran: model.path = [.matran]; await signalReady(after: 2.2)
        case .taode: model.path = [.taoDe]; await signalReady(after: 2.2)
        case .khung: model.path = [.taoDe]; await signalReady(after: 2.6)
        case .job: _ = DeKit.shared.seedMockJob(); model.path = [.job("j_mock_seed")]; await signalReady(after: 1.8)
        case .de: _ = DeKit.shared.seedMockJob(); model.path = [.de]; await signalReady(after: 1.8)
        case .lambai: model.path = [.lamBai("toan-d01")]; await signalReady(after: 2.4)
        case .ketqua: model.path = [.lamBai("toan-d01")]; await signalReady(after: 3.4)
        case .nap: model.path = [.nap]; await signalReady(after: 2.2)
        case .mucluc: model.path = [.mucLuc]; await signalReady(after: 2.2)
        case .caidat: model.path = [.caidat]; await signalReady(after: 1.2)
        }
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
