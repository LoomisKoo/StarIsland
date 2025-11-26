//
//  LaunchpadView.swift
//  StarIsland
//

import SwiftUI

struct LaunchpadView: View {
    private let showsFloatingLayer: Bool
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel
    @State private var dragStartTime: Date?

    init(showsFloatingLayer: Bool = false) {
        self.showsFloatingLayer = showsFloatingLayer
    }

    var body: some View {
        ZStack {
            mainContentView
            FolderGridContent()
        }
        .contentShape(.rect)
        .frame(width: vm.windowSize.width, height: vm.windowSize.height)
        .simultaneousGesture(globalDragGesture)
        .overlay(alignment: .bottom) {
            VStack {
                if !vm.isLoading {
                    searchBarView
                }
                pageIndicatorView
            }
            .opacity(vm.hasOpenedFolder ? 0 : 1)
        }
        .overlay {
            if showsFloatingLayer {
                floatingIconLayer
            }
        }
    }
}

// MARK: - Subviews

private extension LaunchpadView {
    @ViewBuilder
    var searchBarView: some View {
        SearchBar()
            .frame(width: 280)
            .padding(.top, 30)
            .padding(.bottom, 20)
            .padding(.horizontal, 40)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ViewBuilder
    var mainContentView: some View {
        if vm.isLoading {
            loadingView
        } else if vm.isSearchMode && vm.searchPages.pages.isEmpty {
            emptySearchView
        } else {
            AppGridContent()
        }
    }

    @ViewBuilder
    var loadingView: some View {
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

    @ViewBuilder
    var emptySearchView: some View {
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

    @ViewBuilder
    var pageIndicatorView: some View {
        IndicatorView(pageCount: vm.mainPages.count, curPage: vm.mainPageIndex)
            .padding(.bottom, 30)
            .opacity(vm.mainPages.count > 1 ? 1.0 : 0)
    }
}

// MARK: - Drag Handling

private extension LaunchpadView {
    var globalDragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                vm.handleGlobalDragUpdate(cursorLocation: value.location)
            }
            .onEnded { value in
                handleGlobalDragEnded(cursorLocation: value.location)
            }
    }

    func handleGlobalDragEnded(cursorLocation: CGPoint) {
        vm.handleDragEnded(startTime: dragStartTime, cursorLocation: cursorLocation)
        dragStartTime = nil
    }

    @ViewBuilder
    var floatingIconLayer: some View {
        switch vm.iconStatus {
        case .idle, .holding:
            EmptyView()
        case let .dragging(position, item),
             let .back(position, item):
            draggingIconView(for: item)
                .position(x: position.x, y: position.y)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    func draggingIconView(for item: LaunchpadItem) -> some View {
        switch item {
        case let .app(app):
            VStack(spacing: 0) {
                if let cachedIcon = vm.getIcon(for: app) {
                    Image(nsImage: cachedIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: GridLocationManager.ICON_SIZE, height: GridLocationManager.ICON_SIZE)
                        .scaleEffect(vm.isBackPosition ? 1 : 1.1)
                        .opacity(vm.draggingItemId == app.id ? 0.7 : 1)
                } else {
                    Image(systemName: "app.fill")
                        .resizable()
                        .scaledToFill()
                        .foregroundColor(.white.opacity(0.5))
                        .frame(width: GridLocationManager.ICON_SIZE * 0.8,
                               height: GridLocationManager.ICON_SIZE * 0.8)
                }

                Text(app.name)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .frame(width: GridLocationManager.ICON_SIZE,
                           height: GridLocationManager.ITEM_NAME_HEIGHT,
                           alignment: .center)
                    .opacity((vm.mergeTarget?.id == app.id) ? 0 : 1)
                    .animation(.easeInOut(duration: 0.1), value: vm.mergeTarget)
            }

        case let .folder(folder):
            AppFolderThumbnailView(folder: folder)
        case .placeholder:
            Color.clear
        }
    }
}
