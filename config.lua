--[[
Author       : Yue Wu wuyue8848@gmail.com
Date         : 2026-04-05 23:36:30
LastEditors  : Yue Wu wuyue8848@gmail.com
LastEditTime : 2026-04-06 07:38:02
FilePath     : /config.lua
Description  : 全局配置，集中管理可调参数。
--]]

--- 使用全局表作为个人配置命名空间，避免散落的全局变量污染。
GlobalConfig = {
    hyperkey = {"cmd", "alt", "ctrl", "shift"}, -- 全局修饰键，供快捷键使用
    animationDuration = 0,
    margin = 10,

--------------------------------------------------------------------------------
--- sleep_guard 相关配置，控制睡眠守护功能的行为和状态显示。
--------------------------------------------------------------------------------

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

--------------------------------------------------------------------------------
--- finder_window_layout 相关配置，控制 Finder 窗口布局调整的行为和路径画像功能。
--------------------------------------------------------------------------------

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

        -- 在不同屏幕比例下自适应宽度，保持窗口长宽比一致。
        enable_aspect_adaptive_width = true,

        -- 参考屏幕比例（当前参数基于 16:9 调校）。
        reference_screen_aspect_ratio = 16 / 9,

        -- 自适应宽度比例上限，防止超宽屏下窗口过宽。
        max_adaptive_width_ratio = 0.95,

        -- Finder 激活后短时触发窗口（秒）。
        activation_window_seconds = 1.5,

        -- 最小排队间隔（秒），用于防抖。
        min_queue_interval = 0.30,

        -- 打开 dmg 形成的卷窗口时，跳过尺寸调整。
        skip_disk_image_window = true,

        -- 是否启用路径画像学习与应用。
        enable_path_profiles = true,

        -- 路径画像存储文件，建议使用 /tmp，重启后会自然失效。
        path_profile_storage_path = "/tmp/finder_window_layout_profiles.json",

        -- 手动修改窗口后，学习新尺寸前的等待时间（秒）。
        path_profile_record_suppression_seconds = 1.0,

        -- 路径画像图标是否显示在状态栏。
        enable_path_profile_menubar = true,

        -- 状态栏图标/标题样式。
        path_profile_menubar_title = "FW 🗂",
        path_profile_menubar_tooltip = "路径画像",

        -- 路径在状态栏菜单中的显示模式。
        -- 可选：absolute, tilde, home_relative, basename, tail, volume_relative, smart
        path_profile_menu_display_mode = "smart",

        -- tail / smart 模式下，显示末尾多少级目录。
        path_profile_menu_tail_components = 2,

        debug = false,
    },
}

return GlobalConfig
