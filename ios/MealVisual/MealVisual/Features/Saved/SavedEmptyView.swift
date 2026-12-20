import SwiftUI

struct SavedEmptyView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "bookmark.slash")
                    .font(.system(size: 48))
                    .foregroundStyle(Theme.primaryAccent)
                    .accessibilityHidden(true)

                Text("No Saved Menus")
                    .font(.title2.weight(.semibold))

                Text("Menus you save after scanning will appear here for offline viewing.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.canvas)
            .navigationTitle("Saved")
        }
    }
}

#Preview {
    SavedEmptyView()
        .preferredColorScheme(.dark)
}
