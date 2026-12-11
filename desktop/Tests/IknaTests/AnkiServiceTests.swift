import Foundation
import Combine
import XCTest
@testable import Ikna

final class AnkiServiceTests: XCTestCase {
    func testLoginDeckTreeAndAccountWideReview() async throws {
        let decksFixture = try fixture("deck-list-info")
        let studyFixture = try fixture("study-cards")
        let studyMessage = try AnkiWire(studyFixture)
        let firstStates = try XCTUnwrap(try AnkiWire(studyMessage.blobs(2)[0]).message(8))
        let secondStates = try XCTUnwrap(try AnkiWire(studyMessage.blobs(2)[1]).message(8))
        let third = StudyCard(id: 1673815531354, label: "Refill", stateValue: 30)
        var secondEcho = AnkiWire.Writer()
        secondEcho.integer(1, 1673815531352)
        let service = makeService(loginSteps() + [
            .init("POST", "https://ankiweb.net/svc/decks/deck-list-info", data: decksFixture) { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "session=web-final")
                let fields = try AnkiWire(try Self.body(req))
                XCTAssertEqual(fields.integer(1), Int64(TimeZone.current.secondsFromGMT() / 60))
            },
            .init("POST", "https://ankiuser.net/svc/study/study-cards", data: studyFixture) { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "session=study")
                XCTAssertEqual(try Self.body(req), Data())
            },
            .init("POST", studyURL, data: cardResponse(secondEcho.data, third.wire)) { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "session=study")
                let body = try AnkiWire(try Self.body(req))
                XCTAssertEqual(body.integer(2), 1673815531352)
                let answer = try XCTUnwrap(body.message(1))
                XCTAssertEqual(answer.integer(1), 1673815531350)
                XCTAssertEqual(answer.number(2), 3)
                XCTAssertLessThan(try answer.count(3), 60_000)
                XCTAssertEqual(Int64(Date().timeIntervalSince1970 * 1_000), answer.integer(4), accuracy: 5_000)
                XCTAssertNotNil(firstStates.blob(1))
                XCTAssertNotNil(firstStates.blob(4))
                XCTAssertEqual(answer.blob(5), firstStates.blob(1))
                XCTAssertEqual(answer.blob(6), firstStates.blob(4))
            },
            .init("POST", studyURL) { req in
                let body = try AnkiWire(try Self.body(req))
                XCTAssertEqual(body.integer(2), third.id)
                let answer = try XCTUnwrap(body.message(1))
                XCTAssertEqual(answer.integer(1), 1673815531352)
                XCTAssertEqual(answer.number(2), 4)
                XCTAssertEqual(answer.blob(5), try XCTUnwrap(secondStates.blob(1)))
                XCTAssertEqual(answer.blob(6), try XCTUnwrap(secondStates.blob(5)))
            },
            answerStep(third)
        ])

        try await login(service)
        let decks = try await service.decks()
        XCTAssertEqual(decks.first, LibraryDeck(id: "1796815883209", name: "blank", path: "",
                                               newCount: 0, learnCount: 0, reviewCount: 0))
        XCTAssertEqual(decks.first(where: { $0.id == "1645168771982" }),
                       LibraryDeck(id: "1645168771982", name: "02 Useful Expressions", path: "Genki 1 / L06",
                                   newCount: 0, learnCount: 5, reviewCount: 15))
        XCTAssertEqual(decks.first(where: { $0.id == "1645168771985" })?.newCount, 20)
        let started = try await service.begin()
        let first = try XCTUnwrap(started)
        XCTAssertEqual(first.id, "1673815531350")
        XCTAssertEqual(first.intervals, ["<1m", "<6m", "<10m", "5d"])
        XCTAssertTrue(first.front.text.hasPrefix("Before you start (2)"))
        XCTAssertEqual(first.front.text, first.back.text)
        XCTAssertFalse(first.back.text.contains("font-family"))
        await expect(.invalidRating) { _ = try await service.rate(0, card: first) }
        let rated = try await service.rate(3, card: first)
        let second = try XCTUnwrap(rated)
        XCTAssertEqual(second.id, "1673815531352")
        XCTAssertTrue(second.front.text.contains("こんにちは"))
        XCTAssertFalse(second.front.text.contains("good afternoon"))
        XCTAssertTrue(second.back.text.contains("konnichiha: hello; good day; good afternoon"))
        XCTAssertEqual(second.front.media.map(\.kind), [.audio, .image])
        XCTAssertEqual(second.front.media.map { $0.url.lastPathComponent }, ["1600420050000.mp3", "1600420050000.jpg"])
        XCTAssertEqual(second.intervals, ["<1m", "<6m", "<10m", "5d"])
        await expect(.staleCard) { _ = try await service.rate(3, card: first) }
        let refilled = try await service.rate(4, card: second)
        XCTAssertEqual(refilled, third.display)
        let finished = try await service.rate(3, card: try XCTUnwrap(refilled))
        XCTAssertNil(finished)
    }

    func testRefillWithoutEchoKeepsPrefetchedCardAheadOfNewCard() async throws {
        try await verifyRefill(StudyCard(id: 3, label: "New C", stateValue: 30))
    }

    func testEmptyRefillDoesNotEndReviewWithPrefetchedCardRemaining() async throws {
        try await verifyRefill(nil)
    }

    func testRefillMayReturnPreviouslyRatedCardWithFreshState() async throws {
        try await verifyRefill(StudyCard(id: 1, label: "Rescheduled A", stateValue: 40))
    }

    func testLastRatingEndsSessionWhenThereWasNoPrefetchedCard() async throws {
        let final = StudyCard(id: 1, label: "Last", stateValue: 10)
        let later = StudyCard(id: 2, label: "Later", stateValue: 20)
        let service = makeService(loginSteps() + [
            .init("POST", studyURL, data: cardResponse(final.wire)),
            answerStep(final, response: cardResponse(later.wire)), // no nextCardId in the submission
            .init("POST", studyURL, data: cardResponse(later.wire)) { req in XCTAssertEqual(try Self.body(req), Data()) }
        ])
        try await login(service)
        let first = try await service.begin()
        let finished = try await service.rate(3, card: try XCTUnwrap(first))
        XCTAssertNil(finished)
        let reopened = try await service.begin()
        XCTAssertEqual(reopened, later.display)
    }

    func testUnconfirmedRatingDiscardsBothSlotsWithoutRetry() async throws {
        let first = StudyCard(id: 1, label: "A", stateValue: 10)
        let next = StudyCard(id: 2, label: "B", stateValue: 20)
        let service = makeService(loginSteps() + [
            .init("POST", studyURL, data: cardResponse(first.wire, next.wire)),
            .init("POST", studyURL, status: 503)
        ])
        try await login(service)
        _ = try await service.begin()
        await expectHTTPFailure(503) { _ = try await service.rate(3, card: first.display) }
        for stale in [first, next] {
            await expect(.staleCard) { _ = try await service.rate(3, card: stale.display) }
        }
    }

    private func verifyRefill(_ refill: StudyCard?, file: StaticString = #filePath, line: UInt = #line) async throws {
        let first = StudyCard(id: 1, label: "A", stateValue: 10)
        let prefetched = StudyCard(id: 2, label: "B", stateValue: 20)
        var steps: [Stub.Step] = [
            .init("POST", studyURL, data: cardResponse(first.wire, prefetched.wire)) { req in
                XCTAssertEqual(try Self.body(req), Data())
            },
            answerStep(first, next: prefetched, response: refill.map { cardResponse($0.wire) } ?? Data()),
            answerStep(prefetched, next: refill)
        ]
        if let refill { steps.append(answerStep(refill)) }
        let service = makeService(loginSteps() + steps)
        try await login(service)

        let started = try await service.begin()
        XCTAssertEqual(started, first.display, file: file, line: line)
        let advanced = try await service.rate(3, card: try XCTUnwrap(started, file: file, line: line))
        XCTAssertEqual(advanced, prefetched.display, file: file, line: line)
        let afterPrefetch = try await service.rate(3, card: try XCTUnwrap(advanced, file: file, line: line))
        XCTAssertEqual(afterPrefetch, refill?.display, file: file, line: line)
        if refill != nil {
            let finished = try await service.rate(3, card: try XCTUnwrap(afterPrefetch, file: file, line: line))
            XCTAssertNil(finished, file: file, line: line)
        }
    }

    func testRejectedLoginAndUnsafeOrExcessiveRedirects() async throws {
        let rejected = makeService([.init("POST", loginURL, data: Data([8, 3]))])
        await expect(.loginRejected) { try await self.login(rejected) }
        await expect(.authenticationRequired) { _ = try await rejected.begin() }
        Stub.assertExhausted()

        for location in ["https://example.invalid/receive?t=secret", "http://ankiuser.net/", "https://ankiuser.net:444/"] {
            let redirected = makeService([
                .init("POST", loginURL, data: loginResponse),
                .init("GET", exchangeURL, status: 302, headers: ["Location": location, "Set-Cookie": "session=study; Path=/"])
            ])
            await expect(.unsafeRedirect) { try await self.login(redirected) }
            await expect(.authenticationRequired) { _ = try await redirected.decks() }
            Stub.assertExhausted()
        }

        let loop = makeService([.init("POST", loginURL, data: loginResponse)] + Array(repeating:
            .init("GET", exchangeURL, status: 302, headers: ["Location": exchangeURL]), count: 8))
        await expect(.tooManyRedirects) { try await self.login(loop) }
    }

    func testPartialLoginAndCredentialRPCDoesNotRedirect() async throws {
        let partial = makeService([
            .init("POST", loginURL, data: loginResponse),
            .init("GET", exchangeURL, headers: ["Set-Cookie": "session=study; Path=/, fake=web; Domain=ankiweb.net; Path=/"])
        ])
        await expect(.loginNotCompleted) { try await self.login(partial) }
        await expect(.authenticationRequired) { _ = try await partial.decks() }
        Stub.assertExhausted()

        let redirected = makeService([.init("POST", loginURL, status: 307, headers: ["Location": "https://ankiuser.net/other"])])
        await expect(.unsafeRedirect) { try await self.login(redirected) }
    }

    func testTokenRedemptionKeepsTheWebCookieFromTheLoginPost() async throws {
        // The web cookie can arrive with the protobuf response; no web redirect is necessary.
        let service = makeService([
            .init("POST", loginURL, headers: ["Set-Cookie": "ankiweb=web; Path=/; Secure; HttpOnly"], data: loginResponse),
            .init("GET", exchangeURL, headers: ["Set-Cookie": "ankiweb=study; Path=/; Secure; HttpOnly"]) { req in
                XCTAssertNil(req.value(forHTTPHeaderField: "Cookie"))
            },
            .init("POST", "https://ankiweb.net/svc/decks/deck-list-info") { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "ankiweb=web")
            },
            .init("POST", "https://ankiuser.net/svc/study/study-cards") { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "ankiweb=study")
            }
        ])
        try await login(service)
        _ = try await service.decks()
        _ = try await service.begin()
    }

    func testCredentialPostHTTP400ReportsSignInDetails() async {
        let service = makeService([badRequest("POST", loginURL)])

        await expectHTTPFailure(400, operation: "sign-in details", redacting: loginDiagnostics) {
            try await self.login(service)
        }
        await expect(.authenticationRequired) { _ = try await service.decks() }
    }

    func testSessionExchangeHTTP400AfterRedirectReportsSession() async {
        let service = makeService(Array(loginSteps().prefix(2)) + [
            badRequest("GET", "https://ankiweb.net/account/session") { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "prelogin=one")
            }
        ])

        await expectHTTPFailure(400, operation: "session", redacting: loginDiagnostics) {
            try await self.login(service)
        }
        await expect(.authenticationRequired) { _ = try await service.decks() }
    }

    func testDeckFetchHTTP400AfterLoginReportsDeckList() async throws {
        let service = makeService(loginSteps() + [
            badRequest("POST", "https://ankiweb.net/svc/decks/deck-list-info") { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "session=web-final")
            }
        ])

        try await login(service)
        await expectHTTPFailure(400, operation: "deck list", redacting: loginDiagnostics) {
            _ = try await service.decks()
        }
    }

    func testExpiryMalformedRepliesAndSignedIDWithOpaqueStates() async throws {
        // A raw SchedulingState with a field unknown to the local schema; must survive byte-for-byte.
        let opaque = Data([0x0a, 0x00, 0xf8, 0x07, 0x01])
        var states = AnkiWire.Writer()
        states.bytes(1, Data())
        states.bytes(2, opaque)
        var card = AnkiWire.Writer()
        card.integer(1, -17)
        card.bytes(2, Data("<div>Alpha &amp; β<br> &#x1F30A;</div><script>secrets()</script>".utf8))
        card.bytes(3, Data("<p><strong>One</strong></p><style>unwanted</style><p>Two&nbsp;é</p>".utf8))
        card.bytes(5, Data("1m".utf8))
        card.bytes(8, states.data)
        let studyURL = "https://ankiuser.net/svc/study/study-cards"
        let service = makeService(loginSteps() + [
            .init("POST", "https://ankiweb.net/svc/decks/deck-list-info", status: 403),
            .init("POST", studyURL, data: Data([0x12, 0xff])),
            .init("POST", studyURL, data: cardResponse(card.data)),
            .init("POST", studyURL, status: 500) { req in
                let body = try AnkiWire(try Self.body(req))
                XCTAssertNil(body.number(2))
                let answer = try XCTUnwrap(body.message(1))
                XCTAssertEqual(answer.integer(1), -17)
                XCTAssertEqual(answer.number(2), 1)
                XCTAssertEqual(answer.blob(5), Data())
                XCTAssertEqual(answer.blob(6), opaque)
            }
        ])
        try await login(service)
        await expect(.http(403, during: .decks)) { _ = try await service.decks() }
        await expect(.invalidResponse) { _ = try await service.begin() }
        let fetched = try await service.begin()
        let current = try XCTUnwrap(fetched)
        XCTAssertEqual(current, ReviewCard(id: "-17", question: "Alpha & β\n🌊", answer: "One\nTwo é", intervals: ["1m"]))
        await expect(.missingSchedulingState) { _ = try await service.rate(2, card: current) }
        await expectHTTPFailure(500) { _ = try await service.rate(1, card: current) }
        await expect(.staleCard) { _ = try await service.rate(1, card: current) }
    }

    @MainActor func testRoomRevealsImageBackAndOnlyThenAllowsRating() async throws {
        var states = AnkiWire.Writer(); states.bytes(4, Data())
        var raw = AnkiWire.Writer(); raw.integer(1, 17)
        raw.bytes(2, Data("What do you see?".utf8)); raw.bytes(3, Data("<img src='answer.png'>".utf8)); raw.bytes(8, states.data)
        let studyURL = "https://ankiuser.net/svc/study/study-cards"
        let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aP1sAAAAASUVORK5CYII="))
        let live = makeService(loginSteps() + [
            .init("POST", "https://ankiweb.net/svc/decks/deck-list-info"),
            .init("POST", studyURL, data: cardResponse(raw.data)),
            .init("GET", "https://ankiuser.net/study/media/answer.png", data: png),
            .init("POST", studyURL) { req in
                let request = try AnkiWire(try Self.body(req)); XCTAssertEqual(try request.message(1)?.number(2), 3)
            },
            .init("POST", "https://ankiweb.net/svc/decks/deck-list-info") // refresh counts on completion
        ])
        let room = StudyRoom()
        let error = await room.login("fake@example.invalid", "fake", using: live)
        XCTAssertNil(error)
        await room.start()
        XCTAssertEqual(room.card?.front.text, "What do you see?"); XCTAssertFalse(room.revealed)
        XCTAssertTrue(room.media.isEmpty); XCTAssertFalse(room.canRate); Stub.assertRemaining(3)
        let ready = expectation(description: "Decoded the revealed image")
        let observation = room.$media.values
        let watcher = Task {
            for await media in observation where media.values.contains(where: { if case .ready(.image) = $0 { return true }; return false }) {
                ready.fulfill(); break
            }
        }
        defer { watcher.cancel() }
        room.reveal()
        XCTAssertFalse(room.canRate)
        await fulfillment(of: [ready], timeout: 5)
        XCTAssertTrue(room.canRate); Stub.assertRemaining(2)
        await room.rate(3)
        XCTAssertEqual(room.reviews, 1); XCTAssertEqual(room.page, .finished)
    }

    func testDoesNotSubmitRatingsForUndisplayableFaces() async throws {
        for (front, back) in [("<img src='diagram.png'>", "Answer"), ("Question", "[sound:answer.mp3]"),
                              ("Question", "<script>renderAnswer()</script>"), ("", "Answer")] {
            var states = AnkiWire.Writer(); states.bytes(4, Data())
            var raw = AnkiWire.Writer(); raw.integer(1, 17)
            raw.bytes(2, Data(front.utf8)); raw.bytes(3, Data(back.utf8)); raw.bytes(8, states.data)
            // No rating response is installed in the stub. An attempted write fails the test.
            let service = makeService(loginSteps() + [
                .init("POST", "https://ankiuser.net/svc/study/study-cards", data: cardResponse(raw.data))
            ])
            try await login(service)
            let started = try await service.begin()
            let card = try XCTUnwrap(started)
            await expect(.unreadableCard) { _ = try await service.rate(3, card: card) }
            Stub.assertExhausted()
        }
    }

    func testHTMLIsInertAndWireRejectsMalformedData() throws {
        // No active rendering, attribute text, external entities, or second pass over decoded text.
        let html = """
        <!DOCTYPE html SYSTEM "https://example.invalid/dtd"><style>.ignored{}</style>
        <div>2 &lt; 3 &middot; &lt;b&gt;<img src="https://example.invalid/image"></div>
        <!-- not text --><p>ligne <em>deux</em></p><iframe src="https://example.invalid/">hidden</iframe>
        """
        XCTAssertEqual(AnkiCardText.plain(html), "2 < 3 · <b>\nligne deux")
        XCTAssertEqual(AnkiCardText.plain("A < B"), "A < B")
        XCTAssertEqual(AnkiCardText.plain(""), "")

        // Fixed-width unknown fields can be skipped; invalid varints and lengths cannot.
        let unknown = try AnkiWire(Data([0x19] + Array(repeating: 0, count: 8) + [0x25, 0, 0, 0, 0, 8, 127]))
        XCTAssertEqual(unknown.number(1), 127)
        for invalid in [[0], [8, 0x80], [0x0a, 4, 0], [0x0d, 0], [8] + Array(repeating: 0xff, count: 10)] as [[UInt8]] {
            XCTAssertThrowsError(try AnkiWire(Data(invalid)))
        }
        XCTAssertThrowsError(try AnkiWire(Data([0x0a, 1, 0xff])).string(1))
    }

    private struct StudyCard {
        let id: Int64
        let label: String
        let stateValue: Int64

        var display: ReviewCard {
            ReviewCard(id: String(id), question: "\(label) question", answer: "\(label) answer", intervals: ["<10m"])
        }
        var currentState: Data { state(stateValue) }
        var goodState: Data { state(stateValue + 1) }

        var wire: Data {
            var states = AnkiWire.Writer()
            states.bytes(1, currentState)
            states.bytes(4, goodState)
            var card = AnkiWire.Writer()
            card.integer(1, id)
            card.bytes(2, Data(display.front.text.utf8))
            card.bytes(3, Data(display.back.text.utf8))
            card.bytes(5, Data(display.intervals[0].utf8))
            card.bytes(8, states.data)
            return card.data
        }

        private func state(_ value: Int64) -> Data {
            var state = AnkiWire.Writer()
            state.integer(127, value) // Deliberately opaque scheduling data.
            return state.data
        }
    }

    private func answerStep(_ current: StudyCard, next: StudyCard? = nil, response: Data = Data()) -> Stub.Step {
        .init("POST", studyURL, data: response) { req in
            let body = try AnkiWire(try Self.body(req))
            XCTAssertEqual(body.number(2), next.map { UInt64(bitPattern: $0.id) })
            let answer = try XCTUnwrap(body.message(1))
            XCTAssertEqual(answer.integer(1), current.id)
            XCTAssertEqual(answer.number(2), 3)
            XCTAssertEqual(answer.blob(5), current.currentState)
            XCTAssertEqual(answer.blob(6), current.goodState)
        }
    }

    private let studyURL = "https://ankiuser.net/svc/study/study-cards"
    private let loginURL = "https://ankiweb.net/svc/account/login"
    private let exchangeURL = "https://ankiuser.net/account/ankiuser-login?t=a%2Bb%2Fc%3D%26%25"
    private var loginResponse: Data { Data([0x08, 0x01, 0x12, 0x08] + Array("a+b/c=&%".utf8)) }
    private let badRequestBody = "server-only diagnostic body"
    private let badRequestCookie = "error-cookie-sentinel"

    private var loginDiagnostics: [String] {
        [badRequestBody, badRequestCookie, "https://", "http://", "/svc/", "/account/", "/session",
         "a+b/c=&%", "a%2Bb%2Fc%3D%26%25", "prelogin=one", "session=web", "session=study", "web-final",
         "fake@example.invalid", "fake"]
    }

    private func badRequest(_ method: String, _ url: String,
                            inspect: @escaping (URLRequest) throws -> Void = { _ in }) -> Stub.Step {
        .init(method, url, status: 400, headers: ["Set-Cookie": "diagnostic=\(badRequestCookie); Path=/; Secure"],
              data: Data(badRequestBody.utf8), inspect: inspect)
    }

    private func login(_ service: AnkiService) async throws {
        try await service.login(email: "fake@example.invalid", password: "fake")
    }

    private func loginSteps() -> [Stub.Step] {
        [
            .init("POST", loginURL, headers: ["Set-Cookie": "prelogin=one; Path=/account"], data: loginResponse) { req in
                XCTAssertNil(req.value(forHTTPHeaderField: "Cookie"))
                let expected = Data([0x0a, 20] + Array("fake@example.invalid".utf8) + [0x12, 4] + Array("fake".utf8))
                XCTAssertEqual(try Self.body(req), expected)
            },
            // Redemption starts on ankiuser.net; the web host's prelogin cookie must not follow the token.
            .init("GET", exchangeURL, status: 302, headers: ["Location": "https://ankiweb.net/account/session",
                "Set-Cookie": "session=study; Path=/; Secure, invalid=domain; Domain=ankiweb.net; Path=/; Secure"]) { req in
                XCTAssertNil(req.value(forHTTPHeaderField: "Cookie"))
                XCTAssertNil(req.httpBody)
                XCTAssertNil(req.httpBodyStream)
            },
            .init("GET", "https://ankiweb.net/account/session", status: 303, headers: ["Location": "/ready",
                "Set-Cookie": "session=web; Path=/; Secure; HttpOnly"]) { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "prelogin=one")
            },
            .init("GET", "https://ankiweb.net/ready", status: 302, headers: ["Location": "https://ankiuser.net/ready",
                "Set-Cookie": "session=web-final; Path=/; Secure"]) { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "session=web")
            },
            .init("GET", "https://ankiuser.net/ready") { req in
                XCTAssertEqual(req.value(forHTTPHeaderField: "Cookie"), "session=study")
            }
        ]
    }

    private func fixture(_ name: String) throws -> Data {
        let root = (0..<4).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        return try Data(contentsOf: root.appendingPathComponent("fixtures/\(name).bin"))
    }

    private func cardResponse(_ cards: Data...) -> Data {
        var response = AnkiWire.Writer()
        for card in cards { response.bytes(2, card) }
        return response.data
    }

    private func makeService(_ steps: [Stub.Step]) -> AnkiService {
        Stub.setSteps(steps)
        return AnkiService(protocolClasses: [Stub.self])
    }

    override func tearDown() {
        Stub.assertExhausted()
        super.tearDown()
    }

    private func expect(_ expected: AnkiService.Failure, file: StaticString = #filePath, line: UInt = #line,
                        _ action: () async throws -> Void) async {
        do {
            try await action()
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? AnkiService.Failure, expected, file: file, line: line)
        }
    }

    private func expectHTTPFailure(_ status: Int, operation: String? = nil, redacting: [String] = [],
                                   file: StaticString = #filePath, line: UInt = #line,
                                   _ action: () async throws -> Void) async {
        do {
            try await action()
            XCTFail("Expected HTTP \(status)", file: file, line: line)
        } catch {
            let description = error.localizedDescription.lowercased()
            XCTAssertTrue(description.contains("http \(status)"), "Missing HTTP status: \(description)", file: file, line: line)
            if let operation {
                XCTAssertTrue(description.contains(operation), "Missing operation: \(description)", file: file, line: line)
            }
            for value in redacting {
                XCTAssertFalse(description.contains(value.lowercased()), "Unexpected diagnostic detail: \(value)", file: file, line: line)
            }
        }
    }

    private static func body(_ request: URLRequest) throws -> Data {
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/octet-stream")
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data(), buffer = [UInt8](repeating: 0, count: 1024)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count >= 0 else { throw URLError(.cannotDecodeRawData) }
            if count == 0 { return data }
            data.append(contentsOf: buffer.prefix(count))
        }
    }
}

private final class Stub: URLProtocol {
    struct Step {
        let method: String
        let url: String
        let status: Int
        let headers: [String: String]
        let data: Data
        let inspect: (URLRequest) throws -> Void

        init(_ method: String, _ url: String, status: Int = 200, headers: [String: String] = [:],
             data: Data = Data(), inspect: @escaping (URLRequest) throws -> Void = { _ in }) {
            self.method = method
            self.url = url
            self.status = status
            self.headers = headers
            self.data = data
            self.inspect = inspect
        }
    }

    private static var steps: [Step] = []
    private static let lock = NSLock()
    static func setSteps(_ steps: [Step]) { lock.withLock { Self.steps = steps } }
    static func assertRemaining(_ count: Int, file: StaticString = #filePath, line: UInt = #line) {
        lock.withLock { XCTAssertEqual(steps.count, count, file: file, line: line) }
    }
    static func assertExhausted() { assertRemaining(0) }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let step = Self.lock.withLock({ Self.steps.isEmpty ? nil : Self.steps.removeFirst() }),
              let url = request.url else {
            XCTFail("Unexpected request: \(String(describing: request.url))")
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        do {
            XCTAssertEqual(request.httpMethod, step.method)
            XCTAssertEqual(url.absoluteString, step.url)
            if url.path.hasPrefix("/study/media/") {
                XCTAssertEqual(request.value(forHTTPHeaderField: "Cookie"), "session=study")
                XCTAssertNil(request.value(forHTTPHeaderField: "Referer"))
            } else {
                // Exchange hops use their own destination, never the previous URL or its token.
                let origin = "https://\(try XCTUnwrap(url.host))"
                let isRPC = step.method == "POST"
                XCTAssertEqual(request.value(forHTTPHeaderField: "Origin"), origin)
                XCTAssertEqual(request.value(forHTTPHeaderField: "Referer"), origin + (isRPC ? "/decks" : "/"))
                XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), isRPC ? "*/*" : "text/html")
            }
            try step.inspect(request)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: step.status, httpVersion: "HTTP/1.1", headerFields: step.headers))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: step.data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            XCTFail("Stub inspection failed: \(error)")
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}
