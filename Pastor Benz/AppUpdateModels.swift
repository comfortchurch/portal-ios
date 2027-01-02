import Foundation

struct AppStoreListing: Equatable {
    let version: String
    let trackViewURL: URL?
    let trackId: Int?

    /// App Store page from `trackViewUrl`, falling back to `trackId`.
    var storeURL: URL? {
        if let trackViewURL {
            return trackViewURL
        }
        if let trackId {
            return URL(string: "https://apps.apple.com/app/id\(trackId)")
        }
        return nil
    }
}

struct AppUpdateConfig: Equatable {
    let updateMode: String?
    let minIOSVersion: String?
    let iosStoreURL: URL?
}

enum AppUpdateJSON {
    static func storeListing(from data: Data) -> AppStoreListing? {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let results = json["results"] as? [[String: Any]],
            let first = results.first,
            let version = stringValue(first["version"]),
            !version.isEmpty
        else {
            return nil
        }

        let trackViewURL = urlValue(first["trackViewUrl"])
        let trackId = intValue(first["trackId"])
        return AppStoreListing(version: version, trackViewURL: trackViewURL, trackId: trackId)
    }

    /// Missing, empty, or unreadable payloads mean "no force".
    static func config(from data: Data?) -> AppUpdateConfig? {
        guard
            let data,
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        let minIOSVersion = stringValue(json["min_ios_version"])
        return AppUpdateConfig(
            updateMode: stringValue(json["update_mode"]),
            minIOSVersion: minIOSVersion?.isEmpty == true ? nil : minIOSVersion,
            iosStoreURL: urlValue(json["ios_store_url"])
        )
    }

    private static func stringValue(_ raw: Any?) -> String? {
        if let value = raw as? String {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let value = raw as? NSNumber {
            return value.stringValue
        }
        return nil
    }

    private static func intValue(_ raw: Any?) -> Int? {
        if let value = raw as? Int { return value }
        if let value = raw as? NSNumber { return value.intValue }
        if let value = raw as? String { return Int(value) }
        return nil
    }

    private static func urlValue(_ raw: Any?) -> URL? {
        guard let string = stringValue(raw) else { return nil }
        return URL(string: string)
    }
}
