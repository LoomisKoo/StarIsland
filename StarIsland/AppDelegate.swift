/// AppDelegate - 应用主控制器
/// 管理启动台窗口、菜单栏、全局快捷键和应用生命周期
import SwiftUI
import Carbon

private weak var globalAppDelegate: AppDelegate?

/// 热键回调处理器
private func hotKeyHandler(nextHandler: EventHandlerCallRef?, event: EventRef?, userData: UnsafeMutableRawPointer?) -> OSStatus {
    DispatchQueue.main.async {
        globalAppDelegate?.toggleLaunchpad()
    }
    return noErr
}

/// 允许无边框窗口成为焦点窗口
class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    /// 保持在应用窗口之上、Dock 之下的窗口层级
    private let launchpadWindowLevel = NSWindow.Level(
        rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1
    )
    var launchpadWindow: NSWindow? // 启动台窗口
    var statusItem: NSStatusItem? // 菜单栏图标
    var toggleLaunchpadMenuItem: NSMenuItem? // 切换启动台菜单项

    /// 应用被激活时切换启动台
    func applicationDidBecomeActive(_ notification: Notification) {
        toggleLaunchpad()
    }

    /// 点击 Dock 图标时切换启动台
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        toggleLaunchpad()
        return true
    }

    /// 应用启动完成，初始化各项功能
    func applicationDidFinishLaunching(_ notification: Notification) {
        // 暂时禁用多实例检测来排查问题
        // checkForRunningInstances()
        NSApp.setActivationPolicy(.accessory)
        setupMenuBar()
        setupGlobalHotkey()
        setupApplicationActivationMonitor()
        setupDistributedNotificationObserver()
        
        // 启动后自动显示启动台
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            print("⏰ 定时器触发，准备显示启动台")
            self?.showLaunchpad()
        }
    }
    
    /// 监听来自其他实例的通知
    private func setupDistributedNotificationObserver() {
        print("🔔 设置分布式通知监听器")
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleShowLaunchpadNotification(_:)),
            name: NSNotification.Name("com.tincom.StarIsland.showLaunchpad"),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
        print("   ✅ 监听器已设置")
    }
    
    /// 处理显示启动台的通知
    @objc private func handleShowLaunchpadNotification(_ notification: Notification) {
        print("📢 收到显示启动台的通知！")
        print("   通知对象: \(notification.object ?? "nil")")
        print("   通知信息: \(notification.userInfo ?? [:])")
        DispatchQueue.main.async { [weak self] in
            self?.showLaunchpad()
        }
    }

    /// 监听其他应用激活事件
    private func setupApplicationActivationMonitor() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(otherApplicationActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    /// 其他应用激活时自动隐藏启动台
    @objc private func otherApplicationActivated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app != NSRunningApplication.current,
              let window = launchpadWindow,
              window.alphaValue > 0.5 else { return }
        hideLaunchpad()
    }

    /// 注册全局快捷键 ⌘L
    private func setupGlobalHotkey() {
        globalAppDelegate = self
        
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x4C4D4B48), id: 1)
        
        let status = RegisterEventHotKey(37, UInt32(cmdKey), hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        
        if status == noErr {
            var eventHandler: EventHandlerRef?
            var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &eventType, nil, &eventHandler)
        }
    }

    /// 设置菜单栏图标和菜单
    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "rocket.fill", accessibilityDescription: "starIsland") ?? {
                button.title = "🚀"
                return nil
            }()
        }

        let menu = NSMenu()
        toggleLaunchpadMenuItem = NSMenuItem(title: "打开启动台", action: #selector(toggleLaunchpad), keyEquivalent: "l")
        menu.addItem(toggleLaunchpadMenuItem!)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "关于星星岛", action: #selector(showAbout), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q"))

        menu.items.forEach { $0.target = self }
        statusItem?.menu = menu
    }

    /// 显示关于窗口
    @objc private func showAbout() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let aboutView = NSHostingController(rootView: AboutView(version: version))
        
        let window = NSWindow(contentViewController: aboutView)
        window.title = "关于星星岛"
        window.styleMask = [.titled, .closable]
        window.setContentSize(NSSize(width: 400, height: 200))
        window.center()
        window.isReleasedWhenClosed = false
        window.level = .screenSaver
        
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// 退出应用
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    /// 切换启动台显示/隐藏
    @objc func toggleLaunchpad() {
        if let window = launchpadWindow, window.alphaValue > 0.5 {
            hideLaunchpad()
        } else {
            showLaunchpad()
        }
    }
    
    /// 更新菜单项文字
    private func updateMenuItemTitle() {
        if let window = launchpadWindow, window.alphaValue > 0.5 {
            toggleLaunchpadMenuItem?.title = "关闭启动台"
        } else {
            toggleLaunchpadMenuItem?.title = "打开启动台"
        }
    }

    /// 显示启动台（带淡入缩放动画）
    private func showLaunchpad() {
        print("🎬 显示启动台...")
        print("   当前窗口状态: \(launchpadWindow == nil ? "nil" : "存在")")

        if launchpadWindow == nil {
            print("   创建新窗口...")
            let launchpadView = ContentView(onDismiss: { [weak self] in
                self?.hideLaunchpad()
            })
            
            let hostingController = NSHostingController(rootView: launchpadView)

            let window = KeyableWindow(contentViewController: hostingController)
            window.styleMask = [.borderless, .fullSizeContentView]
            window.level = launchpadWindowLevel
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false
            window.collectionBehavior = .stationary
            window.isMovableByWindowBackground = false

            if let screen = NSScreen.main {
                window.setFrame(screen.frame, display: true)
                print("✅ 窗口设置: frame=\(screen.frame)")
            }

            window.alphaValue = 0
            if let contentView = window.contentView {
                contentView.wantsLayer = true
                let screenFrame = window.frame
                contentView.layer?.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                contentView.layer?.position = CGPoint(x: screenFrame.midX, y: screenFrame.midY)
                contentView.layer?.transform = CATransform3DMakeScale(1.05, 1.05, 1.0)
            }

            launchpadWindow = window
        } else {
            print("   使用现有窗口")
        }

        if let window = launchpadWindow {
            window.level = launchpadWindowLevel
            print("   窗口当前状态: alpha=\(window.alphaValue), isVisible=\(window.isVisible)")
            let screenFrame = window.frame
            let centerX = screenFrame.midX
            let centerY = screenFrame.midY

            if let contentView = window.contentView {
                contentView.wantsLayer = true
                contentView.layer?.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                contentView.layer?.position = CGPoint(x: centerX, y: centerY)
            }

            window.alphaValue = 0
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)

            print("✅ 窗口已显示，开始缩放+淡入动画")
            print("   📌 窗口状态: isKeyWindow=\(window.isKeyWindow), canBecomeKey=\(window.canBecomeKey)")

            window.contentView?.layer?.removeAnimation(forKey: "scaleDown")

            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().alphaValue = 1.0

                if let contentView = window.contentView {
                    let scaleAnimation = CABasicAnimation(keyPath: "transform")
                    scaleAnimation.fromValue = CATransform3DMakeScale(1.05, 1.05, 1.0)
                    scaleAnimation.toValue = CATransform3DIdentity
                    scaleAnimation.duration = 0.2
                    scaleAnimation.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    scaleAnimation.fillMode = .forwards
                    scaleAnimation.isRemovedOnCompletion = false
                    contentView.layer?.add(scaleAnimation, forKey: "scaleUp")
                }
            }, completionHandler: {
                print("✅ 动画完成，窗口最终状态:")
                print("   alphaValue: \(window.alphaValue)")
                print("   isVisible: \(window.isVisible)")
                print("   isKeyWindow: \(window.isKeyWindow)")
                print("   frame: \(window.frame)")
                print("   level: \(window.level.rawValue)")
                self.updateMenuItemTitle()
            })
        }
    }

    /// 隐藏启动台（带淡出放大动画）
    private func hideLaunchpad() {
        guard let window = launchpadWindow, let contentView = window.contentView else { return }
        print("⬇️ 开始放大+淡出动画")

        contentView.wantsLayer = true

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window.animator().alphaValue = 0

            let scaleAnimation = CABasicAnimation(keyPath: "transform")
            scaleAnimation.fromValue = CATransform3DIdentity
            scaleAnimation.toValue = CATransform3DMakeScale(1.05, 1.05, 1.0)
            scaleAnimation.duration = 0.18
            scaleAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)
            scaleAnimation.fillMode = .forwards
            scaleAnimation.isRemovedOnCompletion = false
            contentView.layer?.add(scaleAnimation, forKey: "scaleDown")

        }, completionHandler: {
            print("✅ 启动台已隐藏（透明度=0）")
            self.updateMenuItemTitle()
        })
    }

    /// 检查是否有其他实例运行，防止重复启动
    private func checkForRunningInstances() {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.tincom.StarIsland"
        let runningApps = NSWorkspace.shared.runningApplications
        
        let sameApps = runningApps.filter { 
            $0.bundleIdentifier == bundleID && $0 != NSRunningApplication.current 
        }
        
        if !sameApps.isEmpty {
            print("⚠️ 检测到已有 \(sameApps.count) 个实例在运行")
            
            if let firstInstance = sameApps.first {
                firstInstance.activate()
                print("   已激活现有实例，准备发送显示通知")
                
                // 延迟发送通知，确保激活完成
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    // 发送分布式通知
                    DistributedNotificationCenter.default().postNotificationName(
                        NSNotification.Name("com.tincom.StarIsland.showLaunchpad"),
                        object: bundleID,
                        userInfo: nil,
                        deliverImmediately: true
                    )
                    print("   ✅ 已发送显示通知，当前实例将退出")
                    
                    // 再延迟一点退出，确保通知发送完成
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        NSApp.terminate(nil)
                    }
                }
            }
        } else {
            print("✅ 未检测到其他运行实例")
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        print("👋 应用即将退出")
    }
}
