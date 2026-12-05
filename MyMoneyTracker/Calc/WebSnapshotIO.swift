import Foundation

enum WebSnapshotIOError: Error, Equatable {
    case invalidJSON
    case notASnapshot
    case emptyLedger
}

/// Native import/export of the web app JSON backup shape (`exportSnapshot`).
enum WebSnapshotIO {
    static let storeKeys = [
        "accounts", "categories", "transactions", "recurring", "budgets", "trips",
        "goals", "allowances", "oneOffs", "fxRates", "snapshots", "adhocBudgets",
        "deposits", "promoSavings", "yearlyPlans", "wishlist", "holdings",
        "retirementAccounts", "retirementAssetAccess",
    ]

    /// Accepts web `AppSnapshot` JSON or an IndexedDB dump keyed by store names.
    static func parse(_ data: Data) throws -> [String: Any] {
        let obj: Any
        do {
            obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw WebSnapshotIOError.invalidJSON
        }
        guard var dict = obj as? [String: Any] else { throw WebSnapshotIOError.notASnapshot }

        // Meta array → flatten settings onto root when present.
        if let meta = dict["meta"] as? [[String: Any]],
           let settings = meta.first(where: { ($0["key"] as? String) == "settings" }) ?? meta.first {
            if dict["schemaVersion"] == nil { dict["schemaVersion"] = settings["schemaVersion"] ?? 3 }
            if dict["defaultCurrency"] == nil { dict["defaultCurrency"] = settings["defaultCurrency"] ?? "HKD" }
            if dict["annualTravelBudget"] == nil { dict["annualTravelBudget"] = settings["annualTravelBudget"] ?? 0 }
            if dict["budgetTargetMode"] == nil, settings["budgetTargetMode"] != nil { dict["budgetTargetMode"] = settings["budgetTargetMode"] as Any }
            if dict["depositCategoryId"] == nil, settings["depositCategoryId"] != nil { dict["depositCategoryId"] = settings["depositCategoryId"] as Any }
        }

        if dict["lifePlan"] == nil, let life = dict["lifePlans"] { dict["lifePlan"] = life }

        let accounts = dict["accounts"] as? [[String: Any]] ?? []
        let txs = dict["transactions"] as? [[String: Any]] ?? []
        if accounts.isEmpty && txs.isEmpty { throw WebSnapshotIOError.emptyLedger }

        var snap: [String: Any] = [:]
        for key in storeKeys {
            snap[key] = dict[key] ?? []
        }
        snap["mortgage"] = dict["mortgage"] ?? []
        snap["retirement"] = dict["retirement"] ?? []
        snap["lifePlan"] = dict["lifePlan"] ?? dict["lifePlans"] ?? []
        snap["schemaVersion"] = dict["schemaVersion"] ?? 3
        snap["exportedAt"] = dict["exportedAt"] ?? ISO8601DateFormatter().string(from: Date())
        snap["annualTravelBudget"] = dict["annualTravelBudget"] ?? 0
        snap["defaultCurrency"] = dict["defaultCurrency"] ?? "HKD"
        if let mode = dict["budgetTargetMode"] { snap["budgetTargetMode"] = mode }
        if let dep = dict["depositCategoryId"] { snap["depositCategoryId"] = dep }
        return snap
    }

    static func encode(_ snapshot: [String: Any]) throws -> Data {
        var out = snapshot
        out["schemaVersion"] = snapshot["schemaVersion"] ?? 3
        out["exportedAt"] = ISO8601DateFormatter().string(from: Date())
        // Prefer lifePlan array key used by web export.
        if out["lifePlans"] == nil, let life = out["lifePlan"] { out["lifePlans"] = life }
        return try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
    }
}
