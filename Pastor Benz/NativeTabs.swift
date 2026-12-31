import Foundation
import HotwireNative
import UIKit

/// Tab destinations from the Hotwire path configuration (`settings.tabs`).
struct NativeTabSpec: Equatable {
    let id: String
    let path: String
    let titleEn: String
    let titleTa: String
    let symbol: String
    let selectedSymbol: String

    func title(for language: AppLanguage) -> String {
        language == .tamil ? titleTa : titleEn
    }

    func hotwireTab(baseURL: URL, language: AppLanguage) -> HotwireTab {
        HotwireTab(
            id: id,
            title: title(for: language),
            image: UIImage(systemName: symbol),
            selectedImage: UIImage(systemName: selectedSymbol),
            url: url(baseURL: baseURL)
        )
    }

    func url(baseURL: URL) -> URL {
        if path == "/" {
            return baseURL
        }
        return URL(string: path, relativeTo: baseURL)?.absoluteURL ?? baseURL
    }

    /// Home matches only `/`. Other tabs match their path prefix so nested
    /// screens stay on the same tab.
    func matches(_ url: URL) -> Bool {
        let candidate = url.path.isEmpty ? "/" : url.path
        if path == "/" {
            return candidate == "/"
        }
        let normalizedTab = path.hasSuffix("/") ? String(path.dropLast()) : path
        let normalizedCandidate = candidate.hasSuffix("/") && candidate != "/"
            ? String(candidate.dropLast())
            : candidate
        return normalizedCandidate == normalizedTab
            || candidate.hasPrefix(normalizedTab + "/")
            || candidate.hasPrefix(path)
    }
}

enum NativeTabs {
    static let fallback: [NativeTabSpec] = [
        NativeTabSpec(
            id: "home",
            path: "/",
            titleEn: "Home",
            titleTa: "முகப்பு",
            symbol: "house",
            selectedSymbol: "house.fill"
        ),
        NativeTabSpec(
            id: "videos",
            path: "/videos/",
            titleEn: "Videos",
            titleTa: "வீடியோக்கள்",
            symbol: "play.circle",
            selectedSymbol: "play.circle.fill"
        ),
        NativeTabSpec(
            id: "find_us",
            path: "/find-us",
            titleEn: "Find Us",
            titleTa: "இருப்பிடம்",
            symbol: "mappin.and.ellipse",
            selectedSymbol: "mappin.circle.fill"
        ),
        NativeTabSpec(
            id: "offerings",
            path: "/offerings",
            titleEn: "Offering",
            titleTa: "பங்களிப்பு",
            symbol: "gift",
            selectedSymbol: "gift.fill"
        )
    ]

    static func specs(from data: Data) -> [NativeTabSpec] {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let settings = json["settings"] as? [String: Any],
            let tabs = settings["tabs"] as? [[String: Any]]
        else {
            return fallback
        }

        let parsed = tabs.compactMap(spec(from:))
        return parsed.isEmpty ? fallback : parsed
    }

    static func bundledSpecs() -> [NativeTabSpec] {
        guard
            let url = Bundle.main.url(forResource: "path-configuration", withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else {
            return fallback
        }
        return specs(from: data)
    }

    private static func spec(from dictionary: [String: Any]) -> NativeTabSpec? {
        guard
            let path = dictionary["path"] as? String,
            let titleEn = (dictionary["title_en"] as? String) ?? (dictionary["title"] as? String)
        else {
            return nil
        }

        let titleTa = (dictionary["title_ta"] as? String) ?? titleEn
        let id = (dictionary["id"] as? String) ?? path
        let symbol = (dictionary["ios_sf_symbol"] as? String) ?? "circle"
        let selected = (dictionary["ios_sf_symbol_selected"] as? String) ?? symbol
        return NativeTabSpec(
            id: id,
            path: path,
            titleEn: titleEn,
            titleTa: titleTa,
            symbol: symbol,
            selectedSymbol: selected
        )
    }
}
