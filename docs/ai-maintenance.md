# Hydrogen 维护手册

## 从用户的操作开始

1. 查看 `git status --short --branch`、相关实现和测试。描述触发条件与期望结果。例如，打开 ⌘K、输入“复制”、全选删除后，查询应清空，架上的文件应保留。
2. 菜单栏、拖放、URL、Services 与快捷指令的入口在 `Sources/MDropApp`。创建、恢复和关闭暂存架复用 `ShelfCoordinator`，单个面板的选择和呈现由 `ShelfStore` 管理，文件动作从 `ShelfActionController` 进入 `MDropCore`。同一动作从不同入口触发时应得到相同结果。
3. 用临时目录、样例文件、独立的偏好域或测试剪贴板验证文件操作。保留用户正在使用的暂存架、剪贴板和原件。日志、示例及截图使用虚构内容。

## 玻璃界面与交互

| 修改位置 | 本仓库的参考实现 | 验收要点 |
| --- | --- | --- |
| 设置窗口与卡片 | [HydrogenGlassSystem.swift](../Sources/MDropApp/Views/Settings/HydrogenGlassSystem.swift)、[SettingsComponents.swift](../Sources/MDropApp/Views/Settings/SettingsComponents.swift) | 复用 `HydrogenWindowGlassBackground`、`HydrogenGlassCard` 和调色板。模糊强度只改变背景。保留系统圆体、单层描边和明暗配色。从 640 × 520 pt 最小设置窗口开始检查，再拉宽，核对长译文、阴影和弹层边缘。 |
| 按钮、开关与选择器 | 同上文件中的 `HydrogenLiquidActionButton`、`HydrogenLiquidToggle`、`HydrogenPillSegment` 和 `SettingsGlassPicker` | 设置开关沿用 `HydrogenControlMotion.minimumHitTarget` 的 40 pt 点击范围。每个动作只有一个响应区域，优先交给原生 Button 或相应控件处理。分段选择只移动选中指示器。下拉框锚定触发按钮，显示当前项，允许键盘选择与 Esc 退出，截断的名称仍可读全。 |
| 浮窗、文件堆与即时操作 | [ShelfControlButtonStyle.swift](../Sources/MDropApp/Views/ShelfControlButtonStyle.swift)、[ShelfMotionProfile.swift](../Sources/MDropCore/ShelfMotionProfile.swift)、[ShelfDragLayout.swift](../Sources/MDropCore/ShelfDragLayout.swift) | 沿用 Shelf 的按压、悬停、展开和收起动效。外框收放不越界，文字、命中区和拖动热区保持稳定。保留紧凑堆叠、边缘停靠、四个即时操作槽和空架投放反馈。 |
| 搜索、弹层与键盘 | [CommandBarSearchField.swift](../Sources/MDropApp/AppKit/CommandBarSearchField.swift)、[ShelfMenuContent.swift](../Sources/MDropApp/Views/ShelfMenuContent.swift) | 长列表滚动结果区，搜索框保持可见。验证输入、无结果、清空、选择、退出、重开。用原生编辑器验证中文组字、光标和选区。模态弹层打开时，点击和辅助功能焦点留在弹层内。 |

运动只用于解释状态变化。快速开关两次、停靠后立刻移出或拖入后马上关闭时，旧动画或异步回调应核对当前面板和呈现状态。持续刷新的搜索结果和正在编辑的文字保持稳定。系统或应用内任一减少动态效果设置生效时，取消缩放、位移和旋转，使用勾选、描边、文字或短淡入淡出反馈。

新增自绘的窗口内模态弹层时，默认从 0.96 倍、向下 8 pt 的位置用 0.32 秒无回弹弹簧展开，关闭用 0.16 秒收起。减少动态效果时改用 0.12 秒淡入淡出。系统菜单和原生 popover 沿用系统呈现，Shelf 自身的显示和停靠继续取值于 `ShelfMotionProfile.reference`。

新增控件在浅色、深色、减少透明度、增强对比度和显示边框下均须可辨。图标按钮提供本地化无障碍名称。新增文案复用 [Localizable.xcstrings](../Resources/Localizable.xcstrings)，核对 en、zh-Hans、zh-Hant、ja、fr、ru、es、pt，并检查切换语言后已打开的界面。

## 文件、恢复与后台开销

- 从 Finder 拖入文件时保留原件和书签引用。二进制数据和拖放源异步交付的文件写入应用暂存目录。保存或替换输出时让失败可恢复。批量操作需覆盖同名文件、部分失败、重复执行，以及导入尚未结束就关闭面板的情况。
- 复用 [ShelfRepository.swift](../Sources/MDropCore/ShelfRepository.swift) 的原子写入与版本顺序。覆盖可见、最近关闭、置顶和重启恢复。用旧存档验证 `.detail` 的兼容读取，保留 `Application Support/MDrop` 和既有偏好键。
- 全局拖动监听、浮窗、缩略图和定时器按需持有，关闭最后一个架或禁用相关偏好时验证清理。性能结论给出空闲与操作时的采样、回调次数或资源生命周期。对比发行包时使用相同架构与签名方式，分别记录 DMG 和应用包内文件大小。

## 交付验证

- 在仓库根目录先跑相关回归，例如 `swift test --filter CommandBarFocusTests`，再跑 `swift test`，覆盖 `MDropCoreTests` 和 `MDropAppTests`。Xcode 的 Hydrogen scheme 当前只登记核心测试。
- 编译 Swift 包使用 `swift build`。涉及应用资源、签名或打包时，用 `./script/build_and_run.sh --build-only` 生成并验签 `dist/Hydrogen.app`。默认运行模式会重启本机 Hydrogen，单纯检查构建时用 `--build-only`。
- 改动 UI 后，从实际受影响的入口操作一遍。例如，从 Finder 拖入样例文件，检查载入、反馈和拖出。改了 ⌘K 则重开并用中文输入和删除。记录检查过的窗口、外观、输入方式，以及需要刘海屏、多屏或系统授权才能覆盖的情形。
- 发布更新时，核对应用内版本、递增构建号、DMG、校验和与 Sparkle appcast 的目标版本、长度和签名。用测试安装副本验证旧版升级后仍能恢复历史和偏好。交付说明分别写明构建、自动化测试、实机操作和发布结果。
