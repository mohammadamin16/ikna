import Foundation

struct LibraryDeck: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let path: String
    let newCount: Int
    let learnCount: Int
    let reviewCount: Int
    var due: Int { newCount + learnCount + reviewCount }
}

struct ReviewCard: Identifiable, Equatable, Sendable {
    let id: String
    let front: CardFace
    let back: CardFace
    let intervals: [String]

    func canReview(with media: Set<CardMediaResource>) -> Bool {
        front.isReadable(available: media) && back.isReadable(available: media)
    }
}

extension ReviewCard {
    init(id: String, question: String, answer: String, intervals: [String]) {
        self.init(id: id, front: CardFace(text: question), back: CardFace(text: answer), intervals: intervals)
    }
}

enum Samples {
    static let decks = [
        LibraryDeck(id: "sky", name: "The night sky", path: "Natural sciences", newCount: 2, learnCount: 0, reviewCount: 1),
        LibraryDeck(id: "art", name: "Ways of seeing", path: "Art & design", newCount: 1, learnCount: 1, reviewCount: 0),
        LibraryDeck(id: "words", name: "Untranslatable words", path: "Language", newCount: 2, learnCount: 0, reviewCount: 0)
    ]
    static func cards(for id: String) -> [ReviewCard] {
        let pairs: [(String, String)]
        switch id {
        case "sky": pairs = [("Why do stars appear to twinkle?", "Moving layers of air bend starlight by different amounts. As the light shifts, a distant star appears to flicker."), ("What gives Mars its reddish color?", "Iron oxides in dust and rocks on its surface."), ("What is a light-year a measure of?", "Distance: how far light travels in a vacuum in one year.")]
        case "art": pairs = [("What is negative space?", "The area around and between the subjects of an image."), ("What does chiaroscuro describe?", "The use of contrasting light and dark to give a subject volume.")]
        default: pairs = [("What does the Japanese word komorebi describe?", "Sunlight filtering through leaves."), ("What is petrichor?", "The earthy scent that follows rain on dry ground.")]
        }
        return pairs.enumerated().map { ReviewCard(id: "\(id)-\($0.offset)", question: $0.element.0, answer: $0.element.1, intervals: []) }
    }
}
