//
//  ItemBackground.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/16.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import SwiftUI

/// app/文件夹背景
struct ItemBackground: View {
    let cornerRadius: CGFloat

    init(cornerRadius: CGFloat = 25) {
        self.cornerRadius = cornerRadius
    }

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(.ultraThinMaterial)
            .background(Color(red: 0.4, green: 0.25, blue: 0.6).opacity(0.3), in: .rect(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.white.opacity(0.6),
                                Color(red: 0.7, green: 0.5, blue: 0.9).opacity(0.4),
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
    }
}
