# 项目界面开发提示

- 本项目为沉浸式应用，界面按全屏设计，不考虑系统安全区；与用户沟通时也不要主动提及系统安全区。

## iPhone Duo 界面适配

- 开发或调整 iPhone Duo 界面前，先查阅 Apple 官方的 [iPhone Duo 设计指南](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)和[工具栏适配说明](https://developer.apple.com/videos/play/tech-talks/111462/)。
- 右侧系统操作区使用系统导航容器和工具栏适配：SwiftUI 优先使用 `NavigationStack` 配合 `.toolbar` 和合适的 `ToolbarItem`，由系统根据设备形态安排操作位置。例如底部操作可使用 `.bottomBar`。
- 不要通过给内容区增加固定宽度侧栏或硬编码设备尺寸来模拟系统操作区，也不要因此挤窄列表。系统侧边布局会随屏幕、方向、窗口和设备状态变化。
- 注意项目兼容的系统版本；涉及界面交互和布局变更时说明影响，并在具备条件时检查 Duo 内外屏及其他设备的显示效果。
