//
//  TabSelector.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/26.
//
import SwiftUI


// MARK: - Tab选择器组件

struct TabSelector: View {
    @Binding var selectedMode: LaunchpadMode
    let namespace: Namespace.ID

    var body: some View {
        HStack(spacing: 0) {
            TabButton(
                title: "自定义排序",
                isSelected: selectedMode == .normal,
                namespace: namespace,
                matchedGeometryKey: LaunchpadMode.normal.text,
                action: {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        selectedMode = .normal
                    }
                }
            )

            TabButton(
                title: "按使用频率",
                isSelected: selectedMode == .frequentlyUsed,
                namespace: namespace,
                matchedGeometryKey: LaunchpadMode.frequentlyUsed.text,
                action: {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        selectedMode = .frequentlyUsed
                    }
                }
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.25, green: 0.15, blue: 0.4).opacity(0.4),
                            Color(red: 0.2, green: 0.12, blue: 0.35).opacity(0.35),
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.6, green: 0.4, blue: 0.8).opacity(0.6),
                                    Color(red: 0.4, green: 0.3, blue: 0.7).opacity(0.5),
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
        )
    }
}
