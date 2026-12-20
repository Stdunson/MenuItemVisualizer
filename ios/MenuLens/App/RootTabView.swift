import SwiftUI

struct RootTabView: View {
    enum Tab: Hashable {
        case scan, saved, settings
    }

    @State private var selection: Tab = .scan

    var body: some View {
        TabView(selection: $selection) {
            ScanEmptyView()
                .tabItem { Label("Scan", systemImage: "camera.viewfinder") }
                .tag(Tab.scan)

            SavedMenusView()
                .tabItem { Label("Saved", systemImage: "bookmark") }
                .tag(Tab.saved)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        // Midnight Kitchen is dark-only; the full theme lands with the design system issue
        .preferredColorScheme(.dark)
    }
}

#Preview {
    RootTabView()
}
