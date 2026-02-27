import AppKit
import Foundation

@MainActor
final class OAuthService: ObservableObject {
    @Published var isAuthenticating = false
    @Published var userCode: String?
    @Published var verificationURL: URL?
    @Published var error: String?

    var isAuthenticated: Bool {
        KeychainService.loadToken() != nil
    }

    func startDeviceFlow() async {
        isAuthenticating = true
        error = nil

        do {
            let deviceResponse = try await requestDeviceCode()
            userCode = deviceResponse.userCode
            verificationURL = URL(string: deviceResponse.verificationURI)

            if let url = verificationURL {
                NSWorkspace.shared.open(url)
            }

            let token = try await pollForToken(
                deviceCode: deviceResponse.deviceCode,
                interval: deviceResponse.interval
            )
            try KeychainService.saveToken(token)
            isAuthenticating = false
        } catch {
            self.error = error.localizedDescription
            isAuthenticating = false
        }
    }

    func savePersonalAccessToken(_ token: String) async {
        error = nil
        do {
            try KeychainService.saveToken(token)
            // Validate by fetching user
            let user = try await GitHubService.shared.fetchUser()
            UserDefaults.standard.set(user.login, forKey: "github_username")
            objectWillChange.send()
        } catch {
            KeychainService.deleteToken()
            self.error = "Invalid token: \(error.localizedDescription)"
        }
    }

    func signOut() {
        KeychainService.deleteToken()
        UserDefaults.standard.removeObject(forKey: "github_username")
        objectWillChange.send()
    }

    private func requestDeviceCode() async throws -> DeviceCodeResponse {
        var request = URLRequest(url: URL(string: "https://github.com/login/device/code")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: String] = [
            "client_id": Constants.githubOAuthClientID,
            "scope": Constants.githubOAuthScope,
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(DeviceCodeResponse.self, from: data)
    }

    private func pollForToken(deviceCode: String, interval: Int) async throws -> String {
        let pollURL = URL(string: "https://github.com/login/oauth/access_token")!
        let pollInterval = max(interval, 5)

        while true {
            try await Task.sleep(for: .seconds(pollInterval))

            var request = URLRequest(url: pollURL)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: String] = [
                "client_id": Constants.githubOAuthClientID,
                "device_code": deviceCode,
                "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, _) = try await URLSession.shared.data(for: request)
            let response = try JSONDecoder().decode(TokenPollResponse.self, from: data)

            if let token = response.accessToken {
                return token
            }

            switch response.error {
            case "authorization_pending":
                continue
            case "slow_down":
                try await Task.sleep(for: .seconds(pollInterval + 5))
                continue
            case "expired_token":
                throw OAuthError.expired
            case "access_denied":
                throw OAuthError.denied
            default:
                if let err = response.error {
                    throw OAuthError.unknown(err)
                }
                continue
            }
        }
    }
}

struct DeviceCodeResponse: Decodable {
    let deviceCode: String
    let userCode: String
    let verificationURI: String
    let interval: Int

    enum CodingKeys: String, CodingKey {
        case deviceCode = "device_code"
        case userCode = "user_code"
        case verificationURI = "verification_uri"
        case interval
    }
}

struct TokenPollResponse: Decodable {
    let accessToken: String?
    let error: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case error
    }
}

enum OAuthError: LocalizedError {
    case expired
    case denied
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .expired: return "Authorization expired. Please try again."
        case .denied: return "Authorization denied."
        case .unknown(let msg): return "OAuth error: \(msg)"
        }
    }
}
