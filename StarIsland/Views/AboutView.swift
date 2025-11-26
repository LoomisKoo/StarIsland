//
//  AboutView.swift
//  StarIsland (星星岛)
//
//  Created by Loomis Koo on 2025/11/01.
//

import SwiftUI

struct AboutView: View {
    let version: String
    
    var body: some View {
        VStack(spacing: 20) {
            // 应用图标
            if let appIcon = NSImage(named: "AppIcon") {
                Image(nsImage: appIcon)
                    .resizable()
                    .frame(width: 80, height: 80)
            } else {
                Image(systemName: "rocket.fill")
                    .resizable()
                    .frame(width: 60, height: 60)
                    .foregroundColor(.blue)
            }
            
            // 应用名称和版本
            VStack(spacing: 8) {
                Text("星星岛")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("v\(version)")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    AboutView(version: "1.0")
}

