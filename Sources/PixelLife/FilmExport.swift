import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WorldCore
import PixelArt

/// One cancellable writer per process. A task owns copies of the selected
/// edition, the world and its artwork. There are no calls into the live
/// renderer, music player, window server or save store on the encoder thread.
@MainActor
final class FilmExport: ObservableObject {
    @Published private(set) var percent: Int?
    @Published private(set) var saved: URL?
    @Published private(set) var problem: String?
    private(set) var title = ""
    private(set) var task: Task<Void,Never>?
    private var job = UUID()
    var running: Bool { task != nil }

    func choose(_ edition: Screening) {
        guard !running, !edition.story.pages.isEmpty else { return }
        if let url = destination(for:"苇湾-" + edition.story.act.name) {
            start(edition,to:url)
        }
    }

    func choose(_ signal: LastLight, in district: World?) {
        guard !running, let ending = signal.ending else { return }
        if let url = destination(for:"余灯-" + signal.region.locality + "-" + ending.rawValue) {
            start(signal,to:url,district:district)
        }
    }

    private func destination(for name: String) -> URL? {
        let save = NSSavePanel()
        save.allowedContentTypes = [.mpeg4Movie]
        save.nameFieldStringValue = name + ".mp4"
        save.title = "保存河湾短片"
        save.message = "按这次经历重新绘制，配上游戏乐声。不会录制桌面、麦克风或正在播放的音乐。"
        save.prompt = "保存短片"
        return save.runModal() == .OK ? save.url : nil
    }

    func start(_ edition: Screening,to destination: URL) {
        guard !running,!edition.story.pages.isEmpty else { return }
        let story = edition.story
        let archive = edition.archive
        start(story.act.name,to:destination) { update in
            try await FilmEncoder.write(to:destination,make:{ RiverFilm(story,archive:archive) },progress:update)
        }
    }

    func start(_ signal: LastLight,to destination: URL,district: World? = nil) {
        guard !running, let film = LastLightFilm(signal,district:district) else { return }
        start("余灯",to:destination) { update in
            try await FilmEncoder.write(to:destination,make:{ film },progress:update)
        }
    }

    private typealias Render = @Sendable (@Sendable (Double) -> Void) async throws -> FilmReport

    private func start(_ name: String, to destination: URL, render: @escaping Render) {
        let token = UUID()
        job = token
        title = name
        saved = nil
        problem = nil
        percent = 0
        let owner = self
        task = Task.detached(priority:.utility) {
            do {
                _ = try await render { fraction in
                    let guess = Int(fraction*100)
                    Task { @MainActor in
                        guard owner.job == token,let old = owner.percent,old >= 0,guess>old else { return }
                        owner.percent = guess
                    }
                }
                await owner.finish(token,saved:destination)
            } catch is CancellationError {
                await owner.finish(token)
            } catch {
                await owner.finish(token,error:error.localizedDescription)
            }
        }
    }

    func cancel() {
        guard let task else { return }
        percent = -1
        task.cancel()
    }

    private func finish(_ token: UUID,saved destination: URL? = nil,error: String? = nil) {
        guard token == job else { return }
        task = nil
        percent = nil
        saved = destination
        problem = error
    }

    func clear() {
        guard !running else { return }
        saved = nil
        problem = nil
    }
}

struct FilmExportButton: View {
    @ObservedObject var export: FilmExport
    var edition: Screening?
    var rescue: LastLight?
    var district: World?
    var onPaper = false
    private var textInk: Color { rescue == nil || onPaper ? .script : Color(hex:0xffefce) }
    var body: some View {
        if let progress = export.percent {
            HStack(spacing:4) {
                Text(progress < 0 ? "正在取消" : "\(progress)%")
                    .font(.system(size:12,weight:.medium,design:.monospaced))
                Button { export.cancel() } label: {
                    Image(systemName:"xmark.circle.fill").frame(width:21,height:21)
                }.buttonStyle(.plain).disabled(progress<0)
                    .accessibilityLabel("取消保存短片")
            }.foregroundStyle(textInk).help("正在保存《" + export.title + "》")
        } else if let error = export.problem {
            Button { export.clear() } label: {
                Label("未保存",systemImage:"exclamationmark.triangle")
            }.buttonStyle(FlatButton(ink:.tangerine,paper:.parchment,x:8))
                .help(error + "　点按关闭此提示，再次选择保存位置。")
        } else if let file = export.saved {
            HStack(spacing:3) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([file])
                    export.clear()
                } label: {
                    Label("已保存",systemImage:"folder.badge.plus")
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:6))
                    .help("在访达中显示《" + export.title + "》")
                Button { export.clear() } label: {
                    Image(systemName:"xmark").font(.system(size:10)).frame(width:18,height:22)
                }.buttonStyle(.plain).foregroundStyle(textInk)
                    .accessibilityLabel("关闭提示")
            }
        } else if let signal = rescue, signal.ending != nil {
            Button { export.choose(signal,in:district) } label: {
                Label("存为短片",systemImage:"film")
            }.buttonStyle(FlatButton(ink:textInk,paper:onPaper ? .parchment : Color(hex:0x223a37),x:9))
                .help("把这次搜救的路线、留言和结局存为 38 秒的本地 MP4，含游戏配乐")
        } else if let edition, edition.page != nil {
            Button { export.choose(edition) } label: {
                Label("存为短片",systemImage:"film")
            }.buttonStyle(FlatButton(ink:.script,border:.rule,x:9))
                .help("将《" + edition.story.act.name + "》的全部片段和游戏配乐存为本地 MP4")
        }
    }
}
