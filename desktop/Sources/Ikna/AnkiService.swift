import Foundation

actor AnkiService {
    private enum Host: String {
        case web = "ankiweb.net"
        case study = "ankiuser.net"
    }

    enum RequestStage: String {
        case login = "checking your sign-in details"
        case exchange = "opening your session"
        case decks = "loading your deck list"
        case study = "updating your study queue"
    }

    enum Failure: LocalizedError, Equatable {
        case busy, loginRejected, loginNotCompleted, unsafeRedirect, tooManyRedirects
        case authenticationRequired, network(during: RequestStage), http(Int, during: RequestStage), invalidResponse
        case invalidRating, staleCard, missingSchedulingState, unreadableCard

        var errorDescription: String? {
            switch self {
            case .busy: return "Another AnkiWeb request is in progress."
            case .loginRejected: return "AnkiWeb did not accept that email or password."
            case .loginNotCompleted: return "AnkiWeb did not establish an account and study session."
            case .unsafeRedirect: return "AnkiWeb sent an unexpected redirect."
            case .tooManyRedirects: return "AnkiWeb sign-in redirected too many times."
            case .authenticationRequired: return "Your AnkiWeb session is missing or has expired. Sign in again."
            case .network(let stage): return "Could not reach AnkiWeb while \(stage.rawValue)."
            case let .http(status, stage):
                if (status == 401 || status == 403), stage == .decks || stage == .study {
                    return "AnkiWeb could not use your session while \(stage.rawValue) (HTTP \(status)). Sign in again."
                }
                return "AnkiWeb returned HTTP \(status) while \(stage.rawValue)."
            case .invalidResponse: return "AnkiWeb returned an invalid response."
            case .invalidRating: return "An AnkiWeb rating must be between 1 and 4."
            case .staleCard: return "This card is no longer current. Start a new review from the library."
            case .missingSchedulingState: return "AnkiWeb did not provide scheduling data for that rating."
            case .unreadableCard: return "This card could not be displayed on both sides. No rating was sent."
            }
        }
    }

    private final class StopRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    private struct QueuedCard {
        let id: Int64
        let display: ReviewCard
        let states: AnkiWire

        init(_ card: AnkiWire) throws {
            id = card.integer(1)
            guard id != 0 else { throw Failure.invalidResponse }
            display = ReviewCard(id: String(id), front: AnkiCardText.face(try card.string(2) ?? ""),
                                 back: AnkiCardText.face(try card.string(3) ?? ""), intervals: try card.strings(5))
            states = try card.message(8) ?? AnkiWire(Data())
        }
    }

    private struct StudyQueue {
        let current: QueuedCard
        let next: QueuedCard?

        init?(response: AnkiWire, promoting reserved: QueuedCard?) throws {
            var entries = response.blobs(2).makeIterator()
            func take() throws -> AnkiWire? { try entries.next().map(AnkiWire.init) }
            let first = try take()
            if let reserved {
                // nextCardId named a full card we already hold. The reply refills the slot
                // *after* it. An echo of its ID is not a replacement for its HTML or states.
                current = reserved
                let refill = first?.integer(1) == reserved.id ? try take() : first
                next = try refill.map(QueuedCard.init)
            } else {
                guard let first else { return nil }
                current = try QueuedCard(first)
                next = try take().map(QueuedCard.init)
            }
        }
    }

    private static let decksURL = URL(string: "https://ankiweb.net/svc/decks/deck-list-info")!
    private static let studyURL = URL(string: "https://ankiuser.net/svc/study/study-cards")!
    private let session: URLSession
    private var cookies: [Host: [HTTPCookie]] = [:]
    private var queue: StudyQueue?
    private var shownAt: TimeInterval = 0
    // An actor may admit another caller while awaiting I/O. Don't overlap stateful RPCs.
    private var busy = false

    init(protocolClasses: [AnyClass] = []) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        if !protocolClasses.isEmpty { configuration.protocolClasses = protocolClasses }
        session = URLSession(configuration: configuration, delegate: StopRedirects(), delegateQueue: nil)
    }

    deinit { session.invalidateAndCancel() }

    func login(email: String, password: String) async throws {
        try enter()
        defer { busy = false }
        cookies = [:]
        queue = nil
        do {
            var request = AnkiWire.Writer()
            request.bytes(1, Data(email.utf8))
            request.bytes(2, Data(password.utf8))
            let url = URL(string: "https://ankiweb.net/svc/account/login")!
            let response = try AnkiWire(await rpc(url, body: request.data, during: .login))
            switch response.number(1) {
            case 1: break
            case 2, 3: throw Failure.loginRejected
            default: throw Failure.invalidResponse
            }
            guard let token = try response.string(2), !token.isEmpty else { throw Failure.invalidResponse }
            try await exchange(token)
            guard cookieHeader(for: Self.decksURL) != nil, cookieHeader(for: Self.studyURL) != nil else {
                throw Failure.loginNotCompleted
            }
        } catch {
            cookies = [:]
            throw error
        }
    }

    func decks() async throws -> [LibraryDeck] {
        try enter()
        defer { busy = false }
        // The reference client sends -Date.getTimezoneOffset(), i.e. minutes east of UTC.
        var request = AnkiWire.Writer()
        request.integer(1, Int64(TimeZone.current.secondsFromGMT() / 60))
        let response = try AnkiWire(await rpc(Self.decksURL, body: request.data, during: .decks))
        guard let root = try response.message(1) else { return [] }
        var result: [LibraryDeck] = []
        func walk(_ parent: AnkiWire, path: String, depth: Int) throws {
            guard depth < 128 else { throw Failure.invalidResponse }
            for bytes in parent.blobs(3) {
                let node = try AnkiWire(bytes)
                let name = try node.string(2) ?? ""
                let id = node.integer(1)
                guard id != 0 else { throw Failure.invalidResponse }
                result.append(LibraryDeck(id: String(id), name: name, path: path,
                                          newCount: try node.count(8), learnCount: try node.count(7),
                                          reviewCount: try node.count(6)))
                try walk(node, path: path.isEmpty ? name : "\(path) / \(name)", depth: depth + 1)
            }
        }
        try walk(root, path: "", depth: 0)
        return result
    }

    /// Start the account-wide AnkiWeb queue without changing the selected deck.
    func begin() async throws -> ReviewCard? {
        try enter()
        defer { busy = false }
        queue = nil
        let response = try await studyResponse(to: Data())
        return try installBatch(response, promoting: nil)
    }

    func rate(_ button: Int, card: ReviewCard, availableMedia: Set<CardMediaResource> = []) async throws -> ReviewCard? {
        try enter()
        defer { busy = false }
        guard (1...4).contains(button) else { throw Failure.invalidRating }
        guard let batch = queue, batch.current.display == card else { throw Failure.staleCard }
        let current = batch.current
        guard card.canReview(with: availableMedia) else { throw Failure.unreadableCard }
        guard let nextState = current.states.blob(button + 1) else { throw Failure.missingSchedulingState }

        let elapsedMillis = (ProcessInfo.processInfo.systemUptime - shownAt) * 1_000
        var answer = AnkiWire.Writer()
        answer.integer(1, current.id)
        answer.integer(2, Int64(button))
        answer.integer(3, Int64(min(max(0, elapsedMillis), Double(UInt32.max))))
        answer.integer(4, Int64(Date().timeIntervalSince1970 * 1_000))
        if let state = current.states.blob(1) { answer.bytes(5, state) }
        answer.bytes(6, nextState)

        var request = AnkiWire.Writer()
        request.bytes(1, answer.data)
        if let next = batch.next { request.integer(2, next.id) }
        // If submission fails after the server accepted it, reusing this queue could double-answer.
        queue = nil
        let response = try await studyResponse(to: request.data)
        // With no prefetched card the web review ends after this submission. A new
        // session fetches a fresh batch; don't turn a refill into a new current card.
        guard let reserved = batch.next else { return nil }
        return try installBatch(response, promoting: reserved)
    }

    private func studyResponse(to body: Data) async throws -> AnkiWire {
        try AnkiWire(await rpc(Self.studyURL, body: body, during: .study))
    }

    private func installBatch(_ response: AnkiWire, promoting reserved: QueuedCard?) throws -> ReviewCard? {
        queue = try StudyQueue(response: response, promoting: reserved)
        shownAt = ProcessInfo.processInfo.systemUptime
        return queue?.current.display
    }

    private func enter() throws {
        guard !busy else { throw Failure.busy }
        busy = true
    }

    private func rpc(_ url: URL, body: Data, during stage: RequestStage) async throws -> Data {
        var request = try makeRequest(url, during: stage)
        if stage != .login && request.value(forHTTPHeaderField: "Cookie") == nil {
            throw Failure.authenticationRequired
        }
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        let (data, response) = try await send(request, during: stage)
        if (300..<400).contains(response.statusCode) { throw Failure.unsafeRedirect }
        try checkStatus(response.statusCode, during: stage)
        captureCookies(response, for: url)
        return data
    }

    private func exchange(_ token: String) async throws {
        // The web login RPC issues the token; AnkiWeb navigates to the study host to redeem it.
        var components = URLComponents(string: "https://ankiuser.net/account/ankiuser-login")!
        let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard let encoded = token.addingPercentEncoding(withAllowedCharacters: unreserved) else {
            throw Failure.invalidResponse
        }
        components.percentEncodedQuery = "t=\(encoded)"
        guard var url = components.url else { throw Failure.invalidResponse }

        for _ in 0..<8 {
            let request = try makeRequest(url, during: .exchange)
            let (_, response) = try await send(request, during: .exchange)
            switch response.statusCode {
            case 301, 302, 303, 307, 308:
                guard let location = response.value(forHTTPHeaderField: "Location"), !location.isEmpty,
                      let next = URL(string: location, relativeTo: url)?.absoluteURL,
                      Self.allowedHost(next) != nil else { throw Failure.unsafeRedirect }
                captureCookies(response, for: url)
                url = next
            default:
                try checkStatus(response.statusCode, during: .exchange)
                captureCookies(response, for: url)
                return
            }
        }
        throw Failure.tooManyRedirects
    }

    private static func allowedHost(_ url: URL) -> Host? {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, let host = url.host?.lowercased() else { return nil }
        return Host(rawValue: host)
    }

    private func makeRequest(_ url: URL, during stage: RequestStage) throws -> URLRequest {
        guard let host = Self.allowedHost(url) else { throw Failure.unsafeRedirect }
        let origin = "https://\(host.rawValue)"
        var request = URLRequest(url: url)
        request.httpShouldHandleCookies = false
        request.setValue(stage == .exchange ? "text/html" : "*/*", forHTTPHeaderField: "Accept")
        request.setValue(origin, forHTTPHeaderField: "Origin")
        // Build a fresh referer per destination; never forward a token-bearing redirect URL.
        request.setValue(origin + (stage == .exchange ? "/" : "/decks"), forHTTPHeaderField: "Referer")
        if let header = cookieHeader(for: url) {
            request.setValue(header, forHTTPHeaderField: "Cookie")
        }
        return request
    }

    private func send(_ request: URLRequest, during stage: RequestStage) async throws -> (Data, HTTPURLResponse) {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            if Task.isCancelled { throw CancellationError() }
            // URLSession errors can carry the exchange URL, which contains the token.
            throw Failure.network(during: stage)
        }
        guard let http = response as? HTTPURLResponse else { throw Failure.invalidResponse }
        return (data, http)
    }

    private func checkStatus(_ status: Int, during stage: RequestStage) throws {
        guard (200..<300).contains(status) else { throw Failure.http(status, during: stage) }
    }

    func loadMedia(_ resource: CardMediaResource) async throws -> LoadedCardMedia {
        try Task.checkCancellation()
        // Use the request's encoded path for cookie matching, as a browser would.
        let path = resource.url.path(percentEncoded: true)
        let now = Date()
        let matches = (cookies[.study] ?? []).filter { cookie in
            (cookie.expiresDate.map { $0 > now } ?? true) &&
            (path == cookie.path || path.hasPrefix(cookie.path.hasSuffix("/") ? cookie.path : cookie.path + "/"))
        }.sorted { $0.path.count > $1.path.count }
        guard let cookie = HTTPCookie.requestHeaderFields(with: matches)["Cookie"], !cookie.isEmpty else {
            throw LoadedCardMedia.Failure.unavailable
        }
        var request = URLRequest(url: resource.url, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.httpShouldHandleCookies = false
        request.setValue(cookie, forHTTPHeaderField: "Cookie")
        request.setValue(resource.kind == .image ? "image/*" : "audio/*", forHTTPHeaderField: "Accept")

        let boundedRequest = request
        let session = self.session
        let limit = (resource.kind == .image ? 12 : 16) * 1_024 * 1_024
        let data = try await withThrowingTaskGroup(of: Data.self) { group in
            group.addTask { try await Self.downloadMedia(boundedRequest, using: session, limit: limit) }
            group.addTask {
                // A request's idle timeout alone doesn't stop a slow stream of bytes.
                try await Task.sleep(for: .seconds(20))
                throw LoadedCardMedia.Failure.unavailable
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw LoadedCardMedia.Failure.unavailable }
            return first
        }
        return try LoadedCardMedia.decode(data, as: resource.kind)
    }

    private static func downloadMedia(_ request: URLRequest, using session: URLSession, limit: Int) async throws -> Data {
        do {
            let (bytes, response) = try await session.bytes(for: request)
            defer { bytes.task.cancel() }
            guard let http = response as? HTTPURLResponse, http.url == request.url, http.statusCode == 200 else {
                throw LoadedCardMedia.Failure.unavailable
            }
            guard http.expectedContentLength <= Int64(limit) else { throw LoadedCardMedia.Failure.tooLarge }
            return try await withTaskCancellationHandler {
                var data = Data()
                var chunk = [UInt8]()
                chunk.reserveCapacity(16 * 1_024)
                for try await byte in bytes {
                    guard data.count + chunk.count < limit else { throw LoadedCardMedia.Failure.tooLarge }
                    chunk.append(byte)
                    if chunk.count == 16 * 1_024 {
                        try Task.checkCancellation()
                        data.append(contentsOf: chunk)
                        chunk.removeAll(keepingCapacity: true)
                    }
                }
                try Task.checkCancellation()
                data.append(contentsOf: chunk)
                return data
            } onCancel: {
                bytes.task.cancel()
            }
        } catch {
            try Task.checkCancellation()
            // Network errors can contain the filename or otherwise expose request details.
            throw (error as? LoadedCardMedia.Failure) ?? LoadedCardMedia.Failure.unavailable
        }
    }

    private func captureCookies(_ response: HTTPURLResponse, for url: URL) {
        guard let host = Self.allowedHost(url), let header = response.value(forHTTPHeaderField: "Set-Cookie") else { return }
        for cookie in HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": header], for: url) {
            let domain = cookie.domain.lowercased()
            guard domain == host.rawValue || domain == ".\(host.rawValue)" else { continue }
            cookies[host, default: []].removeAll { $0.name == cookie.name && $0.path == cookie.path }
            if cookie.expiresDate.map({ $0 > Date() }) ?? true {
                cookies[host, default: []].append(cookie)
            }
        }
    }

    private func cookieHeader(for url: URL) -> String? {
        guard let host = Self.allowedHost(url), let jar = cookies[host] else { return nil }
        let path = url.path.isEmpty ? "/" : url.path
        let now = Date()
        let matches = jar.filter { cookie in
            (cookie.expiresDate.map { $0 > now } ?? true) &&
            (path == cookie.path || path.hasPrefix(cookie.path.hasSuffix("/") ? cookie.path : cookie.path + "/"))
        }.sorted { $0.path.count > $1.path.count }
        return matches.isEmpty ? nil : HTTPCookie.requestHeaderFields(with: matches)["Cookie"]
    }
}
