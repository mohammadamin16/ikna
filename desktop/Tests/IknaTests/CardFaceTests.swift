import XCTest
@testable import Ikna

final class CardFaceTests: XCTestCase {
    func testStyleFirstJapaneseFacesKeepStudyTextAndMediaInSourceOrder() throws {
        // The recorded study response starts with a stylesheet, then sound and image tags.
        let style = """
        <style>.card { font-family: arial; text-align: center; }
        .kanjipopup ruby rt { visibility: hidden; }</style>
        """
        let front = AnkiCardText.face(style + """
        [sound:1600420050000.mp3]<br><img src="1600420050000.jpg" alt="Scene from the example"><br>
        konnichiha<br><br><div class=kanjipopup>こんにちは</div>
        """)
        let back = AnkiCardText.face(style + "<div>konnichiha: hello; good day; good afternoon</div>")
        let sound = try XCTUnwrap(CardMediaResource(source: "1600420050000.mp3", kind: .audio))
        let scene = try XCTUnwrap(CardMediaResource(source: "1600420050000.jpg", kind: .image))
        XCTAssertEqual(front.parts, [.media(sound, label: nil), .media(scene, label: "Scene from the example"),
                                     .text("konnichiha\nこんにちは")])
        XCTAssertEqual(front.media, [sound, scene])
        XCTAssertTrue(front.isReadable(available: []))
        XCTAssertFalse(front.text.contains("good afternoon"))
        XCTAssertEqual(back.parts, [.text("konnichiha: hello; good day; good afternoon")])
        XCTAssertTrue(back.isReadable(available: []))
    }

    func testMixedMediaAndWhitespaceMaintainReadingOrderAndDeduplicateDownloads() throws {
        let face = AnkiCardText.face("""
        <p>One <strong>&amp; Two</strong><br>三</p>
        <img src="/study/media/猫%20picture.png" alt="Cat">
        <p>Read [SOUND:voice.mp3] next</p><img src="猫 picture.png">
        <audio controls><source src="../unsupported.mp3"><source src="voice.mp3">Fallback text</audio>
        """)
        let cat = try XCTUnwrap(CardMediaResource(source: "猫 picture.png", kind: .image))
        let voice = try XCTUnwrap(CardMediaResource(source: "voice.mp3", kind: .audio))
        XCTAssertEqual(face.parts, [.text("One & Two\n三"), .media(cat, label: "Cat"), .text("Read"),
                                    .media(voice, label: nil), .text("next"), .media(cat, label: nil),
                                    .media(voice, label: nil)])
        XCTAssertEqual(face.text, "One & Two\n三\nRead\nnext")
        XCTAssertEqual(face.media, [cat, voice])
    }

    func testMediaOnlyFacesRequireActualAvailableMedia() throws {
        let face = AnkiCardText.face("<img src='lantern.png' alt='A lantern'>")
        let lantern = try XCTUnwrap(CardMediaResource(source: "lantern.png", kind: .image))
        let other = try XCTUnwrap(CardMediaResource(source: "other.png", kind: .image))
        XCTAssertEqual(face.text, "")
        XCTAssertFalse(face.isReadable(available: []))
        XCTAssertFalse(face.isReadable(available: [other]))
        XCTAssertTrue(face.isReadable(available: [lantern]))

        let sound = try XCTUnwrap(CardMediaResource(source: "answer.mp3", kind: .audio))
        for html in ["[sound:answer.mp3]", "<audio src='answer.mp3'></audio>"] {
            let audio = AnkiCardText.face(html)
            XCTAssertEqual(audio.parts, [.media(sound, label: nil)])
            XCTAssertFalse(audio.isReadable(available: []))
            XCTAssertTrue(audio.isReadable(available: [sound]))
        }
    }

    func testUnsupportedMediaNoticeDoesNotCountAsStudyContent() {
        let face = AnkiCardText.face("""
        <img src="https://example.invalid/private.png" alt="An example">
        [sound:data:audio/mp3;base64,private] <video src="private.mp4">fallback</video>
        """)
        XCTAssertEqual(face.parts, [.unsupported("Unsupported image: An example"),
                                    .unsupported("Unsupported audio."), .unsupported("Unsupported embedded media.")])
        XCTAssertEqual(face.media, [])
        XCTAssertEqual(face.text, "")
        XCTAssertFalse(face.isReadable(available: []))
    }

    func testInertAndInvisibleContentDoesNotCount() {
        let html = """
        <!DOCTYPE html SYSTEM "https://example.invalid/card.dtd">
        <style>@import url('https://example.invalid/foreign.css');</style>
        <script>alert('not study text')</script><template>Secret answer</template>
        <div hidden="false">No <img src="secret.png"> [sound:secret.mp3]</div>
        <div style="DISPLAY: /* comment */ none !important; display:block">hidden text</div>
        <div style="visibility: hidden">hidden text</div><div style="opacity: 0.0">invisible text</div>
        <!-- a hidden comment --><span>&nbsp;&#8203;&#8204;&#8205;&#65279;</span><br><hr>{{FrontSide}}
        """
        let face = AnkiCardText.face(html)
        XCTAssertTrue(face.parts.isEmpty)
        XCTAssertFalse(face.isReadable(available: []))
        XCTAssertTrue(AnkiCardText.face("<p>&nbsp;<br><span></span></p>").parts.isEmpty)
        XCTAssertFalse(CardFace(text: " \u{200B}\u{FEFF}\u{FFFC}").isReadable(available: []))
        let textOnly = CardFace(text: "[sound:not-a-face.mp3] {{FrontSide}}")
        XCTAssertEqual(textOnly.text, "")
        XCTAssertFalse(textOnly.isReadable(available: []))
    }

    func testPlainTextPreservesEntitiesLiteralInequalitiesAndUnicode() {
        let html = "<p>A < B &amp; 2 &lt; 3</p><p>&lt;b&gt;&nbsp;東京 🗼</p>"
        XCTAssertEqual(AnkiCardText.plain(html), "A < B & 2 < 3\n<b> 東京 🗼")
    }
}
