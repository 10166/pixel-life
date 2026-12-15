
import SwiftUI
import PixelArt
import ReleaseKit

struct UpdatePane: View {
    let host: Host
    @ObservedObject var updates: UpdateCenter

    private static let signal = Raster.keepsake(.copper).illuminated().image()
    private var caption: String {
        switch updates.phase {
        case .checking: return "正在连接 GitHub Releases…"
        case .current: return "已是最新版本"
        case .found: return updates.release?.supported == true ? "更新前会保存所有进度。" : "需要 macOS \(updates.release?.minimumOS ?? "") 或更高版本"
        case .downloading(let progress): return "正在下载　\(Int(progress*100))%"
        case .preparing: return "正在核对安装包与应用签名…"
        case .installing: return "进度已保存，正在重新打开苇湾…"
        case .failed(let message): return message
        case .idle:
            if let last = updates.lastCheck { return "上次检查　"+last.formatted(date:.abbreviated,time:.shortened) }
            return "从 GitHub Releases 获取正式版。"
        }
    }
    private var failure: Bool {
        if case .failed = updates.phase { return true }
        return false
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:14) {
                PixelStamp(image:Self.signal,scale:1.1).frame(width:50,height:54)
                VStack(alignment:.leading,spacing:6) {
                    Text(updates.release.map { "有新版本　\($0.version)" } ?? "一寸文明　\(updates.version)")
                        .font(.system(size:16,weight:.semibold,design:.serif))
                    Text(caption).font(.system(size:12)).lineSpacing(3)
                        .foregroundStyle(failure ? Color.gold : Color.lagoon)
                        .fixedSize(horizontal:false,vertical:true)
                }
                Spacer(minLength:0)
                switch updates.phase {
                case .checking, .downloading:
                    Button("取消") { updates.cancel() }.buttonStyle(FlatButton(ink:.paper,border:.softPen))
                case .preparing, .installing:
                    ProgressView().controlSize(.small)
                default:
                    if let release = updates.release, release.supported && !host.options.lab {
                        Button(failure ? "重试更新" : "更新并重启") { updates.install(for:host) }
                            .buttonStyle(FlatButton(ink:.stage,paper:.gold))
                    } else {
                        Button("检查更新") { updates.check(for:host) }
                            .buttonStyle(FlatButton(ink:.stage,paper:.lagoon)).disabled(updates.installed == nil)
                    }
                }
            }
            if case .downloading(let fraction) = updates.phase {
                ProgressView(value:fraction).tint(.lagoon).accessibilityLabel("更新下载进度")
            }
            if let release = updates.release {
                Text(release.summary).font(.system(size:13)).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                Text("当前版本 \(updates.version)　·　通用安装包 \(ByteCountFormatter.string(fromByteCount:Int64(release.size),countStyle:.file))")
                    .font(.caption).foregroundStyle(Color.lagoon)
            }
            if updates.release != nil || failure {
                HStack(spacing:18) {
                    Link("查看发布说明 ↗",destination:updates.release?.notes ?? Release.releases)
                    if updates.release != nil && !updates.busy {
                        Button("重新检查") { updates.check(for:host) }.buttonStyle(.plain)
                    }
                }.font(.caption).foregroundStyle(Color.gold)
            }
        }.foregroundStyle(Color.paper).padding(16)
            .background(Color.stage,in:RoundedRectangle(cornerRadius:12)).padding(.bottom,10)
        PreferenceRow("自动检查更新","每天检查一次。有新版本时在菜单栏提示，确认后才会下载和重启。") {
            Toggle("自动检查更新",isOn:$updates.automatic)
                .disabled((host.options.lab && !host.options.has("public-ui")) || updates.installed == nil)
        }.padding(.bottom,16)
    }
}
