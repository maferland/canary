import XCTest
@testable import Canary

final class OAuthServiceTests: XCTestCase {

    func testDeviceCodeResponseDecoding() throws {
        let json = """
        {
            "device_code": "3584d83530557fdd1f46af8289938c8ef79f9dc5",
            "user_code": "WDJB-MJHT",
            "verification_uri": "https://github.com/login/device",
            "expires_in": 900,
            "interval": 5
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(DeviceCodeResponse.self, from: json)
        XCTAssertEqual(response.deviceCode, "3584d83530557fdd1f46af8289938c8ef79f9dc5")
        XCTAssertEqual(response.userCode, "WDJB-MJHT")
        XCTAssertEqual(response.verificationURI, "https://github.com/login/device")
        XCTAssertEqual(response.interval, 5)
    }

    func testTokenPollResponseSuccess() throws {
        let json = """
        {
            "access_token": "gho_16C7e42F292c6912E7710c838347Ae178B4a",
            "token_type": "bearer",
            "scope": "repo"
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(TokenPollResponse.self, from: json)
        XCTAssertEqual(response.accessToken, "gho_16C7e42F292c6912E7710c838347Ae178B4a")
        XCTAssertNil(response.error)
    }

    func testTokenPollResponseAuthorizationPending() throws {
        let json = """
        {
            "error": "authorization_pending",
            "error_description": "The authorization request is still pending."
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(TokenPollResponse.self, from: json)
        XCTAssertNil(response.accessToken)
        XCTAssertEqual(response.error, "authorization_pending")
    }

    func testTokenPollResponseSlowDown() throws {
        let json = """
        {
            "error": "slow_down",
            "error_description": "Too fast."
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(TokenPollResponse.self, from: json)
        XCTAssertNil(response.accessToken)
        XCTAssertEqual(response.error, "slow_down")
    }

    func testTokenPollResponseExpiredToken() throws {
        let json = """
        {
            "error": "expired_token",
            "error_description": "The device_code has expired."
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(TokenPollResponse.self, from: json)
        XCTAssertNil(response.accessToken)
        XCTAssertEqual(response.error, "expired_token")
    }

    func testTokenPollResponseAccessDenied() throws {
        let json = """
        {
            "error": "access_denied",
            "error_description": "The user has denied your application."
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(TokenPollResponse.self, from: json)
        XCTAssertNil(response.accessToken)
        XCTAssertEqual(response.error, "access_denied")
    }
}
