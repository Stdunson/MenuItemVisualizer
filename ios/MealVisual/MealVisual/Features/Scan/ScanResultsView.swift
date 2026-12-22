import SwiftUI

struct ScanResultsView: View {
    let response: ScanResponse
    var activeWarningCodes: Set<WarningCode>
    var onNewScan: () -> Void

    @State private var menuTitle: String
    @State private var selectedItem: SelectedScanItem?

    init(
        response: ScanResponse,
        activeWarningCodes: Set<WarningCode> = [.crustaceans, .molluscs, .milk],
        onNewScan: @escaping () -> Void
    ) {
        self.response = response
        self.activeWarningCodes = activeWarningCodes
        self.onNewScan = onNewScan
        _menuTitle = State(initialValue: response.menuTitle ?? "Untitled Menu")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerSection
                    safetyDisclaimerBanner

                    if response.items.isEmpty {
                        emptyDishesCard
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(response.items.enumerated()), id: \.offset) { _, scanItem in
                                DishCardView(
                                    scanItem: scanItem,
                                    activeWarningCodes: activeWarningCodes
                                ) {
                                    selectedItem = SelectedScanItem(item: scanItem)
                                }
                            }
                        }
                    }

                    if !response.unreadLineIds.isEmpty {
                        Text("\(response.unreadLineIds.count) scanned line(s) were skipped (prices or non-dish text).")
                            .font(Typography.footnote)
                            .foregroundStyle(Theme.neutralInfoText)
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $selectedItem) { selection in
                DishDetailSheet(
                    scanItem: selection.item,
                    activeWarningCodes: activeWarningCodes
                )
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button(action: onNewScan) {
                    Label("New Scan", systemImage: "chevron.left")
                        .font(Typography.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.primaryAccent)
                        .frame(minHeight: 44)
                }

                Spacer()

                Text("\(response.items.count) \(response.items.count == 1 ? "dish" : "dishes")")
                    .font(Typography.monoCode)
                    .foregroundStyle(Theme.nonProfilePossibleText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(Theme.surfaceContainerHigh, in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                    )
            }

            HStack(spacing: 8) {
                TextField("Menu Name", text: $menuTitle)
                    .font(Typography.title)
                    .foregroundStyle(Theme.nonProfilePossibleText)
                    .submitLabel(.done)

                Image(systemName: "pencil")
                    .font(.subheadline)
                    .foregroundStyle(Theme.neutralInfoText)
                    .accessibilityHidden(true)
            }
        }
    }

    private var safetyDisclaimerBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .foregroundStyle(Theme.primaryAccent)
                .accessibilityHidden(true)

            Text("MenuLens only surfaces warnings and never labels a dish safe. Confirm with restaurant staff.")
                .font(Typography.footnote)
                .foregroundStyle(Theme.neutralInfoText)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }

    private var emptyDishesCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(Theme.neutralInfoText)

            Text("No dishes recognized")
                .font(Typography.headline)
                .foregroundStyle(Theme.nonProfilePossibleText)

            Text("Try scanning closer to the menu items with even lighting.")
                .font(Typography.subheadline)
                .foregroundStyle(Theme.neutralInfoText)
                .multilineTextAlignment(.center)

            Button(action: onNewScan) {
                Text("Scan Again")
                    .font(Typography.headline)
                    .foregroundStyle(Color(red: 0.0, green: 0.22, blue: 0.153))
                    .padding(.horizontal, 24)
                    .frame(minHeight: 44)
                    .background(Theme.primaryAccent, in: Capsule())
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }
}

private struct SelectedScanItem: Identifiable {
    let id = UUID()
    let item: ScanItem
}
