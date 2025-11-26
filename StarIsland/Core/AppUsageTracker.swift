//
//  AppUsageTracker.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/11/14.
//

import Foundation

/// 应用使用统计追踪器（单例）
class AppUsageTracker {
    static let shared = AppUsageTracker()
    
    private var usageStats: [UUID: AppUsageStats] = [:]
    
    private init() {
        loadUsageStats()
    }
    
    /// 记录应用使用
    func recordAppUsage(_ appId: UUID) {
        var stats = usageStats[appId] ?? AppUsageStats(id: appId)
        let oldCount = stats.useCount
        stats.recordUsage()
        usageStats[appId] = stats
        saveUsageStats()
        
        // 验证保存是否成功
        loadUsageStats() // 重新加载验证
        if let savedStats = usageStats[appId], savedStats.useCount == oldCount + 1 {
            // 保存成功
        } else {
            print("❌ [AppUsageTracker] 保存失败! appId=\(appId.uuidString.prefix(8)), 期望次数=\(oldCount + 1), 实际次数=\(usageStats[appId]?.useCount ?? -1)")
        }
    }
    
    /// 获取使用统计
    func getUsageStats(for appId: UUID) -> AppUsageStats? {
        return usageStats[appId]
    }
    
    /// 获取所有使用统计
    func getAllUsageStats() -> [UUID: AppUsageStats] {
        // 重新加载一次，确保获取最新数据
        loadUsageStats()
        return usageStats
    }
    
    // MARK: - 持久化
    
    private func getUsageStatsDefaults() -> UserDefaults {
        return UserDefaults.standard
    }
    
    /// 加载使用统计
    private func loadUsageStats() {
        let defaults = getUsageStatsDefaults()
        
        guard let data = defaults.data(forKey: "AppUsageStats") else {
            usageStats = [:]
            return
        }
        
        let decoder = JSONDecoder()
        do {
            let statsArray = try decoder.decode([AppUsageStats].self, from: data)
            usageStats = Dictionary(uniqueKeysWithValues: statsArray.map { ($0.id, $0) })
        } catch {
            print("❌ 解码使用统计失败: \(error)")
            usageStats = [:]
        }
    }
    
    /// 保存使用统计
    private func saveUsageStats() {
        let defaults = getUsageStatsDefaults()
        let encoder = JSONEncoder()
        
        do {
            let statsArray = Array(usageStats.values)
            let data = try encoder.encode(statsArray)
            defaults.set(data, forKey: "AppUsageStats")
            defaults.synchronize()
        } catch {
            print("❌ 保存使用统计失败: \(error)")
        }
    }
}

