//
//  GridLocationManager.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/13.
//
//
//  GridLocationManager.swift
//

import AppKit
import CoreGraphics
import Foundation

/// 网格布局与拖拽区域逻辑管理器
@Observable
final class GridLocationManager {
    static let ICON_SIZE: CGFloat = 80
    static let ITEM_NAME_HEIGHT: CGFloat = 25

    // MARK: - 📐 静态常量（窗口 / 网格 / 图标 / 间距等）

    /// 参考窗口大小（比如屏幕 bounds，可动态获取或使用默认值）
    var windowSize: CGSize = .zero

    /// 网格占窗口比例
    let gridWRatio: CGFloat = 0.85
    let gridHRatio: CGFloat = 0.7

    /// 每个 App 图标固定大小
    static let iconSize: CGSize = CGSize(width: ICON_SIZE, height: ICON_SIZE)

    /// 左右边缘翻页区域宽度（左右一致）
    let edgeWidth: CGFloat = ICON_SIZE / 2

    /// 每行行头/行尾的额外间隔
    static let rowEdgeSpacing: CGFloat = ICON_SIZE

    // MARK: - ⚙️ 可配置参数（建议通过初始化传入，或定义为常量）

    /// 网格的行数
    let numberOfRows: Int = 7

    /// 网格的列数
    let numberOfColumns: Int = 9

    /// 图标之间的水平间距（可选，如未传入则自动计算）
    var itemSpacing: CGFloat = .zero

    /// 图标之间的垂直间距（可选，如未传入则自动计算）1280 - 320
    var interRowSpacing: CGFloat = .zero

    var hasInit: Bool = false

    var gridInfoList: [GridInfo] = []

    /// app网格左上角起点
    var gridOriginPoint: CGPoint = .zero

    /// 文件夹范围
    var folderRect: CGRect {
        return .init(
            x: windowSize.width * (1.0 - gridWRatio) / 2 + Self.ICON_SIZE / 2,
            y: windowSize.height * (1.0 - gridHRatio) / 2 - Self.ICON_SIZE,
            width: windowSize.width * gridWRatio - Self.ICON_SIZE,
            height: windowSize.height * gridHRatio + Self.ICON_SIZE * 2
        )
    }

    init() {
        let screen = NSScreen.main
        let width = screen?.frame.width ?? 1920
        let height = screen?.frame.height ?? 1080

        initParameter(windowSize: .init(width: width, height: height))
    }

    func initParameter(windowSize: CGSize) {
        self.windowSize = windowSize
        interRowSpacing = CGFloat((windowSize.height * gridHRatio) - (CGFloat(numberOfRows) * Self.ICON_SIZE)) / CGFloat(numberOfRows - 1)

        let gridWidth = (windowSize.width * gridWRatio)
        let gridWidthWithoutPadding = gridWidth - Self.ICON_SIZE * 2
        itemSpacing = (gridWidthWithoutPadding - Self.ICON_SIZE * CGFloat(numberOfColumns)) / CGFloat(numberOfColumns - 1)

        let ox: CGFloat = windowSize.width * (1.0 - gridWRatio) / 2
        let oy: CGFloat = windowSize.height * (1.0 - gridHRatio) / 2.5
        gridOriginPoint = .init(x: ox, y: oy)

        buildGridInfoList()

        hasInit = true
    }

    /// 根据全局坐标点，返回当前点所处的拖拽区域类型
    /// - Parameter globalPoint: 全局坐标点（例如在窗口中的坐标）
    /// - Returns: 对应的 DragRegion 枚举值
    func getGridTypeByPoint(for globalPoint: CGPoint) -> GridType {
        let expendWidth = Self.ICON_SIZE / 2

        let grid = gridInfoList.first { grid in

            var fixRect = grid.rect
            // 边缘类型的坐标需要扩展一个icon的宽度

            if case .prePage = grid.gridType {
                fixRect = .init(x: grid.rect.minX - expendWidth, y: grid.rect.minY, width: grid.rect.width + expendWidth, height: grid.rect.height)
            } else if case .nextPage = grid.gridType {
                fixRect = .init(x: grid.rect.minX, y: grid.rect.minY, width: grid.rect.width + expendWidth, height: grid.rect.height)
            }

            return fixRect.contains(globalPoint)
        }

        if let grid {
            return grid.gridType
        } else {
            return .empty
        }
    }

    private func buildGridInfoList() {
        gridInfoList.removeAll()
        // 上一页区域
        let prePage = GridInfo(gridType: .prePage, rect: .init(x: 0, y: 0, width: edgeWidth, height: windowSize.height))
        gridInfoList.append(prePage)
        // 下一页区域
        let nextPage = GridInfo(gridType: .nextPage, rect: .init(x: windowSize.width - edgeWidth, y: 0, width: edgeWidth, height: windowSize.height))
        gridInfoList.append(nextPage)

        // item
        gridInfoList.append(contentsOf: getItemGridInfoList())
        // 头尾格子
        gridInfoList.append(contentsOf: getHeaderTailGridInfoList())
        // item横向之间的格子
        gridInfoList.append(contentsOf: getItemHSpacingGridInfoList())
    }

    private(set) var itemGridInfoList: [GridInfo] = []

    private func getItemGridInfoList() -> [GridInfo] {
        var list: [GridInfo] = []

        // 边缘开始x位置
        let appStartX: CGFloat = gridOriginPoint.x + GridLocationManager.ICON_SIZE

        for row in 0 ..< numberOfRows {
            for col in 0 ..< numberOfColumns {
                let x: CGFloat = appStartX + CGFloat(col) * (GridLocationManager.ICON_SIZE + itemSpacing)
                let y: CGFloat = gridOriginPoint.y + CGFloat(row) * (GridLocationManager.ICON_SIZE + interRowSpacing)

                let index = row * numberOfColumns + col
                let item = GridInfo(gridType: .item(index), rect: .init(x: x, y: y, width: Self.ICON_SIZE, height: Self.ICON_SIZE))
                list.append(item)
            }
        }

        itemGridInfoList = list

        return itemGridInfoList
    }

    /// 通过下标获取对应网格的左上角坐标
    func getItemPosition(index: Int) -> CGPoint? {
        guard index >= 0, index < itemGridInfoList.count else {
            return nil
        }
        let rect = itemGridInfoList[index].rect
        return .init(x: rect.minX, y: rect.minY)
    }

    private func getItemHSpacingGridInfoList() -> [GridInfo] {
        var list: [GridInfo] = []

        // 第一行第一个开始位置
        let appStartX: CGFloat = gridOriginPoint.x + GridLocationManager.ICON_SIZE * 2
        let appStartY: CGFloat = gridOriginPoint.y

        for row in 0 ..< numberOfRows {
            for col in 0 ..< numberOfColumns - 1 {
                let x: CGFloat = appStartX + CGFloat(col) * (GridLocationManager.ICON_SIZE + itemSpacing)
                let y: CGFloat = appStartY + CGFloat(row) * (GridLocationManager.ICON_SIZE + interRowSpacing)

                let leftIndex = row * numberOfColumns + col
                let rightIndex = leftIndex + 1
                let spacing = GridInfo(gridType: .spacing(leftIndex, rightIndex), rect: .init(x: x, y: y, width: itemSpacing, height: Self.ICON_SIZE))
                list.append(spacing)
            }
        }
        return list
    }

    private func getHeaderTailGridInfoList() -> [GridInfo] {
        var list: [GridInfo] = []
        // 行头行位信息
        let leftStartX: CGFloat = gridOriginPoint.x

        let rightStartX = windowSize.width * (1 - (1 - gridWRatio) / 2) - Self.ICON_SIZE
        let startY: CGFloat = gridOriginPoint.y

        for row in 0 ..< numberOfRows {
            let y: CGFloat = startY + CGFloat(row) * (Self.ICON_SIZE + interRowSpacing)

            let head = GridInfo(gridType: .rowHeader(row * numberOfColumns), rect: .init(x: leftStartX, y: y, width: Self.ICON_SIZE, height: Self.ICON_SIZE))
            list.append(head)

            let tailItemIndex = (row + 1) * numberOfColumns - 1
            let tail = GridInfo(gridType: .rowTail(tailItemIndex), rect: .init(x: rightStartX, y: y, width: Self.ICON_SIZE, height: Self.ICON_SIZE))
            list.append(tail)
        }

        return list
    }

    func getItemIndexByPositino(position: CGPoint) -> Int? {
        return itemGridInfoList.firstIndex(where: { $0.rect.contains(position) })
    }

    // 获取item的左上角坐标
    func getItemOriginPoint(position: CGPoint) -> CGPoint? {
        if let index = getItemIndexByPositino(position: position),
           let point = getItemPosition(index: index) {
            return point
        }
        return nil
    }
}

struct GridInfo: Hashable {
    static func == (lhs: GridInfo, rhs: GridInfo) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id) // 用 id 来计算哈希值
    }

    let id = UUID()
    let gridType: GridType
    let rect: CGRect
}

enum GridType {
    case prePage
    case nextPage
    case rowHeader(Int) // 行头区域（紧贴的item Index）
    case rowTail(Int) // 行尾区域（紧贴的item Index）
    case item(Int) // app、文件夹区域(本页item下标)
    case spacing(Int, Int) // item横向之间的间隙（左边item下标、右边item下标）
    case empty

    var content: String {
        switch self {
        case .prePage:
            "上一页"
        case .nextPage:
            "下一页"
        case let .rowHeader(index):
            "头部 \(index)"
        case let .rowTail(index):
            "尾部 \(index)"
        case let .item(index):
            "item \(index)"
        case let .spacing(left, right):
            "spacing \(left) \(right)"
        case .empty:
            "empty"
        }
    }
}
