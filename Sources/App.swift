import SwiftUI

@main
struct XmlyApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    let api: API
    let library: Library
    let resolver: VIPResolver
    let player: Player

    @Published var toast: String?

    init() {
        let api = API()
        let library = Library()
        let resolver = VIPResolver()
        self.api = api
        self.library = library
        self.resolver = resolver
        self.player = Player(api: api, resolver: resolver, library: library)
    }

    func flash(_ text: String) {
        toast = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if toast == text { toast = nil }
        }
    }
}

enum Theme {
    static let accent = Color(red: 1.0, green: 0.36, blue: 0.12)
    static let accent2 = Color(red: 1.0, green: 0.62, blue: 0.24)
    static let bg = Color(red: 0.045, green: 0.045, blue: 0.055)
    static let bg2 = Color(red: 0.075, green: 0.075, blue: 0.09)
    static let panel = Color(red: 0.10, green: 0.10, blue: 0.12)
    static let line = Color.white.opacity(0.07)
    static let dim = Color.white.opacity(0.62)
    static let dim2 = Color.white.opacity(0.40)
}

extension View {
    func cardBG() -> some View {
        self.background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.panel)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1))
        )
    }
}