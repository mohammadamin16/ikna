import XCTest
@testable import Ikna

final class StudyRoomTests: XCTestCase {
    @MainActor func testPracticeRequiresRevealAndRepeatsAgain() async {
        let room = StudyRoom()
        await room.start(); let first = room.card
        XCTAssertNotNil(first)
        await room.rate(3)
        XCTAssertEqual(room.card, first); XCTAssertEqual(room.reviews, 0)
        room.reveal(); await room.rate(1)
        XCTAssertNotEqual(room.card, first); XCTAssertFalse(room.revealed)
        room.reveal(); await room.rate(3); room.reveal(); await room.rate(3)
        XCTAssertEqual(room.card, first)
        room.reveal(); await room.rate(3)
        XCTAssertEqual(room.page, .finished); XCTAssertNil(room.card); XCTAssertEqual(room.reviews, 4)
        room.library(); room.selection = "words"; await room.start()
        XCTAssertEqual(room.reviews, 0); XCTAssertEqual(room.card?.id, "words-0")
    }
}
