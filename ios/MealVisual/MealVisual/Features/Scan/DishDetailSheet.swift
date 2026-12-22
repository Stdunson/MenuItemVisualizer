import SwiftUI

struct DishDetailSheet: View {
    let scanItem: ScanItem
    let activeWarningCodes: Set<WarningCode>

    @Environment(\.dismiss) private var dismiss
    @State private var imageState: DishImageLoadState = .idle

    private var mergedFlags: [MergedFlag] {
        MergedFlag.merge(
            menuFlags: scanItem.item.menuFlags,
            dishFlags: scanItem.dish?.flags ?? [],
            activeWarningCodes: activeWarningCodes
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroImageSection

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(scanItem.item.translatedName)
                                .font(Typography.title)
                                .foregroundStyle(Theme.primaryAccent)

                            Spacer()

                            if let price = scanItem.item.priceText {
                                Text(price)
                                    .font(Typography.monoPrice)
                                    .foregroundStyle(Theme.nonProfilePossibleText)
                            }
                        }

                        if scanItem.item.originalName.caseInsensitiveCompare(scanItem.item.translatedName) != .orderedSame {
                            Text(scanItem.item.originalName)
                                .font(Typography.subheadline)
                                .foregroundStyle(Theme.neutralInfoText)
                        }
                    }

                    if let description = scanItem.dish?.description, !description.isEmpty {
                        Text(description)
                            .font(Typography.body)
                            .foregroundStyle(Theme.nonProfilePossibleText)
                    }

                    warningsSection

                    if let ingredients = scanItem.dish?.ingredients, !ingredients.isEmpty {
                        ingredientsSection(ingredients)
                    }
                }
                .padding(16)
            }
            .background(Theme.canvas.ignoresSafeArea())
            .navigationTitle("Dish Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: scanItem.dish?.dishId) {
                guard scanItem.status == .ok, let dish = scanItem.dish else {
                    imageState = .unavailable
                    return
                }
                imageState = .loading
                imageState = await ImageLoaderService.shared.loadImage(for: dish)
            }
        }
    }

    @ViewBuilder
    private var heroImageSection: some View {
        switch imageState {
        case let .loaded(uiImage, isAI, credit):
            VStack(alignment: .leading, spacing: 6) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                    )

                Text(isAI ? "AI-generated placeholder illustration" : (credit ?? "Menu dish photo"))
                    .font(Typography.caption)
                    .foregroundStyle(Theme.neutralInfoText)
            }
        case .loading:
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.surfaceContainerHigh)
                .frame(height: 160)
                .overlay {
                    ProgressView("Loading dish image…")
                        .tint(Theme.primaryAccent)
                        .foregroundStyle(Theme.neutralInfoText)
                }
        case .idle, .failed, .unavailable:
            EmptyView()
        }
    }

    private var warningsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Allergen & Dietary Warnings")
                .font(Typography.headline)
                .foregroundStyle(Theme.nonProfilePossibleText)

            WrappingFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                if mergedFlags.isEmpty || scanItem.status == .infoUnavailable {
                    AllergenBadge(kind: .unclear)
                }
                ForEach(mergedFlags) { flag in
                    AllergenBadge(kind: .flag(flag))
                }
            }

            Text("Allergen badges only warn of possible ingredients. Always confirm with restaurant staff.")
                .font(Typography.footnote)
                .foregroundStyle(Theme.neutralInfoText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }

    private func ingredientsSection(_ ingredients: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Expected Ingredients")
                .font(Typography.headline)
                .foregroundStyle(Theme.nonProfilePossibleText)

            Text(ingredients.joined(separator: " • "))
                .font(Typography.subheadline)
                .foregroundStyle(Theme.neutralInfoText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }
}
