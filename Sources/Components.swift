import SwiftUI

struct CoverImage: View {
    let url: URL?
    let title: String
    var radius: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(white: 0.13), Color(red: 0.17, green: 0.13, blue: 0.11)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if let url {
                    AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.18))) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFill()
                        default:
                            letter(geo.size)
                        }
                    }
                } else {
                    letter(geo.size)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    private func letter(_ size: CGSize) -> some View {
        Text(String(title.prefix(1)))
            .font(.system(size: max(14, size.width * 0.36), weight: .heavy, design: .rounded))
            .foregroundStyle(.white.opacity(0.16))
    }
}

struct AlbumCard: View {
    let album: Album
    var width: CGFloat = 132

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topTrailing) {
                CoverImage(url: album.coverURLValue, title: album.title)
                    .frame(width: width, height: width)
                if album.paid {
                    Text("会员")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(Color.black.opacity(0.55), in: Capsule())
                        .foregroundStyle(Theme.accent2)
                        .padding(6)
                }
            }
            Text(album.title)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(2)
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: width, alignment: .leading)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim2)
                .lineLimit(1)
                .frame(width: width, alignment: .leading)
        }
        .frame(width: width, alignment: .leading)
    }

    private var subtitle: String {
        var parts: [String] = []
        if !album.anchor.isEmpty { parts.append(album.anchor) }
        if album.tracks > 0 { parts.append("\(fmtCount(album.tracks))集") }
        if parts.isEmpty, album.plays > 0 { parts.append("\(fmtCount(album.plays))播放") }
        return parts.joined(separator: " · ")
    }
}

struct TrackRow: View {
    let track: Track
    let index: Int
    var playing: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if playing {
                    Image(systemName: "waveform")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.accent)
                } else {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(Theme.dim2)
                }
            }
            .frame(width: 24)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(track.title)
                        .font(.system(size: 13.5, weight: playing ? .semibold : .regular))
                        .foregroundStyle(playing ? Theme.accent2 : .white.opacity(0.92))
                        .lineLimit(2)
                    if track.paid {
                        Text("会员")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.18), in: Capsule())
                            .foregroundStyle(Theme.accent2)
                    }
                }
                if !track.albumTitle.isEmpty {
                    Text(track.albumTitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim2)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(fmtDuration(track.duration))
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(Theme.dim2)
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }
}

struct MiniPlayer: View {
    @EnvironmentObject var model: AppModel
    var onOpen: () -> Void

    var body: some View {
        let p = model.player
        HStack(spacing: 11) {
            CoverImage(url: p.current?.coverURLValue, title: p.current?.title ?? "?", radius: 9)
                .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.current?.title ?? "未在播放")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text(p.isLoading ? "正在解析音源…" : (p.current?.albumTitle ?? "选一集开始"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.dim2)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Button {
                p.toggle()
            } label: {
                Image(systemName: p.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            Button {
                p.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 15))
                    .frame(width: 30, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Theme.line, lineWidth: 1))
        )
        .onTapGesture(perform: onOpen)
    }
}

struct SectionHeader: View {
    let title: String
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 17, weight: .bold))
            Spacer()
            if let action {
                Button("查看全部", action: action)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.dim)
            }
        }
        .padding(.horizontal, 16)
    }
}