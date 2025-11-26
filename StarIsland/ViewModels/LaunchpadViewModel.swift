//
//  LaunchpadViewModel.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/10/27.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import AppKit
import Combine
import SwiftUI

/// LaunchpadViewModel
/// 启动台视图模型，管理应用列表、搜索、分页、拖动排序等功能

@MainActor
@Observable
class LaunchpadViewModel {
    /// 控制网格布局与拖拽区域
    var gridLocationManager = GridLocationManager()

    /// 承载所有拖拽逻辑
    private let draggingEngine = DraggingEngine()

    // MARK: - 数据

    /// 搜索模式分页数据
    var searchPages: PagesInfo = .init(pages: [])
    /// 正常模式分页数据
    var normalPages: PagesInfo = .init(pages: [])
    /// 打开文件夹时的分页数据
    var folderPages: PagesInfo = .init(pages: [])

    /// 获取显示用的页面数据（直接返回 normalPages 或 searchPages）
    var mainPages: [[LaunchpadItem]] {
        isSearchMode ? searchPages.pages : normalPages.pages
    }

    var hasOpenedFolder: Bool {
        folderPages.parentFolder != nil
    }

    var curMainPagesIndex: Int {
        if isSearchMode {
            searchPages.curPage
        } else {
            normalPages.curPage
        }
    }

    /// 搜索关键字
    var searchText: String = "" {
        didSet {
            if searchText != oldValue {
                updateSearchResults()
            }
        }
    }

    /// 是否正在归位
    var isBackPosition: Bool {
        if case .back = iconStatus { true } else { false }
    }

    /// 是否正在加载 app 列表
    var isLoading: Bool = false // 是否正在加载

    var mainPageIndex: Int {
        isSearchMode ? searchPages.curPage : normalPages.curPage
    }

    var maxItemCountPerPage: Int { gridLocationManager.numberOfColumns * gridLocationManager.numberOfRows } // 每页项目数

    // MARK: - 缓存

    private var iconCache: [UUID: NSImage] = [:] // 图标缓存

    // MARK: - 滚动手势状态

    /// 主场景滚动偏移
    var scrollOffset: CGFloat = 0
    /// 文件夹场景滚动偏移
    var folderScrollOffset: CGFloat = 0
    /// 是否正在滚动
    var isScrolling: Bool = false
    /// 滚动累计偏移
    private var accumulatedDelta: CGFloat = 0
    /// 上一帧 deltaX
    private var lastDeltaX: CGFloat = 0
    /// 上上一帧 deltaX
    private var previousDeltaX: CGFloat = 0
    /// 最近滚动事件时间
    private var lastEventTime: Date = Date()
    /// 末端速度采样
    private var velocityHistory: [(delta: CGFloat, time: Date)] = [] // 速度历史记录

    /// 启动动画目标 id，用于 scale 动画
    var launchAnimationId: UUID?

    // MARK: - 计算属性（兼容现有 View 代码）

    /// 正在拖动的项目ID
    var draggingItemId: UUID? {
        if case let .dragging(_, item) = iconStatus {
            return item.id
        } else {
            return nil
        }
    }

    /// 合并目标
    var mergeTarget: LaunchpadItem? {
        draggingEngine.mergeTarget
    }

    // MARK: - 事件监听器

    var scrollMonitor: Any? // 滚动事件监听器
    var keyboardMonitor: Any? // 键盘事件监听器
    var windowObserver: NSObjectProtocol? // 窗口观察者

    // MARK: - 回调

    var onDismiss: (() -> Void)? // 关闭回调

    // MARK: - 计算属性

    /// 是否为搜索模式
    var isSearchMode: Bool {
        return !searchText.isEmpty
    }

    /// 是否允许拖动（两种模式都允许）
    var isDraggingEnabled: Bool {
        return true // 搜索模式也允许拖动，只是不保存布局
    }

    /// 更新搜索结果并重建页面
    private func updateSearchResults() {
        if searchText.isEmpty {
            // 退出搜索模式：恢复正常布局
            searchPages.clearPages()

        } else {
            // 进入搜索模式：重建搜索页面
            rebuildSearchPages()
        }
    }

    var iconStatus: IconStatus {
        if hasOpenedFolder {
            folderPages.iconStatus
        } else {
            normalPages.iconStatus
        }
    }

    var totalPages: Int {
        if hasOpenedFolder {
            return folderPages.pages.count
        } else if isSearchMode {
            return searchPages.pages.count
        } else {
            return normalPages.pages.count
        }
    }

    /// 当前页的项目
    var currentPageItems: [LaunchpadItem] {
        guard !normalPages.pages.isEmpty else { return [] }
        return normalPages.pages[normalPages.curPage]
    }

    // MARK: - 初始化

    init() {
        loadApps()
        gridLocationManager.initParameter(windowSize: .init(width: NSScreen.main?.frame.width ?? 1920, height: NSScreen.main?.frame.height ?? 1080))
    }

    var windowSize: CGSize {
        gridLocationManager.windowSize
    }

    // MARK: - 应用管理

    /// 加载所有应用
    func loadApps() {
//        #if DEBUG
//            deleteLayoutCache()
//        #endif

        isLoading = true

        Task {
            // 1. 异步扫描系统当前安装的 App
            let systemApps = AppScanner.shared.scanInstalledApps()

            await MainActor.run {
                // 2. 去重系统 App（可选，推荐保留）
                let uniqueSystemApps = removeDuplicateApps(systemApps)
                Logger.debug("✅ 当前系统有效 App 数量: \(uniqueSystemApps.count)")

                // 3. 加载缓存数据（LaunchpadItem 列表，可能包含 app / folder / placeholder）
                let cachedItems: [LaunchpadItem] = loadLayoutCache() // 你需实现此方法，从 UserDefaults 读取

                var finalItems: [LaunchpadItem] = []

                if cachedItems.isEmpty {
                    // 无缓存：直接用当前系统 App 构建布局
                    Logger.debug("📦 无缓存，使用当前系统 App 构建布局")
                    for (index, app) in uniqueSystemApps.enumerated() {
                        var app = app
                        app.pageIndex = index / maxItemCountPerPage
                        finalItems.append(.app(app))
                    }
                } else {
                    // 有缓存：同步系统 App 与缓存，清理无效项，构建最终 items
                    finalItems = syncCachedItemsWithSystemApps(cachedItems: cachedItems, systemApps: uniqueSystemApps)
                }

                // 4. 生成 normalPages（根据 pageIndex 和 order）
                self.normalPages = buildNormalPages(from: finalItems)

                // 5. 保存当前布局到本地
                self.saveLayout()

                // 6. 加载完成
                self.isLoading = false

                Logger.debug("✅ loadApps 完成，共 \(self.normalPages.pages.flatMap { $0 }.count) 个项目，分布在 \(self.normalPages.pages.count) 页")
            }
        }
    }

    private func loadLayoutCache() -> [LaunchpadItem] {
        let defaults = getLayoutDefaults()

        guard let layoutData = defaults.data(forKey: AppConstants.UserDefaultsKey.launchpadLayout) else {
            Logger.debug("📂 未找到缓存数据")
            return []
        }

        let decoder = JSONDecoder()
        do {
            let savedItems: [LaunchpadItem] = try decoder.decode([LaunchpadItem].self, from: layoutData)
            return savedItems // ✅ 直接返回一维数组
        } catch {
            Logger.error("❌ 解码失败: \(error)", category: LogCategory.viewModel, error: error)
            return []
        }
    }

    private func deleteLayoutCache() {
        let defaults = getLayoutDefaults() // 和你 loadLayoutCache() 用的是同一个
        defaults.removeObject(forKey: AppConstants.UserDefaultsKey.launchpadLayout)
        defaults.synchronize() // 可选，但建议加上，确保立即生效
    }

    /// 获取现在打开文件夹的item二维数组
    private func getFolderItems(folder: AppFolder) -> [[LaunchpadItem]] {
        let folderPages = folder.apps.map { page in
            page.map { appInfo in
                LaunchpadItem.app(appInfo)
            }
        }
        return folderPages
    }

    private func removeDuplicateApps(_ apps: [AppInfo]) -> [AppInfo] {
        let appIds = apps.map { $0.id }
        let uniqueIds = Set(appIds)
        if appIds.count == uniqueIds.count {
            return apps
        } else {
            var seen = Set<UUID>()
            var unique: [AppInfo] = []
            for app in apps {
                if !seen.contains(app.id) {
                    unique.append(app)
                    seen.insert(app.id)
                } else {
                    Logger.debug("   ⚠️ 跳过重复 App: \(app.name)")
                }
            }
            Logger.debug("✅ 去重后剩余 App 数量: \(unique.count)")
            return unique
        }
    }

    /// 同步缓存中的 items 与当前系统 App，返回最终有效的 [LaunchpadItem]
    private func syncCachedItemsWithSystemApps(cachedItems: [LaunchpadItem], systemApps: [AppInfo]) -> [LaunchpadItem] {
        var systemAppIds = Set(systemApps.map { $0.id })
        var systemAppMap: [UUID: AppInfo] = [:]
        for app in systemApps {
            systemAppMap[app.id] = app
        }
        var finalItems: [LaunchpadItem] = []

        // Step 1: 遍历缓存，筛选出有效的 App 和 Folder
        for item in cachedItems {
            switch item {
            case let .app(cachedApp):
                if systemAppIds.contains(cachedApp.id),
                   var latestApp = systemAppMap[cachedApp.id] {
                    // 使用系统扫描得到的最新信息（名称、图标等），但保留布局信息
                    latestApp.pageIndex = cachedApp.pageIndex
                    latestApp.order = cachedApp.order
                    finalItems.append(.app(latestApp))
                    systemAppIds.remove(cachedApp.id)
                    systemAppMap.removeValue(forKey: cachedApp.id)
                }
                // 如果系统中没有，就跳过（不加入 finalItems，后续会清理）

            case let .folder(cachedFolder):
                var validApps: [AppInfo] = []
                // 遍历二维数组 apps（每页一个数组）
                for page in cachedFolder.apps {
                    for folderApp in page {
                        if systemAppIds.contains(folderApp.id),
                           var latestApp = systemAppMap[folderApp.id] {
                            latestApp.pageIndex = folderApp.pageIndex
                            latestApp.order = folderApp.order
                            validApps.append(latestApp)
                            systemAppIds.remove(folderApp.id)
                            systemAppMap.removeValue(forKey: folderApp.id)
                        }
                    }
                }
                if !validApps.isEmpty {
                    var updatedFolder = cachedFolder
                    // 注意：我们只是收集有效的 apps，但仍保持二维结构
                    // 如果您想保持原有的分页结构，需要更复杂的逻辑来重建二维数组
                    // 这里简单起见，将所有有效 apps 放入一个页面（您可能需要根据需求调整）

                    // 方案1：将所有有效 apps 放入一个页面（简化处理）
                    updatedFolder.apps = [validApps]

                    // 方案2：如果您想保持原有分页结构，需要更复杂的逻辑
                    // 这里暂时采用方案1

                    finalItems.append(.folder(updatedFolder))
                }
                // 如果 validApps 为空，这个 folder 就被丢弃

            case .placeholder:
                // 占位符一般不保留，除非你之后要支持
                break
            }
        }

        // Step 2: 剩下的 systemAppIds 就是系统有、但缓存中没有的 App → 要添加到布局最后
        let newApps = systemAppIds.compactMap { systemAppMap[$0] }
        var pageIndex = 0
        var orderInPage = 0

        for app in newApps {
            // 找到合适的页和位置（如果最后一页满了就新开一页）
            if orderInPage >= maxItemCountPerPage {
                pageIndex += 1
                orderInPage = 0
            }

            var newApp = app
            newApp.pageIndex = pageIndex
            newApp.order = orderInPage
            finalItems.append(.app(newApp))
            orderInPage += 1
        }

        return finalItems
    }

    /// 根据 LaunchpadItem 列表，生成 normalPages: [[LaunchpadItem]]
    private func buildNormalPages(from items: [LaunchpadItem]) -> PagesInfo {
        var pages: [[LaunchpadItem]] = []

        for item in items {
            if let pageIndex = getPageIndex(from: item) {
                if pageIndex >= pages.count {
                    let extra = pageIndex - pages.count + 1
                    pages.append(contentsOf: Array(repeating: [], count: extra))
                }
                pages[pageIndex].append(item)
            }
        }

        let sortedPages = pages.map { page in
            page.sorted { lhs, rhs in
                let lhsOrder = getPageOrder(from: lhs)
                let rhsOrder = getPageOrder(from: rhs)

                switch (lhsOrder, rhsOrder) {
                case let (.some(a), .some(b)):
                    return a < b
                case (.some, .none):
                    // 真实 item 永远排在占位符前面
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    // 双方都是占位符时，使用 id 兜底保证稳定排序
                    return lhs.id.uuidString < rhs.id.uuidString
                }
            }
        }

        return .init(pages: sortedPages, curPage: 0)
    }

    /// 启动应用
    func launchApp(_ app: AppInfo) {
        // 记录使用统计
        AppUsageTracker.shared.recordAppUsage(app.id)

        onDismiss?()
        let workspace = NSWorkspace.shared
        let url = URL(fileURLWithPath: app.path)
        workspace.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error = error {
                Logger.error("启动应用失败: \(error.localizedDescription)", category: LogCategory.viewModel, error: error)
            }
        }
    }

    /// 获取应用图标（带缓存）
    func getIcon(for app: AppInfo) -> NSImage? {
        if let cachedIcon = iconCache[app.id] {
            return cachedIcon
        }

        if let iconData = app.iconData,
           let image = NSImage(data: iconData) {
            iconCache[app.id] = image
            return image
        }

        let icon = NSWorkspace.shared.icon(forFile: app.path)
        iconCache[app.id] = icon
        return icon
    }

    /// 清除图标缓存
    func clearIconCache() {
        iconCache.removeAll()
    }

    /// 清除所有缓存（包括图标缓存、搜索结果缓存等）
    func clearAllCache() {
        // 清除 ViewModel 的图标缓存
        iconCache.removeAll()
        // 清除 IconCache 单例的缓存
        IconCache.shared.clearCache()
    }

    /// 重建搜索模式页面（简单分页，忽略pageIndex）
    func rebuildSearchPages() {
        let pageItemLimit = gridLocationManager.numberOfColumns * gridLocationManager.numberOfRows

        // 1. 用于存放所有匹配的单个 item（App 或文件夹里的 App）
        var matchedItems: [LaunchpadItem] = []

        // 2. 遍历 normalPages 中的每一页
        for page in normalPages.pages {
            for item in page {
                switch item {
                case let .app(app):
                    // 匹配 App 名称
                    if app.name.localizedCaseInsensitiveContains(searchText) {
                        matchedItems.append(item) // 加入匹配列表
                    }

                case let .folder(folder):
                    // 遍历文件夹中的每一个 App（注意：apps 现在是二维数组）
                    for pageOfApps in folder.apps {
                        for app in pageOfApps {
                            if app.name.localizedCaseInsensitiveContains(searchText) {
                                // 把文件夹里的每个匹配的 App 也作为独立 item 加入结果
                                matchedItems.append(.app(app))
                            }
                        }
                    }

                case .placeholder:
                    // 占位符不处理
                    break
                }
            }
        }

        // 3. 把所有匹配的 item，按每页最多 pageItemLimit 个，拆分成多页
        var searchPages: [[LaunchpadItem]] = []
        var currentPage: [LaunchpadItem] = []

        for item in matchedItems {
            currentPage.append(item)
            if currentPage.count == pageItemLimit {
                searchPages.append(currentPage)
                currentPage = [] // 开始新一页
            }
        }

        // 4. 如果最后一页没满，也要加入
        if !currentPage.isEmpty {
            searchPages.append(currentPage)
        }

        // 5. 最终结果
        self.searchPages.pages = searchPages
    }

    // MARK: - 分页控制

    /// 下一页
    func nextPage() {
        Task { @MainActor in
            removePlaceholder()
            if case .dragging = iconStatus {
                // 拖拽到新的一页
                if normalPages.curPage == totalPages - 1 && !normalPages.pages[normalPages.curPage].isEmpty {
                    normalPages.pages.append([])
                    normalPages.curPage += 1
                }
            } else {
                if normalPages.curPage < totalPages - 1 {
                    normalPages.curPage += 1
                }
            }
        }
    }

    // 清理占位符
    private func removePlaceholder() {
        let newPages = normalPages.pages.map { page in
            page.filter { $0.isPlaceholder == false }
        }

        normalPages.pages = newPages
    }

    /// 上一页
    func previousPage() {
        Task { @MainActor in
            removePlaceholder()
            if normalPages.curPage > 0 {
                normalPages.curPage -= 1
            }
        }
    }

    /// 跳转到指定页
    func setPage(_ page: Int) {
        if page >= 0 && page < totalPages && page != normalPages.curPage {
            normalPages.curPage = page
        }
    }

    /// 正在点击的item（未拖动）
    var holdingItem: LaunchpadItem? {
        if case let .holding(_, _, item) = iconStatus {
            return item
        }
        return nil
    }

    // MARK: - 拖动排序

    /// 全局拖动更新（处理光标偏移）
    func handleGlobalDragUpdate(cursorLocation: CGPoint) {
        guard !isSearchMode else { return }

        if hasOpenedFolder {
            draggingEngine.handleGlobalDragUpdate(cursorLocation: cursorLocation, pagesInfo: folderPages) {
                self.dragOutFolder()
            }
        } else {
            Logger.debug("handleGlobalDragUpdate \(cursorLocation)")
            draggingEngine.handleGlobalDragUpdate(cursorLocation: cursorLocation, pagesInfo: normalPages)
        }
    }

    /// 从文件件拖出来到主界面
    private func dragOutFolder() {
        // 1. 获取文件夹 ID 与 拖出的 App
        guard let folderId = folderPages.parentFolder?.id else {
            folderPages.closeFolder()
            return
        }

        let iconStatus = folderPages.iconStatus

        var draggedApp: AppInfo?
        if case let .dragging(_, item) = iconStatus {
            if case let .app(app) = item {
                draggedApp = app
            }
        }

        // 2. 如果没有拖出 App，直接关闭文件夹
        guard let appToRemove = draggedApp else {
            normalPages.iconStatus = iconStatus
            folderPages.closeFolder()
            return
        }

        // 3. 从 folderPages.pages（UI 临时数据）中删除用户拖出的 App
        for pageIndex in folderPages.pages.indices {
            var page = folderPages.pages[pageIndex]
            if let appIndex = page.firstIndex(where: {
                if case let .app(a) = $0 {
                    return a.id == appToRemove.id
                } else {
                    return false
                }
            }) {
                page.remove(at: appIndex)
                folderPages.pages[pageIndex] = page
                break
            }
        }

        // 5. 检查该文件夹是否只剩 1 个 App，如果是则解散文件夹
        for pageIndex in normalPages.pages.indices {
            var pageItems = normalPages.pages[pageIndex]
            if let itemIndex = pageItems.firstIndex(where: { $0.id == folderId }) {
                if case let .folder(folder) = pageItems[itemIndex] {
                    // 1. 扁平化所有 App（所有页面的所有 App）
                    let allApps = folder.apps.flatMap { $0 }

                    // 2. 排除掉被拖出的 App（通过 id 匹配）
                    let remainingApps = allApps.filter { $0.id != appToRemove.id }

                    let totalAppCount = remainingApps.count

                    // 3. 如果只剩 1 个 App，执行解散逻辑
                    if totalAppCount == 1 {
                        if let singleApp = remainingApps.first {
                            // 4. 替换 .folder 为 .app（解散文件夹）
                            pageItems[itemIndex] = .app(singleApp)
                            normalPages.pages[pageIndex] = pageItems
                            break
                        }
                    }
                }
            }
        }

        syncNormalPagesWithFolder()

        // 6. 正常关闭文件夹
        normalPages.iconStatus = iconStatus
        folderPages.closeFolder()
    }

    /// 判断是否为快速点击
    func isQuickClick(startTime: Date?) -> Bool {
        guard let startTime = startTime else { return false }
        let timeInterval = Date().timeIntervalSince(startTime)

        return timeInterval < 0.3
    }

    /// 带放大动画的启动应用（对外可复用，比如常用应用页）
    func launchAppWithAnimation(app: AppInfo) {
        launchApp(app)
        withAnimation(.easeOut(duration: 0.3)) {
            launchAnimationId = app.id
        } completion: {
            self.launchAnimationId = nil
        }
    }

    /// 处理拖动结束（返回是否需要播放启动动画和应用信息）
    func handleDragEnded(startTime: Date?, cursorLocation: CGPoint) {
        if hasOpenedFolder {
            draggingEngine.handleDragEnded(startTime: startTime, pagesInfo: folderPages, cursorLocation: cursorLocation) { app in
                launchAppWithAnimation(app: app)
            } onOpenCloseFolder: { folder in
                if let folder {
                    openFolder(folder: folder)
                } else {
                    folderPages.closeFolder()
                }

            } onSaveLayout: {
                self.syncNormalPagesWithFolder()
                self.updateOrdersAndPageIndices(pagesInfo: self.normalPages)
                self.saveLayout()
            }

        } else {
            draggingEngine.handleDragEnded(startTime: startTime, pagesInfo: normalPages, cursorLocation: cursorLocation) { app in
                launchAppWithAnimation(app: app)
            } onOpenCloseFolder: { folder in
                if let folder {
                    openFolder(folder: folder)
                }
            } onSaveLayout: {
                self.updateOrdersAndPageIndices(pagesInfo: self.normalPages)
                self.saveLayout()
            } onDismiss: {
                self.onDismiss?()
            }
        }
    }

    /// 同步文件夹的顺序到normalPages
    private func syncNormalPagesWithFolder() {
        guard let folderId = folderPages.parentFolder?.id else { return }

        // 1. 从 folderPages.pages 提取所有 AppInfo，生成 [[AppInfo]]
        var updatedApps: [[AppInfo]] = []
        for page in folderPages.pages {
            let apps = page.compactMap { item in
                if case let .app(app) = item {
                    return app
                }
                return nil
            }
            if !apps.isEmpty {
                updatedApps.append(apps)
            }
        }

        // 2. 在 normalPages 中找到对应文件夹并更新
        for pageIndex in normalPages.pages.indices {
            var pageItems = normalPages.pages[pageIndex]
            if let itemIndex = pageItems.firstIndex(where: { $0.id == folderId }) {
                let oldItem = pageItems[itemIndex]
                if case var .folder(folder) = oldItem {
                    folder.apps = updatedApps
                    pageItems[itemIndex] = .folder(folder.withNewId()) // 使用新id 触发UI刷新
                    normalPages.pages[pageIndex] = pageItems
                    return
                }
            }
        }
    }

    private func openFolder(folder: AppFolder) {
        folderPages = .init(pages: getFolderItems(folder: folder), curPage: 0, parentFolder: folder)
    }

    // MARK: - 状态管理方法

    private func convertItemToPlaceholder(indexInCurPage: Int, id: UUID) {
        normalPages.pages[normalPages.curPage][indexInCurPage] = .placeholder(UUID())
    }

    private func removeItemFromCurPage(indexOfCurPage: Int) {
        normalPages.pages[normalPages.curPage].remove(at: indexOfCurPage)
    }

    /// 更新所有页面中元素的 order 和 pageIndex
    /// - Parameter pages: 需要更新的二维数组
    /// - Returns: 更新后的二维数组
    private func updateOrdersAndPageIndices(pagesInfo: PagesInfo) {
        var updatedPages = pagesInfo.pages // 仍然建议先拷贝一份 pages，避免直接修改原数组
        var globalOrder = 0

        for (pageIndex, page) in updatedPages.enumerated() {
            for (itemIndex, item) in page.enumerated() {
                switch item {
                case var .app(app):
                    app.order = globalOrder
                    app.pageIndex = pageIndex
                    updatedPages[pageIndex][itemIndex] = .app(app)
                    globalOrder += 1
                case var .folder(folder):
                    folder.order = globalOrder
                    folder.pageIndex = pageIndex
                    updatedPages[pageIndex][itemIndex] = .folder(folder)
                    globalOrder += 1
                case .placeholder:
                    // 占位符不参与全局排序计数
                    continue
                }
            }
        }

        updatedPages.removeAll { $0.isEmpty }

        pagesInfo.pages = updatedPages
    }

    /// - Parameter appsPages: 需要更新的二维应用数组（每页一个数组）
    /// - Returns: 更新后的二维应用数组
    private func updateFolderAppsOrdersAndPageIndices(appsPages: [[AppInfo]]) -> [[AppInfo]] {
        var updatedAppsPages = appsPages
        var globalOrder = 0

        for (pageIndex, page) in updatedAppsPages.enumerated() {
            for (itemIndex, app) in page.enumerated() {
                var updatedApp = app
                updatedApp.order = globalOrder
                updatedApp.pageIndex = pageIndex
                updatedAppsPages[pageIndex][itemIndex] = updatedApp
                globalOrder += 1
            }
        }

        return updatedAppsPages
    }

    // MARK: - 持久化

    private func getLayoutDefaults() -> UserDefaults {
        return UserDefaults.standard
    }

    func saveLayout() {
        let defaults = getLayoutDefaults()

        let items = normalPages.pages.flatMap({ $0 })

        // 🔍 打印保存前的状态
        let folderCountBefore = items.filter { item in
            if case .folder = item { return true }
            return false
        }.count
        let appCountBefore = items.filter { item in
            if case .app = item { return true }
            return false
        }.count
        Logger.debug("💾 [saveLayout] 开始保存布局")
        Logger.debug("   当前 items 统计: 应用=\(appCountBefore)个, 文件夹=\(folderCountBefore)个, 总计=\(items.count)个")

        // 使用 JSONEncoder 保存完整的 items 数组（包括文件夹内容）
        let encoder = JSONEncoder()

        // 过滤掉占位符并去重
        var seenIds = Set<UUID>()
        let itemsToSave = items.filter { item in
            if case .placeholder = item {
                return false
            }
            // 去重检查
            if seenIds.contains(item.id) {
                Logger.debug("⚠️ 发现重复项目，跳过: \(item.id)")
                return false
            }
            seenIds.insert(item.id)
            return true
        }

        // 🔍 打印要保存的数据统计
        let folderCountToSave = itemsToSave.filter { item in
            if case .folder = item { return true }
            return false
        }.count
        let appCountToSave = itemsToSave.filter { item in
            if case .app = item { return true }
            return false
        }.count
        Logger.debug("   📊 要保存的数据统计: 应用=\(appCountToSave)个, 文件夹=\(folderCountToSave)个, 总计=\(itemsToSave.count)个")

        if folderCountToSave > 0 {
            Logger.warning("   ⚠️ 警告：即将保存 \(folderCountToSave) 个文件夹！", category: LogCategory.viewModel)
        }

        // 移除 iconData 以减小数据大小（图标可以从应用路径重新读取）
        let itemsWithoutIcons = itemsToSave.map { item -> LaunchpadItem in
            switch item {
            case var .app(app):
                app.iconData = nil // 不保存图标数据
                return .app(app)
            case var .folder(folder):
                // 文件夹内的应用也移除图标
                folder.apps = folder.apps.map { page in
                    page.map { app in
                        var appCopy = app
                        appCopy.iconData = nil
                        return appCopy
                    }
                }
                return .folder(folder)
            case .placeholder:
                return item
            }
        }

        do {
            let data = try encoder.encode(itemsWithoutIcons)
            let dataSizeKB = Double(data.count) / 1000.0

            Logger.debug("💾 保存布局: \(itemsWithoutIcons.count)个项目，大小: \(String(format: "%.2f", dataSizeKB))KB")

            // 检查数据大小（应该在几十KB以内）
            if data.count > 500000 { // 500KB
                Logger.warning("⚠️ 数据较大: \(String(format: "%.2f", dataSizeKB))KB", category: LogCategory.viewModel)
            }

            defaults.set(data, forKey: AppConstants.UserDefaultsKey.launchpadLayout)
            defaults.synchronize()

            // 打印文件夹数量
            let folderCount = itemsWithoutIcons.filter { item in
                if case .folder = item { return true }
                return false
            }.count
            Logger.debug("   其中文件夹: \(folderCount)个，保存成功")
        } catch {
            Logger.error("❌ 保存布局失败: \(error)", category: LogCategory.viewModel, error: error)
        }
    }

    /// 从 LaunchpadItem 中获取 pageIndex（仅 app 和 folder 有）
    private func getPageIndex(from item: LaunchpadItem) -> Int? {
        switch item {
        case let .app(app):
            return app.pageIndex
        case let .folder(folder):
            return folder.pageIndex
        case .placeholder:
            return nil
        }
    }

    /// 从 LaunchpadItem 中获取 order（仅 app 和 folder 有）
    private func getPageOrder(from item: LaunchpadItem) -> Int? {
        return switch item {
        case let .app(app):
            app.order
        case let .folder(folder):
            folder.order
        case .placeholder:
            nil
        }
    }

    // MARK: - 事件监听器管理

    func setupScrollMonitor() {
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self = self else { return event }

            let deltaX = event.scrollingDeltaX
            let deltaY = event.scrollingDeltaY
            let phase = event.phase

            guard phase != [] && phase.rawValue != 0 else {
                return event
            }

            // 如果是垂直滚动（deltaY > deltaX），让事件通过，不拦截
            // 这样常用应用模式的ScrollView可以正常工作
            if abs(deltaY) > abs(deltaX) {
                return event
            }

            if phase == .ended || phase == .cancelled {
                Task { @MainActor in
                    self.isScrolling = false
                    self.handleScrollEnd()
                }
                return nil
            }

            guard abs(deltaX) > abs(deltaY) else {
                return event
            }

            if phase == .began || phase == .mayBegin {
                Task { @MainActor in
                    self.isScrolling = true
                    self.accumulatedDelta = 0
                    self.lastDeltaX = 0
                    self.previousDeltaX = 0
                    self.scrollOffset = 0
                    self.folderScrollOffset = 0
                    self.velocityHistory.removeAll()
                    self.lastEventTime = Date()
                }
            } else if phase == .changed {
                Task { @MainActor in
                    self.isScrolling = true
                    self.previousDeltaX = self.lastDeltaX
                    self.accumulatedDelta += deltaX
                    self.lastDeltaX = deltaX

                    // 记录速度历史
                    let now = Date()
                    self.velocityHistory.append((delta: deltaX, time: now))
                    // 只保留最近5个事件
                    if self.velocityHistory.count > 5 {
                        self.velocityHistory.removeFirst()
                    }
                    self.lastEventTime = now

                    let dampedOffset = self.accumulatedDelta / 8.0

                    let curPage = self.getCurPageIndex()
                    if (curPage == 0 && dampedOffset > 0) ||
                        (curPage == self.totalPages - 1 && dampedOffset < 0) {
                        self.setScrollOffset(dampedOffset * 0.1)
                    } else {
                        self.setScrollOffset(dampedOffset)
                    }
                }
            }

            return nil
        }
    }

    private func setScrollOffset(_ offset: CGFloat) {
        if hasOpenedFolder {
            folderScrollOffset = offset
        } else {
            scrollOffset = offset
        }
    }

    func setupKeyboardMonitor() {
        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }

            if self.isScrolling {
                Task { @MainActor in
                    self.isScrolling = false
                    self.handleScrollEnd()
                }
            }

            switch event.keyCode {
            case 123: // 左箭头
                previousPage()
                return nil

            case 124: // 右箭头
                nextPage()
                return nil

            case 53: // ESC
                if self.isScrolling {
                    Task { @MainActor in
                        self.isScrolling = false
                        self.scrollOffset = 0
                        self.folderScrollOffset = 0
                        self.accumulatedDelta = 0
                        self.lastDeltaX = 0
                    }
                    return nil
                } else {
                    Task { @MainActor in
                        if self.hasOpenedFolder {
                            self.folderPages.parentFolder = nil
                        } else {
                            self.onDismiss?()
                        }
                    }
                    return nil
                }

            default:
                // 让系统处理所有其他按键（包括输入、删除、组合键等）
                // TextField 会自动处理输入法、删除键等
                return event
            }
        }
    }

    func setupWindowMonitor() {
        // 不监听应用失去焦点事件，让启动台在 Mission Control 中可见
        // 用户可以通过 ESC 或点击空白处手动关闭
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                // 如果正在滚动，先结束滚动
                if self.isScrolling {
                    self.isScrolling = false
                    self.handleScrollEnd()
                }
            }
        }
    }

    func cleanupMonitors() {
        if let monitor = scrollMonitor {
            NSEvent.removeMonitor(monitor)
            scrollMonitor = nil
        }

        if let monitor = keyboardMonitor {
            NSEvent.removeMonitor(monitor)
            keyboardMonitor = nil
        }

        if let observer = windowObserver {
            NotificationCenter.default.removeObserver(observer)
            windowObserver = nil
        }
    }

    // MARK: - 滚动手势处理

    // 计算末端速度（最近2-3个事件的平均速度）
    private func calculateEndVelocity() -> CGFloat {
        guard velocityHistory.count >= 2 else {
            return 0
        }

        // 只取最后2-3个事件来计算末端速度
        let recentCount = min(3, velocityHistory.count)
        let recentEvents = Array(velocityHistory.suffix(recentCount))

        guard recentEvents.count >= 2 else {
            return 0
        }

        let totalDelta = recentEvents.reduce(0) { $0 + $1.delta }
        let firstTime = recentEvents.first!.time
        let lastTime = recentEvents.last!.time
        let totalTime = lastTime.timeIntervalSince(firstTime)

        guard totalTime > 0 else {
            return 0
        }

        return totalDelta / CGFloat(totalTime)
    }

    func handleScrollEnd() {
        var shouldChangePage = false

        let curPage = getCurPageIndex()
        var targetPage = curPage

        // 检查最后一次事件的时间
        let timeSinceLastEvent = Date().timeIntervalSince(lastEventTime)

        // 计算末端速度
        let endVelocity = calculateEndVelocity()

        // 关键：只有在短时间内（0.1秒）且末端速度足够大时才翻页
        if timeSinceLastEvent <= 0.1 && abs(endVelocity) > 200 {
            shouldChangePage = true
            targetPage = endVelocity < 0 ? curPage + 1 : curPage - 1
        }

        // 限制页码范围
        targetPage = max(0, min(targetPage, totalPages - 1))

        // 执行翻页（去弹性动画）
        withAnimation(.easeOut(duration: 0.25)) {
            if shouldChangePage && targetPage != curPage {
                setCurPageIndx(index: targetPage)
            }
            scrollOffset = 0
            folderScrollOffset = 0
        }

        // 重置状态
        accumulatedDelta = 0
        lastDeltaX = 0
        previousDeltaX = 0
        velocityHistory.removeAll()
    }

    private func getCurPageIndex() -> Int {
        if hasOpenedFolder {
            folderPages.curPage
        } else if isSearchMode {
            searchPages.curPage
        } else {
            normalPages.curPage
        }
    }

    private func setCurPageIndx(index: Int) {
        if hasOpenedFolder {
            folderPages.curPage = index
        } else if isSearchMode {
            searchPages.curPage = index
        } else {
            normalPages.curPage = index
        }
    }
}

extension DragGesture.Value {
    /// 判断当前位置与初始位置的距离是否超过阈值
    /// - Parameters:
    ///   - initialLocation: 初始位置
    ///   - threshold: 距离阈值，默认为 5 像素
    /// - Returns: 如果距离超过阈值，返回 true；否则，返回 false
    func hasMovedBeyond(initial: CGPoint, threshold: CGFloat = 5) -> Bool {
        let currentLocation = location
        let distance = sqrt(pow(currentLocation.x - initial.x, 2) + pow(currentLocation.y - initial.y, 2))
        return distance > threshold
    }
}
