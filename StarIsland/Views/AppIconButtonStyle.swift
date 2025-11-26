//
//  AppIconButtonStyle.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/21.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import SwiftUI

/// 通用的应用图标按钮样式：按下时半透明，去掉系统默认高亮
struct AppIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.8), value: configuration.isPressed)
    }
}


