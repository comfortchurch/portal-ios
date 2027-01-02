import Foundation

protocol AppUpdateFetching {
    func fetchStoreListing() async -> AppStoreListing?
    func fetchConfig() async -> AppUpdateConfig?
}

struct AppUpdateService: AppUpdateFetching {
    static let lookupURL = URL(
        string: "https://itunes.apple.com/lookup?bundleId=in.comfortchurch.portal&country=in"
    )!
    static let configURL = URL(string: "https://portal-v2.comfortchurch.in/api/app-config/")!

    var session: URLSession = .shared

    func fetchStoreListing() async -> AppStoreListing? {
        guard let data = await get(Self.lookupURL) else { return nil }
        return AppUpdateJSON.storeListing(from: data)
    }

    func fetchConfig() async -> AppUpdateConfig? {
        guard let (data, response) = await getWithResponse(Self.configURL) else {
            return nil
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return nil
        }
        return AppUpdateJSON.config(from: data)
    }

    private func get(_ url: URL) async -> Data? {
        await getWithResponse(url)?.0
    }

    private func getWithResponse(_ url: URL) async -> (Data, URLResponse)? {
        do {
            return try await session.data(from: url)
        } catch {
            return nil
        }
    }
}
