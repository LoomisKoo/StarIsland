//
//  AppInfo.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/10/27.
//

import AppKit
import Foundation

// MARK: - AppInfo

struct AppInfo: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var name: String
    var path: String
    var bundleIdentifier: String?
    var iconData: Data?
    var order: Int
    var pageIndex: Int // 记录应用属于第几页

    init(id: UUID = UUID(), name: String, path: String, bundleIdentifier: String? = nil, iconData: Data? = nil, order: Int = 0, pageIndex: Int = 0) {
        self.id = id
        self.name = name
        self.path = path
        self.bundleIdentifier = bundleIdentifier
        self.iconData = iconData
        self.order = order
        self.pageIndex = pageIndex
    }

    static func == (lhs: AppInfo, rhs: AppInfo) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - AppFolder

struct AppFolder: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var apps: [[AppInfo]]
    var order: Int
    var pageIndex: Int // 记录文件夹属于第几页

    init(name: String, apps: [[AppInfo]], order: Int = 0, pageIndex: Int = 0) {
        id = UUID()
        self.name = name
        self.apps = apps
        self.order = order
        self.pageIndex = pageIndex
    }
    
    /// 返回一个新的 AppFolder 实例，其中 id 为新的（默认自动生成），其他属性与当前实例一致
    func withNewId(_ newId: UUID = UUID()) -> AppFolder {
        return AppFolder(
            name: self.name,
            apps: self.apps,
            order: self.order,
            pageIndex: self.pageIndex
        )
    }

    static func == (lhs: AppFolder, rhs: AppFolder) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - LaunchpadItem

enum LaunchpadItem: Identifiable, Codable, Equatable {
    case app(AppInfo)
    case folder(AppFolder)
    case placeholder(UUID) // 拖动时的占位符

    var id: UUID {
        switch self {
        case let .app(app):
            return app.id
        case let .folder(folder):
            return folder.id
        case let .placeholder(id):
            return id
        }
    }

    var order: Int {
        switch self {
        case let .app(app):
            return app.order
        case let .folder(folder):
            return folder.order
        case .placeholder:
            return 0
        }
    }

    var isPlaceholder: Bool {
        if case .placeholder = self {
            return true
        }
        return false
    }

    static func == (lhs: LaunchpadItem, rhs: LaunchpadItem) -> Bool {
        return lhs.id == rhs.id
    }
}
