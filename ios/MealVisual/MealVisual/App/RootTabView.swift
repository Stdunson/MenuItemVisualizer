import SwiftUI

enum RootTab: Hashable {
    case scan
    case saved
    case settings
}

struct RootTabView: View {
    @State private var selectedTab: RootTab = .scan
    @State private var scanViewModel = ScanViewModel()
    private let activeWarningCodes: Set<WarningCode> = [.crustaceans, .molluscs, .milk]
    private let targetLanguageCode = "EN"

    var body: some View {
        TabView(selection: $selectedTab) {
            scanTabContent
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

    @ViewBuilder
    private var scanTabContent: some View {
        switch scanViewModel.state {
        case .idle:
            ScanEmptyView(
                activeWarningSummary: "Shellfish, Milk / Dairy",
                targetLanguageCode: targetLanguageCode,
                onEditProfile: {
                    selectedTab = .settings
                },
                onScanCompleted: { ocrResult in
                    scanViewModel.submitOCRResult(
                        ocrResult,
                        targetLanguage: targetLanguageCode.lowercased()
                    )
                }
            )

        case .loading:
            scanLoadingView

        case .results(let response):
            ScanResultsView(
                response: response,
                activeWarningCodes: activeWarningCodes,
                onNewScan: {
                    scanViewModel.resetToScanner()
                }
            )

        case .error(let message, _, _):
            scanErrorView(message: message)
        }
    }

    private var scanLoadingView: some View {
        VStack(spacing: 18) {
            ProgressView()
                .tint(Theme.primaryAccent)
                .scaleEffect(1.3)

            Text("Analyzing dishes & allergens…")
                .font(Typography.headline)
                .foregroundStyle(Theme.nonProfilePossibleText)

            Text("Sending recognized menu lines to MenuLens")
                .font(Typography.subheadline)
                .foregroundStyle(Theme.neutralInfoText)

            Button {
                scanViewModel.cancelScan()
            } label: {
                Text("Cancel")
                    .font(Typography.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.nonProfilePossibleText)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 44)
                    .background(Theme.surfaceContainerHigh, in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                    )
            }
            .padding(.top, 8)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas.ignoresSafeArea())
    }

    private func scanErrorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(Theme.onErrorContainer)

            Text("Scan Failed")
                .font(Typography.title)
                .foregroundStyle(Theme.nonProfilePossibleText)

            Text(message)
                .font(Typography.subheadline)
                .foregroundStyle(Theme.neutralInfoText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

            HStack(spacing: 12) {
                Button {
                    scanViewModel.resetToScanner()
                } label: {
                    Text("Back")
                        .font(Typography.headline)
                        .foregroundStyle(Theme.nonProfilePossibleText)
                        .padding(.horizontal, 22)
                        .frame(minHeight: 48)
                        .background(Theme.surfaceContainerHigh, in: Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                        )
                }

                Button {
                    scanViewModel.retryLastScan(targetLanguage: targetLanguageCode.lowercased())
                } label: {
                    Text("Retry")
                        .font(Typography.headline)
                        .foregroundStyle(Color(red: 0.0, green: 0.22, blue: 0.153))
                        .padding(.horizontal, 28)
                        .frame(minHeight: 48)
                        .background(Theme.primaryAccent, in: Capsule())
                }
            }
            .padding(.top, 8)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas.ignoresSafeArea())
    }
}

#Preview {
    RootTabView()
        .preferredColorScheme(.dark)
}
