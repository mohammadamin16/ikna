import SwiftUI

@MainActor
final class StudyRoom: ObservableObject {
    enum Page: Equatable { case library, review, finished }
    @Published private(set) var decks = Samples.decks
    @Published var selection = Samples.decks[0].id
    @Published private(set) var page: Page = .library
    @Published private(set) var online = false
    @Published private(set) var busy = false
    @Published private(set) var card: ReviewCard?
    @Published private(set) var revealed = false
    @Published private(set) var reviews = 0
    @Published var message: String?
    @Published var signInSheet = false
    enum MediaState { case ready(LoadedCardMedia), unavailable }
    @Published private(set) var media: [CardMediaResource: MediaState] = [:]
    private var mediaTask: Task<Void, Never>?
    private var pendingMedia: [CardMediaResource] = []
    private var mediaGeneration = 0
    private var service = AnkiService()
    private var sampleQueue: [ReviewCard] = []

    private var availableMedia: Set<CardMediaResource> {
        Set(media.compactMap { if case .ready = $0.value { return $0.key }; return nil })
    }
    var canRate: Bool { revealed && !busy && card?.canReview(with: availableMedia) == true }
    func isLoadingMedia(for face: CardFace) -> Bool { face.media.contains { media[$0] == nil } }
    var selected: LibraryDeck? { decks.first { $0.id == selection } }
    var sessionTitle: String { online ? "AnkiWeb queue" : selected?.name ?? "Practice" }

    func login(_ email: String, _ password: String, using fresh: AnkiService = AnkiService()) async -> String? {
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            try await fresh.login(email: email, password: password)
            let result = try await fresh.decks()
            service = fresh; decks = result; selection = result.first?.id ?? ""
            online = true; library(); signInSheet = false
            return nil
        } catch { return error.localizedDescription }
    }
    func logout() {
        guard !busy else { return }
        service = AnkiService(); online = false; decks = Samples.decks
        selection = decks[0].id; library()
    }
    func library() { show(nil); sampleQueue = []; page = .library }

    private func show(_ next: ReviewCard?) {
        mediaTask?.cancel(); mediaTask = nil; pendingMedia.removeAll(); mediaGeneration += 1
        media.removeAll(); card = next; revealed = false
        if online, let next { loadMedia(for: next.front) }
    }

    private func loadMedia(for face: CardFace) {
        // Keep an in-flight resource in the queue until it finishes, so revealing a back
        // that repeats the front's media doesn't download it twice.
        for resource in face.media where media[resource] == nil && !pendingMedia.contains(resource) {
            if media.count + pendingMedia.count < 8 { pendingMedia.append(resource) }
            else { media[resource] = .unavailable }
        }
        guard mediaTask == nil, !pendingMedia.isEmpty else { return }
        let generation = mediaGeneration
        mediaTask = Task { [weak self, service] in
            while let resource = self?.pendingMedia.first, !Task.isCancelled {
                let loaded = try? await service.loadMedia(resource)
                guard let self, generation == self.mediaGeneration, !Task.isCancelled else { return }
                self.pendingMedia.removeFirst()
                self.media[resource] = loaded.map(MediaState.ready) ?? .unavailable
            }
            if self?.mediaGeneration == generation { self?.mediaTask = nil }
        }
    }
    func refresh() async {
        guard online, !busy else { return }; busy = true; defer { busy = false }
        await updateCounts()
    }
    private func updateCounts() async {
        do {
            decks = try await service.decks()
            if selected == nil { selection = decks.first?.id ?? "" }
        } catch { message = error.localizedDescription }
    }
    func start() async {
        guard !busy, page == .library else { return }
        busy = true; defer { busy = false }; reviews = 0
        do {
            if online { show(try await service.begin()) }
            else { sampleQueue = Samples.cards(for: selection); show(sampleQueue.removeFirst()) }
            page = card == nil ? .finished : .review
        } catch { message = error.localizedDescription }
    }
    func reveal() {
        guard !busy, page == .review, !revealed, let card else { return }
        revealed = true
        if online { loadMedia(for: card.back) }
    }
    func rate(_ button: Int) async {
        guard let current = card, canRate, (1...4).contains(button) else { return }
        busy = true; defer { busy = false }
        do {
            if online { show(try await service.rate(button, card: current, availableMedia: availableMedia)) }
            else {
                if button == 1 { sampleQueue.append(current) }
                show(sampleQueue.isEmpty ? nil : sampleQueue.removeFirst())
            }
            reviews += 1
            if card == nil { page = .finished; if online { await updateCounts() } }
        } catch {
            // A lost response can mean a successful write. Never offer to resubmit it blindly.
            library(); message = "Open the study queue again to get its latest state. \(error.localizedDescription)"
        }
    }
}
