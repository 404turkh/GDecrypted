import Foundation
import MapleSAP

@MainActor
final class StoreClient {
    private(set) var account: StoreAccount
    private var store: StoreSession?
    private var transport: AppleAuthenticationTransport?
    init(account: StoreAccount) { self.account = account }
    var appleId: String { account.email }
    func close() { transport?.close(); transport = nil; store = nil }
    private func session() throws -> StoreSession {
        if let store = store { return store }
        let transport = AppleAuthenticationTransport(cookies: account.cookies)
        let store = try StoreSession(account: account, identity: KeychainMachineIdentity.loadOrCreate(),
            transport: transport, generator: GDecryptedSAPKBSyncGenerator(), persistence: KeychainKBSync(),
            accountPersistence: KeychainStoreAccount(), progress: { stage in
                await MainActor.run {
                    switch stage {
                    case .purchase: AppData.shared.applicationStatus = "Obtaining free app…"
                    case .bag, .latest: AppData.shared.applicationStatus = "Finding available versions…"
                    default: AppData.shared.applicationStatus = "Preparing download…"
                    }
                    #if DEBUG
                    print("Apple Store stage: \(stage.rawValue)")
                    #endif
                }
            })
        self.transport = transport; self.store = store
        return store
    }
    func lookup(_ input: String, country: String? = nil) async throws -> StoreApp { try await session().lookup(input, country: country) }
    func descriptor(app: StoreApp, version: String = "") async throws -> StoreDownload {
        AppData.shared.storeRequestCount += 1
        defer { AppData.shared.storeRequestCount -= 1 }
        do {
            let current = try session()
            let result = try await current.descriptor(app: app, externalVersionID: version)
            // The validated -128 Apple response may correct the storefront.
            account = await current.currentAccount()
            AppData.shared.trackLicense(app, account)
            return result
        }
        catch {
            if let storeError = error as? StoreError, storeError == .sessionExpired {
                // User interaction is required: passwords and 2FA are not saved.
                // Keep Keychain credentials intact instead of inventing a token.
                AppData.shared.authenticationError = storeError.localizedDescription
                AppData.shared.selectedTab = .account
            }
            #if DEBUG
            print("Apple Store failure: category=\(ResponseDiagnostic.category(error))")
            #endif
            throw error
        }
    }
}

nonisolated struct PurchaseRecord: Codable, Sendable {
    let name: String
    let date: Date?

    static func parseDate(_ raw: Any?) -> Date? {
        guard let raw else { return nil }
        let value = String(describing: raw).trimmingCharacters(in: .whitespacesAndNewlines)
        if let number = Double(value), number.isFinite, number > 0 {
            return Date(timeIntervalSince1970: number > 1e10 ? number / 1000 : number)
        }
        let iso = ISO8601DateFormatter()
        if let result = iso.date(from: value) { return result }
        iso.formatOptions.insert(.withFractionalSeconds)
        if let result = iso.date(from: value) { return result }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.timeZone = TimeZone(secondsFromGMT: 0)
        for format in ["MMM d, yyyy", "MMMM d, yyyy", "M/d/yyyy", "yyyy-MM-dd", "MMM d, yyyy 'at' h:mm a"] {
            parser.dateFormat = format
            if let result = parser.date(from: value) { return result }
        }
        return nil
    }
}

extension StoreClient {
    func purchases() async throws -> [String: PurchaseRecord] {
        let client = try session()
        var rows = [String: PurchaseRecord]()
        let current = Calendar(identifier: .gregorian).component(.year, from: Date())
        for year in stride(from: current, through: 2008, by: -1) {
            var seen = Set<String>()
            for page in 1...1000 {
                try Task.checkCancellation()
                let bytes = try await client.purchasePage(year: year, page: page)
                guard let root = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
                      let envelope = root["data"] as? [String: Any],
                      let attributes = envelope["attributes"] as? [String: Any],
                      let invoices = attributes["purchases"] as? [[String: Any]] else { throw URLError(.cannotParseResponse) }
                let count = seen.count
                for invoice in invoices {
                    let order = invoice["order-id"] ?? invoice["orderId"]
                    if let order, !seen.insert(String(describing: order)).inserted { continue }
                    let date = PurchaseRecord.parseDate(invoice["invoice-date"] ?? invoice["invoiceDate"])
                    for entry in invoice["items"] as? [[String: Any]] ?? [] {
                        let kind = (entry["kind"] as? String ?? "").lowercased()
                        guard kind == "app" || kind.hasSuffix(" app"),
                              let raw = entry["item-id"] ?? entry["itemId"],
                              let number = Int(String(describing: raw)), number > 0 else { continue }
                        let id = String(number)
                        let title = (entry["item-name"] ?? entry["itemName"] ?? entry["item-title"] ?? entry["itemTitle"]) as? String
                        let purchased = PurchaseRecord.parseDate(entry["purchase-date"] ?? entry["purchaseDate"]) ?? date
                        if rows[id] == nil || (rows[id]?.date ?? .distantPast) < (purchased ?? .distantPast) {
                            rows[id] = PurchaseRecord(name: title ?? id, date: purchased)
                        }
                    }
                }
                if (attributes["is-complete"] ?? attributes["isComplete"]) as? Bool ?? true { break }
                guard seen.count > count, page < 1000 else { throw URLError(.cannotParseResponse) }
            }
        }
        return rows
    }
}
