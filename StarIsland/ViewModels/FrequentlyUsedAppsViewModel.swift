//
//  FrequentlyUsedAppsViewModel.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/14.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import AppKit
import Combine
import SwiftUI

@MainActor
@Observable
class FrequentlyUsedAppsViewModel {
    // MARK: - 数据
    
    var apps: [AppInfo] = [] // 排序后的应用列表
    var isLoading: Bool = false
    
    // MARK: - 分页和滚动
    
    var gridLocationManager = GridLocationManager()
    var pages: [[AppInfo]] = [] // 分页后的应用列表
    var curPage: Int = 0 // 当前页索引
    var scrollOffset: CGFloat = 0 // 滚动偏移量
    var isScrolling: Bool = false // 是否正在滚动
    
    private var accumulatedDelta: CGFloat = 0 // 累计滚动增量
    private var lastDeltaX: CGFloat = 0 // 上次滚动增量
    private var previousDeltaX: CGFloat = 0 // 前一次滚动增量
    private var lastEventTime: Date = Date() // 上次事件时间
    private var velocityHistory: [(delta: CGFloat, time: Date)] = [] // 速度历史记录
    
    // MARK: - 搜索
    
    var searchText: String = "" {
        didSet {
            if searchText != oldValue {
                updateSearchResults()
            }
        }
    }
    
    var isSearchMode: Bool {
        return !searchText.isEmpty
    }
    
    var searchPages: [[AppInfo]] = [] // 搜索结果分页
    var searchCurPage: Int = 0 // 搜索结果当前页
    
    // MARK: - 事件监听器
    
    var scrollMonitor: Any? // 滚动事件监听器
    var keyboardMonitor: Any? // 键盘事件监听器
    
    // MARK: - 缓存
    
    private var iconCache: [UUID: NSImage] = [:] // 图标缓存
    var cachedApps: [AppInfo] = [] // 缓存的应用列表（公开以便检查是否已加载）
    private var hasPreloadedIcons: Bool = false // 是否已经做过首屏图标预加载
    
    // MARK: - 计算属性
    
    var maxItemCountPerPage: Int {
        gridLocationManager.numberOfColumns * gridLocationManager.numberOfRows
    }
    
    var windowSize: CGSize {
        gridLocationManager.windowSize
    }
    
    var mainPages: [[AppInfo]] {
        isSearchMode ? searchPages : pages
    }
    
    var mainPageIndex: Int {
        isSearchMode ? searchCurPage : curPage
    }
    
    var totalPages: Int {
        mainPages.count
    }
    
    // MARK: - 初始化
    
    init() {
        // 不在这里加载，等待从LaunchpadViewModel获取应用列表
        gridLocationManager.initParameter(windowSize: .init(width: NSScreen.main?.frame.width ?? 1920, height: NSScreen.main?.frame.height ?? 1080))
    }
    
    // MARK: - 应用管理
    
    /// 从LaunchpadViewModel的应用列表更新并排序（只在首次加载时提取应用列表）
    func updateApps(from launchpadViewModel: LaunchpadViewModel) {
        // 如果应用列表已经加载过，只重新排序即可
        if !cachedApps.isEmpty {
            sortApps()
            return
        }
        
        // 首次加载：从normalPages中提取所有应用
        let allItems = launchpadViewModel.normalPages.pages.flatMap { $0 }
        var extractedApps: [AppInfo] = []
        var seenIds = Set<UUID>()
        
        for item in allItems {
            switch item {
            case let .app(app):
                // 去重：确保同一个ID的应用只添加一次
                if !seenIds.contains(app.id) {
                    extractedApps.append(app)
                    seenIds.insert(app.id)
                }
            case let .folder(folder):
                // 从文件夹中提取所有应用
                for page in folder.apps {
                    for app in page {
                        // 去重：确保同一个ID的应用只添加一次
                        if !seenIds.contains(app.id) {
                            extractedApps.append(app)
                            seenIds.insert(app.id)
                        }
                    }
                }
            case .placeholder:
                break
            }
        }
        
        // 如果应用列表为空，说明LaunchpadViewModel还在加载，需要等待
        if extractedApps.isEmpty && launchpadViewModel.isLoading {
            isLoading = true
            return
        }
        
        // 首次加载：更新缓存并排序
        if !extractedApps.isEmpty {
            cachedApps = extractedApps
            Logger.info("📦 [首次加载] 提取了 \(extractedApps.count) 个应用", category: .viewModel)
            sortApps()
        }
    }
    
    /// 加载所有应用并排序（仅在LaunchpadViewModel未加载时使用）
    func loadApps() {
        // 如果已有缓存，直接排序
        if !cachedApps.isEmpty {
            sortApps()
            return
        }
        
        isLoading = true
        
        Task {
            // 1. 异步扫描系统当前安装的 App
            let systemApps = AppScanner.shared.scanInstalledApps()
            
            await MainActor.run {
                // 2. 去重系统 App
                let uniqueSystemApps = removeDuplicateApps(systemApps)
                cachedApps = uniqueSystemApps
                
                // 3. 排序
                sortApps()
                
                // 4. 加载完成
                self.isLoading = false
            }
        }
    }
    
    /// 对应用进行排序
    private func sortApps() {
        // 从AppUsageTracker获取使用统计信息（确保获取最新数据）
        let allUsageStats = AppUsageTracker.shared.getAllUsageStats()
        
        // 调试：打印所有统计信息
        Logger.debug("📊 [排序] 开始排序，当前缓存应用数: \(cachedApps.count)")
        Logger.debug("   统计信息总数: \(allUsageStats.count)")
        
        // 合并使用统计信息
        var appsWithStats: [(AppInfo, AppUsageStats)] = []
        var matchedStats: [UUID: AppUsageStats] = [:]
        
        for app in cachedApps {
            if let stats = allUsageStats[app.id] {
                appsWithStats.append((app, stats))
                matchedStats[app.id] = stats
            } else {
                // 没有统计信息，使用默认值
                appsWithStats.append((app, AppUsageStats(id: app.id)))
            }
        }
        
        // 调试：检查是否有ID不匹配的情况
        for (id, stats) in allUsageStats {
            if stats.useCount > 0 {
                let found = cachedApps.contains { $0.id == id }
                if !found {
                    Logger.warning("   ⚠️ [排序] 警告: 统计信息中有使用记录但找不到对应的app! ID=\(id.uuidString.prefix(8)), 使用次数=\(stats.useCount)", category: .viewModel)
                } else if let app = cachedApps.first(where: { $0.id == id }) {
                    Logger.debug("   ✅ [排序] 匹配成功: \(app.name) - 使用次数=\(stats.useCount), 最后使用=\(stats.lastUsedDate)")
                }
            }
        }
        
        // 分离有使用记录和没有使用记录的应用
        let usedApps = appsWithStats.filter { $0.1.useCount > 0 }
        let unusedApps = appsWithStats.filter { $0.1.useCount == 0 }
        
        Logger.debug("   有使用记录: \(usedApps.count)个, 无使用记录: \(unusedApps.count)个")
        
        // 调试：打印所有有使用记录的app
        Logger.debug("   📋 所有有使用记录的app:")
        for (app, stats) in usedApps {
            Logger.debug("      - \(app.name) (ID: \(app.id.uuidString.prefix(8))): 使用次数=\(stats.useCount), 最后使用=\(stats.lastUsedDate)")
        }
        
        // 有使用记录的应用，按使用次数和时间排序
        // 使用稳定的排序算法，确保相同条件的app顺序一致
        // 排序规则：使用次数多的靠前，次数相同则时间近的靠前，时间相同则按名称排序
        let sortedUsedApps = usedApps.sorted { (app1, app2) -> Bool in
            let stats1 = app1.1
            let stats2 = app2.1
            
            // 先按使用次数降序排序（使用次数多的靠前）
            if stats1.useCount > stats2.useCount {
                return true
            }
            if stats1.useCount < stats2.useCount {
                return false
            }
            
            // 使用次数相同，按最后使用时间降序排序（时间近的靠前）
            let timeComparison = stats1.lastUsedDate.compare(stats2.lastUsedDate)
            if timeComparison == .orderedDescending {
                return true // stats1时间更新，靠前
            }
            if timeComparison == .orderedAscending {
                return false // stats2时间更新，stats1靠后
            }
            
            // 时间也相同，按名称排序以确保稳定性
            return app1.0.name.localizedCompare(app2.0.name) == .orderedAscending
        }
        
        // 没有使用记录的应用按名称排序
        let sortedUnusedApps = unusedApps.sorted { app1, app2 in
            app1.0.name.localizedCompare(app2.0.name) == .orderedAscending
        }
        
        // 显示所有应用：有使用记录的在前，没有使用记录的在后
        var finalApps: [AppInfo] = []
        finalApps.append(contentsOf: sortedUsedApps.map { $0.0 })
        finalApps.append(contentsOf: sortedUnusedApps.map { $0.0 })
        
        // 调试信息
        Logger.debug("📊 [排序] 排序结果:")
        Logger.debug("   所有有使用记录的app（按排序顺序）:")
        for (index, item) in sortedUsedApps.enumerated() {
            let row = index / 8 + 1  // 假设每行8个
            let col = index % 8 + 1
            Logger.debug("   位置\(index + 1) (第\(row)行第\(col)列): \(item.0.name) - 使用次数: \(item.1.useCount), 最后使用: \(String(format: "%.2f", item.1.lastUsedDate.timeIntervalSince1970))")
        }
        
        self.apps = finalApps
        isLoading = false
        
        // 重新分页
        rebuildPages()
        
        // 首次排序完成后，预加载一部分图标，减少首次滑动时的卡顿
        preloadIconsIfNeeded()
    }
    
    // MARK: - 分页管理
    
    /// 重建分页（将apps分成多页）
    private func rebuildPages() {
        let pageItemLimit = maxItemCountPerPage
        var newPages: [[AppInfo]] = []
        var currentPage: [AppInfo] = []
        
        for app in apps {
            currentPage.append(app)
            if currentPage.count == pageItemLimit {
                newPages.append(currentPage)
                currentPage = []
            }
        }
        
        if !currentPage.isEmpty {
            newPages.append(currentPage)
        }
        
        pages = newPages
        if curPage >= pages.count {
            curPage = max(0, pages.count - 1)
        }
    }
    
    // MARK: - 搜索管理
    
    /// 更新搜索结果并重建页面
    private func updateSearchResults() {
        if searchText.isEmpty {
            searchPages = []
            searchCurPage = 0
        } else {
            rebuildSearchPages()
        }
    }
    
    /// 重建搜索模式页面
    private func rebuildSearchPages() {
        let pageItemLimit = maxItemCountPerPage
        
        // 过滤匹配的应用
        let matchedApps = apps.filter { app in
            app.name.localizedCaseInsensitiveContains(searchText)
        }
        
        // 分页
        var newSearchPages: [[AppInfo]] = []
        var currentPage: [AppInfo] = []
        
        for app in matchedApps {
            currentPage.append(app)
            if currentPage.count == pageItemLimit {
                newSearchPages.append(currentPage)
                currentPage = []
            }
        }
        
        if !currentPage.isEmpty {
            newSearchPages.append(currentPage)
        }
        
        searchPages = newSearchPages
        if searchCurPage >= searchPages.count {
            searchCurPage = max(0, searchPages.count - 1)
        }
    }
    
    // MARK: - 分页控制
    
    /// 下一页
    func nextPage() {
        let targetPage = mainPageIndex + 1
        if targetPage < totalPages {
            if isSearchMode {
                searchCurPage = targetPage
            } else {
                curPage = targetPage
            }
        }
    }
    
    /// 上一页
    func previousPage() {
        let targetPage = mainPageIndex - 1
        if targetPage >= 0 {
            if isSearchMode {
                searchCurPage = targetPage
            } else {
                curPage = targetPage
            }
        }
    }
    
    /// 跳转到指定页
    func setPage(_ page: Int) {
        if page >= 0 && page < totalPages {
            if isSearchMode {
                searchCurPage = page
            } else {
                curPage = page
            }
        }
    }
    
    /// 记录应用使用（不立即更新排序，等界面下次显示时再更新）
    func recordAppUsage(_ app: AppInfo) {
        Logger.debug("📝 [记录使用] \(app.name) (ID: \(app.id.uuidString.prefix(8)))")
        AppUsageTracker.shared.recordAppUsage(app.id)
        // 验证记录是否成功
        if let stats = AppUsageTracker.shared.getUsageStats(for: app.id) {
            Logger.debug("   ✅ 记录成功: 使用次数=\(stats.useCount), 最后使用=\(stats.lastUsedDate)")
        } else {
            Logger.warning("   ❌ 记录失败: 无法获取统计信息", category: .viewModel)
        }
        // 不立即调用sortApps()，避免在启动动画时改变排序
    }
    
    /// 刷新排序（不重新加载应用列表）
    func refreshSort() {
        if !cachedApps.isEmpty {
            sortApps()
        }
    }
    
    /// 启动应用
    func launchApp(_ app: AppInfo) {
        recordAppUsage(app)
        
        let workspace = NSWorkspace.shared
        let url = URL(fileURLWithPath: app.path)
        workspace.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error = error {
                Logger.error("启动应用失败: \(error.localizedDescription)", category: .viewModel, error: error)
            }
        }
    }
    
    /// 预加载前若干个应用的图标，避免首次滑动时集中解码导致卡顿
    func preloadIconsIfNeeded(limit: Int = 80) {
        // 只做一次预加载即可
        guard !hasPreloadedIcons else { return }
        hasPreloadedIcons = true
        
        // 取排序后靠前的一部分应用做预加载（大致覆盖前几屏）
        let targetApps = Array(apps.prefix(limit))
        
        // ViewModel 在 @MainActor 上，图标获取也依赖 AppKit，这里分批预加载并适当让出主线程
        Task { @MainActor in
            for (index, app) in targetApps.enumerated() {
                if iconCache[app.id] == nil {
                    _ = getIcon(for: app)
                }
                
                // 每处理一小批，让出主线程，避免长时间阻塞导致掉帧
                if index % 8 == 0 {
                    await Task.yield()
                }
            }
        }
    }
    
    /// 获取应用图标（带缓存，资源质量压缩为50%）
    func getIcon(for app: AppInfo) -> NSImage? {
        if let cachedIcon = iconCache[app.id] {
            return cachedIcon
        }
        
        var sourceImage: NSImage?
        
        if let iconData = app.iconData,
           let image = NSImage(data: iconData) {
            sourceImage = image
        } else {
            sourceImage = NSWorkspace.shared.icon(forFile: app.path)
        }
        
        guard let sourceImage = sourceImage else {
            return nil
        }
        
        // 将图标资源质量压缩（减少模糊，同时保持性能）
        let originalSize = sourceImage.size
        let targetDisplaySize = GridLocationManager.ICON_SIZE
        // 压缩到指定比例，但确保至少是显示大小的指定倍数以获得更好的质量
        let compressedSize = NSSize(
            width: max(originalSize.width * AppConstants.Icon.compressionRatio, targetDisplaySize * AppConstants.Icon.minDisplayScale),
            height: max(originalSize.height * AppConstants.Icon.compressionRatio, targetDisplaySize * AppConstants.Icon.minDisplayScale)
        )
        
        let compressedIcon = NSImage(size: compressedSize)
        compressedIcon.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        sourceImage.draw(
            in: NSRect(origin: .zero, size: compressedSize),
            from: NSRect(origin: .zero, size: originalSize),
            operation: .copy,
            fraction: 1.0
        )
        compressedIcon.unlockFocus()
        
        iconCache[app.id] = compressedIcon
        return compressedIcon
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
                    let curPage = self.mainPageIndex
                    
                    if (curPage == 0 && dampedOffset > 0) ||
                        (curPage == self.totalPages - 1 && dampedOffset < 0) {
                        self.scrollOffset = dampedOffset * 0.1
                    } else {
                        self.scrollOffset = dampedOffset
                    }
                }
            }
            
            return nil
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
                self.previousPage()
                return nil
                
            case 124: // 右箭头
                self.nextPage()
                return nil
                
            case 53: // ESC
                if self.isScrolling {
                    Task { @MainActor in
                        self.isScrolling = false
                        self.scrollOffset = 0
                        self.accumulatedDelta = 0
                        self.lastDeltaX = 0
                    }
                    return nil
                }
                // ESC 键由外部处理
                return event
                
            default:
                return event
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
    }
    
    // MARK: - 滚动手势处理
    
    /// 计算末端速度
    private func calculateEndVelocity() -> CGFloat {
        guard velocityHistory.count >= 2 else {
            return 0
        }
        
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
        let curPage = mainPageIndex
        var targetPage = curPage
        
        let timeSinceLastEvent = Date().timeIntervalSince(lastEventTime)
        let endVelocity = calculateEndVelocity()
        
        // 只有在短时间内（0.1秒）且末端速度足够大时才翻页
        if timeSinceLastEvent <= 0.1 && abs(endVelocity) > 200 {
            shouldChangePage = true
            targetPage = endVelocity < 0 ? curPage + 1 : curPage - 1
        }
        
        // 限制页码范围
        targetPage = max(0, min(targetPage, totalPages - 1))
        
        // 执行翻页
        withAnimation(.easeOut(duration: 0.25)) {
            if shouldChangePage && targetPage != curPage {
                setPage(targetPage)
            }
            scrollOffset = 0
        }
        
        // 重置状态
        accumulatedDelta = 0
        lastDeltaX = 0
        previousDeltaX = 0
        velocityHistory.removeAll()
    }
    
    // MARK: - 私有方法
    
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
                }
            }
            return unique
        }
    }
    
}

