import Foundation
import Testing
@testable import Randnotiz

/// In-memory profile with switches for failures.
private actor FakeProfiles: ProfileRepository {
    var acceptedAt: Date?
    var failsRead = false
    var failsWrite = false
    private(set) var acceptCalls = 0

    init(acceptedAt: Date? = nil, failsRead: Bool = false, failsWrite: Bool = false) {
        self.acceptedAt = acceptedAt
        self.failsRead = failsRead
        self.failsWrite = failsWrite
    }

    func setFailsRead(_ value: Bool) { failsRead = value }
    func setFailsWrite(_ value: Bool) { failsWrite = value }

    func privacyAcceptedAt() async throws -> Date? {
        if failsRead { throw RandnotizError.network }
        return acceptedAt
    }

    func acceptPrivacyNotice() async throws {
        acceptCalls += 1
        if failsWrite { throw RandnotizError.network }
        acceptedAt = .now
    }

    func reminderTime() async throws -> ReminderTime? { nil }
    func setReminderTime(_ time: ReminderTime?) async throws {}
}

@MainActor
struct PrivacyGateModelTests {
    @Test func newAccountMustAccept() async {
        let model = PrivacyGateModel(profiles: FakeProfiles())
        #expect(model.state == .checking)
        await model.check()
        #expect(model.state == .needsAcceptance)
    }

    @Test func acceptedAccountGoesStraightIn() async {
        let model = PrivacyGateModel(profiles: FakeProfiles(acceptedAt: .now))
        await model.check()
        #expect(model.state == .accepted)
    }

    @Test func acceptingStoresTheTimestampAndOpensTheApp() async {
        let profiles = FakeProfiles()
        let model = PrivacyGateModel(profiles: profiles)
        await model.check()
        await model.accept()
        #expect(model.state == .accepted)
        #expect(!model.acceptFailed)
        #expect(await profiles.acceptedAt != nil)
    }

    @Test func failedAcceptKeepsTheNoticeAndCanRetry() async {
        let profiles = FakeProfiles(failsWrite: true)
        let model = PrivacyGateModel(profiles: profiles)
        await model.check()

        await model.accept()
        #expect(model.state == .needsAcceptance)
        #expect(model.acceptFailed)
        #expect(!model.isAccepting)

        await profiles.setFailsWrite(false)
        await model.accept()
        #expect(model.state == .accepted)
        #expect(!model.acceptFailed)
        #expect(await profiles.acceptCalls == 2)
    }

    @Test func failedCheckDoesNotLetTheUserIn() async {
        let profiles = FakeProfiles(acceptedAt: nil, failsRead: true)
        let model = PrivacyGateModel(profiles: profiles)
        await model.check()
        #expect(model.state == .checkFailed)

        await profiles.setFailsRead(false)
        await model.check()
        #expect(model.state == .needsAcceptance)
    }

    @Test func mockBackendStartsAcceptedWhenSeededAndRecordsAcceptance() async throws {
        let seeded = MockBackend(options: .init(latency: .zero), seeded: true)
        #expect(try await seeded.privacyAcceptedAt() != nil)

        let empty = MockBackend(options: .init(latency: .zero), seeded: false)
        #expect(try await empty.privacyAcceptedAt() == nil)
        try await empty.acceptPrivacyNotice()
        #expect(try await empty.privacyAcceptedAt() != nil)
    }
}

struct ProfileRowTests {
    @Test func decodesMissingAcceptanceAsNil() throws {
        let json = #"[{"privacy_accepted_at": null}]"#
        let rows = try JSONDecoder().decode([ProfilePrivacyRow].self, from: Data(json.utf8))
        #expect(try rows.first?.acceptedAt() == nil)
    }

    @Test func decodesPostgRESTTimestamp() throws {
        let json = #"{"privacy_accepted_at": "2026-12-17T09:30:12.345678+00:00"}"#
        let row = try JSONDecoder().decode(ProfilePrivacyRow.self, from: Data(json.utf8))
        let date = try #require(try row.acceptedAt())
        #expect(abs(date.timeIntervalSince1970 - 1_797_499_812.345) < 0.01)
    }

    @Test func rejectsMalformedTimestamp() throws {
        let row = try JSONDecoder().decode(ProfilePrivacyRow.self, from: Data(#"{"privacy_accepted_at": "yesterday"}"#.utf8))
        #expect(throws: DecodingError.self) { try row.acceptedAt() }
    }

    @Test func upsertSendsOnlyUserAndAcceptance() throws {
        let id = UUID()
        let row = ProfilePrivacyUpsert(userID: id, privacyAcceptedAt: "2026-12-17T09:30:12Z")
        let object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(row)) as? [String: Any])
        #expect(Set(object.keys) == ["user_id", "privacy_accepted_at"])
        #expect(object["user_id"] as? String == id.uuidString)
    }
}

struct AppLinksTests {
    @Test func readsHTTPSURL() {
        let url = AppLinks.url(forInfoKey: "K", in: ["K": "https://randnotiz.example/privacy"])
        #expect(url?.absoluteString == "https://randnotiz.example/privacy")
    }

    @Test(arguments: ["", "   ", "$(PRIVACY_POLICY_URL)", "http://example.com/privacy", "example.com/privacy"])
    func ignoresMissingOrUnsafeValues(_ value: String) {
        #expect(AppLinks.url(forInfoKey: "K", in: ["K": value]) == nil)
    }

    @Test func ignoresMissingKey() {
        #expect(AppLinks.url(forInfoKey: "K", in: [:]) == nil)
    }
}
