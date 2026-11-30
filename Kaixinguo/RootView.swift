import KaixinguoKit
import SwiftUI

/// RootView is the app's tabs. iOS 16 上没有 iOS 18 的 Tab 语法，也没有
/// iPad 的自适应侧栏，统一用 TabView + tabItem（iPad 上退化成顶部标签栏）。
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var router: Router
    @State private var launching = true // until the first frame is up

    var body: some View {
        let player = model.player
        TabView(selection: $router.tab) {
            stack(.discover) { DiscoverView() }
                .tabItem { Label("推荐", systemImage: "house") }
                .tag(Router.Tab.discover)
            stack(.rank) { RankView() }
                .tabItem { Label("排行榜", systemImage: "chart.bar") }
                .tag(Router.Tab.rank)
            stack(.new) { NewReleasesView() }
                .tabItem { Label("新剧", systemImage: "calendar") }
                .tag(Router.Tab.new)
            stack(.mine) { MineView() }
                .tabItem { Label("我的", systemImage: "star") }
                .tag(Router.Tab.mine)
            stack(.search) { SearchView() }
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                .tag(Router.Tab.search)
        }
        .fullScreenCover(isPresented: Binding(get: { player.isPresented }, set: { if !$0 { player.leave() } })) {
            PlayerScreen()
                .environmentObject(model)
                .environmentObject(router)
                .environmentObject(player)
        }
        // A player the app opens again where it was left is there from the
        // start, rather than sliding up over the page under it.
        .transaction { if launching { $0.disablesAnimations = true } }
        .task { launching = false }
    }

    private func stack(_ tab: Router.Tab, @ViewBuilder root: () -> some View) -> some View {
        NavigationStack(path: router.path(tab)) {
            root().navigationDestination(for: Route.self) { route in
                switch route {
                case .series(let id):
                    SeriesView(id: id)
                }
            }
        }
    }
}
