import Foundation
import UIKit

struct LoadedDishImage: Sendable {
    let image: UIImage
    let isAI: Bool
    let credit: String?
}

enum DishImageLoadState: Equatable {
    case idle
    case loading
    case loaded(UIImage, isAI: Bool, credit: String?)
    case failed
    case unavailable

    static func == (lhs: DishImageLoadState, rhs: DishImageLoadState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.loading, .loading), (.failed, .failed), (.unavailable, .unavailable):
            return true
        case let (.loaded(lImg, lAI, lCredit), .loaded(rImg, rAI, rCredit)):
            return lImg === rImg && lAI == rAI && lCredit == rCredit
        default:
            return false
        }
    }
}

/// Polls `GET /v1/dishes/{dish_id}/image` for pending dish visuals and caches downloaded images in memory.
actor ImageLoaderService {
    static let shared = ImageLoaderService()

    private let apiClient: APIClient
    private let pollDelays: [Duration]
    private var cache: [String: LoadedDishImage] = [:]

    init(
        apiClient: APIClient = .shared,
        pollDelays: [Duration] = [
            .milliseconds(800),
            .seconds(1.5),
            .seconds(2),
            .seconds(3),
            .seconds(4),
            .seconds(5)
        ]
    ) {
        self.apiClient = apiClient
        self.pollDelays = pollDelays
    }

    func cachedImage(for dishId: String) -> LoadedDishImage? {
        cache[dishId]
    }

    func loadImage(for dish: Dish) async -> DishImageLoadState {
        if let cached = cache[dish.dishId] {
            return .loaded(cached.image, isAI: cached.isAI, credit: cached.credit)
        }

        if let rawURL = dish.imageURL, let url = URL(string: rawURL) {
            if let loaded = await downloadAndCache(url: url, dishId: dish.dishId, isAI: dish.imageIsAI, credit: dish.imageCredit) {
                return .loaded(loaded.image, isAI: loaded.isAI, credit: loaded.credit)
            }
            return .failed
        }

        // Poll GET /v1/dishes/{dish_id}/image until ready, failed, or attempts exhausted.
        for delay in pollDelays {
            if Task.isCancelled { return .idle }

            do {
                let result = try await apiClient.fetchDishImage(dishId: dish.dishId)
                switch result.status {
                case .ready:
                    guard let rawURL = result.url, let url = URL(string: rawURL) else {
                        return .failed
                    }
                    if let loaded = await downloadAndCache(url: url, dishId: dish.dishId, isAI: result.isAI, credit: result.credit) {
                        return .loaded(loaded.image, isAI: loaded.isAI, credit: loaded.credit)
                    }
                    return .failed
                case .pending:
                    try await Task.sleep(for: delay)
                case .failed:
                    return .failed
                }
            } catch is CancellationError {
                return .idle
            } catch {
                return .failed
            }
        }

        // Final attempt after the last delay.
        if Task.isCancelled { return .idle }
        do {
            let result = try await apiClient.fetchDishImage(dishId: dish.dishId)
            if result.status == .ready,
               let rawURL = result.url,
               let url = URL(string: rawURL),
               let loaded = await downloadAndCache(url: url, dishId: dish.dishId, isAI: result.isAI, credit: result.credit) {
                return .loaded(loaded.image, isAI: loaded.isAI, credit: loaded.credit)
            }
            return .failed
        } catch {
            return .failed
        }
    }

    private func downloadAndCache(
        url: URL,
        dishId: String,
        isAI: Bool,
        credit: String?
    ) async -> LoadedDishImage? {
        do {
            let data = try await apiClient.downloadImageData(from: url)
            guard let image = UIImage(data: data) else {
                return nil
            }
            let loaded = LoadedDishImage(image: image, isAI: isAI, credit: credit)
            cache[dishId] = loaded
            return loaded
        } catch {
            return nil
        }
    }
}
