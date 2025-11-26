//
//  AppUsageStats.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/11/14.
//

import Foundation

/// 应用使用统计信息
struct AppUsageStats: Codable, Identifiable {
    let id: UUID // 对应 AppInfo.id
    var useCount: Int // 使用次数
    var lastUsedDate: Date // 最后使用时间
    
    init(id: UUID, useCount: Int = 0, lastUsedDate: Date = Date()) {
        self.id = id
        self.useCount = useCount
        self.lastUsedDate = lastUsedDate
    }
    
    /// 记录一次使用
    mutating func recordUsage() {
        useCount += 1
        lastUsedDate = Date()
    }
}

