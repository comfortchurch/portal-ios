import Foundation

enum AppStoreListingFetch: Equatable {
    case failed
    case completed(AppStoreListing?)
}

enum AppUpdateConfigFetch: Equatable {
    case failed
    case completed(AppUpdateConfig?)
}

protocol AppUpdateFetching {
    func fetchStoreListing() async -> AppStoreListingFetch
    func fetchConfig() async -> AppUpdateConfigFetch
}

struct AppUpdateService: AppUpdateFetching {
    static let lookupURL = URL(
        string: "https://itunes.apple.com/lookup?bundleId=in.comfortchurch.portal&country=in"
    )!
    static let configURL = URL(string: "https://portal-v2.comfortchurch.in/api/app-config/")!

    var session: URLSession = .shared

    func fetchStoreListing() async -> AppStoreListingFetch {
        guard let (data, response) = await getWithResponse(Self.lookupURL) else {
            return .failed
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return .failed
        }
        return .completed(AppUpdateJSON.storeListing(from: data))
    }

    func fetchConfig() async -> AppUpdateConfigFetch {
        guard let (data, response) = await getWithResponse(Self.configURL) else {
            return .failed
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return .failed
        }
        return .completed(AppUpdateJSON.config(from: data))
    }

    private func getWithResponse(_ url: URL) async -> (Data, URLResponse)? {
        do {
            return try await session.data(from: url)
        } catch {
            return nil
        }
    }
}
