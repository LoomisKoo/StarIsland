# StarIsland (星星岛)

> 一个优雅的 macOS 启动台应用，模拟 **macOS 原生 Launchpad** 的交互和视觉体验

## ✨ 特性

- 🚀 **快速启动应用** - 通过全局快捷键快速访问所有应用
- 💻 **类 macOS Launchpad 体验** - 熟悉的全屏网格布局、分页和手势交互
- 🔍 **智能搜索** - 顶部搜索栏实时过滤应用
- 📊 **常用应用** - 自动记录使用频率，并提供常用应用专属页面
- 📁 **文件夹管理** - 支持应用分组和文件夹层级视图


## 📸 截图

![主界面](Images/主界面.jpg)
![打开文件夹](Images/文件夹.jpg)

## 🛠️ 系统要求

- macOS 12.0 (Monterey) 或更高版本
- Xcode 14.0 或更高版本（用于从源码构建）

## 📦 安装

### 从源码构建

1. 克隆仓库：
```bash
git clone https://github.com/yourusername/StarIsland.git
cd StarIsland
```

2. 使用 Xcode 打开项目：
```bash
open StarIsland.xcodeproj
```

3. 在 Xcode 中选择 `StarIsland` target，点击运行（⌘R）

4. 如需打包为 `.app`，可通过 Xcode 的 `Product > Archive` 进行导出

### 下载预编译版本

如果你不想自己编译，可以在 GitHub Releases 页面下载预编译版本：

[下载最新版本](https://github.com/LoomisKoo/StarIsland/raw/main/Builds/StarIsland-macos.zip)

## 🚀 使用说明

### 启动 StarIsland

- 应用启动后会在 **菜单栏** 显示一个火箭图标 🚀
- 点击菜单栏图标或使用全局快捷键 **⌘L** 打开/关闭 StarIsland 启动台

### 网格和交互（模仿 macOS Launchpad）

- **启动应用**：点击任意应用图标
- **搜索应用**：在顶部搜索栏输入应用名称，结果以分页网格展示
- **翻页**：
  - 使用 **鼠标滚轮** 左右滚动
  - 或使用键盘 **← / →** 翻页
- **创建文件夹**：将一个应用图标拖拽到另一个图标上，自动生成文件夹
- **整理应用**：拖拽应用图标到新的位置，支持跨页和文件夹内排序
- **关闭启动台**：
  - 按 **Esc** 键
  - 或点击空白区域 / 切换到其他应用，StarIsland 会自动隐藏

### 常用应用页面

- StarIsland 会记录每个应用的 **启动次数** 和 **最后使用时间**
- 在界面中切换到 **「常用应用」模式**，可以看到按使用频率排序的应用网格
- 常用应用页面支持：
  - 分页滚动
  - 搜索过滤
  - 窗口重新成为焦点时自动刷新排序

## 🏗️ 项目结构

```text
StarIsland/
├── StarIsland/
│   ├── Models/          # 数据模型（应用信息、分页信息、状态等）
│   ├── Core/            # 核心系统逻辑（AppScanner、AppUsageTracker、IconCache、GridLocationManager 等）
│   ├── Engines/         # 交互引擎（例如拖拽逻辑 DraggingEngine）
│   ├── ViewModels/      # 纯视图模型（启动台、常用应用等）
│   ├── Views/           # 视图组件（LaunchpadView、AppView、Folder 视图等）
│   ├── Utilities/       # 工具类（Logger、Constants 等）
│   ├── AppDelegate.swift
│   └── StarIslandApp.swift
└── README.md
```

## 🛠️ 开发

### 环境设置

1. 确保安装了 Xcode 14.0+
2. 克隆项目并打开 Xcode
3. 选择 `StarIsland` 目标并运行

### 代码规范

- 遵循 Swift API Design Guidelines
- 使用统一的 `Logger` 进行日志记录（基于 `os.log`）
- 使用 `AppConstants` 管理所有硬编码常量（Bundle ID、网格配置、动画参数等）

### 主要技术点（简要）

- 使用 **SwiftUI** 构建 UI（`LaunchpadView`、`AppView`、`FrequentlyUsedAppsView` 等）
- 采用 **MVVM 架构**（`LaunchpadViewModel`、`FrequentlyUsedAppsViewModel`）
- 通过 `GridLocationManager` 精确计算图标网格布局，支持拖拽重排和分页
- 使用 `AppScanner` 扫描系统已安装应用，并通过 `IconCache` 缓存应用图标
- 使用 `AppUsageTracker` 记录应用使用频率，驱动常用应用排序
- 使用 `Logger` 统一管理调试与运行时日志

### 贡献

欢迎提交 Issue 和 Pull Request！建议在提交前：

- 先简单描述改动动机和方案
- 保持与现有代码风格一致
- 尽量补充必要的注释

## 📝 许可证

本项目采用 [MIT License](LICENSE) 许可证。

## 🙏 致谢

- 感谢所有贡献者和用户的支持
- 灵感主要来源于 **macOS 原生 Launchpad**，以及部分桌面启动器的交互设计

## 📮 联系方式

- Issues: [GitHub Issues](https://github.com/LoomisKoo/StarIsland/issues)
- Email: [tincom@qq.com]

---

**StarIsland** - 让 macOS 应用启动更优雅 ✨

