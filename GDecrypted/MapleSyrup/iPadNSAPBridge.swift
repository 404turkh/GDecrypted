import Foundation
import MapleSAP
import SwiftUI
import WebKit

// The iPadN signer loads the verified SAPRuntime.zip archive.
extension GDecryptedSAPSigner {
    static let shared = GDecryptedSAPSigner()
}

struct GDecryptedSAPActionSigner: ActionSigning {
    let guid: String
    func actionSignature(body: Data) async throws -> String {
        try await GDecryptedSAPSigner.shared.sign(body, guid: guid, useCache: true, cacheSignature: false)
    }
}

struct GDecryptedSAPStoreProof: StoreProofProvider {
    func currentHeaders(guid: String) async throws -> [String: String]? {
        try await GDecryptedSAPSigner.shared.storeProofHeaders(guid: guid, useCache: true)
    }
    func provision(challenge: String, guid: String) async throws -> [String: String] {
        try await GDecryptedSAPSigner.shared.provisionStoreProof(challenge: challenge, guid: guid, useCache: true)
    }
    func reset(guid: String) async {
        await GDecryptedSAPSigner.shared.resetStoreProof(guid: guid)
    }
}

// Generate fresh KBSync values with the iPadN WASM signer.
struct GDecryptedSAPKBSyncGenerator: KBSyncGenerator {
    func generate(identity: MachineIdentity, dsid: UInt64) async throws -> Data {
        let encoded = try await GDecryptedSAPSigner.shared.kbsync(
            guid: identity.guid, dsid: String(dsid), useCache: true)
        guard let blob = Data(base64Encoded: encoded), !blob.isEmpty, blob.count <= 16 << 20 else {
            throw GDecryptedSAPToolError.message("iPadN returned invalid KBSync data")
        }
        return blob
    }
}

// Attach the signer WKWebView to the iOS view hierarchy. Detached WebViews can
// suspend background script evaluation, leaving authentication hanging.
struct GDecryptedSAPWebView: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ view: WKWebView, context: Context) { }
}
