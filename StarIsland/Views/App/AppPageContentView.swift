//
//  AppPageContentView.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/14.
//  Copyright © 2025 StarIsland. All rights reserved.
//
import SwiftUI

struct AppPageContentView: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    let items: [LaunchpadItem]

    var body: some View {
        ZStack(alignment: .topLeading) {
            let gridInfoList = vm.gridLocationManager.itemGridInfoList

            // 使用绝对定位来实现流畅的动画
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                // 安全检查：确保索引在 gridInfoList 范围内
                if index < gridInfoList.count {
                    let gridInfo = gridInfoList[index]
                    let x = gridInfo.rect.minX
                    let y = gridInfo.rect.minY
                    let offsetKey = CGSize(width: x, height: y)

                    iconView(for: item)
                        .id(item.id)
                        .offset(x: x, y: y)
                        .animation(.timingCurve(0.0, 0.0, 0.2, 1.0, duration: 0.3), value: offsetKey)
                }
            }
        }
        .frame(width: vm.windowSize.width, height: vm.windowSize.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func iconView(for item: LaunchpadItem) -> some View {
        Group {
            switch item {
            case let .app(app):
                AppView(app: app)
            case let .folder(folder):
                AppFolderThumbnailView(folder: folder)
            case .placeholder:
                // 占位符：完全透明
                Color.clear
            }
        }
        .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ICON_SIZE + GridLocationManager.ITEM_NAME_HEIGHT)
    }
}
