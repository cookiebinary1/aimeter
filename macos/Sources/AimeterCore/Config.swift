import Foundation

public struct ProviderInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let isOAuth: Bool

    public init(id: String, name: String, isOAuth: Bool) {
        self.id = id
        self.name = name
        self.isOAuth = isOAuth
    }
}

/// Mirrors `adminProviders` in admin.go (also the default dashboard order).
public let builtInProviders: [ProviderInfo] = [
    ProviderInfo(id: "anthropic", name: "Anthropic", isOAuth: true),
    ProviderInfo(id: "codex", name: "OpenAI Codex", isOAuth: true),
    ProviderInfo(id: "zai", name: "Z.AI", isOAuth: false),
    ProviderInfo(id: "kimi", name: "Kimi", isOAuth: false),
    ProviderInfo(id: "minimax", name: "MiniMax Code", isOAuth: false),
    ProviderInfo(id: "openrouter", name: "OpenRouter", isOAuth: false),
    ProviderInfo(id: "elevenlabs", name: "ElevenLabs", isOAuth: false),
    ProviderInfo(id: "meshy", name: "Meshy", isOAuth: false),
    ProviderInfo(id: "alibaba", name: "Alibaba", isOAuth: false),
]

public struct ServiceItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public var hidden: Bool
    public let custom: Bool
    public var cost: String
    public var source: String

    public var isConfigured: Bool {
        !source.isEmpty && source != "missing"
    }

    public init(id: String, name: String, hidden: Bool, custom: Bool, cost: String, source: String) {
        self.id = id
        self.name = name
        self.hidden = hidden
        self.custom = custom
        self.cost = cost
        self.source = source
    }
}

/// Reads and writes `~/.config/aimeter/credentials.json` while preserving
/// unknown fields and enforcing 0600 file permissions.
public struct CredentialsStore {
    public let url: URL

    public init(url: URL = CredentialsStore.defaultURL()) {
        self.url = url
    }

    public static func defaultURL() -> URL {
        if let xdg = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"], !xdg.isEmpty {
            return URL(fileURLWithPath: xdg)
                .appendingPathComponent("aimeter", isDirectory: true)
                .appendingPathComponent("credentials.json")
        }
        return URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("aimeter", isDirectory: true)
            .appendingPathComponent("credentials.json")
    }

    public func loadServices(sources: [String: String]) -> [ServiceItem] {
        let raw = loadRawObject()
        let dashboard = raw["dashboard"] as? [String: Any] ?? [:]
        let order = dashboard["order"] as? [String] ?? []
        let hidden = Set(dashboard["hidden"] as? [String] ?? [])
        let costs = raw["costs"] as? [String: String] ?? [:]

        var items: [ServiceItem] = builtInProviders.map { p in
            ServiceItem(
                id: p.id,
                name: p.name,
                hidden: hidden.contains(p.id),
                custom: false,
                cost: costs[p.id] ?? "",
                source: sources[p.id] ?? "missing"
            )
        }

        if let customList = raw["custom"] as? [[String: Any]] {
            for entry in customList {
                if let name = entry["name"] as? String, !name.isEmpty {
                    let id = "custom:\(name)"
                    items.append(
                        ServiceItem(
                            id: id,
                            name: name,
                            hidden: hidden.contains(id),
                            custom: true,
                            cost: costs[id] ?? "",
                            source: sources[id] ?? "missing"
                        )
                    )
                }
            }
        }

        var rank: [String: Int] = [:]
        for (i, id) in order.enumerated() {
            rank[id] = i
        }
        items.sort { a, b in
            let ra = rank[a.id] ?? Int.max
            let rb = rank[b.id] ?? Int.max
            if ra != rb { return ra < rb }
            return false
        }
        return items
    }

    public func hasConfigSecret(providerID: String) -> Bool {
        let raw = loadRawObject()
        guard let section = raw[providerID] as? [String: Any] else { return false }
        let isOAuth = builtInProviders.first(where: { $0.id == providerID })?.isOAuth ?? false
        let key = isOAuth ? "access_token" : "api_key"
        guard let val = section[key] as? String else { return false }
        return !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func saveDashboard(order: [String], hidden: [String]) throws {
        var raw = loadRawObject()
        var dashboard: [String: Any] = ["order": order]
        if !hidden.isEmpty {
            dashboard["hidden"] = hidden
        }
        raw["dashboard"] = dashboard
        try saveRawObject(raw)
    }

    public func saveSecret(providerID: String, value: String) throws {
        var raw = loadRawObject()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let isOAuth = builtInProviders.first(where: { $0.id == providerID })?.isOAuth ?? false
        let key = isOAuth ? "access_token" : "api_key"

        if trimmed.isEmpty {
            if isOAuth {
                raw.removeValue(forKey: providerID)
            } else if var section = raw[providerID] as? [String: Any] {
                section.removeValue(forKey: key)
                if section.isEmpty {
                    raw.removeValue(forKey: providerID)
                } else {
                    raw[providerID] = section
                }
            }
        } else {
            var section = raw[providerID] as? [String: Any] ?? [:]
            section[key] = trimmed
            raw[providerID] = section
        }
        try saveRawObject(raw)
    }

    public func saveCost(providerID: String, value: String) throws {
        var raw = loadRawObject()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        var costs = raw["costs"] as? [String: String] ?? [:]
        if trimmed.isEmpty {
            costs.removeValue(forKey: providerID)
        } else {
            costs[providerID] = trimmed
        }
        if costs.isEmpty {
            raw.removeValue(forKey: "costs")
        } else {
            raw["costs"] = costs
        }
        try saveRawObject(raw)
    }

    private func loadRawObject() -> [String: Any] {
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return [:]
        }
        return obj
    }

    private func saveRawObject(_ obj: [String: Any]) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let data = try JSONSerialization.data(
            withJSONObject: obj,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        let tmp = dir.appendingPathComponent(".credentials.json.tmp.\(UUID().uuidString)")
        FileManager.default.createFile(
            atPath: tmp.path,
            contents: data,
            attributes: [.posixPermissions: 0o600]
        )
        _ = try FileManager.default.replaceItemAt(url, withItemAt: tmp)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

/// Parses `aimeter -show-creds` output (`<id>  <source>` per line).
public func parseCredSources(_ output: String) -> [String: String] {
    var result: [String: String] = [:]
    for line in output.split(whereSeparator: \.isNewline) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { continue }
        // Split on two or more spaces (or first whitespace run).
        if let range = trimmed.range(of: #"\s{2,}"#, options: .regularExpression) {
            let id = String(trimmed[..<range.lowerBound])
            let src = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !id.isEmpty {
                result[id] = src.isEmpty ? "missing" : src
            }
        }
    }
    return result
}
