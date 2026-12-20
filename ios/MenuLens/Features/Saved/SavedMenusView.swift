import SwiftUI

// Placeholder: saved menus (SwiftData) come in a later issue
struct SavedMenusView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "No saved menus",
                systemImage: "bookmark",
                description: Text("Menus you save will appear here, even offline.")
            )
            .navigationTitle("Saved")
        }
    }
}

#Preview {
    SavedMenusView()
}
