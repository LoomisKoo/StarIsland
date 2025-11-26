//
//  SearchBar.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/26.
//
import SwiftUI

// MARK: - 搜索栏组件扩展

struct SearchBar: View {
    @Environment(LaunchpadViewModel.self) private var vm: LaunchpadViewModel
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        @Bindable var vm = vm

        HStack(spacing: 10) {
            searchIcon
            TextField("搜索应用", text: $vm.searchText)
                .foregroundColor(.white)
                .frame(height: 20)
                .textFieldStyle(.plain)
                .focused($isTextFieldFocused)
            clearButton
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14)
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
                    RoundedRectangle(cornerRadius: 14)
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
                .shadow(color: Color(red: 0.5, green: 0.3, blue: 0.8).opacity(0.4), radius: 10, x: 0, y: 3)
        )
        .onAppear {
            self.isTextFieldFocused = true
        }
    }

    /// 搜索图标
    @ViewBuilder
    private var searchIcon: some View {
        Image(systemName: "magnifyingglass")
            .font(.system(size: 12)) // 匹配更小的字体
            .foregroundColor(.white.opacity(0.7))
    }

    /// 清除按钮
    @ViewBuilder
    private var clearButton: some View {
        if !vm.searchText.isEmpty {
            Button(action: {
                vm.searchText = ""
            }) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }
}
