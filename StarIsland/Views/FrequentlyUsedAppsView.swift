//
//  FrequentlyUsedAppsView.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/14.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import AppKit
import SwiftUI

struct FrequentlyUsedAppsView: View {
    @Environment(FrequentlyUsedAppsViewModel.self) var viewModel: FrequentlyUsedAppsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(LaunchpadViewModel.self) private var launchpadViewModel
    @State private var keyboardMonitor: Any?

    var onDismiss: (() -> Void)?

    var body: some View {
        contentView
            .background(backgroundView)
            .task {
                initializeGridManager()
                viewModel.updateApps(from: launchpadViewModel)
            }
            .onAppear {
                viewModel.refreshSort()
                setupEscapeMonitor()
                viewModel.setupScrollMonitor()
                viewModel.setupKeyboardMonitor()
            }
            .onChange(of: launchpadViewModel.isLoading) { _, newValue in
                handleLaunchpadLoadingChange(newValue)
            }
            .onDisappear {
                cleanupEscapeMonitor()
                viewModel.cleanupMonitors()
            }
    }
}

// MARK: - FrequentlyUsedAppsView Extension

extension FrequentlyUsedAppsView {
    // MARK: - 主视图组件

    /// 主内容视图
    @ViewBuilder
    private var contentView: some View {
        ZStack {
            mainContentView
        }
        .frame(width: viewModel.windowSize.width, height: viewModel.windowSize.height)
        .overlay(alignment: .bottom) {
            VStack {
                if !viewModel.isLoading {
                    searchBarView
                }

                pageIndicatorView
            }
        }
    }

    /// 主内容区域
    @ViewBuilder
    private var mainContentView: some View {
        if viewModel.isLoading || (viewModel.apps.isEmpty && launchpadViewModel.isLoading) {
            loadingView
        } else if viewModel.apps.isEmpty {
            emptyView
        } else if viewModel.isSearchMode && viewModel.searchPages.isEmpty {
            emptySearchView
        } else {
            appsGridView
        }
    }

    /// 应用网格视图（使用和AppGridContent一样的布局，支持分页）
    @ViewBuilder
    private var appsGridView: some View {
        let pages = viewModel.mainPages
        GeometryReader { _ in
            HStack(spacing: 0) {
                ForEach(pages.indices, id: \.self) { pageIndex in
                    // 安全检查：确保页面索引有效
                    if pageIndex < pages.count {
                        FrequentlyUsedAppsPageView(items: pages[pageIndex])
                    }
                }
            }
            .offset(x: -CGFloat(viewModel.mainPageIndex) * viewModel.windowSize.width + viewModel.scrollOffset)
            .animation(
                viewModel.isScrolling ? nil : .spring(response: 0.6, dampingFraction: 1.0),
                value: viewModel.mainPageIndex
            )
            .animation(
                viewModel.isScrolling ? nil : .spring(response: 0.35, dampingFraction: 0.8),
                value: viewModel.scrollOffset
            )
        }
    }

    /// 搜索栏
    @ViewBuilder
    private var searchBarView: some View {
        FrequentlyUsedAppsSearchBar()
            .frame(width: 280)
            .padding(.top, 30)
            .padding(.bottom, 20)
            .padding(.horizontal, 40)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// 页面指示器视图
    @ViewBuilder
    private var pageIndicatorView: some View {
        IndicatorView(pageCount: viewModel.totalPages, curPage: viewModel.mainPageIndex)
            .padding(.bottom, 30)
            .opacity(viewModel.totalPages > 1 ? 1.0 : 0)
    }

    /// 加载指示器
    @ViewBuilder
    private var loadingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
                .progressViewStyle(CircularProgressViewStyle(tint: .white))

            Text("正在加载应用...")
                .font(.title2)
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 空视图
    @ViewBuilder
    private var emptyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "clock.fill")
                .font(.system(size: 60))
                .foregroundColor(.white.opacity(0.6))

            Text("暂无常用应用")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            Text("使用应用后，它们会出现在这里")
                .font(.body)
                .foregroundColor(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 空搜索结果视图
    @ViewBuilder
    private var emptySearchView: some View {
        VStack(spacing: 20) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 60))
                .foregroundColor(.white.opacity(0.6))

            Text("未找到应用")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            Text("请尝试其他关键词")
                .font(.body)
                .foregroundColor(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 背景视图
    @ViewBuilder
    private var backgroundView: some View {
        Color.clear
            .contentShape(.rect)
            .onTapGesture {
                if let onDismiss {
                    onDismiss()
                } else {
                    launchpadViewModel.onDismiss?()
                }
            }
    }

    // MARK: - 辅助方法

    /// 初始化网格管理器
    private func initializeGridManager() {
        if let screen = NSScreen.main {
            viewModel.gridLocationManager.initParameter(windowSize: screen.frame.size)
        }
    }

    /// 处理LaunchpadViewModel加载状态变化
    private func handleLaunchpadLoadingChange(_ isLoading: Bool) {
        if !isLoading && viewModel.cachedApps.isEmpty {
            viewModel.updateApps(from: launchpadViewModel)
        }
    }

    private func setupEscapeMonitor() {
        cleanupEscapeMonitor()
        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                if let onDismiss {
                    onDismiss()
                } else {
                    launchpadViewModel.onDismiss?()
                }
                return nil
            }
            return event
        }
    }

    private func cleanupEscapeMonitor() {
        if let monitor = keyboardMonitor {
            NSEvent.removeMonitor(monitor)
            keyboardMonitor = nil
        }
    }
}

// MARK: - 常用应用页面视图

struct FrequentlyUsedAppsPageView: View {
    @Environment(FrequentlyUsedAppsViewModel.self) private var viewModel: FrequentlyUsedAppsViewModel

    let items: [AppInfo]

    var body: some View {
        ZStack(alignment: .topLeading) {
            let gridInfoList = viewModel.gridLocationManager.itemGridInfoList

            // 使用绝对定位来实现流畅的动画
            ForEach(Array(items.enumerated()), id: \.element.id) { index, app in
                if index < gridInfoList.count {
                    let gridInfo = gridInfoList[index]
                    let x = gridInfo.rect.minX
                    let y = gridInfo.rect.minY
                    let offsetKey = CGSize(width: x, height: y)

                    FrequentlyUsedAppItemView(app: app)
                        .id(app.id)
                        .offset(x: x, y: y)
                        .animation(.timingCurve(0.0, 0.0, 0.2, 1.0, duration: 0.3), value: offsetKey)
                }
            }
        }
        .frame(width: viewModel.windowSize.width, height: viewModel.windowSize.height, alignment: .topLeading)
    }
}

// MARK: - 常用应用搜索栏

struct FrequentlyUsedAppsSearchBar: View {
    @Environment(FrequentlyUsedAppsViewModel.self) private var viewModel: FrequentlyUsedAppsViewModel
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        @Bindable var bindingViewModel = viewModel

        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.7))

            TextField("搜索应用", text: $bindingViewModel.searchText)
                .foregroundColor(.white)
                .frame(height: 20)
                .textFieldStyle(.plain)
                .focused($isTextFieldFocused)

            if !bindingViewModel.searchText.isEmpty {
                Button(action: {
                    bindingViewModel.searchText = ""
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.white.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.25, green: 0.15, blue: 0.4).opacity(0.4),
                            Color(red: 0.2, green: 0.12, blue: 0.35).opacity(0.35),
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.6, green: 0.4, blue: 0.8).opacity(0.6),
                                    Color(red: 0.4, green: 0.3, blue: 0.7).opacity(0.5),
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
                .shadow(color: Color(red: 0.5, green: 0.3, blue: 0.8).opacity(0.4), radius: 10, x: 0, y: 3)
        )
        .onAppear {
            self.isTextFieldFocused = true
        }
    }
}

// MARK: - 常用应用项视图

struct FrequentlyUsedAppItemView: View {
    @Environment(FrequentlyUsedAppsViewModel.self) private var viewModel: FrequentlyUsedAppsViewModel
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel

    let app: AppInfo

    @State private var isHovering = false
    @State private var cachedIcon: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            // 应用图标
            if let image = cachedIcon {
                Button {
                    // 启动应用
                    vm.launchAppWithAnimation(app: app)
                } label: {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ICON_SIZE)
                        // 悬停放大
                        .scaleEffect(isHovering ? 1.1 : 1)
                        // 启动动画放大（与主页面保持一致）
                        .scaleEffect(vm.launchAnimationId == app.id ? 2 : 1)
                        .onHover { hovering in
                            isHovering = hovering
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(AppIconButtonStyle())
                .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovering)
            } else {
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
        .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ICON_SIZE + GridLocationManager.ITEM_NAME_HEIGHT)
        .onAppear {
            if cachedIcon == nil {
                cachedIcon = viewModel.getIcon(for: app)
            }
        }
    }
}
