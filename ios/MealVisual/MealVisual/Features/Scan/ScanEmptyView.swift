import SwiftUI

struct ScanEmptyView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 48))
                    .foregroundStyle(Theme.primaryAccent)
                    .accessibilityHidden(true)

                Text("Scan a Menu")
                    .font(.title2.weight(.semibold))

                Text("Capture a menu photo or choose one from your library to translate dishes and check allergen warnings.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.canvas)
            .navigationTitle("Scan")
        }
    }
}

#Preview {
    ScanEmptyView()
        .preferredColorScheme(.dark)
}
