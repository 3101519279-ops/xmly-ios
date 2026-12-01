import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab = 0

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $tab) {
                    Text("收藏专辑").tag(0)
                    Text("收藏声音").tag(1)
                    Text("最近播放").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                ScrollView {
                    switch tab {
                    case 0: favAlbums
                    case 1: favTracks
                    default: historyList
                    }
                }
                .background(Theme.bg.ignoresSafeArea())
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("我的")
            .navigationDestination(for: Album.self) { AlbumView(album: $0) }
        }
    }

    private var favAlbums: some View {
        Group {
            if model.library.albums.isEmpty {
                empty("还没有收藏的专辑", "在专辑页点 ♡ 就会出现在这里")
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(model.library.albums) { a in
                        NavigationLink(value: a) { AlbumCard(album: a, width: 104) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
        }
    }

    private var favTracks: some View {
        Group {
            if model.library.tracks.isEmpty {
                empty("还没有收藏的声音", "播放页点「收藏」即可")
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(model.library.tracks.enumerated()), id: \.element.id) { i, t in
                        Button {
                            model.player.playQueue(model.library.tracks, startAt: i)
                        } label: {
                            TrackRow(track: t, index: i, playing: model.player.current?.id == t.id)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Theme.line).padding(.leading, 36)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
        }
    }

    private var historyList: some View {
        Group {
            if model.library.history.isEmpty {
                empty("还没有播放记录", "听过的内容会按时间倒序排在这里")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Spacer()
                        Button("清空") {
                            model.library.clearHistory()
                            model.flash("已清空播放记录")
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.dim)
                    }
                    .padding(.horizontal, 16)
                    ForEach(Array(model.library.history.enumerated()), id: \.element.id) { i, t in
                        Button {
                            model.player.playQueue(model.library.history, startAt: i)
                        } label: {
                            TrackRow(track: t, index: i, playing: model.player.current?.id == t.id)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Theme.line).padding(.leading, 36)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
        }
    }

    private func empty(_ title: String, _ sub: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 30))
                .foregroundStyle(Theme.dim2)
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.dim)
            Text(sub).font(.system(size: 11.5)).foregroundStyle(Theme.dim2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 90)
    }
}