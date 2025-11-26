//
//  DraggingEngine.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/18.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import SwiftUI

class DraggingEngine {
    private let gridManager = GridLocationManager()
    var dragItemOffset: CGPoint = .zero
    // 让位、补位、换页共用的计时器
    private var reorderDelayTimer: Task<Void, Never>?

    /// 合并目标
    var mergeTarget: LaunchpadItem?

    func handleGlobalDragUpdate(
        cursorLocation: CGPoint,
        pagesInfo: PagesInfo,
        onDragOutFold: (() -> Void)? = nil
    ) {
        switch pagesInfo.iconStatus {
        case .idle:
            handleIdle(cursorLocation: cursorLocation, pagesInfo: pagesInfo)
        case let .holding(_, location, item):
            handleHolding(cursorLocation: cursorLocation, holdingPosition: location, item: item, pagesInfo: pagesInfo)
        case let .dragging(_, item):
            handleDraggingItem(cursorLocation: cursorLocation, item: item, pagesInfo: pagesInfo, onDragOutFold: onDragOutFold)
            break
        case .back:
            break
        }
    }

    /// 处理拖动结束（返回是否需要播放启动动画和应用信息）
    func handleDragEnded(
        startTime: Date?,
        pagesInfo: PagesInfo,
        cursorLocation: CGPoint,
        onLaunchApp: (AppInfo) -> Void,
        onOpenCloseFolder: (AppFolder?) -> Void,
        onSaveLayout: @escaping () -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        switch pagesInfo.iconStatus {
        case .idle:
            let gridType = detectDragRegion(dragLocation: cursorLocation)
            let isItemGrid = if case .item = gridType { true } else { false }

            // 打开文件夹情况下，若点击文件夹之外的范围则关闭文件夹
            if pagesInfo.isInFolder,
               !isInFolderRect(point: cursorLocation) {
                onOpenCloseFolder(nil)
                return
            } else {
                // 非打开文件夹情况下下，若点击非item区域则dismiss
                if !isItemGrid {
                    onDismiss?()
                    return
                }
            }
            break
        case let .holding(date, _, item):
          

            switch item {
            case let .app(appInfo):
                if isQuickClick(startTime: date) {
                    onLaunchApp(appInfo)
                }
                pagesInfo.iconStatus = .idle
            case let .folder(appFolder):
                if isQuickClick(startTime: date) {
                    onOpenCloseFolder(appFolder)
                }
                pagesInfo.iconStatus = .idle
            case .placeholder:
                break
            }

        case let .dragging(_, item):
            enddragging(item: item, pagesInfo: pagesInfo, onSaveLayout: onSaveLayout)
        case .back:
            pagesInfo.iconStatus = .idle
            break
        }
    }

    /// 结束拖动，应用重排序
    func enddragging(item: LaunchpadItem, pagesInfo: PagesInfo, onSaveLayout: @escaping () -> Void) {
        cancelReorderDelay()

        // 有合并id则执行合并操作
        if let mergeTarget {
            mergeItems(item: item, target: mergeTarget, pagesInfo: pagesInfo, onSaveLayout: onSaveLayout)
            completeSwapItems(pagesInfo: pagesInfo)
            onSaveLayout()
        } else {
            // 没有合并id则插入本页：
            // 有占位符则插入占位符处，否则插入本页最后

            let curPage = pagesInfo.curPage

            if let phIndexInCurPage = findCurPagePlaceholder(pagesInfo: pagesInfo) {
                // 有占位符则插入到占位符的地方
                playIconBackAnimation(itemIndex: phIndexInCurPage, item: item, pagesInfo: pagesInfo) {
                    pagesInfo.pages[curPage][phIndexInCurPage] = item
                    onSaveLayout()
                }
            } else {
                // 没有占位符则插入占位符到本页末尾
                insertItemToCurPageEnd(.placeholder(UUID()), pagesInfo: pagesInfo)
                let index = pagesInfo.pages[curPage].count - 1
                playIconBackAnimation(itemIndex: index, item: item, pagesInfo: pagesInfo) {
                    // 动画完成后替换占位符
                    pagesInfo.pages[curPage][index] = item
                    onSaveLayout()
                }
            }
        }
    }

    /// 图标归位动画
    private func playIconBackAnimation(itemIndex: Int, item: LaunchpadItem, pagesInfo: PagesInfo, onComplete: @escaping () -> Void) {
        guard var backPosition = gridManager.getItemPosition(index: itemIndex) else {
            pagesInfo.iconStatus = .back(.zero, item)
            return
        }

        let offsetX: CGFloat = GridLocationManager.ICON_SIZE / 2
        let offsetY: CGFloat = (GridLocationManager.ICON_SIZE + GridLocationManager.ITEM_NAME_HEIGHT) / 2
        backPosition = .init(x: backPosition.x + offsetX, y: backPosition.y + offsetY)

        withAnimation(.timingCurve(0.25, 0.1, 0.25, 1.0, duration: 0.25)) {
            pagesInfo.iconStatus = .back(backPosition, item)
        } completion: {
            onComplete()

            self.completeSwapItems(pagesInfo: pagesInfo)
        }
    }

    /// 查找当前拖动项对应的占位符，返回(页, 页内索引)
    private func findCurPagePlaceholder(pagesInfo: PagesInfo) -> Int? {
        guard pagesInfo.curPage >= 0,
              pagesInfo.curPage < pagesInfo.pages.count
        else {
            return nil
        }

        return pagesInfo.pages[pagesInfo.curPage].firstIndex(where: { $0.isPlaceholder })
    }

    /// 判断是否为快速点击
    func isQuickClick(startTime: Date?) -> Bool {
        guard let startTime = startTime else { return false }
        let timeInterval = Date().timeIntervalSince(startTime)

        return timeInterval < 0.3
    }

    /// 完成app/文件夹换位
    func completeSwapItems(pagesInfo: PagesInfo) {
        pagesInfo.iconStatus = .idle
        dragItemOffset = .zero
        clearMergeStateIfNeeded()

        // 清理让位延迟计时器
        cancelReorderDelay()
    }

    private func mergeItems(item: LaunchpadItem, target: LaunchpadItem, pagesInfo: PagesInfo, onSaveLayout: () -> Void) {
        // 操作当前页之前，确保 curPage 有效，避免数组越界
        guard pagesInfo.curPage >= 0,
              pagesInfo.curPage < pagesInfo.pages.count
        else {
            return
        }

        if case let .app(appInfo) = item {
            switch target {
            case let .app(targetApp):
                let currentPage = pagesInfo.curPage
                let folder = mergeTowApps(app: appInfo, targetApp: targetApp)
                if let phIndex = pagesInfo.pages[currentPage].firstIndex(where: { $0.isPlaceholder }),
                   let targetIndex = pagesInfo.pages[currentPage].firstIndex(where: { $0.id == target.id }) {
                    pagesInfo.pages[currentPage][targetIndex] = folder
                    pagesInfo.pages[currentPage].remove(at: phIndex)
                }

            case let .folder(folder):
                let currentPage = pagesInfo.curPage
                // app插入到文件夹 - 插入到最后一页的最后位置
                if let folderIndex = pagesInfo.pages[currentPage].firstIndex(where: { $0.id == folder.id }),
                   case let .app(appInfo) = item {
                    var tempFolder = folder

                    if tempFolder.apps.isEmpty {
                        // 如果文件夹没有任何页面，创建一个新页面并添加应用
                        tempFolder.apps = [[appInfo]]
                    } else {
                        // 获取最后一页
                        var lastPage = tempFolder.apps.last!

                        if lastPage.count < itemCountPerPage() {
                            // 如果最后一页未满，直接添加到最后一页面
                            lastPage.append(appInfo)
                            // 更新最后一页
                            tempFolder.apps[tempFolder.apps.count - 1] = lastPage
                        } else {
                            // 如果最后一页已满，创建一个新页面并添加应用
                            let newPage = [appInfo] // 创建一个新页面（数组）包含这个应用
                            tempFolder.apps.append(newPage) // 将新页面添加到文件夹的页面数组中
                        }
                    }

                    // 这里使用新的id，触发ui刷新
                    let newFolder: AppFolder = .init(name: tempFolder.name, apps: tempFolder.apps)

                    pagesInfo.pages[currentPage][folderIndex] = .folder(newFolder)
                }
                // 删除本页的占位符
                if let phIndex = pagesInfo.pages[currentPage].firstIndex(where: { $0.isPlaceholder }) {
                    pagesInfo.pages[currentPage].remove(at: phIndex)
                }

            case .placeholder:
                break
            }
        }
    }

    /// 合并两个app成文件夹
    private func mergeTowApps(app: AppInfo, targetApp: AppInfo) -> LaunchpadItem {
        // 创建包含两个应用的数组
        let apps = [app, targetApp]

        // 直接创建一个只包含一页的二维数组
        let appsPages: [[AppInfo]] = [apps]

        let folder: AppFolder = .init(name: app.name, apps: appsPages)
        let item: LaunchpadItem = .folder(folder)
        return item
    }

    private func handleIdle(cursorLocation: CGPoint, pagesInfo: PagesInfo) {
        let detectedGrid = detectDragRegion(dragLocation: cursorLocation)
        if case let .item(index) = detectedGrid,
           let item = pagesInfo.getCurPageItemByIndex(index: index) {
            pagesInfo.iconStatus = .holding(Date(), cursorLocation, item)
        }
    }

    private func handleHolding(cursorLocation: CGPoint, holdingPosition: CGPoint, item: LaunchpadItem, pagesInfo: PagesInfo) {
        let distance = sqrt(pow(cursorLocation.x - holdingPosition.x, 2) + pow(cursorLocation.y - holdingPosition.y, 2))
        if distance >= 1,
           let itemOriginLocation = gridManager.getItemOriginPoint(position: cursorLocation) {
            setDragItemOffset(cursorLocation: cursorLocation, itemLocation: itemOriginLocation)

            let offsetPosition: CGPoint = .init(x: cursorLocation.x - dragItemOffset.x, y: cursorLocation.y - dragItemOffset.y)

            pagesInfo.iconStatus = .dragging(offsetPosition, item)

            if let index = gridManager.getItemIndexByPositino(position: cursorLocation) {
                convertItemToPlaceholder(indexInCurPage: index, id: item.id, pagesInfo: pagesInfo)
            }
        }
    }

    private func setDragItemOffset(cursorLocation: CGPoint, itemLocation: CGPoint) {
        let offsetX = cursorLocation.x - itemLocation.x - GridLocationManager.ICON_SIZE / 2
        let offsetY = cursorLocation.y - itemLocation.y - (GridLocationManager.ICON_SIZE + GridLocationManager.ITEM_NAME_HEIGHT) / 2
        dragItemOffset = .init(x: offsetX, y: offsetY)
    }

    private func convertItemToPlaceholder(indexInCurPage: Int, id: UUID, pagesInfo: PagesInfo) {
        guard pagesInfo.curPage >= 0,
              pagesInfo.curPage < pagesInfo.pages.count,
              indexInCurPage >= 0,
              indexInCurPage < pagesInfo.pages[pagesInfo.curPage].count
        else {
            return
        }
        pagesInfo.pages[pagesInfo.curPage][indexInCurPage] = .placeholder(UUID())
    }

    /// 更新拖动位置（简化版：只更新位置，不处理让位、补位、合并）
    /// 所有的让位、补位、合并逻辑由 DebugGridOverlay 中的区域检测方法触发
    func handleDraggingItem(
        cursorLocation: CGPoint,
        item: LaunchpadItem,
        pagesInfo: PagesInfo,
        onDragOutFold: (() -> Void)? = nil
    ) {
        let offsetLocation: CGPoint = .init(x: cursorLocation.x - dragItemOffset.x, y: cursorLocation.y - dragItemOffset.y)
        pagesInfo.iconStatus = .dragging(offsetLocation, item)

        if pagesInfo.isInFolder,
           !isInFolderRect(point: offsetLocation) {
            onDragOutFold?()
        }

        let detectedGrid = detectDragRegion(dragLocation: offsetLocation)

        switch detectedGrid {
        case .prePage:
            // 左边切页区域
            handleLeftEdgeDetected(pagesInfo: pagesInfo)
        case .nextPage:
            // 右边切页区域
            handleRightEdgeDetected(pagesInfo: pagesInfo)
        case let .rowHeader(index):
            // 行头空间：行头延伸区域
            handleHeadDetected(index: index, pagesInfo: pagesInfo)
        case let .rowTail(index):
            // 行尾空间：行尾延伸区域
            handleTailDetected(index: index, pagesInfo: pagesInfo)
        case let .item(index):
            handleItemDetected(index: index, pagesInfo: pagesInfo)
        case let .spacing(leftIndex, rightIndex):
            handleSpacingGridDetected(leftIndex: leftIndex, rightIndex: rightIndex, pagesInfo: pagesInfo)
        case .empty:
            handleEmptyAreaDetected()
        }
    }

    private func isInFolderRect(point: CGPoint) -> Bool {
        return gridManager.folderRect.contains(point)
    }

    /// 检测坐标位置属于哪个区域
    private func detectDragRegion(dragLocation: CGPoint) -> GridType {
        gridManager.getGridTypeByPoint(for: dragLocation)
    }

    /// 处理左边换页区域
    private func handleLeftEdgeDetected(pagesInfo: PagesInfo) {
        switchPage(isLeft: true, pagesInfo: pagesInfo)
    }

    /// 处理右边换页区域
    private func handleRightEdgeDetected(pagesInfo: PagesInfo) {
        switchPage(isLeft: false, pagesInfo: pagesInfo)
    }

    /// 处理区域3头部检测（行头延伸区域 - 让位到行首）
    /// - Parameter index: 对应旁边的item index
    func handleHeadDetected(index: Int, pagesInfo: PagesInfo) {
        clearMergeStateIfNeeded()

        // 🔑 取消区域2的倒计时（进入区域3时，区域2的倒计时应该取消）
        cancelReorderDelay()

        let iconStatus = pagesInfo.iconStatus
        // 使用通用倒计时，与区域2行为一致：停留一定时间再触发让位
        startDelayedRegionAction(expectedGrid: .rowHeader(index), iconStatus: iconStatus) { [weak self] in
            guard let self = self else { return }
            moveOrInsertPlaceholder(at: index, pagesInfo: pagesInfo)
        }
    }

    /// 处理区域3尾部检测（行尾延伸区域 - 让位到行尾）
    /// - Parameter row: 对应旁边的item index
    func handleTailDetected(index: Int, pagesInfo: PagesInfo) {
        clearMergeStateIfNeeded()

        // 🔑 取消区域2的倒计时（进入区域3时，区域2的倒计时应该取消）
        cancelReorderDelay()

        // 让位逻辑：将占位符移动到该行的尾部右侧（等价于在该行最后一个位置之后）
        // 计算页内插入索引：min((row+1)*columns, 当前页items数量)
        let currentPage = pagesInfo.curPage
        guard currentPage >= 0 && currentPage < pagesInfo.pages.count else { return }

        // 若该行左边（本行最后一个位置）已有占位符，则不触发区域3尾逻辑
        if index >= pagesInfo.pages[currentPage].count || pagesInfo.pages[currentPage][index].isPlaceholder {
            return
        }

        // 与区域2/区域3-头一致：使用通用延时触发，避免抖动
        startDelayedRegionAction(expectedGrid: .rowTail(index), iconStatus: pagesInfo.iconStatus) { [weak self] in
            guard let self = self else { return }

            moveOrInsertPlaceholder(at: index, pagesInfo: pagesInfo)
        }
    }

    /// 处理进入区域2的逻辑
    private func handleSpacingGridDetected(leftIndex: Int, rightIndex: Int, pagesInfo: PagesInfo) {
        // 🔑 清除合并状态（非区域1，取消合并高亮）
        clearMergeStateIfNeeded()

        guard pagesInfo.curPage >= 0 && pagesInfo.curPage < pagesInfo.pages.count else {
            return
        }

        let currentPageItems = pagesInfo.pages[pagesInfo.curPage]

        // 🔑 检查 leftIndex 位置是否有占位符
        if leftIndex < currentPageItems.count {
            let leftItem = currentPageItems[leftIndex]
            if case .placeholder = leftItem {
                Logger.debug("⏸️ [区域2] leftIndex位置是占位符，不触发让位")
                return
            }
        }

        // 🔑 检查 rightIndex 位置是否有占位符
        if rightIndex < currentPageItems.count {
            let rightItem = currentPageItems[rightIndex]
            if case .placeholder = rightItem {
                Logger.debug("⏸️ [区域2] rightIndex位置是占位符，不触发让位")
                return
            }
        }

        // 通用倒计时：区域2
        startDelayedRegionAction(expectedGrid: .spacing(leftIndex, rightIndex), iconStatus: pagesInfo.iconStatus) { [weak self] in
            guard let self = self else { return }
            self.generateSpacingRearrange(leftIndex: leftIndex, rightIndex: rightIndex, pagesInfo: pagesInfo)
        }
    }

    /// 生成spacing区域的app重排序
    private func generateSpacingRearrange(leftIndex: Int, rightIndex: Int, pagesInfo: PagesInfo) {
        let pages = pagesInfo.pages
        // 查找占位符
        if let phIndex = pages[pagesInfo.curPage].firstIndex(where: { $0.isPlaceholder }) {
            if phIndex <= leftIndex {
                moveOrInsertPlaceholder(at: leftIndex, pagesInfo: pagesInfo)
            } else {
                moveOrInsertPlaceholder(at: rightIndex, pagesInfo: pagesInfo)
            }
        } else {
            insertItemToCurPageEnd(.placeholder(UUID()), pagesInfo: pagesInfo)
        }
    }

    private func switchPage(isLeft: Bool, pagesInfo: PagesInfo, delay: CGFloat = 1) {
        if isLeft {
            // 向左翻页：当前页必须大于 0，才有上一页
            guard pagesInfo.curPage > 0 else { return }
        } else {
            // 向右翻页：当前页必须小于 pages.count - 1，才有下一页
            guard pagesInfo.curPage < pagesInfo.pages.count - 1 else { return }
        }

        cancelReorderDelay()

        let nanos = UInt64(0.5 * 1000000000)

        reorderDelayTimer = Task { @MainActor in
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }

            if isLeft {
                previousPage(pagesInfo: pagesInfo)
            } else {
                nextPage(pagesInfo: pagesInfo)
            }

            // 切页后光标应该还在原处，开始倒计时下一次切页
            // 若光标离开切页区，会暂停reorderDelayTimer
            switchPage(isLeft: isLeft, pagesInfo: pagesInfo, delay: 1) // 因为换页有动画时间，所以这里稍微延迟
        }
    }

    /// 取消倒计时
    private func cancelReorderDelay() {
        Logger.debug("reorderDelayTimer cancelReorderDelay")
        reorderDelayTimer?.cancel()
        reorderDelayTimer = nil
    }

    /// 上一页
    func previousPage(pagesInfo: PagesInfo) {
        removePlaceholder(pagesInfo: pagesInfo)
        if pagesInfo.curPage > 0 {
            pagesInfo.curPage -= 1
        }
    }

    // 清理占位符
    private func removePlaceholder(pagesInfo: PagesInfo) {
        let newPages = pagesInfo.pages.map { page in
            page.filter { $0.isPlaceholder == false }
        }

        pagesInfo.pages = newPages
    }

    /// 下一页
    func nextPage(pagesInfo: PagesInfo) {
        removePlaceholder(pagesInfo: pagesInfo)

        let totalPages = pagesInfo.pages.count

        if case .dragging = pagesInfo.iconStatus {
            // 当前是拖拽状态
            if pagesInfo.curPage == totalPages - 1 {
                // 当前是最后一页

                if pagesInfo.pages[pagesInfo.curPage].isEmpty {
                    // 最后一页为空 不允许新增页
                    return
                } else {
                    // 最后一页有多个 App，正常跳转（或新增页？你原逻辑是：如果非空就新增页）
                    if !pagesInfo.pages[pagesInfo.curPage].isEmpty {
                        pagesInfo.pages.append([])
                    }
                    pagesInfo.curPage += 1
                }
            } else {
                // 不是最后一页，直接跳转下一页
                pagesInfo.curPage += 1
            }
        } else {
            // 不是拖拽状态，正常逻辑：如果不是最后一页，就跳转
            if pagesInfo.curPage < totalPages - 1 {
                pagesInfo.curPage += 1
            }
        }
    }

    /// 清除合并状态（转换回 dragging 状态）
    /// 用于在非区域1的地方取消合并高亮
    private func clearMergeStateIfNeeded() {
        if mergeTarget != nil {
            mergeTarget = nil
        }
    }

    /// 处理空白区域检测（网格外）
    private func handleEmptyAreaDetected() {
        // 🔑 清除合并状态（非区域1，取消合并高亮）
        clearMergeStateIfNeeded()

        // 取消区域2的倒计时
        cancelReorderDelay()
    }

    /// 在当前页面的指定索引位置，确保有一个占位符。
    /// 如果当前页已有占位符，则将其移动到该位置（补位）；
    /// 如果当前页没有占位符：
    ///     - 且当前页未满，则插入一个新的占位符到指定 index；
    ///     - 且当前页已满，则通过通用插入逻辑（自动溢出）插入占位符到目标 index 或最后。
    ///
    /// - Parameter itemIndex: 希望占位符所在的页内索引位置
    private func moveOrInsertPlaceholder(at itemIndex: Int, pagesInfo: PagesInfo) {
        let currentPage = pagesInfo.curPage
        // 先检查当前页是否已经有占位符
        if let phIndex = pagesInfo.pages[currentPage].firstIndex(where: { $0.isPlaceholder }) {
            // 如果已有占位符，直接移动它到目标位置（补位）
            let placeholder = pagesInfo.pages[currentPage][phIndex]
            pagesInfo.pages[currentPage].remove(at: phIndex)
            let safeIndex = min(itemIndex, pagesInfo.pages[currentPage].count)
            pagesInfo.pages[currentPage].insert(placeholder, at: safeIndex)
        } else {
            // 如果没有占位符，则尝试插入一个新的占位符到页面最后
            insertItemToCurPageEnd(.placeholder(UUID()), pagesInfo: pagesInfo)
        }
    }

    /// 将指定的 item 插入到当前页（currentPage）的最后位置。
    /// 如果当前页已满，则将当前页的最后一个 item 移到下一页的头部；
    /// 如果下一页也满了，继续把它的最后一个 item 往下页头部移动，以此类推，
    /// 直到腾出当前页的最后一个位置，然后插入该 item。
    ///
    /// - Parameter item: 要插入的 LaunchpadItem
    private func insertItemToCurPageEnd(_ item: LaunchpadItem, pagesInfo: PagesInfo) {
        var updatedPages = pagesInfo.pages

        let targetPage = pagesInfo.curPage

        var pageItems = updatedPages[targetPage]

        // 2. 如果当前页没满，直接插入到末尾
        if pageItems.count < itemCountPerPage() {
            pageItems.append(item)
            updatedPages[targetPage] = pageItems
        } else {
            // 3. 当前页已满，需要腾出最后一个位置
            // 循环处理：把当前页以及后续每一页的最后一个 item 往后页头部移动
            var currentPageIndex = targetPage

            while currentPageIndex < updatedPages.count && updatedPages[currentPageIndex].count >= itemCountPerPage() {
                // 当前页已满，把最后一个 item 移到下一页的头部
                if let lastItem = updatedPages[currentPageIndex].popLast() {
                    let nextPageIndex = currentPageIndex + 1

                    if nextPageIndex >= updatedPages.count {
                        // 下一页不存在，创建新页并插入 lastItem
                        updatedPages.append([lastItem])
                    } else {
                        var nextPageItems = updatedPages[nextPageIndex]
                        nextPageItems.insert(lastItem, at: 0)
                        updatedPages[nextPageIndex] = nextPageItems
                    }
                }

                // 继续处理下一页（往前腾空间）
                currentPageIndex += 1
            }

            // 4. 此时，currentPageIndex 可能是：
            //    - 腾出空间的那一页（可能是原 targetPage，也可能是往后某页）
            //    - 或者已经到达末尾，我们需要插入到原 targetPage（如果腾出了）

            // 再次检查：最终目标页是否满了（有可能在循环中被处理过）
            var finalPageItems = updatedPages[targetPage]
            if finalPageItems.count < itemCountPerPage() {
                finalPageItems.append(item)
                updatedPages[targetPage] = finalPageItems
            } else {
                // 理论上不应该走到这里，因为前面的循环已经腾出空间了
                // 如果还是满了，我们强行把最后一个 item 移到下一页，然后插入
                if let lastItem = finalPageItems.popLast() {
                    let nextPageIndex = targetPage + 1
                    if nextPageIndex >= updatedPages.count {
                        updatedPages.append([lastItem])
                    } else {
                        var nextPageItems = updatedPages[nextPageIndex]
                        nextPageItems.insert(lastItem, at: 0)
                        updatedPages[nextPageIndex] = nextPageItems
                    }

                    finalPageItems.append(item)
                    updatedPages[targetPage] = finalPageItems
                }
            }
        }

        // 5. 最后，统一更新页面数据
        pagesInfo.pages = updatedPages
    }

    /// 处理区域1检测（图标交互区域 - 合并）
    /// - Parameter index: 目标位置的索引（当前页内的网格索引，0-based，对应 displayPages[currentPage] 的位置）
    func handleItemDetected(index: Int, pagesInfo: PagesInfo) {
        // 🔑 取消区域2的倒计时
        cancelReorderDelay()

        guard pagesInfo.parentFolder == nil else { return }

        let currentPage = pagesInfo.curPage

        guard currentPage >= 0 && currentPage < pagesInfo.pages.count else {
            Logger.warning("❌ [区域1] 当前页索引越界: \(currentPage), 总页数=\(pagesInfo.pages.count)", category: LogCategory.viewModel)
            return
        }

        let currentPageItems = pagesInfo.pages[currentPage]

        // 🔑 关键修复：index 是网格索引（0 到 rows*columns-1），但 currentPageItems 是实际 items 数组
        // 在 PageContentView 中，items 通过 enumerated() 渲染，数组索引对应网格位置
        // 但如果数组长度小于网格容量，需要检查边界
        guard index >= 0 && index < itemCountPerPage() else {
            Logger.warning("❌ [区域1] 网格索引越界: 网格索引=\(index), 每页容量=\(itemCountPerPage())", category: LogCategory.viewModel)
            return
        }

        // 🔑 如果 index 超出 currentPageItems 的范围，说明该网格位置是空的（没有占位符）
        // 这种情况下不应该触发区域1检测，但为了安全起见，我们检查一下
        guard index < currentPageItems.count else {
            Logger.warning("⚠️ [区域1] 网格索引超出当前页items数量: 网格索引=\(index), 当前页items数量=\(currentPageItems.count)", category: LogCategory.viewModel)
            // 如果该位置是空的，不触发任何操作
            return
        }

        // 只有拖动的是app才能合并
        if case let .dragging(_, item) = pagesInfo.iconStatus,
           case .app = item {
            let targetItem = currentPageItems[index]
            switch targetItem {
            case .app, .folder:
                mergeTarget = targetItem
            case .placeholder:
                break
            }
        }
    }

    private func itemCountPerPage() -> Int {
        return gridManager.numberOfRows * gridManager.numberOfColumns
    }

    /// 通用：为指定区域启动倒计时，超时且仍在该区域则执行 action
    private func startDelayedRegionAction(expectedGrid: GridType, iconStatus: IconStatus, delaySeconds: Double = 0.1, action: @escaping @MainActor () -> Void) {
        cancelReorderDelay()

        // 启动新计时
        let nanos = UInt64(delaySeconds * 1000000000)
        reorderDelayTimer = Task { @MainActor in
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else {
                Logger.debug("❌ [区域倒计时] 已取消")
                return
            }

            if case let .dragging(cGPoint, _) = iconStatus {
                let current = detectDragRegion(dragLocation: cGPoint)
                if areGridTypesEqual(current, expectedGrid) {
                    Logger.debug("✅ [区域倒计时] 触发 action: \(expectedGrid)")
                    action()
                } else {
                    Logger.debug("🚫 [区域倒计时] 区域已变化，当前=\(current)，期望=\(expectedGrid)")
                }
            }
        }
        Logger.debug("   ✅ 倒计时已启动（\(String(format: "%.1f", delaySeconds))s）")
    }

    /// 判断两个拖动区域是否相同（含关联值）
    func areGridTypesEqual(_ a: GridType, _ b: GridType) -> Bool {
        switch (a, b) {
        case (.prePage, .prePage),
             (.nextPage, .nextPage),
             (.empty, .empty):
            return true
        case let (.rowHeader(aVal), .rowHeader(bVal)):
            return aVal == bVal
        case let (.rowTail(aVal), .rowTail(bVal)):
            return aVal == bVal
        case let (.item(aVal), .item(bVal)):
            return aVal == bVal
        case let (.spacing(a1, a2), .spacing(b1, b2)):
            return a1 == b1 && a2 == b2
        default:
            return false
        }
    }
}
