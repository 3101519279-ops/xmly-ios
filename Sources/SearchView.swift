import SwiftUI

struct SearchView: View {
    @EnvironmentObject var model: AppModel
    @State private var kw = ""
    @State private var results: [Album] = []
    @State private var busy = false
    @State private var hot: [String] = []
    @State private var searched = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.dim2)
                        TextField("搜专辑、主播、关键词", text: $kw)
                            .textInputAutocapitalization(.never)
                            .submitLabel(.search)
                            .onSubmit { Task { await run() } }
                        if !kw.isEmpty {
                            Button {
                                kw = ""; results = []; searched = false
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dim2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 13).padding(.vertical, 11)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Theme.line))
                    .padding(.horizontal, 16)

                    if busy {
                        ProgressView().tint(Theme.accent).padding(.horizontal, 16)
                    }

                    if !searched, !hot.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("热门搜索").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.dim)
                            FlowChips(items: hot) { w in
                                kw = w
                                Task { await run() }
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    if searched {
                        if results.isEmpty, !busy {
                            Text("没有找到「\(kw)」相关的专辑")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.dim2)
                                .padding(.horizontal, 16)
                        }
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(results) { a in
                                NavigationLink(value: a) {
                                    AlbumCard(album: a, width: 104)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 120)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("搜索")
            .navigationDestination(for: Album.self) { AlbumView(album: $0) }
            .task { if hot.isEmpty { hot = await model.api.hotWords() } }
        }
    }

    @MainActor
    private func run() async {
        let q = kw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        busy = true
        results = await model.api.search(q)
        busy = false
        searched = true
    }
}

struct SearchResultView: View {
    let keyword: String
    @EnvironmentObject var model: AppModel
    @State private var results: [Album] = []
    @State private var busy = true

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if busy { ProgressView().tint(Theme.accent).padding(.horizontal, 16) }
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(results) { a in
                        NavigationLink(value: a) { AlbumCard(album: a, width: 104) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("「\(keyword)」")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Album.self) { AlbumView(album: $0) }
        .task {
            results = await model.api.search(keyword)
            busy = false
        }
    }
}

/// 简易自适应流式标签
struct FlowChips: View {
    let items: [String]
    var tap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { w in
                Button { tap(w) } label: {
                    Text(w)
                        .font(.system(size: 12.5))
                        .lineLimit(1)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .background(Theme.panel, in: Capsule())
                        .overlay(Capsule().stroke(Theme.line))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
            }
        }
    }
}