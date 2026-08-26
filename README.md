# Open File

一个原生 macOS 浮层项目启动器。按 `⇧⌘E` 可在任意应用上方呼出或隐藏项目面板，并选择已安装的代码编辑器打开。

## 功能

- 常驻后台，不显示菜单栏图标；使用全局快捷键 `⇧⌘E` 呼出或隐藏原生浮层
- 自动扫描 `Developer`、`Projects`、`Code`、`Workspace`、`Documents` 等常见目录
- 按项目名、路径、技术类型或 Git 分支即时搜索
- 自动识别 Visual Studio Code、Trae CN、Qoder/Qoder CN、Cursor、Windsurf、Zed、Sublime Text、Xcode、Android Studio、微信开发者工具、WebStorm 和 IntelliJ IDEA
- 默认优先使用 Trae CN；手动切换后记住所选编辑器
- 打开项目成功后自动收起菜单栏弹窗
- 支持添加或移除项目扫描目录
- 内置小程序开发工作台：分支保护切换、终端命令、开发服务启动/中断、日志与微信开发者工具打开
- 可同时打开多个项目开发会话；每个会话独立保存终端命令、日志与开发服务，切换不会中断其他会话

## 小程序工作台

点击项目卡片或其工具按钮即可进入工作台。它根据项目的 `package.json`、锁定文件和 Git 仓库实际状态生成操作：

- 切换分支前会检查未提交改动和冲突，不会自动 stash、强制切换或丢弃代码。
- 终端命令在当前项目目录执行，输出统一进入运行日志。
- 每个项目会话可并行管理多个开发服务；切换会话不会中断服务。每个服务都可单独中断或终止，清空运行日志不会删除项目文件。若脚本使用固定端口，后续实例需传入不同端口。
- 深色半透明界面，宽屏双栏和窄屏紧凑布局

## 开发运行

要求 macOS 13 或更高版本，以及 Xcode Command Line Tools。

```bash
swift run OpenFile
```

应用启动后不会显示 Dock 或菜单栏图标；按 `⇧⌘E` 使用，按 `Esc` 隐藏浮层。

## 测试

```bash
swift test
```

## 构建 `.app`

```bash
./scripts/build-app.sh
```

构建结果位于 `dist/Open File.app`。首次在其他 Mac 上运行时，可能需要在“系统设置 → 隐私与安全性”中确认打开本地签名应用。
