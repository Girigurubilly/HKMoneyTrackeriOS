import Foundation

enum WebSnapshotIOError: Error, Equatable {
    case invalidJSON
    case notASnapshot
    case emptyLedger
}

/// Native import/export of the web app JSON backup shape (`exportSnapshot`).
enum WebSnapshotIO {
    /// Known array/object stores filled with `[]` when absent so the app can read them.
    static let defaultEmptyArrayKeys = [
        "accounts", "categories", "transactions", "recurring", "budgets", "trips",
        "goals", "allowances", "oneOffs", "fxRates", "snapshots", "adhocBudgets",
        "deposits", "promoSavings", "yearlyPlans", "wishlist", "holdings",
        "retirementAccounts", "retirementAssetAccess",
    ]

    /// Accepts web `AppSnapshot` JSON or an IndexedDB dump keyed by store names.
    /// Preserves unknown top-level keys (lastFxSyncAt, fcConfirmedFacts, tripLibrary, …).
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

        // Start from the full dict so unknown top-level keys survive round-trip.
        var snap = dict
        for key in defaultEmptyArrayKeys {
            if snap[key] == nil { snap[key] = [] }
        }
        if snap["mortgage"] == nil { snap["mortgage"] = [] }
        if snap["retirement"] == nil { snap["retirement"] = [] }
        if snap["lifePlan"] == nil { snap["lifePlan"] = dict["lifePlans"] ?? [] }
        if snap["schemaVersion"] == nil { snap["schemaVersion"] = 3 }
        if snap["exportedAt"] == nil { snap["exportedAt"] = ISO8601DateFormatter().string(from: Date()) }
        if snap["annualTravelBudget"] == nil { snap["annualTravelBudget"] = 0 }
        if snap["defaultCurrency"] == nil { snap["defaultCurrency"] = "HKD" }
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

    /// Keys that may differ after a lossless Book import→export without user edits.
    /// Keep this list tight; golden tests fail if anything else drifts.
    static let roundTripWhitelist: Set<String> = [
        "exportedAt", // always refreshed on encode
        "lifePlans",  // mirror of lifePlan added on encode when absent
    ]
}
