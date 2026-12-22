import SwiftUI

/// Merged, deduplicated warning badge item ready for 3-encoding display.
struct MergedFlag: Identifiable, Hashable {
    let code: String
    let likelihood: FlagLikelihood
    let source: FlagSource
    let matchesProfile: Bool

    var id: String { code }

    var displayName: String {
        WarningCode(rawValue: code)?.displayName ?? code.replacingOccurrences(of: "_", with: " ").capitalized
    }

    var labelText: String {
        switch likelihood {
        case .listed, .common:
            return "Contains: \(displayName)"
        case .possible:
            return "May Contain: \(displayName)"
        }
    }

    static func merge(
        menuFlags: [Flag],
        dishFlags: [Flag],
        activeWarningCodes: Set<WarningCode>
    ) -> [MergedFlag] {
        var bestByCode: [String: Flag] = [:]
        for flag in menuFlags + dishFlags {
            if let existing = bestByCode[flag.code] {
                if severityRank(flag.likelihood) > severityRank(existing.likelihood) {
                    bestByCode[flag.code] = flag
                }
            } else {
                bestByCode[flag.code] = flag
            }
        }

        return bestByCode.values
            .map { flag in
                let isProfile = flag.warningCode.map { activeWarningCodes.contains($0) } ?? false
                return MergedFlag(
                    code: flag.code,
                    likelihood: flag.likelihood,
                    source: flag.source,
                    matchesProfile: isProfile
                )
            }
            .sorted { lhs, rhs in
                if lhs.matchesProfile != rhs.matchesProfile {
                    return lhs.matchesProfile && !rhs.matchesProfile
                }
                let lRank = severityRank(lhs.likelihood)
                let rRank = severityRank(rhs.likelihood)
                if lRank != rRank {
                    return lRank > rRank
                }
                return lhs.displayName < rhs.displayName
            }
    }

    private static func severityRank(_ likelihood: FlagLikelihood) -> Int {
        switch likelihood {
        case .listed: return 3
        case .common: return 2
        case .possible: return 1
        }
    }
}

/// 3-encoding allergen & dietary badge (Icon + Explicit Label + Solid/Dashed Border).
struct AllergenBadge: View {
    enum Kind {
        case flag(MergedFlag)
        case unclear
    }

    let kind: Kind

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: iconName)
                .font(.caption.weight(.semibold))
                .accessibilityHidden(true)

            Text(text)
                .font(Typography.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(backgroundColor, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(style: strokeStyle)
                .foregroundStyle(borderColor)
        )
    }

    private var iconName: String {
        switch kind {
        case .unclear:
            return "info.circle.fill"
        case .flag(let flag):
            switch (flag.matchesProfile, flag.likelihood) {
            case (true, .listed), (true, .common):
                return "exclamationmark.triangle.fill"
            case (true, .possible):
                return "questionmark.circle.fill"
            case (false, .listed), (false, .common):
                return "exclamationmark.circle.fill"
            case (false, .possible):
                return "questionmark.circle.fill"
            }
        }
    }

    private var text: String {
        switch kind {
        case .unclear:
            return "Ingredients Unclear · Confirm with staff"
        case .flag(let flag):
            return flag.labelText
        }
    }

    private var backgroundColor: Color {
        switch kind {
        case .unclear:
            return Theme.surfaceContainerHigh
        case .flag(let flag):
            if flag.matchesProfile {
                return Theme.errorContainer
            }
            return flag.likelihood == .possible ? Theme.surfaceContainerHigh : Theme.tertiaryContainer
        }
    }

    private var foregroundColor: Color {
        switch kind {
        case .unclear:
            return Theme.neutralInfoText
        case .flag(let flag):
            if flag.matchesProfile {
                return Theme.onErrorContainer
            }
            return flag.likelihood == .possible ? Theme.nonProfilePossibleText : Theme.onTertiaryContainer
        }
    }

    private var borderColor: Color {
        switch kind {
        case .unclear:
            return Theme.neutralInfoBorder
        case .flag(let flag):
            if flag.matchesProfile {
                return Theme.onErrorContainer
            }
            return flag.likelihood == .possible ? Theme.nonProfilePossibleBorder : Theme.onTertiaryContainer
        }
    }

    private var strokeStyle: StrokeStyle {
        switch kind {
        case .unclear:
            return StrokeStyle(lineWidth: 1)
        case .flag(let flag):
            if flag.matchesProfile {
                return flag.likelihood == .possible
                    ? StrokeStyle(lineWidth: 2, dash: [5, 3])
                    : StrokeStyle(lineWidth: 2)
            }
            return flag.likelihood == .possible
                ? StrokeStyle(lineWidth: 1.5, dash: [5, 3])
                : StrokeStyle(lineWidth: 2)
        }
    }
}

/// Flow layout that wraps badges onto new lines without clipping at large Dynamic Type sizes.
struct WrappingFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            totalWidth = max(totalWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }

        return CGSize(width: proposal.width ?? totalWidth, height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
