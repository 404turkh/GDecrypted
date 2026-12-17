import SwiftUI

struct DeviceSetupView: View {
    var body: some View {
        Form {
            Section("On-device decryption") {
                Text("Decrypt downloaded apps directly in GDecrypted. Keep GDecrypted open until verification finishes.")
            }
            SigningIdentitySection()
        }
        .glassCanvas()
        .navigationTitle("Decrypter")
        .navigationBarTitleDisplayMode(.inline)
    }
}

