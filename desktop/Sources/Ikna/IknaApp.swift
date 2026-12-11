import SwiftUI

@main
struct IknaApp: App {
    var body: some Scene {
        Window("Ikna", id: "study") {
            RoomView().frame(minWidth: 780, minHeight: 580)
        }.windowStyle(.hiddenTitleBar).defaultSize(width: 1040, height: 720)
    }
}

struct RoomView: View {
    @StateObject private var room = StudyRoom()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var motion: Animation? { reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.08) }
    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 238)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Caption(room.page == .library ? "Library  /  Deck notes" : "Library  /  Study session")
                    Spacer(); if room.busy { ProgressView().controlSize(.small) }
                    Image(systemName: room.online ? "network" : "circle.dotted"); Text(room.online ? "AnkiWeb" : "Offline practice").font(.caption)
                }.foregroundStyle(Ink.muted).padding(.bottom, 16)
                Divider()
                Group {
                    switch room.page {
                    case .library: deckPage
                    case .review: ReviewView(room: room)
                    case .finished: finished
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).transition(.opacity)
            }.padding(.horizontal, 32).padding(.top, 36).padding(.bottom, 24).foregroundStyle(Ink.night).background(Ink.paper)
        }.preferredColorScheme(.light)
        .animation(motion, value: room.page).animation(motion, value: room.selection)
        .sheet(isPresented: $room.signInSheet) { LoginView(room: room) }
        .alert("Study room", isPresented: Binding(get: { room.message != nil }, set: { if !$0 { room.message = nil } })) { Button("OK") { room.message = nil } } message: { Text(room.message ?? "") }
    }
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "square.stack.3d.up.fill").font(.title2).foregroundStyle(Ink.amber)
                Text("Ikna").font(Ink.serif(34)); Spacer()
            }.padding(.bottom, 5)
            Caption("A room for recall").foregroundStyle(Ink.lilac).padding(.bottom, 42)
            HStack { Caption(room.online ? "Your decks" : "Practice decks"); Spacer(); Text("\(room.decks.count)").monospacedDigit() }.font(.caption).foregroundStyle(Ink.lilac).padding(.bottom, 10)
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(Array(room.decks.enumerated()), id: \.element.id) { index, deck in
                        Button {
                            room.selection = deck.id; room.library()
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: room.online ? "rectangle.stack" : ["sparkles", "viewfinder", "character.book.closed"][index % 3]).frame(width: 19)
                                Text(deck.name).font(.system(size: 13, weight: .medium)).lineLimit(2).multilineTextAlignment(.leading)
                                Spacer(); Text("\(deck.due)").font(.caption.monospacedDigit())
                            }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(room.selection == deck.id ? Ink.lilac.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                        }.buttonStyle(.plain).help(deck.path)
                    }
                }
            }.disabled(room.busy || room.page == .review)
            Spacer(minLength: 20)
            Divider().overlay(Ink.lilac.opacity(0.22)).padding(.bottom, 16)
            if room.online {
                HStack { Button("Refresh") { Task { await room.refresh() } }; Spacer(); Button("Sign out") { room.logout() } }.buttonStyle(.plain).disabled(room.busy || room.page == .review)
            } else {
                Button { room.signInSheet = true } label: { HStack { Label("Connect AnkiWeb", systemImage: "person.crop.circle"); Spacer(); Image(systemName: "arrow.up.right") } }.buttonStyle(.plain).disabled(room.page == .review)
            }
        }.padding(.horizontal, 17).padding(.top, 45).padding(.bottom, 23).foregroundStyle(Ink.paper).background(Ink.night.ignoresSafeArea())
    }
    @ViewBuilder private var deckPage: some View {
        if let deck = room.selected {
            let index = room.decks.firstIndex(of: deck) ?? 0
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .bottomLeading) {
                        FieldPlate(index: index)
                        Caption(String(format: "FIELD PLATE    /    %02d", index + 1)).foregroundStyle(Ink.paper).padding(16)
                    }.frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 13)).padding(.bottom, 25)
                    Caption(deck.path.isEmpty ? "Collection" : deck.path).foregroundStyle(Ink.muted)
                    Text(deck.name).font(Ink.serif(44)).fixedSize(horizontal: false, vertical: true).padding(.vertical, 6)
                    Text(room.online ? "Counts for this deck. Study opens the current AnkiWeb queue." : "A practice deck to explore at your own pace. Nothing is sent to AnkiWeb.").font(.body).foregroundStyle(Ink.muted)
                    HStack(spacing: 16) {
                        ForEach(Array([(deck.newCount, "new"), (deck.learnCount, "learning"), (deck.reviewCount, "to review")].enumerated()), id: \.offset) { _, item in
                            HStack(spacing: 4) { Text("\(item.0)").bold().monospacedDigit(); Text(item.1) }
                        }
                    }.font(.callout).padding(.vertical, 17)
                    Divider().padding(.bottom, 17)
                    startButton
                }.frame(maxWidth: .infinity, alignment: .leading).id(deck.id).transition(.opacity).padding(.vertical, 22)
            }
        } else { VStack(spacing: 16) { Text("No decks in this library").font(Ink.serif(30)); if room.online { startButton } } }
    }
    private var startButton: some View {
        Button { Task { await room.start() } } label: { HStack(spacing: 20) { Text(room.online ? "Study AnkiWeb queue" : "Start practice"); Image(systemName: "arrow.right") } }.buttonStyle(InkButton()).disabled(room.busy)
    }
    private var finished: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.seal").font(.system(size: 41, weight: .light)); Caption("Session complete")
            Text(room.reviews == 0 ? "Nothing due right now." : "A good place to pause.").font(Ink.serif(36))
            Text(room.reviews == 0 ? "Your current queue is empty." : "\(room.reviews) \(room.reviews == 1 ? "answer" : "answers") reviewed · \(room.sessionTitle)").foregroundStyle(Ink.muted)
            Button("Back to library") { room.library() }.buttonStyle(InkButton())
        }
    }
}
