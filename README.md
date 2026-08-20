# Open File

一个原生 macOS 菜单栏项目启动器。点击菜单栏中的文件夹图标，即可搜索本机项目，并选择已安装的代码编辑器打开。

## 功能

- 菜单栏常驻，使用 SwiftUI `MenuBarExtra` 打开原生弹窗
- 自动扫描 `Developer`、`Projects`、`Code`、`Workspace`、`Documents` 等常见目录
- 按项目名、路径、技术类型或 Git 分支即时搜索
- 自动识别 Visual Studio Code、Trae CN、Qoder/Qoder CN、Cursor、Windsurf、Zed、Sublime Text、Xcode、Android Studio、微信开发者工具、WebStorm 和 IntelliJ IDEA
- 默认优先使用 Trae CN；手动切换后记住所选编辑器
- 打开项目成功后自动收起菜单栏弹窗
- 支持添加或移除项目扫描目录
- 深色半透明界面，宽屏双栏和窄屏紧凑布局

## 开发运行

要求 macOS 13 或更高版本，以及 Xcode Command Line Tools。

```bash
swift run OpenFile
```

应用启动后不会显示 Dock 图标；点击 macOS 菜单栏中的文件夹图标使用。

## 测试

```bash
swift test
```

## 构建 `.app`

```bash
./scripts/build-app.sh
```

构建结果位于 `dist/Open File.app`。首次在其他 Mac 上运行时，可能需要在“系统设置 → 隐私与安全性”中确认打开本地签名应用。
