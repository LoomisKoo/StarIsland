//
//  AppGridContent.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/14.
//  Copyright © 2025 StarIsland. All rights reserved.
//
import SwiftUI

struct AppGridContent: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    var body: some View {
        let pages = vm.mainPages
        GeometryReader { _ in
            HStack(spacing: 0) {
                ForEach(pages.indices, id: \.self) { pageIndex in
                    // 安全检查：确保页面索引有效
                    if pageIndex < pages.count {
                        AppPageContentView(items: pages[pageIndex])
                    }
                }
            }
            .offset(x: -CGFloat(vm.curMainPagesIndex) * vm.windowSize.width + vm.scrollOffset)
            .animation(
                vm.isScrolling ? nil : .spring(response: 0.6, dampingFraction: 1.0),
                value: vm.curMainPagesIndex
            )
            .animation(
                vm.isScrolling ? nil : .spring(response: 0.35, dampingFraction: 0.8),
                value: vm.scrollOffset
            )
        }
    }
}
