import SwiftUI
import MapleSAP

struct LoginPanel: View {
    var modal = false
    @EnvironmentObject private var data: AppData
    @Environment(\.dismiss) private var dismiss
    @FocusState private var editingCode: Bool
    private var fieldColor: Color { modal ? AppPalette.selection : AppPalette.panel }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: data.hasSent2FACode ? "lock.shield.fill" : "person.crop.circle.fill")
                    .font(.system(size: data.hasSent2FACode ? 56 : 64))
                Text(data.hasSent2FACode ? "Two-factor authentication".localized : "Sign in to your Apple Account".localized)
                    .font(.title.bold())
                if data.hasSent2FACode {
                    Text("Enter your verification code.").foregroundStyle(.secondary)
                    verification
                } else {
                    Text("Sign in to choose and download App Store versions.").foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        TextField("Email or phone number", text: $data.appleId)
                            .keyboardType(.emailAddress).textContentType(.username).frame(minHeight: 50)
                        Divider()
                        SecureField("Password", text: $data.password)
                            .textContentType(.password).frame(minHeight: 50)
                    }
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .multilineTextAlignment(.leading).padding(.horizontal, 16)
                    .background(fieldColor, in: RoundedRectangle(cornerRadius: 12))
                    .disabled(data.isAuthenticating)
                }
                if !data.authenticationError.isEmpty {
                    Text(data.authenticationError.localized).font(.subheadline).foregroundStyle(.red)
                }
                NavigationButtons()
                if data.isAuthenticating {
                    ProgressView()
                    Button("Cancel") { data.cancelAppleLogin() }
                } else if data.hasSent2FACode {
                    Button((data.isCodeResendCoolingDown ? "Wait before requesting another code" : "Request new code").localized) {
                        data.requestNewVerificationCode()
                    }.disabled(data.isCodeResendCoolingDown || !data.signInForm.canRequestNewCode)
                    Button("Change Apple ID") { data.changeAppleAccount() }
                }
            }
            .multilineTextAlignment(.center).frame(maxWidth: 460).padding(24)
            .frame(maxWidth: .infinity).padding(.top, modal ? 25 : 12)
        }
        .background((modal ? AppPalette.panel : AppPalette.canvas).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: data.isAuthenticated) { if $0 { dismiss() } }
        .onDisappear { if !data.isAuthenticated { data.cancelAppleLogin() } }
    }

    private var verification: some View {
        ZStack {
            TextField("2FA Code", text: $data.code)
                .keyboardType(.numberPad).textContentType(.oneTimeCode)
                .focused($editingCode).opacity(0.02)
                .onChange(of: data.code) { value in
                    let digits = String(value.filter { $0.isASCII && $0.isNumber }.prefix(6))
                    if value != digits { data.code = digits }
                }
            HStack(spacing: 9) {
                ForEach(0..<6, id: \.self) { index in
                    Text(String(data.code.dropFirst(index).prefix(1))).font(.title.bold())
                        .frame(maxWidth: 44, minHeight: 56)
                        .background(fieldColor, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(editingCode && index == data.code.count ? AppPalette.accent : Color.clear))
                }
            }.accessibilityHidden(true).allowsHitTesting(false)
        }
        .contentShape(Rectangle()).onTapGesture { editingCode = true }
        .onAppear { editingCode = true }.disabled(data.isAuthenticating)
    }
}
