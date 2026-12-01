import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var showLogin = false
    @State private var vip = false
    @State private var checking = false
    @State private var cookies = CookieJar.shared.count

    var body: some View {
        NavigationStack {
            List {
                Section("账户") {
                    HStack {
                        Image(systemName: CookieJar.shared.loggedIn ? "person.crop.circle.badge.checkmark" : "person.crop.circle")
                            .font(.system(size: 22))
                            .foregroundStyle(CookieJar.shared.loggedIn ? Theme.accent : Theme.dim2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(CookieJar.shared.loggedIn ? "已登录" : "未登录")
                                .font(.system(size: 14, weight: .semibold))
                            Text(CookieJar.shared.loggedIn
                                 ? (vip ? "权益检测：会员内容可解析" : "权益检测：未开通会员（免费内容可听）")
                                 : "免费内容可直接播放，会员内容需登录")
                                .font(.system(size: 11.5))
                                .foregroundStyle(Theme.dim)
                        }
                    }
                    Button {
                        showLogin = true
                    } label: {
                        Label(CookieJar.shared.loggedIn ? "切换账号 / 重新登录" : "扫码登录", systemImage: "qrcode")
                    }
                    if CookieJar.shared.loggedIn {
                        Button {
                            checking = true
                            Task {
                                vip = await model.api.vipStatus()
                                checking = false
                                model.flash(vip ? "有会员权益" : "未检测到会员权益")
                            }
                        } label: {
                            HStack {
                                Label("会员权益检测", systemImage: "crown")
                                Spacer()
                                if checking { ProgressView() }
                            }
                        }
                        Button(role: .destructive) {
                            CookieJar.shared.clear()
                            cookies = 0
                            vip = false
                            model.flash("已退出登录")
                        } label: {
                            Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }

                Section("播放") {
                    HStack {
                        Text("默认倍速")
                        Spacer()
                        Menu {
                            ForEach([0.75, 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { r in
                                Button(String(format: "%gx", r)) { model.player.setRate(Float(r)) }
                            }
                        } label: {
                            Text(String(format: "%g", Double(model.player.rate)) + "x").foregroundStyle(Theme.accent)
                        }
                    }
                    Toggle("随机播放", isOn: Binding(
                        get: { model.player.shuffle },
                        set: { _ in model.player.toggleShuffle() }
                    ))
                }

                Section("数据") {
                    Button {
                        model.library.clearHistory()
                        model.flash("已清空播放记录")
                    } label: {
                        Label("清空播放记录", systemImage: "clock.arrow.circlepath")
                    }
                }

                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                            .foregroundStyle(Theme.dim)
                    }
                    HStack {
                        Text("Cookie 条数")
                        Spacer()
                        Text("\(cookies)").foregroundStyle(Theme.dim)
                    }
                    Text("第三方喜马拉雅客户端。内容与接口来自喜马拉雅公开 Web 接口，登录态只保存在本机；会员内容的播放地址通过本机网页解析获取。仅供个人学习与自用。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.dim2)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("设置")
            .sheet(isPresented: $showLogin) {
                LoginView()
                    .environmentObject(model)
            }
            .onChange(of: showLogin) { open in
                if !open { cookies = CookieJar.shared.count }
            }
        }
    }
}