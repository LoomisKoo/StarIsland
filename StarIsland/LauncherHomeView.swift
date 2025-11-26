//
//  ContentView.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/10/27.
//

import SwiftUI

struct LauncherHomeView: View {
    @State private var showLaunchpad = false
    
    var body: some View {
        ZStack {
            VStack(spacing: 30) {
                Image(systemName: "rocket.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .foregroundStyle(.blue)
                
                Text("星星岛应用中心")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("优雅、高效的应用管理工具")
                    .font(.headline)
                    .foregroundColor(.secondary)
                
                VStack(spacing: 15) {
                    Button(action: {
                        openLaunchpadWindow()
                    }) {
                        HStack {
                            Image(systemName: "apps.iphone")
                            Text("打开应用中心")
                                .fontWeight(.semibold)
                        }
                        .frame(width: 200)
                        .padding()
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.2, green: 0.5, blue: 0.9),
                                    Color(red: 0.3, green: 0.6, blue: 1.0)
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .foregroundColor(.white)
                        .cornerRadius(12)
                        .shadow(color: Color(red: 0.2, green: 0.5, blue: 0.9).opacity(0.4), radius: 12, x: 0, y: 6)
                    }
                    .buttonStyle(.plain)
                    
                    Text("快捷键提示：")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "escape")
                            Text("ESC - 关闭应用中心")
                        }
                        HStack {
                            Image(systemName: "magnifyingglass")
                            Text("搜索栏 - 快速查找应用")
                        }
                        HStack {
                            Image(systemName: "arrow.left.arrow.right")
                            Text("左右箭头/手势 - 切换页面")
                        }
                        HStack {
                            Image(systemName: "folder.badge.plus")
                            Text("拖动应用 - 创建智能文件夹")
                        }
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                .padding(.top, 20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }
    
    private func openLaunchpadWindow() {
        let launchpadView = ContentView()
        let hostingController = NSHostingController(rootView: launchpadView)
        
        // 创建窗口 - 使用独特的视觉样式
        let window = NSWindow(contentViewController: hostingController)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.backgroundColor = .clear  // 透明背景，让渐变效果显示
        window.level = .screenSaver
        window.isOpaque = false
        window.title = "StarIsland App Center"
        
        // 设置窗口大小为屏幕的 85%
        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let windowWidth = screenFrame.width * 0.85
            let windowHeight = screenFrame.height * 0.85
            let windowX = screenFrame.origin.x + (screenFrame.width - windowWidth) / 2
            let windowY = screenFrame.origin.y + (screenFrame.height - windowHeight) / 2
            
            window.setFrame(
                NSRect(x: windowX, y: windowY, width: windowWidth, height: windowHeight),
                display: true
            )
        }
        
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

#Preview {
    LauncherHomeView()
}
