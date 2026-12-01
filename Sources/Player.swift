import Foundation
import Combine
import AVFoundation
import MediaPlayer

@MainActor
final class Player: ObservableObject {
    enum RepeatMode: Int { case off = 0, all = 1, one = 2 }

    @Published private(set) var queue: [Track] = []
    @Published private(set) var index: Int = -1
    @Published private(set) var current: Track?
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorText: String?
    @Published var time: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var rate: Float = 1.0
    @Published var shuffle = false
    @Published var repeatMode: RepeatMode = .off
    @Published private(set) var sleepUntil: Date?

    private let av = AVPlayer()
    private let api: API
    private let resolver: VIPResolver
    private let library: Library
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var srcCache: [Int: (String, Date)] = [:]
    private var sleepTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    var onToast: ((String) -> Void)?

    init(api: API, resolver: VIPResolver, library: Library) {
        self.api = api
        self.resolver = resolver
        self.library = library
        setupAudioSession()
        setupRemote()
        timeObserver = av.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] t in
            guard let self else { return }
            Task { @MainActor in
                self.time = t.seconds.isFinite ? t.seconds : 0
                let d = self.av.currentItem?.duration.seconds ?? 0
                if d.isFinite, d > 0 { self.duration = d }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleEnded() }
        }
    }

    // 队列与播放器随 App 生命周期存在，不需要主动释放观察者

    // MARK: - 队列

    func playAlbum(_ album: Album) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let (list, _, _) = await api.tracks(album.id, page: 1)
        guard !list.isEmpty else {
            onToast?("这个专辑没有可播放的曲目")
            return
        }
        setQueue(list, startAt: 0)
        if shuffle, let r = list.indices.randomElement() { play(at: r) }
        else { play(at: 0) }
    }

    func playQueue(_ tracks: [Track], startAt: Int = 0) {
        guard !tracks.isEmpty else { return }
        setQueue(tracks, startAt: startAt)
        play(at: startAt)
    }

    private func setQueue(_ list: [Track], startAt: Int) {
        queue = list
        index = max(0, min(startAt, list.count - 1))
    }

    func play(at i: Int) {
        guard queue.indices.contains(i) else { return }
        index = i
        let track = queue[i]
        current = track
        errorText = nil
        duration = Double(track.duration)
        time = 0
        library.addHistory(track)
        loadTask?.cancel()
        loadTask = Task { @MainActor in
            isLoading = true
            defer { isLoading = false }
            var src = await resolveSource(track)
            if Task.isCancelled { return }
            if src == nil, track.paid {
                onToast?("会员音源解析失败，试试在设置里重新登录")
            }
            guard let first = src, let url = URL(string: first) else {
                errorText = "拿不到播放地址"
                return
            }
            if await reachable(url) {
                startPlayback(url)
                return
            }
            // 直链过期时重试一次
            if let again = await resolveSource(track, force: true), let u2 = URL(string: again) {
                startPlayback(u2)
            } else {
                startPlayback(url)
            }
        }
    }

    private func startPlayback(_ url: URL) {
        let item = AVPlayerItem(url: url)
        av.replaceCurrentItem(with: item)
        av.play()
        av.rate = rate
        isPlaying = true
        updateNowPlaying()
    }

    private func resolveSource(_ t: Track, force: Bool = false) async -> String? {
        if !force, let c = srcCache[t.id], Date().timeIntervalSince(c.1) < 8 * 60, !c.0.isEmpty {
            return c.0
        }
        let map = await api.playSources([t.id])
        if let s = map[t.id], !s.isEmpty {
            srcCache[t.id] = (s, Date())
            return s
        }
        onToast?("会员内容，正在解析音源（5–10 秒）…")
        if let s = await resolver.resolve(trackId: t.id) {
            srcCache[t.id] = (s, Date())
            onToast?("会员音源已就绪")
            return s
        }
        return nil
    }

    private func reachable(_ url: URL) async -> Bool {
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.setValue("bytes=0-1", forHTTPHeaderField: "Range")
        req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
        guard let (_, resp) = try? await URLSession.shared.data(for: req), let http = resp as? HTTPURLResponse else { return false }
        return http.statusCode == 200 || http.statusCode == 206
    }

    // MARK: - 控制

    func toggle() {
        if isPlaying { pause() } else { resume() }
    }

    func pause() {
        av.pause()
        isPlaying = false
        updateNowPlaying()
    }

    func resume() {
        guard current != nil else { return }
        if av.currentItem == nil, queue.indices.contains(index) {
            play(at: index)
            return
        }
        av.play()
        av.rate = rate
        isPlaying = true
        updateNowPlaying()
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        if repeatMode == .one, auto {
            seek(0); resume(); return
        }
        var i = index + 1
        if shuffle { i = Int.random(in: 0..<queue.count) }
        if i >= queue.count {
            if repeatMode == .all || !auto { i = 0 } else { pause(); return }
        }
        play(at: i)
    }

    func prev() {
        guard !queue.isEmpty else { return }
        if time > 4 { seek(0); return }
        var i = index - 1
        if i < 0 { i = queue.count - 1 }
        play(at: i)
    }

    func seek(_ seconds: Double) {
        let t = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        av.seek(to: t)
        time = max(0, seconds)
    }

    func seekRatio(_ r: Double) {
        guard duration > 0 else { return }
        seek(duration * min(max(r, 0), 1))
    }

    func skip(_ delta: Double) {
        seek(min(max(time + delta, 0), max(duration - 0.5, 0)))
    }

    func setRate(_ r: Float) {
        rate = r
        if isPlaying { av.rate = r }
    }

    func cycleRepeat() {
        repeatMode = RepeatMode(rawValue: (repeatMode.rawValue + 1) % 3) ?? .off
    }

    func toggleShuffle() { shuffle.toggle() }

    private func handleEnded() {
        isPlaying = false
        next(auto: true)
    }

    // MARK: - 定时关闭

    func sleepTimer(minutes: Int) {
        sleepTask?.cancel()
        if minutes <= 0 {
            sleepUntil = nil
            return
        }
        let until = Date().addingTimeInterval(Double(minutes) * 60)
        sleepUntil = until
        sleepTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000)
            if Task.isCancelled { return }
            self.pause()
            self.sleepUntil = nil
            self.onToast?("定时结束，已暂停")
        }
    }

    // MARK: - 系统集成

    private func setupAudioSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
        try? s.setActive(true)
    }

    private func setupRemote() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.prev() }
            return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            guard let ev = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(ev.positionTime) }
            return .success
        }
    }

    func updateNowPlaying() {
        guard let t = current else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: t.title,
            MPMediaItemPropertyArtist: t.albumTitle.isEmpty ? t.anchor : t.albumTitle,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: time,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0
        ]
        if let url = t.coverURLValue {
            info["artworkURL"] = url.absoluteString
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}