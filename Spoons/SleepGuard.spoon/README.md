# SleepGuard Spoon

根据外接显示器与供电状态自动控制系统防休眠，并支持状态栏手动覆盖。

## 功能

- 根据目标显示器连接状态自动开启/关闭系统防休眠（systemIdle）。
- 可按显示器名单单独控制显示器常亮策略（displayIdle）。
- 支持电池供电策略：可配置是否允许自动开启。
- 提供状态栏图标与提示，点击可手动强制开/关。
- 目标显示器断开后自动清除手动覆盖，回到自动模式。

## 配置示例（config.lua）

```lua
MyConfig = {
    sleep_guard = {
        target_monitor_names = { "U27N3R" },
        display_awake_monitor_names = { "U27N3R" },
        allow_auto_on_battery = true,
        title_prefix = "NS",
        status_tokens = {
            AUTO_ON = "♻️",
            MANUAL_ON = "✅",
            MANUAL_OFF = "❌",
            AUTO_BLOCKED_BATTERY = "🔋",
            IDLE = "💤",
        },
        debug = true,
    }
}
```

## 加载方式（spoons_setup.lua）

```lua
hs.loadSpoon("SpoonInstall")
spoon.SpoonInstall.use_syncinit = true

spoon.SpoonInstall:andUse("SleepGuard", {
    config = function()
        spoon.SleepGuard:apply_config((MyConfig and MyConfig.sleep_guard) or {})
    end,
    start = true,
})
```

## 手动调用（可选）

```lua
hs.loadSpoon("SleepGuard")
spoon.SleepGuard:apply_config((MyConfig and MyConfig.sleep_guard) or {}):start()
```

## 手动测试步骤

1. 重载 Hammerspoon 配置，确认状态栏出现前缀与状态图标。
2. 接入目标显示器，检查系统防休眠是否自动开启。
3. 断开目标显示器，检查是否自动关闭并清理手动覆盖。
4. 点击状态栏图标，验证可在手动强制开/关之间切换。
5. 切换交流电与电池供电，验证电池策略是否符合配置。
6. 调用 `spoon.SleepGuard:stop()`，验证状态栏消失且防休眠恢复默认。
