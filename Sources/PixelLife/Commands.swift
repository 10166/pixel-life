import AppKit

@MainActor
extension Host {
    /// LSUIElement has no menu nib. Install standard responder-chain commands so
    /// search, selection and window shortcuts work while the inspector is key.
    func installCommands() {
        let top = NSMenu()
        func section(_ title: String) -> NSMenu {
            let item = top.addItem(withTitle:title,action:nil,keyEquivalent:"")
            let menu = NSMenu(title:title)
            item.submenu = menu
            return menu
        }

        let application = section("一寸文明")
        application.addItem(ActionItem("设置…",key:",") { [weak self] in self?.open(.settings) })
        application.addItem(ActionItem("检查更新…") { [weak self] in self?.openUpdates() })
        application.addItem(.separator())
        application.addItem(withTitle:"隐藏一寸文明",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        application.addItem(withTitle:"退出一寸文明",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")

        let world = section("苇湾")
        world.addItem(ActionItem("河湾近景",key:"o") { [weak self] in self?.open(.watch) })
        world.addItem(ActionItem("末日来电…",key:"r") { [weak self] in self?.listenToRadio() })
        world.addItem(ActionItem("自动取景",key:"g") { [weak self] in
            guard let self, self.world.listening == nil else { return }
            if self.guiding { self.endTour() }
            else { self.open(.watch); self.startTour() }
        })
        world.addItem(ActionItem("河湾工坊",key:"t") { [weak self] in self?.open(.workshop) })
        world.addItem(ActionItem("编年史",key:"j") { [weak self] in self?.open(.journal) })
        world.addItem(ActionItem("故事书",key:"b") { [weak self] in self?.open(.legends) })
        world.addItem(.separator())
        world.addItem(ActionItem("暂停或继续",key:"p") { [weak self] in
            guard let self else { return }
            if self.world.listening != nil { self.sendRadio(.pause) }
            else { self.prefs.pause.toggle() }
        })
        world.addItem(ActionItem("导出纪元明信片…",key:"s") { [weak self] in self?.exportPostcard() })

        let edit = section("编辑")
        edit.addItem(withTitle:"撤销",action:Selector(("undo:")),keyEquivalent:"z")
        edit.addItem(withTitle:"重做",action:Selector(("redo:")),keyEquivalent:"Z")
        edit.addItem(.separator())
        edit.addItem(withTitle:"剪切",action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        edit.addItem(withTitle:"复制",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.addItem(withTitle:"粘贴",action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        edit.addItem(withTitle:"全选",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")

        let window = section("窗口")
        window.addItem(withTitle:"最小化",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        window.addItem(withTitle:"关闭",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        NSApp.mainMenu = top
    }
}
