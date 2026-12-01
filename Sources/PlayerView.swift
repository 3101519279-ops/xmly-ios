import SwiftUI

struct PlayerView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private var p: Player { model.player }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.12, green: 0.07, blue: 0.06), Theme.bg],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 17, weight: .semibold))
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        Text("正在播放").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.dim2)
                        Spacer()
                        Menu {
                            ForEach([0.75, 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { r in
                                Button(String(format: "%gx", r)) { p.setRate(Float(r)) }
                            }
                        } label: {
                            Text(String(format: "%g", Double(p.rate)) + "x")
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 38, height: 38)
                                .background(Theme.panel, in: Circle())
                        }
                    }
                    .padding(.horizontal, 18)

                    CoverImage(url: p.current?.coverURLValue, title: p.current?.title ?? "?", radius: 24)
                        .frame(width: 300, height: 300)
                        .shadow(color: .black.opacity(0.5), radius: 26, y: 14)
                        .padding(.top, 4)

                    VStack(spacing: 5) {
                        Text(p.current?.title ?? "未在播放")
                            .font(.system(size: 18, weight: .bold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(subtitle)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.dim)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 24)

                    VStack(spacing: 6) {
                        Slider(value: Binding(get: { p.time }, set: { p.seek($0) }),
                               in: 0...max(p.duration, 1))
                            .tint(Theme.accent)
                        HStack {
                            Text(fmtDuration(Int(p.time))).font(.system(size: 11).monospacedDigit())
                            Spacer()
                            Text(fmtDuration(Int(p.duration))).font(.system(size: 11).monospacedDigit())
                        }
                        .foregroundStyle(Theme.dim2)
                    }
                    .padding(.horizontal, 24)

                    HStack(spacing: 26) {
                        Button { p.toggleShuffle() } label: {
                            Image(systemName: "shuffle")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(p.shuffle ? Theme.accent : Theme.dim)
                        }
                        Button { p.skip(-15) } label: {
                            Image(systemName: "gobackward.15").font(.system(size: 22))
                        }
                        Button { p.toggle() } label: {
                            ZStack {
                                Circle().fill(Theme.accent).frame(width: 68, height: 68)
                                if p.isLoading {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: p.isPlaying ? "pause.fill" : "play.fill")
                                        .font(.system(size: 26, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        Button { p.skip(15) } label: {
                            Image(systemName: "goforward.15").font(.system(size: 22))
                        }
                        Button { p.cycleRepeat() } label: {
                            Image(systemName: repeatIcon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(p.repeatMode == .off ? Theme.dim : Theme.accent)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.top, 2)

                    HStack(spacing: 10) {
                        Menu {
                            Button("关闭定时") { p.sleepTimer(minutes: 0) }
                            ForEach([15, 30, 60, 90], id: \.self) { m in
                                Button("\(m) 分钟") { p.sleepTimer(minutes: m) }
                            }
                        } label: {
                            Label(sleepLabel, systemImage: "moon.zzz")
                                .font(.system(size: 12, weight: .medium))
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(Theme.panel, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        if let t = p.current {
                            Button {
                                let added = model.library.toggleTrack(t)
                                model.flash(added ? "已收藏声音" : "已取消收藏")
                            } label: {
                                Label(model.library.isFav(t) ? "已收藏" : "收藏", systemImage: "heart")
                                    .font(.system(size: 12, weight: .medium))
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(Theme.panel, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 24)

                    queueSection
                        .padding(.top, 6)
                }
                .padding(.bottom, 30)
            }
        }
    }

    private var subtitle: String {
        guard let t = p.current else { return "" }
        let album = t.albumTitle
        return album.isEmpty ? t.anchor : album
    }

    private var repeatIcon: String {
        switch p.repeatMode {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    private var sleepLabel: String {
        guard let until = p.sleepUntil else { return "定时关闭" }
        let mins = max(0, Int(until.timeIntervalSinceNow / 60))
        return "定时 \(mins) 分"
    }

    private var queueSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("播放队列（\(p.queue.count)）")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 24)

            ForEach(Array(p.queue.enumerated()), id: \.element.id) { i, t in
                Button {
                    p.play(at: i)
                } label: {
                    HStack(spacing: 10) {
                        if i == p.index {
                            Image(systemName: "waveform").font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.accent).frame(width: 18)
                        } else {
                            Text("\(i + 1)").font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(Theme.dim2).frame(width: 18)
                        }
                        Text(t.title).font(.system(size: 12.5)).lineLimit(1)
                            .foregroundStyle(i == p.index ? Theme.accent2 : .white.opacity(0.85))
                        Spacer()
                        Text(fmtDuration(t.duration)).font(.system(size: 10.5).monospacedDigit())
                            .foregroundStyle(Theme.dim2)
                    }
                    .padding(.horizontal, 24).padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}