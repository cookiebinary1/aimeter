import Foundation

/// Mirrors the `aimeter -json` schema (see output.go).
public struct Panel: Decodable, Equatable {
    public let provider: String
    public let note: String?
    public let cost: String?
    public let error: String?
    public let gauges: [Gauge]

    public static func decodeList(_ data: Data) throws -> [Panel] {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([Panel].self, from: data)
    }
}

public struct Gauge: Decodable, Equatable {
    public let label: String
    /// 0-100, or negative when the service reports only a balance.
    public let used: Double
    public let detail: String?
    public let resetsAt: Date?
    public let window: String?

    /// nil for balance-only gauges.
    public var percent: Double? {
        used < 0 ? nil : min(used, 100)
    }

    public func resetText(now: Date) -> String? {
        guard let resetsAt else { return nil }
        let remaining = resetsAt.timeIntervalSince(now)
        return remaining <= 0 ? "resets now" : "resets in " + formatDuration(remaining)
    }

    /// Share of the quota window that has already passed, 0-100.
    public func elapsedPercent(now: Date) -> Double? {
        guard let resetsAt, let window, let length = parseGoDuration(window), length > 0 else { return nil }
        return min(max(100 * (1 - resetsAt.timeIntervalSince(now) / length), 0), 100)
    }
}

/// Same thresholds as pctColor in main.go.
public enum Level: Equatable {
    case ok, elevated, high, critical

    public init(percent: Double) {
        switch percent {
        case 90...: self = .critical
        case 75...: self = .high
        case 50...: self = .elevated
        default: self = .ok
        }
    }
}

public func highestUsage(_ panels: [Panel]) -> Double? {
    panels.flatMap(\.gauges).compactMap(\.percent).max()
}

/// Same output as formatDuration in main.go, e.g. "1h 58m" or "6d 9h".
public func formatDuration(_ interval: TimeInterval) -> String {
    let minutes = Int(interval) / 60
    let hours = minutes / 60
    if hours >= 48 { return "\(hours / 24)d \(hours % 24)h" }
    if hours >= 1 { return String(format: "%dh %02dm", hours, minutes % 60) }
    return "\(minutes)m"
}

/// Parses the h/m/s subset of Go's Duration.String(), e.g. "168h0m0s".
public func parseGoDuration(_ text: String) -> TimeInterval? {
    var total = 0.0
    var number = ""
    for ch in text {
        if ch.isNumber || ch == "." {
            number.append(ch)
            continue
        }
        guard let value = Double(number) else { return nil }
        switch ch {
        case "h": total += value * 3600
        case "m": total += value * 60
        case "s": total += value
        default: return nil
        }
        number = ""
    }
    return number.isEmpty && !text.isEmpty ? total : nil
}
