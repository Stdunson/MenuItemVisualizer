import SwiftUI

enum RootTab: Hashable {
    case scan
    case saved
    case settings
}

struct RootTabView: View {
    @State private var selectedTab: RootTab = .scan

    var body: some View {
        TabView(selection: $selectedTab) {
            ScanEmptyView()
                .tabItem {
                    Label("Scan", systemImage: "camera.viewfinder")
                }
                .tag(RootTab.scan)

            SavedEmptyView()
                .tabItem {
                    Label("Saved", systemImage: "bookmark")
                }
                .tag(RootTab.saved)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(RootTab.settings)
        }
        .tint(Theme.primaryAccent)
    }
}

#Preview {
    RootTabView()
        .preferredColorScheme(.dark)
}
