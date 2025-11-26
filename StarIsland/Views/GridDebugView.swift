//
//  GridDebugView.swift
//  星星岛
//

import SwiftUI

/// SwiftUI 调试视图：用于可视化 Grid 布局，显示每个格子的区域类型与坐标，便于验证 dragRegion 逻辑
struct GridDebugView: View {
    // MARK: - 📐 布局参数（直接使用 GridLocationManager 中的静态常量）

    @State var manager = GridLocationManager()

    @State var mousePosition: CGPoint = .zero

    // MARK: - 🎨 Body

    var body: some View {
        ZStack {
            if manager.hasInit {
                ForEach(manager.gridInfoList, id: \.self) { grid in
                    TestView(grid: grid)
                }
            }
        }
        .simultaneousGesture(globalDragGesture)
        .overlay(alignment: .top) {
            Text("🖱️ 鼠标位置: (\(Int(mousePosition.x)), \(Int(mousePosition.y))) \(manager.getGridTypeByPoint(for: mousePosition).content)")
                .font(.caption)
                .frame(width: 100)
                .padding(4)
                .background(Color.black.opacity(0.8))
                .foregroundColor(.white)
                .cornerRadius(4)
                .padding(.top, 200)
        }
    }

    struct TestView: View {
        let grid: GridInfo

        var body: some View {
            Rectangle()
                .fill(color) // 纯色填充
                .frame(
                    width: grid.rect.width,
                    height: grid.rect.height
                )
                .overlay {
                    Text(text)
                }
                .position(x: grid.rect.midX, y: grid.rect.midY)
        }

        var text: String {
            switch grid.gridType {
            case .prePage:
                "上一页"

            case .nextPage:
                "下一页"

            case let .rowHeader(int):
                "头部 \(int)"

            case let .rowTail(int):
                "尾部 \(int)"

            case let .item(int):
                "item \(int)"

            case let .spacing(int, int2):
                "spacing \(int) \(int2)"

            case .empty:
                "empty"
            }
        }

        var color: Color {
            switch grid.gridType {
            case .prePage:
                .blue.opacity(0.1)
            case .nextPage:
                .blue.opacity(0.1)
            case .rowHeader:
                .cyan.opacity(0.2)
            case .rowTail:
                .cyan.opacity(0.2)
            case .item:
                .yellow.opacity(0.1)
            case .spacing:
                .black.opacity(0.1)
            case .empty:
                .clear
            }
        }
    }

    private var globalDragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                mousePosition = value.location
            }
            .onEnded { _ in
//                mousePosition = .zero
            }
    }
}

#Preview {
    GridDebugView()
}

// MARK: - PreferenceKey 用于传递尺寸

struct SizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}
