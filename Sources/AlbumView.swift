import SwiftUI

struct AlbumView: View {
    let album: Album
    @EnvironmentObject var model: AppModel

    @State private var detail: Album?
    @State private var tracks: [Track] = []
    @State private var page = 1
    @State private var maxPage = 1
    @State private var loading = true
    @State private var loadingMore = false
    @State private var showIntro = false
    @State private var fav = false

    var body: some View {
        let a = detail ?? album
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(a)
                actions(a)
                if !a.intro.isEmpty { introBlock(a.intro) }
                trackList
                if page < maxPage {
                    Button {
                        Task { await loadMore() }
                    } label: {
                        HStack(spacing: 6) {
                            if loadingMore { ProgressView().tint(Theme.accent) }
                            Text(loadingMore ? "加载中…" : "加载更多（\(page)/\(maxPage)）")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Theme.line))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 130)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(a.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func header(_ a: Album) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                CoverImage(url: a.coverURLValue, title: a.title, radius: 18)
                    .frame(width: 128, height: 128)
                    .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
                VStack(alignment: .leading, spacing: 6) {
                    Text(a.title)
                        .font(.system(size: 18, weight: .bold))
                        .lineLimit(3)
                    if !a.anchor.isEmpty {
                        Text(a.anchor)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.dim)
                    }
                    HStack(spacing: 8) {
                        if a.paid {
                            Text("会员").font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Theme.accent.opacity(0.2), in: Capsule())
                                .foregroundStyle(Theme.accent2)
                        }
                        if a.finished {
                            Text("已完结").font(.system(size: 10, weight: .medium))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.white.opacity(0.08), in: Capsule())
                                .foregroundStyle(Theme.dim)
                        }
                        if tracks.count > 0 {
                            Text("\(fmtCount(tracks.count))集")
                                .font(.system(size: 11)).foregroundStyle(Theme.dim2)
                        }
                    }
                    Text("\(fmtCount(a.plays)) 播放")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 4)
    }

    private func actions(_ a: Album) -> some View {
        HStack(spacing: 10) {
            Button {
                Task {
                    let list = tracks
                    guard !list.isEmpty else { return }
                    model.player.playQueue(list, startAt: 0)
                }
            } label: {
                Label("播放全部", systemImage: "play.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button {
                guard !tracks.isEmpty else { return }
                model.player.shuffle = true
                let i = Int.random(in: 0..<tracks.count)
                model.player.playQueue(tracks, startAt: i)
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 46, height: 46)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Theme.line))
            }
            .buttonStyle(.plain)

            Button {
                fav = model.library.toggleAlbum(a)
                model.flash(fav ? "已收藏专辑" : "已取消收藏")
            } label: {
                Image(systemName: fav ? "heart.fill" : "heart")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(fav ? Theme.accent : .white)
                    .frame(width: 46, height: 46)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Theme.line))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
    }

    private func introBlock(_ intro: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(showIntro ? intro : String(intro.prefix(46)) + (intro.count > 46 ? "…" : ""))
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.dim)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button(showIntro ? "收起" : "展开简介") { withAnimation { showIntro.toggle() } }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Theme.accent2)
        }
        .padding(.horizontal, 16)
    }

    private var trackList: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { i, t in
                Button {
                    model.player.playQueue(tracks, startAt: i)
                } label: {
                    TrackRow(track: t, index: i, playing: model.player.current?.id == t.id)
                }
                .buttonStyle(.plain)
                Divider().overlay(Theme.line).padding(.leading, 40)
            }
        }
        .padding(.horizontal, 16)
    }

    @MainActor
    private func load() async {
        loading = true
        fav = model.library.isFav(album)
        async let d = model.api.album(album.id)
        async let t = model.api.tracks(album.id, page: 1)
        if let dd = await d { detail = dd }
        let res = await t
        tracks = res.list
        maxPage = res.maxPage
        page = 1
        loading = false
    }

    @MainActor
    private func loadMore() async {
        guard page < maxPage, !loadingMore else { return }
        loadingMore = true
        let res = await model.api.tracks(album.id, page: page + 1)
        let exist = Set(tracks.map { $0.id })
        tracks += res.list.filter { !exist.contains($0.id) }
        page += 1
        maxPage = res.maxPage
        loadingMore = false
    }
}