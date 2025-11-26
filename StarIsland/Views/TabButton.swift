//
//  TabButton.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/26.
//
import SwiftUI

// MARK: - Tab按钮组件

struct TabButton: View {
    let title: String
    let isSelected: Bool
    let namespace: Namespace.ID
    let matchedGeometryKey: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
        }
        .contentShape(.rect)
        .buttonStyle(.plain)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(red: 0.5, green: 0.3, blue: 0.8).opacity(isSelected ? 0.6 : 0),
                                Color(red: 0.4, green: 0.25, blue: 0.7).opacity(isSelected ? 0.5 : 0),
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .matchedGeometryEffect(id: matchedGeometryKey, in: namespace)
            }
        )
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}
