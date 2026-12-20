import SwiftUI

// Placeholder: language, diet presets and the 20 warning codes come in a later issue
struct SettingsView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Settings",
                systemImage: "gearshape",
                description: Text("Language and allergen preferences coming soon.")
            )
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView()
}
