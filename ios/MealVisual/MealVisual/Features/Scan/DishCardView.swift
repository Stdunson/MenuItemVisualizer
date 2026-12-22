import SwiftUI

struct DishCardView: View {
    let scanItem: ScanItem
    let activeWarningCodes: Set<WarningCode>
    let onTap: () -> Void

    @State private var imageState: DishImageLoadState = .idle
    @State private var retryCount = 0

    private var mergedFlags: [MergedFlag] {
        MergedFlag.merge(
            menuFlags: scanItem.item.menuFlags,
            dishFlags: scanItem.dish?.flags ?? [],
            activeWarningCodes: activeWarningCodes
        )
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        thumbnailView
                        dishTextColumn
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        thumbnailView
                        dishTextColumn
                    }
                }

                badgeCluster
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.neutralInfoBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityHint("Double tap for full ingredients and photo details")
        .task(id: imageTaskID) {
            await loadDishImageIfNeeded()
        }
    }

    private var imageTaskID: String {
        "\(scanItem.dish?.dishId ?? "none")-\(retryCount)"
    }

    // MARK: - Thumbnail

    private var thumbnailView: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.surfaceContainerHigh)
                .frame(width: 96, height: 96)
                .overlay {
                    thumbnailContent
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                )

            if case let .loaded(_, isAI, _) = imageState {
                Text(isAI ? "AI" : "Photo")
                    .font(Typography.monoBadge)
                    .foregroundStyle(Theme.nonProfilePossibleText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color(red: 0.0, green: 0.055, blue: 0.137).opacity(0.88), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .padding(6)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var thumbnailContent: some View {
        switch imageState {
        case .idle, .loading:
            VStack(spacing: 6) {
                ProgressView()
                    .tint(Theme.primaryAccent)
                Text("Loading")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.neutralInfoText)
            }
        case let .loaded(uiImage, _, _):
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 96, height: 96)
        case .failed:
            Button {
                retryCount += 1
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "arrow.clockwise")
                        .font(.body.weight(.semibold))
                    Text("Retry")
                        .font(Typography.caption)
                }
                .foregroundStyle(Theme.primaryAccent)
                .frame(width: 96, height: 96)
            }
            .buttonStyle(.plain)
        case .unavailable:
            VStack(spacing: 4) {
                Image(systemName: "fork.knife")
                    .font(.title3)
                    .foregroundStyle(Theme.neutralInfoText)
                Text("No Photo")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.neutralInfoText)
            }
        }
    }

    // MARK: - Text Column

    private var dishTextColumn: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(scanItem.item.translatedName)
                    .font(Typography.headline)
                    .foregroundStyle(Theme.primaryAccent)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 4)

                if let price = scanItem.item.priceText, !price.isEmpty {
                    Text(price)
                        .font(Typography.monoPrice)
                        .foregroundStyle(Theme.nonProfilePossibleText)
                }
            }

            if scanItem.item.originalName.caseInsensitiveCompare(scanItem.item.translatedName) != .orderedSame {
                Text(scanItem.item.originalName)
                    .font(Typography.footnote)
                    .foregroundStyle(Theme.neutralInfoText)
            }

            if let description = scanItem.dish?.description, !description.isEmpty {
                Text(description)
                    .font(Typography.subheadline)
                    .foregroundStyle(Theme.neutralInfoText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            } else if scanItem.status == .infoUnavailable {
                Text("Dish details unavailable. Confirm ingredients with restaurant staff.")
                    .font(Typography.footnote)
                    .foregroundStyle(Theme.neutralInfoText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
    }

    // MARK: - Badges

    private var badgeCluster: some View {
        WrappingFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
            if mergedFlags.isEmpty || scanItem.status == .infoUnavailable {
                AllergenBadge(kind: .unclear)
            }
            ForEach(mergedFlags) { flag in
                AllergenBadge(kind: .flag(flag))
            }
        }
    }

    // MARK: - Image Loading

    private func loadDishImageIfNeeded() async {
        guard scanItem.status == .ok, let dish = scanItem.dish else {
            imageState = .unavailable
            return
        }

        if let cached = await ImageLoaderService.shared.cachedImage(for: dish.dishId) {
            imageState = .loaded(cached.image, isAI: cached.isAI, credit: cached.credit)
            return
        }

        imageState = .loading
        imageState = await ImageLoaderService.shared.loadImage(for: dish)
    }

    // MARK: - Accessibility

    private var accessibilitySummary: String {
        var parts: [String] = [scanItem.item.translatedName]
        if scanItem.item.originalName.caseInsensitiveCompare(scanItem.item.translatedName) != .orderedSame {
            parts.append(scanItem.item.originalName)
        }
        if let price = scanItem.item.priceText {
            parts.append(price)
        }
        if mergedFlags.isEmpty {
            parts.append("Ingredients unclear, confirm with staff")
        } else {
            parts.append(mergedFlags.map(\.labelText).joined(separator: ", "))
        }
        return parts.joined(separator: ". ")
    }
}
