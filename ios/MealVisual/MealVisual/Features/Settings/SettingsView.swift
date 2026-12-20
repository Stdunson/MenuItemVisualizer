import SwiftUI

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label {
                        Text("MenuLens only surfaces warnings and never labels any dish as safe. Always confirm with restaurant staff.")
                            .font(.footnote)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.onErrorContainer)
                    }
                    .listRowBackground(Theme.errorContainer)
                }

                Section("Allergens & Dietary Profile") {
                    Text("Configure target language, diet presets, and warning codes here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.canvas)
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
