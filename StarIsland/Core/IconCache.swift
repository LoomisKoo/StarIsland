//
//  IconCache.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/10/27.
//

import Foundation
import AppKit

/// 应用图标缓存管理器
class IconCache {
    static let shared = IconCache()
    
    private var cache: [String: NSImage] = [:]
    private let cacheQueue = DispatchQueue(label: "com.starIsland.iconCache", attributes: .concurrent)
    
    private init() {}
    
    /// 获取缓存的图标
    func getIcon(for appPath: String) -> NSImage? {
        return cacheQueue.sync {
            return cache[appPath]
        }
    }
    
    /// 缓存图标
    func cacheIcon(_ icon: NSImage, for appPath: String) {
        cacheQueue.async(flags: .barrier) {
            self.cache[appPath] = icon
        }
    }
    
    /// 清除缓存
    func clearCache() {
        cacheQueue.async(flags: .barrier) {
            self.cache.removeAll()
        }
    }
    
    /// 获取应用图标（带缓存）
    func loadIcon(for appPath: String) -> NSImage {
        // 检查缓存
        if let cachedIcon = getIcon(for: appPath) {
            return cachedIcon
        }
        
        // 加载图标
        let icon = NSWorkspace.shared.icon(forFile: appPath)
        
        // 缓存图标
        cacheIcon(icon, for: appPath)
        
        return icon
    }
    
    /// 生成小尺寸图标（用于文件夹缩略图）
    /// - Parameters:
    ///   - iconData: 原始图标数据
    ///   - size: 目标尺寸（默认 56，适合 @2x 显示 28pt）
    /// - Returns: 缩小后的高质量图标
    func generateThumbnailIcon(from iconData: Data, size: CGFloat = 56) -> NSImage? {
        guard let sourceImage = NSImage(data: iconData) else {
            return nil
        }
        
        // 创建目标尺寸的图像
        let targetSize = NSSize(width: size, height: size)
        let thumbnailImage = NSImage(size: targetSize)
        
        thumbnailImage.lockFocus()
        
        // 使用高质量插值绘制
        NSGraphicsContext.current?.imageInterpolation = .high
        
        // 绘制缩小的图像
        sourceImage.draw(
            in: NSRect(origin: .zero, size: targetSize),
            from: NSRect(origin: .zero, size: sourceImage.size),
            operation: .copy,
            fraction: 1.0
        )
        
        thumbnailImage.unlockFocus()
        
        return thumbnailImage
    }
}
