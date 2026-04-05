# FinderWindowLayout Spoon

统一控制 Finder 在打开窗口时的默认大小与位置。
布局设置与尺寸查询均使用 AppleScript，Hammerspoon 仅负责事件触发与调度。

当前策略：仅按窗口大小（宽和高）判断是否需要调整。

- 若大小已匹配：跳过调整，不修改窗口位置。
- 若大小不匹配：应用默认大小和默认位置。

新增策略：

- 会根据当前屏幕比例自动修正窗口宽度，以保持不同屏幕下的窗口长宽比一致。
- 当当前 Finder 窗口是 dmg 挂载卷窗口时，跳过尺寸调整，保留其预设比例。

路径画像策略：

- 当你手动修改某个 POSIX 绝对路径对应的 Finder 窗口大小后，会记录该路径的宽和高。
- 下次打开同一路径时，会优先使用该路径自己的宽高，而不是全局默认值。
- 路径画像保存在临时文件中，mac 重启后会自动失效并被清空。

低开销触发策略：

- 轮询不再因 Finder 前台而“总是触发”。
- 仅在“窗口数变化”或“Finder 激活后的短时间窗口内”触发布局重试。
- 新触发会清理旧重试队列，并带最小排队间隔，避免调用堆积。

## 覆盖场景

- 点击 Dock 中 Finder 图标打开
- 点击桌面上的外接硬盘打开
- 各类应用中“在 Finder 中显示/打开”

## 配置示例（config.lua）

```lua
GlobalConfig = {
    finder_window_layout = {
        -- "main" 表示主屏，也可填具体显示器名称。
        target_screen = "main",

        -- 相对屏幕可视区域（0~1）。
        unit_rect = {
            x = 0.10,
            y = 0.08,
            w = 0.80,
            h = 0.84,
        },

        retry_delays = {0.05},
        poll_interval = 0.6,
        match_tolerance = 2,
        enable_aspect_adaptive_width = true,
        reference_screen_aspect_ratio = 16 / 9,
        max_adaptive_width_ratio = 0.95,
        activation_window_seconds = 1.5,
        min_queue_interval = 0.30,
        skip_disk_image_window = true,
        enable_path_profiles = true,
        path_profile_storage_path = "/tmp/finder_window_layout_profiles.json",
        path_profile_record_suppression_seconds = 1.0,
        enable_path_profile_menubar = true,
        path_profile_menubar_title = "🗂",
        path_profile_menubar_tooltip = "路径画像",
        debug = true,
    },
}
```

## 默认参数详解

### `target_screen = "main"`

- 含义：目标屏幕。`"main"` 代表主屏；也可以填写显示器名称。
- 调整影响：
  - 使用 `"main"` 时，Finder 会始终按主屏尺寸计算目标窗口大小与位置。
  - 使用具体屏幕名称时，会固定落到该屏幕的计算区域。
- 可能后果：
  - 如果填写了不存在的屏幕名称，会回退到主屏。
  - 外接显示器频繁插拔时，若绑定了具体名称，行为可能和预期不一致（因为会回退）。

### `unit_rect = { x = 0.10, y = 0.08, w = 0.80, h = 0.84 }`

- 含义：目标窗口在屏幕可用区域内的相对矩形，范围通常是 0 到 1。
- 计算方式：
  - 目标左上角 = 屏幕左上角 + `x/y` 偏移比例
  - 目标宽高 = 屏幕宽高 * `w/h` 比例
- 调整影响：
  - 增大 `w/h`：窗口更大。
  - 减小 `w/h`：窗口更小。
  - 增大 `x`：窗口更靠右；增大 `y`：窗口更靠下。
- 可能后果：
  - `w` 或 `h` 过大（如接近或超过 1）可能导致窗口过满，影响 Finder 侧栏/预览使用体验。
  - `x + w` 或 `y + h` 过大时，窗口可能贴边甚至超出可视区域（系统可能自动纠正，但会造成位置与预期偏差）。

### `retry_delays = {0.05}`

- 含义：每次触发后，按这些延时点重复尝试应用布局（秒）。
- 当前默认：
  - 第 0.05 秒立即尝试一次。
  - 若需要增加尝试次数，加入更多数即可，如`{0.05, 0.25}`
- 调整影响：
  - 增加延时点数量：对慢场景更稳（例如 Finder 刚启动、窗口晚出现），但脚本执行次数更多。
  - 减少延时点：更轻量，但可能漏掉晚到窗口。
- 可能后果：
  - 过于密集或过多的重试会带来更多 AppleScript 调用，可能出现轻微性能开销。
  - 延时过长时，用户会观察到“窗口先出现后再跳一下”。

### `poll_interval = 0.6`

- 含义：轮询周期（秒），用于兜底捕获未被事件及时覆盖的场景。
- 调整影响：
  - 数值更小（例如 0.2）：响应更快，但轮询更频繁。
  - 数值更大（例如 1.0）：更省资源，但修正更慢。
- 可能后果：
  - 太小会增加 AppleScript 查询频率，可能造成不必要的系统负担。
  - 太大可能让窗口在错误大小状态停留更久。

### `activation_window_seconds = 1.5`

- 含义：Finder 被激活后，轮询允许触发布局重试的短时窗口（秒）。
- 调整影响：
  - 更小：更省资源，但可能错过稍晚出现的窗口。
  - 更大：更稳，但激活后会在更长时间内触发重试。
- 可能后果：
  - 太小可能在慢机器上漏掉调整。
  - 太大可能导致激活后出现不必要的重复检查。

### `min_queue_interval = 0.30`

- 含义：最小排队间隔（秒），用于抑制短时间内重复建队。
- 调整影响：
  - 更小：响应更灵敏，但触发更密集。
  - 更大：更省资源，但在高频事件下可能延后调整。
- 可能后果：
  - 太小会削弱防抖效果。
  - 太大可能让用户感受到调整有延迟。

### `match_tolerance = 2`

- 含义：尺寸匹配容差（像素）。
- 特别说明：当前逻辑只比较宽高，不比较位置。
- 调整影响：
  - 更小（如 0/1）：判定更严格，容易触发调整。
  - 更大（如 5/10）：判定更宽松，减少调整次数。
- 可能后果：
  - 容差太小可能导致“几乎一样也反复调整”。
  - 容差太大可能接受明显偏差，导致窗口大小长期不精确。

### `enable_aspect_adaptive_width = true`

- 含义：是否按当前屏幕比例自动修正窗口宽度。
- 调整影响：
  - `true`：不同屏幕比例下可保持窗口长宽比更一致。
  - `false`：始终使用 `unit_rect.w` 固定宽度比例。
- 可能后果：
  - 关闭后在 16:10、3:2 等屏幕上可能出现视觉比例失衡。

### `reference_screen_aspect_ratio = 16 / 9`

- 含义：基准屏幕比例。当前 `unit_rect` 默认值按这个比例进行换算。
- 调整影响：
  - 提高该值：同屏下计算出的目标宽度会更宽。
  - 降低该值：同屏下计算出的目标宽度会更窄。
- 可能后果：
  - 与你实际主要工作屏比例偏差太大时，跨屏一致性会变差。

### `max_adaptive_width_ratio = 0.95`

- 含义：自适应宽度比例上限，防止在某些屏幕上过宽。
- 调整影响：
  - 更大：允许更宽窗口。
  - 更小：更保守，避免贴边。
- 可能后果：
  - 过小会限制自适应效果，导致窗口偏窄。

### `skip_disk_image_window = true`

- 含义：当前窗口若属于 dmg 挂载卷，则跳过调整。
- 识别方式：按卷根路径匹配是否属于 `hdiutil` 报告的磁盘镜像挂载点，而不是简单判断是否在 `/Volumes`。
- 调整影响：
  - `true`：保留 dmg 预设窗口比例。
  - 外接磁盘（即使也在 `/Volumes` 下）仍会按通用规则调整。
  - `false`：dmg 窗口也会按通用规则调整。
- 可能后果：
  - 关闭后，某些安装镜像的引导窗口布局会被改写。

### `enable_path_profiles = true`

- 含义：是否启用路径画像学习与应用。
- 调整影响：
  - `true`：当你手动修改某路径窗口大小后，会记录该路径的宽和高，下次打开该路径时优先用自己的尺寸。
  - `false`：完全只走全局默认规则，不学习也不应用路径画像。
- 可能后果：
  - 开启后会引入少量状态维护和文件读写，但只发生在路径画像变化时。

### `path_profile_storage_path = "/tmp/finder_window_layout_profiles.json"`

- 含义：路径画像存储文件。
- 调整影响：
  - 放在 `/tmp` 下：符合“重启后自动清空”的要求。
  - 换到其他目录：会变成持久化存储，不再自动删除。
- 可能后果：
  - 如果把路径改到非临时目录，重启后画像可能还在。

### `path_profile_record_suppression_seconds = 1.0`

- 含义：你刚调整过窗口后，等待多久才允许把新尺寸写回路径画像。
- 调整影响：
  - 更小：更快学习用户手动改动。
  - 更大：更稳，不容易把我们自己的自动调整误记成手动改动。
- 可能后果：
  - 太小可能把自动调整误写进画像表。
  - 太大可能让你刚改完的尺寸晚一点才被记录。

### `enable_path_profile_menubar = true`

- 含义：是否显示路径画像状态栏图标。
- 调整影响：
  - `true`：显示状态栏入口，可查看/删除路径画像。
  - `false`：隐藏图标，但路径画像学习与应用仍可继续。
- 可能后果：
  - 关闭后你无法直接从状态栏管理画像表。

### `path_profile_menubar_title = "🗂"`

- 含义：状态栏图标/标题文本。
- 调整影响：
  - 可改成任意 emoji 或短文本。
  - 也可以留空，但通常不建议。
- 可能后果：
  - 过长的文本会占用更多状态栏空间。

### `path_profile_menubar_tooltip = "路径画像"`

- 含义：鼠标悬停在状态栏图标上时显示的提示文本。
- 调整影响：
  - 可改成更符合你习惯的说明。
- 可能后果：
  - 没有明显风险，主要影响可读性。

### `path_profile_menu_display_mode = "smart"`

- 含义：路径画像在状态栏菜单中的显示模式。
- 可选模式：
  - `absolute`：显示 POSIX 绝对路径，如 `/Users/xxx/Desktop/Folder`
  - `tilde`：显示家目录缩写路径，如 `~/Desktop/Folder`
  - `home_relative`：显示家目录相对路径，如 `Desktop/Folder`
  - `basename`：只显示最后一级文件夹名，如 `Folder`
  - `tail` / `tail_n`：显示末尾多级目录，如 `Desktop/Folder`、`Work/Projects/Folder`
  - `volume_relative`：显示挂载卷相对路径，如 `MyDisk/Folder`
  - `smart`：智能模式；家目录下优先显示 `~/...`，外接磁盘优先显示 `卷名/路径`，其他路径优先显示末尾多级目录
- 调整影响：
  - `absolute` 最完整，但菜单更长。
  - `basename` 最短，但容易出现重名。
  - `tail` 与 `smart` 在信息量和紧凑度之间更平衡。
- 可能后果：
  - 过短的模式（例如 `basename`）会在不同目录同名时变得不够直观。

### `path_profile_menu_tail_components = 2`

- 含义：`tail` / `smart` 模式下显示末尾多少级目录。
- 调整影响：
  - 数值更小：更短更紧凑。
  - 数值更大：更具体，但菜单更长。
- 可能后果：
  - 太小会增加同名冲突。
  - 太大则会让菜单变长，压缩状态栏可读性。

## 路径画像菜单

- 点击状态栏图标后，会展开当前已记录路径的下拉菜单。
- 当前正在打开的路径，会以勾选状态标记出来，便于快速识别。
- 左键点击某个路径项，会从画像表中删除该路径，并恢复该路径的默认模式。
- 菜单底部提供 `清除所有路径画像`，用于一键清空全部记录。
- 如果 `enable_path_profile_menubar = false`，则不显示该状态栏图标，但路径画像学习与应用仍可继续。
- 菜单中的路径显示格式受 `path_profile_menu_display_mode` 控制。

### `debug = false`

- 含义：是否输出日志。
- 调整影响：
  - `true`：输出详细触发与调整信息，方便排查。
  - `false`：保持安静运行。
- 可能后果：
  - 长期开启可能产生较多日志，影响控制台可读性。

## 调参建议

1. 先只调 `unit_rect`，把视觉布局调到满意。
2. 再视稳定性调 `retry_delays`（优先小步增加）。
3. 最后微调 `poll_interval` 与 `match_tolerance`，在“响应速度/稳定性/性能”之间平衡。
4. 排查问题时临时开启 `debug = true`，确认后再关闭。

## 日志说明（debug = true）

- `跳过调整`: 窗口大小已匹配，位置不同也不会改。
- `执行调整`: 窗口大小不匹配，开始应用默认大小与位置。
- `调整完成`: 调整后大小已匹配。
- `调整跳过`: 当前没有 Finder 窗口。
- `调整失败`: AppleScript 执行失败或返回异常。
- `调整后未达预期`: 已尝试调整，但尺寸仍未匹配目标。
- `记录路径画像`: 检测到某路径窗口大小变化并已保存新宽高。
- `删除路径画像`: 通过菜单删除某条路径记录。
- `清空全部路径画像`: 通过菜单清空所有记录。

## 加载方式

### 若使用 `spoons_setup.lua`

```lua
-- spoons_setup.lua

hs.loadSpoon("SpoonInstall")
spoon.SpoonInstall:andUse("FinderWindowLayout", {
    config = (GlobalConfig and GlobalConfig.finder_window_layout) or {},
    start = true,
})
```

### 若直接在 `init.lua` 中加载

```lua
-- init.lua

hs.loadSpoon("FinderWindowLayout")
spoon.FinderWindowLayout:start()
```

## 手动测试建议

1. 关闭 Finder 窗口后，点击 Dock Finder 图标打开，确认窗口位置和大小符合配置。
2. 在桌面双击外接硬盘，确认新开的 Finder 窗口仍按配置落位。
3. 在任意应用执行“在 Finder 中显示”，确认 Finder 窗口按配置落位。
4. 调整 `unit_rect` 后重载配置，重复以上步骤验证。
