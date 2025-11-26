//
//  AppIconView.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/3.
//
import SwiftUI

// MARK: - 应用图标视图

struct AppView: View, Equatable {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    let app: AppInfo

    @State private var isHovering = false
    @State private var cachedIcon: NSImage?

    // Equatable 实现：只在 app.id 变化时重新渲染
    static func == (lhs: AppView, rhs: AppView) -> Bool {
        lhs.app.id == rhs.app.id
    }

    var body: some View {
        VStack(spacing: 0) {
            if let image = cachedIcon {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ICON_SIZE)
                    .scaleEffect(isHovering ? 1.1 : 1)
                    .scaleEffect(vm.launchAnimationId == app.id ? 2 : 1)
                    .onHover { hovering in
                        if vm.draggingItemId == nil {
                            isHovering = hovering
                        }
                    }
                    .contentShape(Rectangle()) // 只有图标区域可交互
                    .opacity((vm.holdingItem?.id == app.id) ? 0.7 : 1)
                    .background(
                        ItemBackground(cornerRadius: 18)
                            .opacity(vm.mergeTarget?.id == app.id ? 0.7 : 0)
                            .scaleEffect(vm.mergeTarget?.id == app.id ? 1 : 0.7)
                    )
                    .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovering)
                    .animation(.spring(response: 0.2, dampingFraction: 0.7), value: vm.mergeTarget)

            } else {
                // 占位图标
                Image(systemName: "app.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ICON_SIZE)
                    .foregroundColor(.white.opacity(0.5))
            }

            // 应用名称（不可交互）
            Text(app.name)
                .font(.system(size: 13))
                .foregroundColor(.white)
                .lineLimit(1)
                .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ITEM_NAME_HEIGHT, alignment: .center)
                .allowsHitTesting(false) // 名称区域不响应点击
        }
        .onAppear {
            if cachedIcon == nil {
                cachedIcon = vm.getIcon(for: app)
            }
        }
    }
}
