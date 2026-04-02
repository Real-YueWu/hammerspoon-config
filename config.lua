--[[
Author       : Yue Wu <wuyue8848@gmail.com>
Date         : 2026-03-29 00:00:00
LastEditors  : Yue Wu <wuyue8848@gmail.com>
LastEditTime : 2026-03-29 00:00:00
FilePath     : /config.lua
Description  : 全局配置，集中管理可调参数。
--]]

-- 使用全局表作为个人配置命名空间，避免散落的全局变量污染。
GlobalConfig = {
    hyperkey = {"cmd", "alt", "ctrl", "shift"}, -- 全局修饰键，供快捷键使用
    animationDuration = 0,
    margin = 10,

    sleep_guard = {
        target_monitor_names = {
            "U27N3R",
        },

        -- 未设置时默认与 target_monitor_names 相同。
        display_awake_monitor_names = {
            "U27N3R",
        },

        allow_auto_on_battery = true,
        title_prefix = "NS",
        status_tokens = {
            AUTO_ON = "♻️",
            MANUAL_ON = "✅",
            MANUAL_OFF = "❌",
            AUTO_BLOCKED_BATTERY = "🔋",
            IDLE = "💤",
        },
        debug = false,
    },

    finder_window_layout = {
        -- "main" 表示主屏，也可填具体显示器名称。
        target_screen = "main",

        -- 相对屏幕可视区域（0~1）：x/y 为左上角偏移，w/h 为宽高比例。
        unit_rect = {
            x = 0.10,
            y = 0.10,
            w = 0.70,
            h = 0.84,
        },

        -- AppleScript 设置布局的重试时序（秒）。
        retry_delays = {0.05},

        -- 轮询间隔（秒），用于兜底捕获 Finder 打开路径。
        poll_interval = 0.6,

        -- 判断窗口已匹配目标布局时的像素容差。
        match_tolerance = 2,

        debug = true,
    },
}

return GlobalConfig
