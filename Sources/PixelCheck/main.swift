import Foundation
import WorldCore
import PixelArt

let arguments = Array(CommandLine.arguments.dropFirst())
let usage = """
PixelCheck · 一寸文明
  --test             运行模拟、美术、存档及交互测试，省略所有参数时默认运行
  --sweep [N]        从种子 0 起检查 N 个世界的升空和重生，默认 100
  --bench [N]        每时代绘制 N 帧，默认 300，可加 --city 或 --raw
  --compare [N]      六个时代分别比较直接绘制与场景复用，交替运行四轮
  --gallery [目录]    导出三档地面、六代列车和故事画面，默认 build/Gallery
  --film [文件]       输出原生绘制的《一枚铜铃》MP4 并逐帧回读
  --last-light [文件]  导出「余灯」搜救短片并逐帧校验
  --stories [目录]    在固定种子中拍摄河湾三幕，验证中止、画面和声音
  --icon             导出原始图标至 .build/AppIcon.iconset
  --help             查看帮助
"""
func badInput(_ detail: String) -> Never {
    FileHandle.standardError.write(Data((detail+"\n"+usage+"\n").utf8))
    exit(64)
}

var actions = Set<String>()
var values: [String:String] = [:]
var cursor = 0
let flags = ["--help","--test","--icon","--city","--raw"]
let operands = ["--bench","--compare","--sweep","--gallery","--film","--stories","--last-light"]
while cursor < arguments.count {
    let key = arguments[cursor]
    guard flags.contains(key) || operands.contains(key) else { badInput("未知参数 \(key)") }
    actions.insert(key)
    cursor += 1
    if operands.contains(key) && cursor < arguments.count && !arguments[cursor].hasPrefix("--") {
        values[key] = arguments[cursor]
        cursor += 1
    }
}

if actions.contains("--help") { print(usage); exit(0) }
if !actions.isDisjoint(with:["--raw","--city"]) && !actions.contains("--bench") {
    badInput("--raw 和 --city 用于 --bench")
}
if actions.contains("--test") || arguments.isEmpty {
    do { try verify() }
    catch {
        FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8))
        exit(1)
    }
}
if actions.contains("--sweep") {
    guard let count = Int(values["--sweep"] ?? "100"), count > 0 else { badInput("--sweep 需要正整数") }
    await sweep(count)
}
if actions.contains("--compare") {
    guard let count = Int(values["--compare"] ?? "4320"), count > 0 else { badInput("--compare 需要正整数") }
    do { try compareScenery(count) }
    catch {
        FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8))
        exit(1)
    }
}
if actions.contains("--bench") {
    guard let count = Int(values["--bench"] ?? "300"), count > 0 else { badInput("--bench 需要正整数") }
    let scenes: [Era] = actions.contains("--city") ? [.electric] : Era.allCases
    for era in scenes { benchmark(count,era:era,publish:!actions.contains("--raw")) }
    for band in [20,28,36] { benchmarkContrast(count,band:band) }
}
if actions.contains("--icon") { makeIcon() }
if actions.contains("--gallery") {
    let directory = values["--gallery"] ?? "build/Gallery"
    guard !directory.isEmpty else { badInput("画册目录不能为空") }
    gallery(directory)
}
if actions.contains("--film") {
    let path = values["--film"] ?? "build/一寸文明-一枚铜铃.mp4"
    guard path.lowercased().hasSuffix(".mp4") else { badInput("--film 需要 .mp4 文件路径") }
    do { try await writeFilm(path) }
    catch {
        FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8))
        exit(1)
    }
}
if actions.contains("--last-light") {
    let path = values["--last-light"] ?? "build/一寸文明-余灯.mp4"
    guard path.lowercased().hasSuffix(".mp4") else { badInput("--last-light 需要 .mp4 文件路径") }
    do { try await writeLastLight(path) }
    catch {
        FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8))
        exit(1)
    }
}
if actions.contains("--stories") {
    let path = values["--stories"] ?? "build/河湾三幕"
    guard !path.isEmpty else { badInput("影片目录不能为空") }
    do { try await writeStories(path) }
    catch {
        FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8))
        exit(1)
    }
}
