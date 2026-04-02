--[[
Author       : Yue Wu <wuyue8848@gmail.com>
Date         : 2026-03-29 00:00:00
LastEditors  : Yue Wu <wuyue8848@gmail.com>
LastEditTime : 2026-03-29 00:00:00
FilePath     : /spoons_setup.lua
Description  : Spoon 统一加载入口，使用 SpoonInstall 管理插件加载。
--]]

---@diagnostic disable: undefined-field, undefined-global

-- 1. 加载内置 SpoonInstall
hs.loadSpoon("SpoonInstall")

-- 2. 可选：使用同步初始化，避免重载时序差异
spoon.SpoonInstall.use_syncinit = true

-- 3. 通过 andUse 统一管理
spoon.SpoonInstall:andUse(
    "SleepGuard",
    {
        config = (GlobalConfig and GlobalConfig.sleep_guard) or {},
        start = true,
    }
)

spoon.SpoonInstall:andUse(
    "FinderWindowLayout",
    {
        config = (GlobalConfig and GlobalConfig.finder_window_layout) or {},
        start = true,
    }
)

-- spoon.SpoonInstall:andUse(
--     "ReloadConfiguration",{
--         start = true,
--     }
-- )


-- 兜底：若 andUse 路径不可用，则直接加载本地 Spoon。
-- if not ok then
--     hs.loadSpoon("SleepGuard")
--     spoon.SleepGuard:apply_config((GlobalConfig and GlobalConfig.sleep_guard) or {})
--     spoon.SleepGuard:start()
-- end