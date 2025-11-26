//
//  IconStatus.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/14.
//

import Foundation

enum IconStatus {
    case idle // 闲置状态
    case holding(Date, CGPoint, LaunchpadItem) // 点按中,首次holding坐标
    case dragging(CGPoint, LaunchpadItem) // 拖动中
    case back(CGPoint, LaunchpadItem) // 归位中

    var type: String {
        switch self {
        case .idle:
            "idle"
        case .holding:
            "holding"
        case .dragging:
            "dragging"
        case .back:
            "back"
        }
    }
}
