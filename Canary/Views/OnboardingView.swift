import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var oauthService: OAuthService

    enum AuthMethod { case oauth, pat }
    @State private var authMethod: AuthMethod = .oauth
    @State private var patInput = ""
    @State private var isSavingPAT = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bird.fill")
                .font(.system(size: 48))
                .foregroundStyle(.yellow)

            Text("Canary")
                .font(.title2.bold())

            Text("Monitor your GitHub repos from the menu bar.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Picker("", selection: $authMethod) {
                Text("OAuth").tag(AuthMethod.oauth)
                Text("Personal Access Token").tag(AuthMethod.pat)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch authMethod {
            case .oauth:
                oauthView
            case .pat:
                patView
            }

            if let error = oauthService.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(24)
        .frame(width: 340)
    }

    @ViewBuilder
    private var oauthView: some View {
        if oauthService.isAuthenticating {
            authenticatingView
        } else {
            Text("Creates an OAuth token scoped to your account.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Sign in with GitHub") {
                Task { await oauthService.startDeviceFlow() }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private var authenticatingView: some View {
        if let code = oauthService.userCode {
            VStack(spacing: 12) {
                Text("Enter this code on GitHub:")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(code)
                    .font(.system(.title, design: .monospaced).bold())
                    .textSelection(.enabled)

                Button("Copy Code") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                }

                if let url = oauthService.verificationURL {
                    Button("Open GitHub") {
                        NSWorkspace.shared.open(url)
                    }
                }

                ProgressView()
                    .controlSize(.small)
                Text("Waiting for authorization...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            ProgressView()
        }
    }

    private var patView: some View {
        VStack(spacing: 12) {
            Text("Paste a token with **repo** scope. Best for org repos.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            SecureField("ghp_...", text: $patInput)
                .textFieldStyle(.roundedBorder)

            Button {
                isSavingPAT = true
                Task {
                    await oauthService.savePersonalAccessToken(patInput)
                    isSavingPAT = false
                }
            } label: {
                if isSavingPAT {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("Save Token")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(patInput.isEmpty || isSavingPAT)
        }
    }
}
