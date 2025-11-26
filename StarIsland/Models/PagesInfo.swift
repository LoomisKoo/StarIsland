//
//  PagesInfo.swift
//  星星岛
//
//  Created by Loomis Koo on 2025/11/18.
//

import Foundation

/// app/folder 的分页信息
@Observable
class PagesInfo {
    var pages: [[LaunchpadItem]]
    var curPage: Int
    var iconStatus: IconStatus
    var parentFolder: AppFolder?

    init(pages: [[LaunchpadItem]], curPage: Int = 0, iconStatus: IconStatus = .idle, parentFolder: AppFolder? = nil) {
        self.pages = pages
        self.curPage = curPage
        self.iconStatus = iconStatus
        self.parentFolder = parentFolder
    }

    func clearPages() {
        pages.removeAll()
        curPage = 0
    }

    var isInFolder: Bool {
        parentFolder != nil
    }

    func closeFolder() {
        parentFolder = nil
    }

    func getCurPageItemByIndex(index: Int) -> LaunchpadItem? {
        guard !pages.isEmpty,
              curPage >= 0,
              curPage < pages.count,
              index >= 0,
              index < pages[curPage].count
        else {
            return nil
        }

        return pages[curPage][index]
    }
}
