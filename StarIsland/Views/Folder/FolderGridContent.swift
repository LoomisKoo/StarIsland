//
//  FolderGridContent.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/14.
//  Copyright © 2025 StarIsland. All rights reserved.
//
import SwiftUI

/// 展示当前打开文件夹的内容网格
struct FolderGridContent: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    var body: some View {
        ZStack {
            if !vm.folderPages.pages.isEmpty {
                HStack(spacing: 0) {
                    ForEach(vm.folderPages.pages.indices, id: \.self) { pageIndex in
                        let pageItems = vm.folderPages.pages[pageIndex]
                        AppPageContentView(items: pageItems)
                    }
                }
                .offset(x: -CGFloat(vm.folderPages.curPage) * vm.windowSize.width + vm.folderScrollOffset)
                .animation(
                    vm.isScrolling ? nil : .spring(response: 0.6, dampingFraction: 1.0),
                    value: vm.folderPages.curPage
                )
                .animation(
                    vm.isScrolling ? nil : .spring(response: 0.35, dampingFraction: 0.8),
                    value: vm.folderScrollOffset
                )
            }
        }
        .background {
            ItemBackground(cornerRadius: 60)
                .frame(width: vm.gridLocationManager.folderRect.size.width, height: vm.gridLocationManager.folderRect.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .scaleEffect(vm.hasOpenedFolder ? 1 : 0.9)
        // 前景：半透明遮罩，但中间镂空出 ItemBackground 的形状
        .overlay(alignment: .center) {
            Rectangle()
                .fill(.regularMaterial)
                .inverseMask {
                    RoundedRectangle(cornerRadius: 60)
                        .frame(width: vm.gridLocationManager.folderRect.size.width, height: vm.gridLocationManager.folderRect.size.height)
                        .scaleEffect(vm.hasOpenedFolder ? 1 : 0.9)
                }
                .allowsHitTesting(false) // 遮罩不拦截hover事件
        }
        .opacity(vm.hasOpenedFolder ? 1 : 0)
        .animation(
            .easeOut(duration: 0.15),
            value: vm.hasOpenedFolder
        )
    }
}

extension View {
    func inverseMask<Mask: View>(
        alignment: Alignment = .center,
        @ViewBuilder _ mask: () -> Mask
    ) -> some View {
        self.mask {
            Rectangle()
                .overlay(alignment: alignment) {
                    mask()
                        .blendMode(.destinationOut)
                }
        }
    }
}
