import AVFoundation
import KaixinguoKit
import SwiftUI

/// 开心果 on Apple TV: the same catalog, player and tabs as on iPhone and
/// iPad, from KaixinguoKit, with views made for the remote.
@main
struct KaixinguoTVApp: App {
    @State private var model: AppModel?
    @State private var startError = ""
    @State private var router: Router
    @Environment(\.scenePhase) private var phase

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        let router = Router()
        _router = State(initialValue: router)
        do {
            let model = try AppModel.live()
            if !Router.launchFresh, let s = model.lastSession() {
                router.restore(s)
                model.restore(s)
            }
            router.keep(model)
            _model = State(initialValue: model)
        } catch {
            _startError = State(initialValue: error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup {
            if let model {
                TVRootView()
                    .environmentObject(model)
                    .environmentObject(router)
                    #if DEBUG
                    // `-KXOpen kaixinguo://…` at launch opens the link: how
                    // screenshots and tests reach a page without a remote.
                    .task {
                        if let link = UserDefaults.standard.string(forKey: "KXOpen"), let url = URL(string: link) {
                            router.openLink(url, model)
                        }
                    }
                    #endif
            } else {
                KXEmptyState("开心果打不开", systemImage: "exclamationmark.triangle", description: Text(startError))
            }
        }
        .onChange(of: phase) { p in
            if p != .active {
                model?.player.recordProgress()
            }
            if p == .background {
                model?.flush()
            }
        }
    }
}

/// TVRootView is the tabs along the top, the pages pushed in each, and the
/// player over everything.
struct TVRootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var router: Router

    var body: some View {
        let player = model.player
        TabView(selection: $router.tab) {
            stack(.discover) { TVDiscoverView() }
                .tabItem { Label("推荐", systemImage: "house") }
                .tag(Router.Tab.discover)
            stack(.rank) { TVRankView() }
                .tabItem { Label("排行榜", systemImage: "chart.bar") }
                .tag(Router.Tab.rank)
            stack(.new) { TVNewView() }
                .tabItem { Label("新剧", systemImage: "calendar") }
                .tag(Router.Tab.new)
            stack(.mine) { TVMineView() }
                .tabItem { Label("我的", systemImage: "star") }
                .tag(Router.Tab.mine)
            stack(.search) { TVSearchView() }
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                .tag(Router.Tab.search)
        }
        .fullScreenCover(isPresented: Binding(get: { player.isPresented }, set: { if !$0 { player.leave() } })) {
            TVPlayerView()
                .environmentObject(model)
                .environmentObject(router)
                .environmentObject(player)
        }
    }

    private func stack(_ tab: Router.Tab, @ViewBuilder root: () -> some View) -> some View {
        NavigationStack(path: router.path(tab)) {
            root().navigationDestination(for: Route.self) { route in
                switch route {
                case .series(let id):
                    TVSeriesView(id: id)
                }
            }
        }
    }
}
