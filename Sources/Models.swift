import Foundation

typealias JD = [String: Any]

func jd(_ v: Any?) -> JD? { v as? JD }
func jarr(_ v: Any?) -> [Any] { (v as? [Any]) ?? [] }
func jdarr(_ v: Any?) -> [JD] { jarr(v).compactMap { $0 as? JD } }

func jstr(_ v: Any?) -> String {
    if let s = v as? String { return s }
    if let n = v as? NSNumber { return n.stringValue }
    return ""
}

func jint(_ v: Any?) -> Int {
    if let i = v as? Int { return i }
    if let n = v as? NSNumber { return n.intValue }
    if let s = v as? String { return Int(s) ?? 0 }
    return 0
}

func jdbl(_ v: Any?) -> Double {
    if let d = v as? Double { return d }
    if let n = v as? NSNumber { return n.doubleValue }
    if let s = v as? String { return Double(s) ?? 0 }
    return 0
}

func jbool(_ v: Any?) -> Bool {
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    if let s = v as? String { return s == "1" || s.lowercased() == "true" }
    return false
}

/// 封面路径统一成 https：相对路径补 imagev2 前缀
func coverURL(_ raw: String) -> String {
    var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty { return "" }
    if s.hasPrefix("//") { return "https:" + s }
    if s.hasPrefix("http://") { s = "https://" + s.dropFirst(7) }
    if s.hasPrefix("https://") { return s }
    return "https://imagev2.xmcdn.com/" + s.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
}

func fmtCount(_ n: Int) -> String {
    if n >= 100_000_000 { return String(format: "%.1f亿", Double(n) / 100_000_000) }
    if n >= 10_000 { return String(format: "%.1f万", Double(n) / 10_000) }
    return "\(n)"
}

func fmtDuration(_ sec: Int) -> String {
    let s = max(0, sec)
    let h = s / 3600, m = (s % 3600) / 60, ss = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, ss) : String(format: "%d:%02d", m, ss)
}

struct Album: Identifiable, Codable, Hashable {
    var id: Int
    var title: String
    var cover: String = ""
    var anchor: String = ""
    var plays: Int = 0
    var tracks: Int = 0
    var paid: Bool = false
    var finished: Bool = false
    var category: String = ""
    var intro: String = ""

    var coverURLValue: URL? { URL(string: coverURL(cover)) }
}

struct Track: Identifiable, Codable, Hashable {
    var id: Int
    var title: String
    var duration: Int = 0
    var albumId: Int = 0
    var albumTitle: String = ""
    var cover: String = ""
    var anchor: String = ""
    var plays: Int = 0
    var paid: Bool = false

    var coverURLValue: URL? { URL(string: coverURL(cover)) }
}

enum APIError: LocalizedError {
    case badURL
    case http(Int)
    case decode

    var errorDescription: String? {
        switch self {
        case .badURL: return "地址不合法"
        case .http(let c): return "服务返回 \(c)"
        case .decode: return "解析失败"
        }
    }
}