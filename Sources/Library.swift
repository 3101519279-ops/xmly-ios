import Foundation
import Combine

/// 收藏、历史、播放队列的本地持久化（Documents/library.json）
final class Library: ObservableObject {
    struct Payload: Codable {
        var albums: [Album] = []
        var tracks: [Track] = []
        var history: [Track] = []
    }

    @Published private(set) var albums: [Album] = []
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var history: [Track] = []

    private let fileURL: URL
    private let queue = DispatchQueue(label: "xmly.library")

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("library.json")
        load()
    }

    // MARK: - 收藏

    func isFav(_ album: Album) -> Bool { albums.contains { $0.id == album.id } }
    func isFav(_ track: Track) -> Bool { tracks.contains { $0.id == track.id } }

    @discardableResult
    func toggleAlbum(_ album: Album) -> Bool {
        if let i = albums.firstIndex(where: { $0.id == album.id }) {
            albums.remove(at: i); save(); return false
        }
        albums.insert(album, at: 0); save(); return true
    }

    @discardableResult
    func toggleTrack(_ track: Track) -> Bool {
        if let i = tracks.firstIndex(where: { $0.id == track.id }) {
            tracks.remove(at: i); save(); return false
        }
        tracks.insert(track, at: 0); save(); return true
    }

    // MARK: - 历史

    func addHistory(_ track: Track) {
        history.removeAll { $0.id == track.id }
        history.insert(track, at: 0)
        if history.count > 120 { history = Array(history.prefix(120)) }
        save()
    }

    func clearHistory() { history = []; save() }

    // MARK: - 存取

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let p = try? JSONDecoder().decode(Payload.self, from: data) else { return }
        albums = p.albums
        tracks = p.tracks
        history = p.history
    }

    private func save() {
        let p = Payload(albums: albums, tracks: tracks, history: history)
        guard let data = try? JSONEncoder().encode(p) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}