//
//  AppFolderThumbnailView.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/3.
//  Copyright © 2025 StarIsland. All rights reserved.
//
import SwiftUI

// MARK: - 应用文件夹view

struct AppFolderThumbnailView: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    /// 展示 3×3 网格：最多9个
    private var gridApps: [AppInfo] {
        guard !folder.apps.isEmpty else { return [] }
        return Array(folder.apps[0].prefix(9))
    }

    private let folderSize = GridLocationManager.ICON_SIZE * 0.85
    private let itemSize = GridLocationManager.ICON_SIZE
    private let itemPadding: CGFloat = GridLocationManager.ICON_SIZE / 20 // 3×3网格的间距

    let folder: AppFolder

    var body: some View {
        VStack(spacing: 0) {
            FolderGridThumbnailView(
                apps: gridApps,
                folder: folder,
                itemPadding: itemPadding,
                folderSize: folderSize,
                itemSize: itemSize,
                shouldScale: shouldScale(),
                isLaunching: vm.launchAnimationId == folder.id
            )

            // 文件夹名称（不可交互）
            Text(folder.name)
                .font(.system(size: 13))
                .foregroundColor(.white)
                .lineLimit(1)
                .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ITEM_NAME_HEIGHT, alignment: .center)
                .allowsHitTesting(false)
        }
    }

    private func shouldScale() -> Bool {
        vm.draggingItemId == folder.id || vm.mergeTarget?.id == folder.id
    }
}

// MARK: - Grid Thumbnail

private struct FolderGridThumbnailView: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    let apps: [AppInfo]
    let folder: AppFolder
    let itemPadding: CGFloat
    let folderSize: CGFloat
    let itemSize: CGFloat
    let shouldScale: Bool
    let isLaunching: Bool
    @State private var isHovering = false

    var body: some View {
        gridContent
            .frame(width: folderSize, height: folderSize)
            .background(ItemBackground(cornerRadius: 18))
            .scaleEffect(hoverScaleFactor)
            .scaleEffect(shouldScale ? 1.1 : 1)
            .scaleEffect(isLaunching ? 2 : 1)
            .contentShape(Rectangle())
            .opacity(opacityValue)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: vm.mergeTarget)
            .frame(width: itemSize, height: itemSize)
            .onHover { hovering in
                guard hoverEnabled else {
                    if isHovering {
                        isHovering = false
                    }
                    return
                }
                withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                    isHovering = hovering
                }
            }
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovering)
    }

    private var opacityValue: Double {
        (vm.holdingItem?.id == folder.id || vm.draggingItemId == folder.id) ? 0.7 : 1
    }

    private var hoverEnabled: Bool {
        vm.draggingItemId == nil && vm.mergeTarget?.id != folder.id
    }

    private var hoverScaleFactor: CGFloat {
        hoverEnabled && isHovering ? 1.05 : 1
    }

    @ViewBuilder
    private var gridContent: some View {
        VStack(spacing: itemPadding) {
            ForEach(0 ..< 3, id: \.self) { rowIndex in
                gridRow(rowIndex: rowIndex)
            }
        }
    }

    @ViewBuilder
    private func gridRow(rowIndex: Int) -> some View {
        HStack(spacing: itemPadding) {
            ForEach(0 ..< 3, id: \.self) { colIndex in
                gridCell(rowIndex: rowIndex, colIndex: colIndex)
            }
        }
        .padding(.horizontal, itemPadding)
    }

    @ViewBuilder
    private func gridCell(rowIndex: Int, colIndex: Int) -> some View {
        let globalIndex = rowIndex * 3 + colIndex
        let app = globalIndex < apps.count ? apps[globalIndex] : nil

        GridItemView(appInfo: app)
            .transition(
                .asymmetric(
                    insertion: .scale(scale: 0.5).combined(with: .opacity),
                    removal: .scale(scale: 0.5).combined(with: .opacity)
                )
            )
    }
}

/// 3×3网格中的单个图标视图
private struct GridItemView: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    @State private var cachedIcon: NSImage?

    let iconSize = GridLocationManager.ICON_SIZE / 5.5 // 3×3网格中的图标大小

    let appInfo: AppInfo?

    var body: some View {
        if let appInfo {
            if let cachedIcon {
                Image(nsImage: cachedIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
            } else {
                Image(systemName: "app.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.white.opacity(0.5))
                    .frame(width: iconSize, height: iconSize)
                    .onAppear {
                        if cachedIcon == nil {
                            cachedIcon = vm.getIcon(for: appInfo)
                        }
                    }
            }
        } else {
            Color.clear
                .frame(width: iconSize, height: iconSize)
        }
    }
}
