import SwiftUI
import UIKit

struct LoginView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var qrImage: UIImage?
    @State private var qrId = ""
    @State private var status = "正在生成二维码…"
    @State private var manual = false
    @State private var text = ""
    @State private var pollTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Group {
                        if manual {
                            manualPane
                        } else {
                            qrPane
                        }
                    }
                    .padding(.top, 10)

                    Button(manual ? "改用扫码登录" : "用 Cookie 手动登录") {
                        manual.toggle()
                    }
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.dim)

                    Text("登录态只保存在本机（UserDefaults），不会上传到任何服务器。")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                }
                .padding(.bottom, 30)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("登录喜马拉雅")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                if qrImage == nil { await refreshQR() }
            }
            .onDisappear { pollTask?.cancel() }
        }
    }

    private var qrPane: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.white)
                    .frame(width: 232, height: 232)
                if let qrImage {
                    Image(uiImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 208, height: 208)
                } else {
                    ProgressView().tint(.black)
                }
            }
            Text(status)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.dim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button {
                Task { await refreshQR() }
            } label: {
                Label("刷新二维码", systemImage: "arrow.clockwise")
                    .font(.system(size: 12.5, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent2)
            Text("打开手机喜马拉雅 App → 我的 → 扫一扫")
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim2)
        }
    }

    private var manualPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("从浏览器复制 Cookie（形如 `1&_token=…; ximalaya_uid=…`）粘贴到下面：")
                .font(.system(size: 12))
                .foregroundStyle(Theme.dim)
            TextEditor(text: $text)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 150)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button {
                CookieJar.shared.merge(raw: text)
                if CookieJar.shared.loggedIn {
                    model.flash("Cookie 已保存")
                    dismiss()
                } else {
                    model.flash("没解析出有效登录态")
                }
            } label: {
                Text("保存 Cookie")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
    }

    @MainActor
    private func refreshQR() async {
        pollTask?.cancel()
        qrImage = nil
        status = "正在生成二维码…"
        guard let r = await model.api.qrGen() else {
            status = "二维码生成失败，检查网络后重试"
            return
        }
        qrId = r.qrId
        qrImage = UIImage(data: r.image)
        status = "请用手机 App 扫码"
        pollTask = Task { await poll() }
    }

    @MainActor
    private func poll() async {
        var ticks = 0
        while !Task.isCancelled && ticks < 120 {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            ticks += 1
            guard !qrId.isEmpty else { return }
            let state = await model.api.qrCheck(qrId)
            switch state {
            case "waiting":
                status = "请用手机 App 扫码"
            case "scanned":
                status = "已扫码，请在手机上点「确认登录」"
            case "done":
                status = "登录成功"
                model.flash("登录成功")
                try? await Task.sleep(nanoseconds: 700_000_000)
                dismiss()
                return
            default:
                status = "二维码已过期，点刷新重试"
                return
            }
        }
        status = "二维码已过期，点刷新重试"
    }
}