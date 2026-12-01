import SwiftUI

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var hot: [String] = []
    @State private var sections: [Section] = []
    @State private var hero: Album?
    @State private var loading = true
    @State private var keyword = ""

    struct Section: Identifiable {
        let id: Int
        let title: String
        let albums: [Album]
    }

    private let categories: [(Int, String)] = [(3, "有声书"), (4, "儿童"), (6, "相声评书"), (8, "知识")]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    if loading {
                        ForEach(0..<4, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 14).fill(Theme.panel)
                                .frame(height: 150)
                                .padding(.horizontal, 16)
                        }
                    } else {
                        if let hero { heroCard(hero) }
                        if !hot.isEmpty { hotRow }
                        ForEach(sections) { sec in
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeader(title: sec.title)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(sec.albums.prefix(12)) { a in
                                            NavigationLink(value: a) { AlbumCard(album: a) }
                                                .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 120)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("发现")
            .navigationDestination(for: Album.self) { AlbumView(album: $0) }
            .refreshable { await load() }
            .task { if sections.isEmpty { await load() } }
        }
    }

    private func heroCard(_ a: Album) -> some View {
        NavigationLink(value: a) {
            HStack(spacing: 14) {
                CoverImage(url: a.coverURLValue, title: a.title, radius: 16)
                    .frame(width: 108, height: 108)
                VStack(alignment: .leading, spacing: 7) {
                    Text("今日精选")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.accent2)
                    Text(a.title)
                        .font(.system(size: 17, weight: .bold))
                        .lineLimit(2)
                        .foregroundStyle(.white)
                    Text("\(a.anchor) · \(fmtCount(a.plays))播放")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.dim2)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill").font(.system(size: 10, weight: .bold))
                        Text("进入专辑").font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Theme.accent, in: Capsule())
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.panel, Color(red: 0.16, green: 0.09, blue: 0.07)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.line))
            )
            .padding(.horizontal, 16)
        }
        .buttonStyle(.plain)
    }

    private var hotRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("热门搜索")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.dim)
                .padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(hot.prefix(10), id: \.self) { w in
                        NavigationLink(value: SearchTarget(keyword: w)) {
                            Text(w)
                                .font(.system(size: 12.5))
                                .padding(.horizontal, 13).padding(.vertical, 7)
                                .background(Theme.panel, in: Capsule())
                                .overlay(Capsule().stroke(Theme.line))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .navigationDestination(for: SearchTarget.self) { SearchResultView(keyword: $0.keyword) }
        }
    }

    @MainActor
    private func load() async {
        loading = sections.isEmpty
        async let hotTask = model.api.hotWords()
        var built: [Section] = []
        for (id, title) in categories {
            let albums = await model.api.categoryAlbums(id, page: 1)
            built.append(Section(id: id, title: title, albums: albums))
        }
        hot = await hotTask
        sections = built
        hero = built.first?.albums.first
        loading = false
    }
}

struct SearchTarget: Hashable {
    let keyword: String
}