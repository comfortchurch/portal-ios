import Foundation

/// Semantic version compare for marketing versions such as `1.5` and `1.5.0`.
enum AppVersion {
    /// True when `lhs` is strictly older than `rhs`.
    static func isOlder(_ lhs: String, than rhs: String) -> Bool {
        compare(lhs, rhs) == .orderedAscending
    }

    /// True when `lhs` is strictly newer than `rhs`.
    static func isNewer(_ lhs: String, than rhs: String) -> Bool {
        compare(lhs, rhs) == .orderedDescending
    }

    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = components(of: lhs)
        let right = components(of: rhs)
        let count = max(left.count, right.count)

        for index in 0..<count {
            let leftValue = index < left.count ? left[index] : 0
            let rightValue = index < right.count ? right[index] : 0
            if leftValue < rightValue { return .orderedAscending }
            if leftValue > rightValue { return .orderedDescending }
        }
        return .orderedSame
    }

    /// Numeric dotted components. Non-numeric suffixes such as `1.5-beta` use the
    /// leading integer of each segment; empty or invalid input becomes `[0]`.
    static func components(of version: String) -> [Int] {
        let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [0] }

        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        let values = parts.map { segment -> Int in
            let digits = segment.prefix { $0.isNumber }
            return Int(digits) ?? 0
        }
        return values.isEmpty ? [0] : values
    }
}
