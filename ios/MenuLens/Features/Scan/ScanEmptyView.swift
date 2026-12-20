import SwiftUI

// Placeholder: the camera, photo picker and OCR come in the next issue
struct ScanEmptyView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Scan a menu",
                systemImage: "camera.viewfinder",
                description: Text("Camera and photo picker coming soon.")
            )
            .navigationTitle("Scan")
        }
    }
}

#Preview {
    ScanEmptyView()
}
