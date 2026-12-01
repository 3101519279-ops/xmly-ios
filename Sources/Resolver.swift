import Foundation
import WebKit

/// 会员/付费集：用隐藏的 WKWebView 打开专辑声音页，钩住 HTMLMediaElement 拿到真实播放地址。
/// 与桌面版 resolver.mjs 同一思路，iOS 端不需要无头浏览器进程。
@MainActor
final class VIPResolver: NSObject {
    private var web: WKWebView?
    private var continuation: CheckedContinuation<String?, Never>?

    func resolve(trackId: Int, timeout: TimeInterval = 24) async -> String? {
        finish(nil)

        let cfg = WKWebViewConfiguration()
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.allowsInlineMediaPlayback = true
        let ucc = WKUserContentController()
        ucc.add(self, name: "xsrc")
        ucc.addUserScript(WKUserScript(source: Self.hookJS, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        cfg.userContentController = ucc

        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 720), configuration: cfg)
        web.navigationDelegate = self
        self.web = web
        await applyCookies()

        guard let url = URL(string: "https://www.ximalaya.com/sound/\(trackId)") else { return nil }
        let src: String? = await withCheckedContinuation { (cont: CheckedContinuation<String?, Never>) in
            self.continuation = cont
            web.load(URLRequest(url: url))
            Task { @MainActor in
                // 官方页面会等用户点播放；这里用无手势限制 + 程序化 click/play 触发
                for _ in 0..<8 {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    if self.continuation == nil { return }
                    _ = try? await web.evaluateJavaScript(
                        "document.querySelector('audio,video')?.play?.();" +
                        "document.querySelector('.play-btn,[class*=play-btn]')?.click?.();"
                    )
                }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                self.finish(nil)
            }
        }
        finish(nil)
        return src
    }

    private func applyCookies() async {
        let store = WKWebsiteDataStore.default().httpCookieStore
        for (k, v) in CookieJar.shared.map {
            let props: [HTTPCookiePropertyKey: Any] = [
                .name: k, .value: v, .domain: ".ximalaya.com", .path: "/"
            ]
            guard let cookie = HTTPCookie(properties: props) else { continue }
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                store.setCookie(cookie) { cont.resume() }
            }
        }
    }

    private func finish(_ value: String?) {
        guard let c = continuation else { return }
        continuation = nil
        c.resume(returning: value)
        web?.stopLoading()
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "xsrc")
        web?.navigationDelegate = nil
        web = nil
    }

    private func looksLikeAudio(_ s: String) -> Bool {
        guard s.hasPrefix("http") else { return false }
        let lower = s.lowercased()
        return lower.contains(".m4a") || lower.contains(".mp3") || lower.contains("audiopay") || lower.contains(".m4s")
    }

    static let hookJS = """
    (function(){
      function post(u){
        try{
          if(!u || typeof u !== 'string') return;
          if(u.indexOf('http') !== 0) return;
          if(window.__xsrcs && window.__xsrcs.indexOf(u) >= 0) return;
          (window.__xsrcs = window.__xsrcs || []).push(u);
          window.webkit.messageHandlers.xsrc.postMessage(u);
        }catch(e){}
      }
      try{
        var d = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'src');
        if(d && d.set){
          Object.defineProperty(HTMLMediaElement.prototype, 'src', {
            configurable: true,
            get: function(){ return d.get.call(this); },
            set: function(v){ post(v); return d.set.call(this, v); }
          });
        }
        var p = HTMLMediaElement.prototype.play;
        HTMLMediaElement.prototype.play = function(){
          post(this.currentSrc || this.src);
          return p.apply(this, arguments);
        };
        var A = window.Audio;
        if(A){
          var W = function(src){ var el = new A(src); try{ if(src) post(src); }catch(e){} return el; };
          W.prototype = A.prototype;
          window.Audio = W;
        }
      }catch(e){}
    })();
    """
}

extension VIPResolver: WKScriptMessageHandler {
    nonisolated func userContentController(_ userContentController: WKUserContentController,
                                           didReceive message: WKScriptMessage) {
        let body = message.body
        Task { @MainActor in
            if let s = body as? String, self.looksLikeAudio(s) {
                self.finish(s)
            }
        }
    }
}

extension VIPResolver: WKNavigationDelegate {
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            _ = try? await webView.evaluateJavaScript(
                "document.querySelector('audio,video')?.play?.();" +
                "document.querySelector('.play-btn,[class*=play-btn]')?.click?.();"
            )
        }
    }
}