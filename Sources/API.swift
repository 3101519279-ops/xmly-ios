import Foundation
import UIKit

final class API {
    static let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1"

    // MARK: - 基础请求

    @discardableResult
    func request(_ urlString: String,
                 referer: String = "https://www.ximalaya.com/",
                 useCookie: Bool = true,
                 timeout: TimeInterval = 18) async throws -> Any {
        guard let url = URL(string: urlString) else { throw APIError.badURL }
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue(Self.ua, forHTTPHeaderField: "User-Agent")
        req.setValue(referer, forHTTPHeaderField: "Referer")
        req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        if useCookie, !CookieJar.shared.header.isEmpty {
            req.setValue(CookieJar.shared.header, forHTTPHeaderField: "Cookie")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse {
            let headers = http.allHeaderFields.reduce(into: [String: String]()) { acc, kv in
                if let k = kv.key as? String, let v = kv.value as? String { acc[k] = v }
            }
            let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
            if !cookies.isEmpty { CookieJar.shared.merge(cookies) }
            if http.statusCode >= 400 { throw APIError.http(http.statusCode) }
        }
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            throw APIError.decode
        }
        return obj
    }

    func requestJSON(_ url: String, referer: String = "https://www.ximalaya.com/") async -> JD? {
        guard let obj = try? await request(url, referer: referer) else { return nil }
        return jd(obj)
    }

    // MARK: - 发现

    func hotWords() async -> [String] {
        guard let obj = await requestJSON("https://www.ximalaya.com/revision/search/hotWord?size=10"),
              let d = jd(obj["data"]) else { return [] }
        return jarr(d["hots"]).map { jstr($0) }.filter { !$0.isEmpty }
    }

    func categoryAlbums(_ categoryId: Int, page: Int = 1) async -> [Album] {
        let url = "https://www.ximalaya.com/revision/category/v2/albums?pageNum=\(page)&pageSize=50&categoryId=\(categoryId)"
        guard let obj = await requestJSON(url, referer: "https://www.ximalaya.com/category/\(categoryId)"),
              let d = jd(obj["data"]) else { return [] }
        return jdarr(d["albums"]).map { mapAlbum($0) }
    }

    // MARK: - 专辑

    func album(_ id: Int) async -> Album? {
        let url = "https://www.ximalaya.com/revision/album/v1/simple?albumId=\(id)"
        guard let obj = await requestJSON(url, referer: "https://www.ximalaya.com/album/\(id)"),
              let d = jd(obj["data"]),
              let m = jd(d["albumPageMainInfo"]) else { return nil }
        var a = Album(id: id, title: jstr(m["albumTitle"]))
        a.cover = coverURL(jstr(m["cover"]))
        a.anchor = jstr(m["anchorName"])
        a.plays = jint(m["playCount"])
        a.paid = jbool(m["isPaid"])
        a.finished = jbool(m["isFinished"])
        a.category = jstr(m["categoryTitle"])
        if a.title.isEmpty { a.title = "专辑 \(id)" }
        let short = jstr(m["shortIntro"])
        let selling = jstr(m["sellingPoint"])
        a.intro = short.isEmpty ? selling : short
        return a
    }

    func tracks(_ albumId: Int, page: Int = 1, size: Int = 30) async -> (list: [Track], maxPage: Int, total: Int) {
        let url = "https://mobile.ximalaya.com/mobile/v1/album/track?albumId=\(albumId)&pageId=\(page)&pageSize=\(size)&isAsc=true&device=android"
        guard let obj = await requestJSON(url, referer: "https://www.ximalaya.com/album/\(albumId)"),
              let d = jd(obj["data"]) else { return ([], 1, 0) }
        let list = jdarr(d["list"]).map { mapTrack($0, albumId: albumId) }
        return (list, max(1, jint(d["maxPageId"])), jint(d["totalCount"]))
    }

    // MARK: - 播放地址

    func playSources(_ ids: [Int]) async -> [Int: String] {
        guard !ids.isEmpty else { return [:] }
        let joined = ids.map(String.init).joined(separator: ",")
        let url = "https://www.ximalaya.com/revision/play/tracks?trackIds=\(joined)"
        guard let obj = await requestJSON(url, referer: "https://www.ximalaya.com/"),
              let d = jd(obj["data"]) else { return [:] }
        var out: [Int: String] = [:]
        for row in jdarr(d["tracksForAudioPlay"]) {
            let tid = jint(row["trackId"])
            let src = jstr(row["src"])
            if tid > 0, !src.isEmpty { out[tid] = src }
        }
        return out
    }

    // MARK: - 搜索（suggest + 专辑详情补齐）

    func search(_ keyword: String) async -> [Album] {
        let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty else { return [] }
        let encoded = kw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? kw
        let url = "https://search.ximalaya.com/suggest?kw=\(encoded)&scope=all&size=20"
        guard let obj = await requestJSON(url, referer: "https://www.ximalaya.com/search/\(encoded)") else { return [] }
        var items = jdarr(jd(obj)?["albumResultList"])
        if items.isEmpty, let d = jd(jd(obj)?["data"]) { items = jdarr(d["albumResultList"]) }
        let ids = items.map { jint($0["id"]) }.filter { $0 > 0 }
        let keywords = items.map { jstr($0["keyword"]) }

        if ids.isEmpty {
            let pool = await categoryAlbums(0)
            return pool.filter { $0.title.localizedCaseInsensitiveContains(kw) }
        }

        var results: [Album] = []
        await withTaskGroup(of: Album?.self) { group in
            for (i, id) in ids.prefix(8).enumerated() {
                group.addTask {
                    if var a = await self.album(id) {
                        if a.title.isEmpty { a.title = i < keywords.count ? keywords[i] : "专辑 \(id)" }
                        return a
                    }
                    let fallbackTitle = i < keywords.count ? keywords[i] : "专辑 \(id)"
                    return Album(id: id, title: fallbackTitle)
                }
            }
            for await a in group { if let a { results.append(a) } }
        }
        // 结果按原始顺序排一下
        var order: [Int: Int] = [:]
        for (i, id) in ids.enumerated() where order[id] == nil { order[id] = i }
        return results.sorted { (order[$0.id] ?? 99) < (order[$1.id] ?? 99) }
    }

    // MARK: - 登录

    func qrGen() async -> (qrId: String, image: Data)? {
        for attempt in 0..<3 {
            let url = "https://passport.ximalaya.com/web/qrCode/gen?target=www&level=L&useHeader=false"
            if let obj = await requestJSON(url, referer: "https://www.ximalaya.com/"),
               let d = jd(obj) {
                let qrId = jstr(d["qrId"])
                var img = jstr(d["img"])
                if img.hasPrefix("data:image") {
                    img = String(img.split(separator: ",").last ?? "")
                }
                if !qrId.isEmpty, let data = Data(base64Encoded: img, options: .ignoreUnknownCharacters) {
                    return (qrId, data)
                }
            }
            try? await Task.sleep(nanoseconds: UInt64(400_000_000 * (attempt + 1)))
        }
        return nil
    }

    /// 返回 waiting / scanned / done / expired
    func qrCheck(_ qrId: String) async -> String {
        let ts = Int(Date().timeIntervalSince1970 * 1000)
        let url = "https://passport.ximalaya.com/web/qrCode/check/\(qrId)/\(ts)"
        guard let obj = await requestJSON(url, referer: "https://www.ximalaya.com/") else { return "waiting" }
        let ret = jint(obj["ret"])
        if CookieJar.shared.loggedIn { return "done" }
        switch ret {
        case 32000: return "waiting"
        case 32001: return "scanned"
        case 0: return "done"
        default: return "expired"
        }
    }

    /// 用会员探针确认权益：会员集能拿到 src 视为有权益
    func vipStatus() async -> Bool {
        guard CookieJar.shared.loggedIn else { return false }
        let srcs = await playSources([669118446])
        return srcs[669118446] != nil
    }

    // MARK: - 映射

    func mapAlbum(_ m: JD) -> Album {
        var a = Album(id: jint(m["albumId"]), title: jstr(m["albumTitle"]))
        a.cover = coverURL(jstr(m["albumCoverPath"]))
        a.anchor = jstr(m["albumUserNickName"])
        a.plays = jint(m["albumPlayCount"])
        a.tracks = jint(m["albumTrackCount"])
        a.paid = jbool(m["isPaid"])
        a.finished = jbool(m["isFinished"])
        a.category = jstr(m["categoryTitle"])
        a.intro = jstr(m["intro"])
        return a
    }

    func mapTrack(_ m: JD, albumId: Int) -> Track {
        var t = Track(id: jint(m["trackId"]), title: jstr(m["title"]))
        if t.title.isEmpty { t.title = jstr(m["trackName"]) }
        t.duration = jint(m["duration"])
        t.albumId = jint(m["albumId"]) == 0 ? albumId : jint(m["albumId"])
        t.albumTitle = jstr(m["albumTitle"])
        t.cover = coverURL(jstr(m["coverLarge"]).isEmpty ? jstr(m["coverSmall"]) : jstr(m["coverLarge"]))
        t.anchor = jstr(m["nickname"])
        t.plays = jint(m["playtimes"])
        t.paid = jbool(m["isPaid"])
        return t
    }
}