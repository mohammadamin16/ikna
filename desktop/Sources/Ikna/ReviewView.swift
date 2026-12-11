import SwiftUI

struct ReviewView: View {
    @ObservedObject var room: StudyRoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var turn: Animation? { reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.09) }
    private let ratings = ["Again", "Hard", "Good", "Easy"]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack { Text(room.sessionTitle).font(Ink.serif(25)); Spacer(); Button("End session") { room.library() }.buttonStyle(.link).disabled(room.busy) }
            if let card = room.card {
                VStack(alignment: .leading, spacing: 14) {
                    HStack { Caption(String(format: "Recall   /   %03d", room.reviews + 1)); Spacer(); Image(systemName: "rectangle.on.rectangle.angled") }.foregroundStyle(Ink.muted)
                    Divider()
                    let face = room.revealed ? card.back : card.front
                    if room.revealed { Caption("Answer").foregroundStyle(Ink.muted) }
                    ScrollView {
                        CardFaceView(face: face, isAnswer: room.revealed, media: room.media)
                            .padding(.bottom, 6)
                    }
                    // An Anki back is a complete face, often including FrontSide. Replace the front
                    // and reset scroll position rather than putting the answer below a long question.
                    .id(room.revealed)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Ink.line))
                    .background(RoundedRectangle(cornerRadius: 16).fill(Ink.lilac).rotationEffect(.degrees(room.revealed ? 0 : -1)).offset(y: 4))
                    .shadow(color: Ink.night.opacity(0.08), radius: 10, y: 5)
                    .id(room.reviews).transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(x: 26).combined(with: .opacity), removal: .offset(x: -22).combined(with: .opacity)))
                if room.revealed && !room.canRate && !room.busy {
                    HStack {
                        Text(room.isLoadingMedia(for: card.back) || room.isLoadingMedia(for: card.front)
                             ? "Waiting for card media before rating."
                             : "Rating is off because a side could not be displayed.")
                        Spacer()
                        Link("Review on AnkiWeb", destination: URL(string: "https://ankiuser.net/study")!)
                    }.font(.callout).foregroundStyle(Ink.muted).frame(minHeight: 52)
                } else if room.revealed {
                    HStack(spacing: 7) {
                        ForEach(0..<4) { i in
                            Button { Task { await room.rate(i+1) } } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack { Text(ratings[i]).bold(); Spacer(); Text("\(i+1)").opacity(0.7) }
                                    if card.intervals.indices.contains(i) { Text(card.intervals[i]).font(.caption) }
                                }.padding(11).frame(maxWidth: .infinity).background([Color(red: 1, green: 0.84, blue: 0.80), Ink.amber.opacity(0.55), Ink.lilac, Color(red: 0.78, green: 0.88, blue: 0.81)][i], in: RoundedRectangle(cornerRadius: 9))
                            }.buttonStyle(.plain).keyboardShortcut(KeyEquivalent(Character(String(i+1))), modifiers: []).disabled(room.busy)
                        }
                    }.frame(height: 52)
                } else {
                    HStack { Text("Recall it before you look.").foregroundStyle(Ink.muted); Spacer(); Button { room.reveal() } label: { HStack { Text("Reveal answer"); Image(systemName: "space") } }.buttonStyle(InkButton()).keyboardShortcut(.space, modifiers: []).help("Reveal answer (Space)") }.frame(height: 52)
                }
            }
        }.padding(.top, 21).animation(turn, value: room.revealed).animation(turn, value: room.reviews)
    }
}

struct LoginView: View {
    @ObservedObject var room: StudyRoom
    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Caption("Account  /  AnkiWeb")
            Text("Connect your library").font(Ink.serif(31))
            Text("Ikna is an unofficial client. Sign-in is kept in memory until you sign out or quit. Ratings in the AnkiWeb queue update your real collection.").foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            TextField("Email address", text: $email).textContentType(.emailAddress)
            SecureField("Password", text: $password).textContentType(.password)
            if let error { Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack { Button("Cancel") { room.signInSheet = false }.keyboardShortcut(.cancelAction); Spacer(); if room.busy { ProgressView().controlSize(.small) }; Button("Sign in") {
                Task { error = await room.login(email.trimmingCharacters(in: .whitespacesAndNewlines), password); password = "" }
            }.keyboardShortcut(.defaultAction).disabled(email.isEmpty || password.isEmpty) }
        }.textFieldStyle(.roundedBorder).disabled(room.busy).interactiveDismissDisabled(room.busy).padding(28).frame(width: 420).background(Ink.paper)
    }
}
