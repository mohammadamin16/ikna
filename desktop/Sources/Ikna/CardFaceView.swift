import SwiftUI
import AVFAudio

/// Card content is rendered as native views. Nothing in the card supplies executable UI or URLs to open.
struct CardFaceView: View {
    let face: CardFace
    let isAnswer: Bool
    let media: [CardMediaResource: StudyRoom.MediaState]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if face.parts.isEmpty {
                notice("No displayable \(isAnswer ? "answer" : "question") on this card.", icon: "rectangle.dashed")
            }
            ForEach(Array(face.parts.enumerated()), id: \.offset) { _, part in
                switch part {
                case .text(let text):
                    Text(verbatim: text).font(isAnswer ? .system(size: 20) : Ink.serif(30))
                        .foregroundStyle(Ink.night).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                case let .media(resource, label):
                    mediaView(resource, label: label)
                case .unsupported(let message):
                    notice(message, icon: "rectangle.dashed")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func mediaView(_ resource: CardMediaResource, label: String?) -> some View {
        let kind = resource.kind == .image ? "image" : "audio"
        switch media[resource] {
        case .ready(.image(let image)):
            Image(decorative: image, scale: 1).resizable().scaledToFit()
                .frame(maxWidth: min(840, CGFloat(image.width)), alignment: .leading)
                .accessibilityHidden(false).accessibilityLabel(Text(verbatim: label ?? "Card image"))
        case .ready(.audio(let data)):
            CardAudioButton(data: data, label: label)
        case .unavailable:
            notice("\(kind.capitalized) unavailable" + (label.map { ": \($0)" } ?? "."),
                   icon: resource.kind == .image ? "photo" : "speaker.slash")
        case nil:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Loading \(kind)…").foregroundStyle(Ink.muted)
            }
        }
    }

    private func notice(_ text: String, icon: String) -> some View {
        Label { Text(verbatim: text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: icon) }
            .font(.callout).foregroundStyle(Ink.muted)
    }
}

private struct CardAudioButton: View {
    let data: Data
    let label: String?
    @StateObject private var playback = Playback()
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { playback.toggle(data) } label: {
                Label(playback.playing ? "Stop audio" : (label ?? "Play audio"),
                      systemImage: playback.playing ? "stop.fill" : "speaker.wave.2.fill")
            }.buttonStyle(.bordered)
            if playback.failed { Text("Audio could not be played.").font(.caption).foregroundStyle(Ink.muted) }
        }.onDisappear { playback.stop() }
    }

    private final class Playback: NSObject, ObservableObject, AVAudioPlayerDelegate {
        @Published private(set) var playing = false
        @Published private(set) var failed = false
        private var player: AVAudioPlayer?
        func toggle(_ data: Data) {
            if playing { stop(); return }
            do {
                let next = try AVAudioPlayer(data: data)
                next.delegate = self; player = next
                playing = next.play(); failed = !playing
            } catch { stop(); failed = true }
        }
        func stop() { player?.stop(); player = nil; playing = false }
        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
            guard player === self.player else { return }; playing = false; failed = !flag
        }
    }
}
