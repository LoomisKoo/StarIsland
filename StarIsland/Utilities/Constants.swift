//
//  Constants.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/01/XX.
//  Copyright © 2025 StarIsland. All rights reserved.
//
//  应用常量配置
//  集中管理所有硬编码的常量值，包括配置参数、动画参数、颜色主题等
//

import Foundation

/// 应用常量配置枚举
/// 集中管理所有硬编码的常量值，提高代码可维护性
enum AppConstants {
    // MARK: - Bundle 信息
    
    /// Bundle Identifier
    /// 用于通知、UserDefaults 等系统服务
    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.tincom.StarIsland"
    }
    
    // MARK: - 通知名称
    
    /// 通知名称常量
    enum NotificationName {
        /// 显示启动台的通知名称
        static let showLaunchpad = NSNotification.Name("com.tincom.StarIsland.showLaunchpad")
    }
    
    // MARK: - 用户默认设置键
    
    /// UserDefaults 键名常量
    enum UserDefaultsKey {
        /// 启动台布局数据的键名
        static let launchpadLayout = "LaunchpadLayout"
    }
    
    // MARK: - 网格配置
    
    /// 网格布局配置
    enum Grid {
        /// 默认行数
        static let defaultRows = 7
        
        /// 默认列数
        static let defaultColumns = 9
        
        /// 网格占窗口宽度的比例
        static let gridWidthRatio: CGFloat = 0.85
        
        /// 网格占窗口高度的比例
        static let gridHeightRatio: CGFloat = 0.7
    }
    
    // MARK: - 动画配置
    
    /// 动画参数配置
    enum Animation {
        /// 页面切换动画持续时间（秒）
        static let pageTransitionDuration: Double = 0.6
        
        /// 页面切换动画阻尼系数
        static let pageTransitionDamping: Double = 1.0
        
        /// 滚动偏移动画持续时间（秒）
        static let scrollOffsetDuration: Double = 0.35
        
        /// 滚动偏移动画阻尼系数
        static let scrollOffsetDamping: Double = 0.8
        
        /// 图标缩放动画持续时间（秒）
        static let iconScaleDuration: Double = 0.2
        
        /// 图标缩放动画阻尼系数
        static let iconScaleDamping: Double = 0.7
    }
    
    // MARK: - 滚动配置
    
    /// 滚动相关配置
    enum Scroll {
        /// 滚动速度阈值（超过此值触发翻页）
        static let velocityThreshold: CGFloat = 200
        
        /// 滚动时间阈值（秒）
        static let timeThreshold: TimeInterval = 0.1
        
        /// 滚动阻尼系数
        static let dampingFactor: CGFloat = 8.0
        
        /// 边缘滚动阻尼系数
        static let edgeDampingFactor: CGFloat = 0.1
    }
    
    // MARK: - 窗口配置
    
    /// 窗口相关配置
    enum Window {
        /// 默认窗口宽度（像素）
        static let defaultWidth: CGFloat = 1920
        
        /// 默认窗口高度（像素）
        static let defaultHeight: CGFloat = 1080
        
        /// 淡入动画持续时间（秒）
        static let fadeInDuration: Double = 0.2
        
        /// 淡出动画持续时间（秒）
        static let fadeOutDuration: Double = 0.3
        
        /// 缩放动画持续时间（秒）
        static let scaleAnimationDuration: Double = 0.18
    }
    
    // MARK: - 图标配置
    
    /// 图标相关配置
    enum Icon {
        /// 图标预加载数量限制
        static let preloadLimit = 80
        
        /// 图标压缩比例
        static let compressionRatio: CGFloat = 0.75
        
        /// 最小显示缩放比例
        static let minDisplayScale: CGFloat = 1.5
    }
    
    // MARK: - 快捷键
    
    /// 全局快捷键配置
    enum HotKey {
        /// 切换启动台的快捷键键码（⌘L）
        static let toggleLaunchpad: UInt32 = 37
        
        /// 热键签名
        static let signature: OSType = 0x4C4D4B48
        
        /// 热键 ID
        static let id: UInt32 = 1
    }
}

// MARK: - 颜色主题常量

extension AppConstants {
    enum Theme {
        // 背景渐变
        static let backgroundTop = (red: 0.05, green: 0.03, blue: 0.12)
        static let backgroundMiddle1 = (red: 0.10, green: 0.06, blue: 0.20)
        static let backgroundMiddle2 = (red: 0.08, green: 0.12, blue: 0.25)
        static let backgroundBottom = (red: 0.04, green: 0.08, blue: 0.18)
        
        // 搜索栏
        static let searchBarGradient1 = (red: 0.25, green: 0.15, blue: 0.4, opacity: 0.4)
        static let searchBarGradient2 = (red: 0.2, green: 0.12, blue: 0.35, opacity: 0.35)
        static let searchBarStroke1 = (red: 0.6, green: 0.4, blue: 0.8, opacity: 0.6)
        static let searchBarStroke2 = (red: 0.4, green: 0.3, blue: 0.7, opacity: 0.5)
        
        // Tab 选择器
        static let tabSelectedGradient1 = (red: 0.5, green: 0.3, blue: 0.8, opacity: 0.6)
        static let tabSelectedGradient2 = (red: 0.4, green: 0.25, blue: 0.7, opacity: 0.5)
        
        // 指示器
        static let indicatorActive1 = (red: 0.6, green: 0.4, blue: 0.9)
        static let indicatorActive2 = (red: 0.5, green: 0.3, blue: 0.8)
        static let indicatorInactive = (red: 0.4, green: 0.3, blue: 0.6, opacity: 0.5)
    }
}

