//
//  IndicatorView.swift
//  StarIsland
//
//  Created by Loomis Koo on 2025/11/18.
//  Copyright © 2025 StarIsland. All rights reserved.
//

import SwiftUI

struct IndicatorView: View {
    let pageCount: Int
    let curPage: Int

    var body: some View {
        HStack(spacing: 8) {
            let displayCount = max(pageCount, 1) // 至少一个，避免不渲染的时候高度变化
            ForEach(0 ..< displayCount, id: \.self) { page in
                Capsule()
                    .fill(
                        page == curPage
                            ? LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.6, green: 0.4, blue: 0.9),
                                    Color(red: 0.5, green: 0.3, blue: 0.8),
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            : LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.4, green: 0.3, blue: 0.6).opacity(0.5),
                                    Color(red: 0.4, green: 0.3, blue: 0.6).opacity(0.5),
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                    )
                    .frame(width: page == curPage ? 28 : 8, height: 8)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: curPage)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(Color(red: 0.15, green: 0.1, blue: 0.25).opacity(0.4))
                .overlay(
                    Capsule()
                        .stroke(Color(red: 0.5, green: 0.4, blue: 0.7).opacity(0.3), lineWidth: 1)
                )
        )
    }
}
