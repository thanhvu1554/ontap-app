import SwiftUI

@main
struct OnApp: App {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        _model = State(initialValue: AppModel(options: LaunchOptions.current()))
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                // cảnh đêm ở Máy nhạc thì giờ và pin phải màu trắng
                .preferredColorScheme(model.path.last == .mayNhac && MayNhac.shared.dem == true ? .dark : model.settings.colorScheme)
                .tint(Palette.accent)
                .task { await model.start() }
                .onChange(of: scenePhase) { _, phase in model.sceneChanged(phase) }
        }
    }
}
