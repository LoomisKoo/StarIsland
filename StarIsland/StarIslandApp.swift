//
//  StarIslandApp.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/10/27.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import SwiftUI

@main
struct starIslandApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        // 不需要主窗口，在后台运行
        Settings {
            EmptyView()
        }
    }
}
