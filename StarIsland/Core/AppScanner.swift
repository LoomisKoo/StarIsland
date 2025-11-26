//
//  AppScanner.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/10/27.
//

import Foundation
import AppKit
import CommonCrypto

class AppScanner {
    private static let enableDebugLogging = false
    static let shared = AppScanner()
    
    private init() {}
    
    /// 扫描已安装的应用程序
    func scanInstalledApps() -> [AppInfo] {
        var apps: [AppInfo] = []
        
        // 主要应用目录
        let appDirectories = [
            "/Applications",
            "/System/Applications",
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path
        ]
        
        var order = 0
        
        for directory in appDirectories {
            let url = URL(fileURLWithPath: directory)
            
            guard let enumerator = FileManager.default.enumerator(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .isApplicationKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else {
                continue
            }
            
            for case let fileURL as URL in enumerator {
                // 只扫描 .app 文件
                guard fileURL.pathExtension == "app" else { continue }
                
                // 跳过系统工具和隐藏应用
                let fileName = fileURL.lastPathComponent
                if fileName.hasPrefix(".") || isSystemUtility(fileName) {
                    continue
                }
                
                // 获取应用信息
                if let appInfo = getAppInfo(from: fileURL, order: order) {
                    // 检查是否已存在相同名称的应用
                    if let existing = apps.first(where: { $0.name == appInfo.name }) {
                        if AppScanner.enableDebugLogging {
                            print("⚠️ 发现重复应用: \(appInfo.name)")
                            print("   已存在: \(existing.path)")
                            print("   新发现: \(appInfo.path)")
                            print("   bundleID: 已存在=\(existing.bundleIdentifier ?? "nil"), 新=\(appInfo.bundleIdentifier ?? "nil")")
                        }
                        
                        // 如果 bundleIdentifier 相同，跳过（真正的重复）
                        if let existingID = existing.bundleIdentifier,
                           let newID = appInfo.bundleIdentifier,
                           existingID == newID {
                            if AppScanner.enableDebugLogging {
                                print("   → 跳过（bundleID 相同）")
                            }
                            enumerator.skipDescendants()
                            continue
                        }
                    }
                    
                    apps.append(appInfo)
                    order += 1
                }
                
                // 不递归进入 .app 包内部
                enumerator.skipDescendants()
            }
        }
        
        // 按名称排序
        apps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        
        // 重新分配顺序
        for (index, _) in apps.enumerated() {
            apps[index].order = index
        }
        
        return apps
    }
    
    /// 从应用 URL 获取应用信息
    private func getAppInfo(from url: URL, order: Int) -> AppInfo? {
        var name = url.deletingPathExtension().lastPathComponent
        var debugNameSource = "file name"
        let path = url.path
        
        // 获取 Bundle 信息
        var bundleIdentifier: String?
        if let bundle = Bundle(url: url) {
            bundleIdentifier = bundle.bundleIdentifier
            
            if let localizedResult = getLocalizedAppName(from: bundle) {
                name = localizedResult.value
                debugNameSource = localizedResult.source
            }
        }
        
        // 再尝试使用文件系统提供的本地化名称
        func cleanedAppName(from rawName: String) -> String {
            let nsName = rawName as NSString
            let deletedExtension = nsName.deletingPathExtension
            return deletedExtension.isEmpty ? rawName : deletedExtension
        }
        
        if let resourceValues = try? url.resourceValues(forKeys: [.localizedNameKey]),
           let localizedFileName = resourceValues.localizedName,
           !localizedFileName.isEmpty {
            name = cleanedAppName(from: localizedFileName)
            debugNameSource = "URLResource localizedName"
        } else {
            let fileManagerName = FileManager.default.displayName(atPath: path)
            if !fileManagerName.isEmpty {
                name = cleanedAppName(from: fileManagerName)
                debugNameSource = "FileManager displayName"
            }
        }
        
        // 获取应用图标
        let iconData = getAppIcon(from: url)
        
        // 使用应用路径生成稳定的 UUID（确保每次扫描同一个应用时 ID 相同）
        let stableID = generateStableUUID(from: path)
        
        if AppScanner.enableDebugLogging {
            print("📦 \(name) ← \(path) [source: \(debugNameSource)]")
        }
        
        return AppInfo(
            id: stableID,
            name: name,
            path: path,
            bundleIdentifier: bundleIdentifier,
            iconData: iconData,
            order: order
        )
    }
    
    /// 从 Bundle 中获取更加准确的本地化显示名称
    private func getLocalizedAppName(from bundle: Bundle) -> (value: String, source: String)? {
        let keys = ["CFBundleDisplayName", "CFBundleName"]
        
        func firstValidValue(from dictionary: [String: Any]?, source: String) -> (String, String)? {
            guard let dictionary else { return nil }
            for key in keys {
                if let value = dictionary[key] as? String, !value.isEmpty {
                    return (value, source + "." + key)
                }
            }
            return nil
        }
        
        // 1. 按照多语言优先级手动加载 InfoPlist.strings
        for localization in orderedLocalizationCandidates(for: bundle) {
            guard let path = bundle.path(
                forResource: "InfoPlist",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: localization
            ) else {
                continue
            }
            
            if let dict = NSDictionary(contentsOfFile: path) as? [String: Any],
               let value = firstValidValue(from: dict, source: "InfoPlist.strings(\(localization))") {
                return value
            }
        }
        
        // 2. 尝试 localizedInfoDictionary
        if let localizedValue = firstValidValue(from: bundle.localizedInfoDictionary, source: "localizedInfoDictionary") {
            return localizedValue
        }
        
        // 3. 尝试基础 Info.plist
        if let baseValue = firstValidValue(from: bundle.infoDictionary, source: "infoDictionary") {
            return baseValue
        }
        
        return nil
    }
    
    private func orderedLocalizationCandidates(for bundle: Bundle) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        
        func append(_ value: String) {
            guard !value.isEmpty, !seen.contains(value) else { return }
            seen.insert(value)
            ordered.append(value)
        }
        
        Locale.preferredLanguages.forEach { append($0) }
        Locale.preferredLanguages
            .compactMap { Locale(identifier: $0).language.languageCode?.identifier }
            .forEach { append($0) }
        
        ["zh-Hans", "zh-Hant", "zh_CN", "zh_TW"].forEach { append($0) }
        bundle.preferredLocalizations.forEach { append($0) }
        bundle.localizations.forEach { append($0) }
        append("Base")
        
        return ordered
    }
    
    /// 根据应用路径生成稳定的 UUID（使用 UUID v5，基于命名空间和路径）
    private func generateStableUUID(from path: String) -> UUID {
        // 使用固定的命名空间 UUID
        let namespace = UUID(uuidString: "6BA7B810-9DAD-11D1-80B4-00C04FD430C8")! // DNS 命名空间
        
        // 将路径转换为数据
        guard let pathData = path.data(using: .utf8) else {
            return UUID() // 回退到随机 UUID
        }
        
        // 创建命名空间 UUID 的数据
        var namespaceBytes = [UInt8](repeating: 0, count: 16)
        (namespace as NSUUID).getBytes(&namespaceBytes)
        
        // 组合命名空间和路径数据
        var combinedData = Data(namespaceBytes)
        combinedData.append(pathData)
        
        // 计算 SHA1 哈希
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA1_DIGEST_LENGTH))
        combinedData.withUnsafeBytes { bufferPointer in
            _ = CC_SHA1(bufferPointer.baseAddress, CC_LONG(combinedData.count), &hash)
        }
        
        // 取前 16 字节作为 UUID
        // 设置版本位（version 5）和变体位
        hash[6] = (hash[6] & 0x0F) | 0x50  // 版本 5
        hash[8] = (hash[8] & 0x3F) | 0x80  // 变体
        
        // 创建 UUID
        let uuid = NSUUID(uuidBytes: hash)
        return uuid as UUID
    }
    
    /// 获取应用图标
    private func getAppIcon(from url: URL) -> Data? {
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        
        // 调整图标大小
        let targetSize = NSSize(width: 128, height: 128)
        let resizedIcon = NSImage(size: targetSize)
        resizedIcon.lockFocus()
        icon.draw(in: NSRect(origin: .zero, size: targetSize),
                  from: NSRect(origin: .zero, size: icon.size),
                  operation: .copy,
                  fraction: 1.0)
        resizedIcon.unlockFocus()
        
        // 转换为 PNG 数据
        guard let tiffData = resizedIcon.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapImage.representation(using: .png, properties: [:]) else {
            return nil
        }
        
        return pngData
    }
    
    /// 判断是否为系统工具（需要过滤的应用）
    private func isSystemUtility(_ name: String) -> Bool {
        let systemUtilities = [
            "Siri.app",
            "Spotlight.app",
            "Dictionary.app",
            "Grapher.app",
            "Terminal.app"  // 可以根据需要调整
        ]
        
        return systemUtilities.contains(name)
    }
}
