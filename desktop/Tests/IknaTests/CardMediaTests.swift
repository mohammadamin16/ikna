import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import Ikna

final class CardMediaTests: XCTestCase {
    func testRelativeMediaFilenamesAreEncodedAsOnePathComponent() throws {
        let cases = [
            ("1600420050000.jpg", "1600420050000.jpg", "1600420050000.jpg"),
            ("雪 + café.png", "雪 + café.png", "%E9%9B%AA%20%2B%20caf%C3%A9.png"),
            ("/study/media/%E9%9B%AA%20caf%C3%A9.png", "雪 café.png", "%E9%9B%AA%20caf%C3%A9.png"),
            ("study/media/lesson%20sound.mp3", "lesson sound.mp3", "lesson%20sound.mp3"),
        ]
        for (input, filename, encoded) in cases {
            let resource = try XCTUnwrap(CardMediaResource(source: input, kind: .image))
            XCTAssertEqual(resource.filename, filename)
            XCTAssertEqual(resource.url.absoluteString, MediaStub.mediaBase + encoded)
            XCTAssertNil(resource.url.query)
            XCTAssertNil(resource.url.fragment)
        }
    }

    func testRejectsAnythingOtherThanAFlatFilename() {
        let invalid = ["", " ", ".", "..", "%2E%2E", "/image.png", "./image.png", "../image.png",
                       "/study/media/../escape.png", "sub/image.png", "sub\\image.png", "//evil.invalid/img.png",
                       "https://ankiuser.net/study/media/a.png", "https://study@evil.invalid/img.png",
                       "file:///tmp/a.png", "data:image/png;base64,AAA", "img.png?secret=1", "img.png#id",
                       "img%3fsecret=1", "img%23id", "%2fescape.png", "x%5cy.png", "x%252fy.png",
                       "x%3ay.png", "x%3by.png", "x%ZZ.png", "x%00.png", "img\n.png",
                       String(repeating: "a", count: 256)]
        for source in invalid {
            XCTAssertNil(CardMediaResource(source: source, kind: .image), source.debugDescription)
        }
    }

    func testNoRequestWithoutAMatchingStudyCookie() async throws {
        let resource = try XCTUnwrap(CardMediaResource(source: "image.png", kind: .image))
        let unsignedService = service([])
        await expect(.unavailable) { try await unsignedService.loadMedia(resource) }

        let signedService = service(MediaStub.login(cookiePath: "/svc/study"))
        try await signedService.login(email: "offline@example.invalid", password: "test-only")
        await expect(.unavailable) { try await signedService.loadMedia(resource) }
    }

    func testLoadsSmallImageUsingOnlyCookiesForTheMediaPath() async throws {
        let resource = try XCTUnwrap(CardMediaResource(source: "café image.png", kind: .image))
        let service = service(MediaStub.login(studyHeaders: [
            "Set-Cookie": "session=study; Path=/; Secure, svc=study-only; Path=/svc/study; Secure, media=media-only; Path=/study/media; Secure, exact=file-only; Path=/study/media/caf%C3%A9%20image.png; Secure"
        ]) + [
            .init("GET", MediaStub.mediaBase + "caf%C3%A9%20image.png", body: MediaStub.png,
                  cookie: "exact=file-only; media=media-only; session=study")
        ])
        try await service.login(email: "offline@example.invalid", password: "test-only")
        guard case let .image(image) = try await service.loadMedia(resource) else { return XCTFail("Expected image") }
        XCTAssertEqual(image.width, 1)
        XCTAssertEqual(image.height, 1)
    }

    func testRejectsHTTPErrorRedirectOversizeAndInvalidContent() async throws {
        let url = MediaStub.mediaBase + "private-file.png"
        let resource = try XCTUnwrap(CardMediaResource(source: "private-file.png", kind: .image))
        let service = service(MediaStub.login() + [
            .init("GET", url, status: 404),
            .init("GET", url, status: 302, headers: ["Location": "https://outside.invalid/?secret=redirect-token"], redirects: true),
            .init("GET", url, headers: ["Content-Length": "12582913"], body: MediaStub.png),
            .init("GET", url, body: Data(repeating: 0, count: 12 * 1_024 * 1_024 + 1)),
            .init("GET", url, headers: ["Content-Type": "image/png"], body: Data("<svg xmlns='http://www.w3.org/2000/svg'/>".utf8)),
            .init("GET", url, body: Data("<html>not an image</html>".utf8)),
        ])
        try await service.login(email: "offline@example.invalid", password: "test-only")
        for error: LoadedCardMedia.Failure in [.unavailable, .unavailable, .tooLarge, .tooLarge, .invalidContent, .invalidContent] {
            await expect(error) { try await service.loadMedia(resource) }
        }
    }

    func testRejectsRasterThatExceedsPixelDimensionLimit() async throws {
        let url = MediaStub.mediaBase + "wide.png"
        let resource = try XCTUnwrap(CardMediaResource(source: "wide.png", kind: .image))
        let context = try XCTUnwrap(CGContext(data: nil, width: 8_193, height: 1, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                              bitmapInfo: CGImageAlphaInfo.none.rawValue))
        let png = NSMutableData()
        let encoder = try XCTUnwrap(CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(encoder, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(encoder))
        let service = service(MediaStub.login() + [.init("GET", url, body: png as Data)])
        try await service.login(email: "offline@example.invalid", password: "test-only")
        await expect(.tooLarge) { try await service.loadMedia(resource) }
    }

    func testReturnsPlayableAudioDataButRejectsPlaylists() async throws {
        let url = MediaStub.mediaBase + "sample.wav"
        let resource = try XCTUnwrap(CardMediaResource(source: "sample.wav", kind: .audio))
        let wav = Self.wav()
        let service = service(MediaStub.login() + [
            .init("GET", url, body: wav),
            .init("GET", url, headers: ["Content-Type": "audio/aac"], body: Data("#EXTM3U\nhttps://outside.invalid/audio.aac\n".utf8)),
        ])
        try await service.login(email: "offline@example.invalid", password: "test-only")
        guard case let .audio(audio) = try await service.loadMedia(resource) else { return XCTFail("Expected audio") }
        XCTAssertEqual(audio, wav)
        await expect(.invalidContent) { try await service.loadMedia(resource) }
    }

    override func tearDown() {
        MediaStub.assertExhausted()
        super.tearDown()
    }

    private func service(_ steps: [MediaStub.Step]) -> AnkiService {
        MediaStub.setSteps(steps)
        return AnkiService(protocolClasses: [MediaStub.self])
    }

    private func expect(_ expected: LoadedCardMedia.Failure, file: StaticString = #filePath, line: UInt = #line,
                        _ load: () async throws -> LoadedCardMedia) async {
        do {
            _ = try await load()
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? LoadedCardMedia.Failure, expected, file: file, line: line)
            for text in ["private-file", "https://", "redirect-token", "session=study"] {
                XCTAssertFalse(error.localizedDescription.contains(text), file: file, line: line)
            }
        }
    }

    private static func wav() -> Data {
        // Mono PCM, 16-bit, 8 kHz, 800 silent samples.
        Data([0x52, 0x49, 0x46, 0x46, 0x64, 0x06, 0, 0, 0x57, 0x41, 0x56, 0x45,
              0x66, 0x6D, 0x74, 0x20, 16, 0, 0, 0, 1, 0, 1, 0, 0x40, 0x1F, 0, 0,
              0x80, 0x3E, 0, 0, 2, 0, 16, 0, 0x64, 0x61, 0x74, 0x61, 0x40, 0x06, 0, 0]) +
        Data(repeating: 0, count: 1_600)
    }
}

private final class MediaStub: URLProtocol {
    static let mediaBase = "https://ankiuser.net/study/media/"
    static let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aP1sAAAAASUVORK5CYII=")!

    struct Step {
        let method: String
        let url: String
        let status: Int
        let headers: [String: String]
        let body: Data
        let cookie: String?
        let redirects: Bool

        init(_ method: String, _ url: String, status: Int = 200, headers: [String: String] = [:],
             body: Data = Data(), cookie: String? = "session=study", redirects: Bool = false) {
            self.method = method
            self.url = url
            self.status = status
            self.headers = headers
            self.body = body
            self.cookie = cookie
            self.redirects = redirects
        }
    }

    static func login(cookiePath: String = "/", studyHeaders: [String: String]? = nil) -> [Step] {
        var result = AnkiWire.Writer()
        result.integer(1, 1)
        result.bytes(2, Data("offline-token".utf8))
        return [
            .init("POST", "https://ankiweb.net/svc/account/login", headers: ["Set-Cookie": "session=web; Path=/; Secure"],
                  body: result.data, cookie: nil),
            .init("GET", "https://ankiuser.net/account/ankiuser-login?t=offline-token",
                  headers: studyHeaders ?? ["Set-Cookie": "session=study; Path=\(cookiePath); Secure"], cookie: nil),
        ]
    }

    private static let lock = NSLock()
    private static var steps: [Step] = []
    static func setSteps(_ steps: [Step]) { lock.withLock { Self.steps = steps } }
    static func assertExhausted() { lock.withLock { XCTAssertTrue(steps.isEmpty, "\(steps.count) unsent stubbed requests") } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let step = Self.lock.withLock({ Self.steps.isEmpty ? nil : Self.steps.removeFirst() }),
              let url = request.url else {
            XCTFail("Unexpected network request")
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        XCTAssertEqual(request.httpMethod, step.method)
        XCTAssertEqual(url.absoluteString, step.url)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cookie"), step.cookie)
        if step.url.hasPrefix(Self.mediaBase) {
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertNil(request.value(forHTTPHeaderField: "Referer"))
        }
        guard let response = HTTPURLResponse(url: url, statusCode: step.status, httpVersion: "HTTP/1.1",
                                             headerFields: step.headers) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        if step.redirects, let location = step.headers["Location"].flatMap({ URL(string: $0) }) {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: location), redirectResponse: response)
        } else {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: step.body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}
