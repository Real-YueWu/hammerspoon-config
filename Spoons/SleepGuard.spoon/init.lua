--- === SleepGuard ===
--- 根据显示器连接状态与供电状态自动控制防休眠策略。
---
--- 兼容旧模块字段：
--- * target_monitor_names
--- * display_awake_monitor_names
--- * allow_auto_on_battery
--- * title_prefix
--- * status_tokens
--- * debug

--- @diagnostic disable: undefined-field

local obj = {}
obj.__index = obj

obj.name = "SleepGuard"
obj.version = "1.0"
obj.author = "Yue Wu <wuyue8848@gmail.com>"
obj.license = "MIT"
obj.homepage = ""

obj.target_monitor_names = {}
obj.display_awake_monitor_names = nil
obj.allow_auto_on_battery = true
obj.title_prefix = "NS"
obj.status_tokens = {
    AUTO_ON = "♻️",
    MANUAL_ON = "✅",
    MANUAL_OFF = "❌",
    AUTO_BLOCKED_BATTERY = "🔋",
    IDLE = "💤",
}
obj.debug = false

obj.defaultHotkeys = nil

local function build_monitor_name_set(names)
    local monitor_name_set = {}
    for _, name in ipairs(names or {}) do
        if type(name) == "string" and name ~= "" then
            monitor_name_set[name] = true
        end
    end
    return monitor_name_set
end

function obj:_log(msg)
    if self.debug then
        hs.printf("[SleepGuard] %s", msg)
    end
end

function obj:_reset_runtime_state()
    self.state = {
        menubar = nil,
        screen_watcher = nil,
        battery_watcher = nil,
        has_target_monitor = false,
        has_display_awake_monitor = false,
        is_on_battery = false,
        power_source = "Unknown",
        enabled_system = false,
        enabled_display = false,
        manual_override = nil,
        monitor_name_set = {},
        display_awake_monitor_name_set = {},
    }
end

function obj:_rebuild_monitor_sets()
    local display_awake_names = self.display_awake_monitor_names
    if type(display_awake_names) ~= "table" then
        display_awake_names = self.target_monitor_names
    end

    self.state.monitor_name_set = build_monitor_name_set(self.target_monitor_names)
    self.state.display_awake_monitor_name_set = build_monitor_name_set(display_awake_names)
end

function obj:_detect_target_monitor_connected()
    for _, screen in ipairs(hs.screen.allScreens()) do
        local name = screen:name()
        if name and self.state.monitor_name_set[name] then
            return true
        end
    end
    return false
end

function obj:_detect_display_awake_monitor_connected()
    for _, screen in ipairs(hs.screen.allScreens()) do
        local name = screen:name()
        if name and self.state.display_awake_monitor_name_set[name] then
            return true
        end
    end
    return false
end

function obj:_detect_power_source()
    local source = hs.battery.powerSource()
    if source == nil then
        source = "Unknown"
    end
    self.state.power_source = source
    self.state.is_on_battery = (source ~= "AC Power")
end

function obj:_determine_desired_system_enabled()
    if self.state.manual_override ~= nil then
        return self.state.manual_override, "manual"
    end
    if not self.state.has_target_monitor then
        return false, "auto_no_target"
    end
    if self.state.is_on_battery and not self.allow_auto_on_battery then
        return false, "auto_blocked_battery"
    end
    return true, "auto_target"
end

function obj:_determine_desired_display_enabled(system_enabled)
    if not system_enabled then
        return false
    end
    return self.state.has_display_awake_monitor
end

function obj:_get_status_key(decision_reason)
    if self.state.manual_override == true then
        return "MANUAL_ON"
    end
    if self.state.manual_override == false then
        return "MANUAL_OFF"
    end
    if decision_reason == "auto_blocked_battery" and self.state.has_target_monitor then
        return "AUTO_BLOCKED_BATTERY"
    end
    if self.state.enabled_system then
        return "AUTO_ON"
    end
    return "IDLE"
end

function obj:_update_menubar(decision_reason)
    if not self.state.menubar then
        return
    end

    local status_key = self:_get_status_key(decision_reason)
    local status_token = self.status_tokens[status_key] or "???"
    local title = string.format("%s %s", self.title_prefix, status_token)
    self.state.menubar:setTitle(title)

    local effective_text = self.state.enabled_system and "开启" or "关闭"
    local display_text = self.state.enabled_display and "保持常亮" or "允许关闭"
    local auto_text = self.state.has_target_monitor and "是" or "否"
    local display_monitor_text = self.state.has_display_awake_monitor and "是" or "否"
    local manual_text = "自动"
    if self.state.manual_override == true then
        manual_text = "手动强制开启"
    elseif self.state.manual_override == false then
        manual_text = "手动强制关闭"
    end

    self.state.menubar:setTooltip(string.format(
        "休眠守护\n系统防休眠: %s\n显示器策略: %s\n目标显示器已连接: %s\n显示常亮显示器已连接: %s\n供电状态: %s\n模式: %s",
        effective_text,
        display_text,
        auto_text,
        display_monitor_text,
        self.state.power_source,
        manual_text
    ))
end

function obj:_apply_power_assertion(system_enabled, display_enabled)
    if self.state.enabled_system == system_enabled and self.state.enabled_display == display_enabled then
        return
    end

    self.state.enabled_system = system_enabled
    self.state.enabled_display = display_enabled

    hs.caffeinate.set("systemIdle", system_enabled)
    hs.caffeinate.set("displayIdle", display_enabled)

    self:_log(string.format("系统防休眠=%s, 显示器防休眠=%s", tostring(system_enabled), tostring(display_enabled)))
end

function obj:_sync_state(reason)
    self.state.has_target_monitor = self:_detect_target_monitor_connected()
    self.state.has_display_awake_monitor = self:_detect_display_awake_monitor_connected()
    self:_detect_power_source()

    local desired_system_enabled, decision_reason = self:_determine_desired_system_enabled()
    local desired_display_enabled = self:_determine_desired_display_enabled(desired_system_enabled)
    self:_apply_power_assertion(desired_system_enabled, desired_display_enabled)
    self:_update_menubar(decision_reason)

    self:_log(string.format(
        "状态同步(%s), enabled_system=%s, enabled_display=%s, has_target_monitor=%s, has_display_awake_monitor=%s, is_on_battery=%s, manual_override=%s",
        reason,
        tostring(self.state.enabled_system),
        tostring(self.state.enabled_display),
        tostring(self.state.has_target_monitor),
        tostring(self.state.has_display_awake_monitor),
        tostring(self.state.is_on_battery),
        tostring(self.state.manual_override)
    ))
end

function obj:_on_menubar_click()
    if self.state.enabled_system then
        self.state.manual_override = false
    else
        self.state.manual_override = true
    end
    self:_sync_state("menubar click")
end

function obj:_on_power_source_change()
    self:_sync_state("power source changed")
end

function obj:_on_screen_change()
    local previous_has_target = self.state.has_target_monitor
    local current_has_target = self:_detect_target_monitor_connected()

    if previous_has_target and not current_has_target then
        self.state.manual_override = nil
    end

    self:_sync_state("screen changed")
end

function obj:apply_config(config)
    if type(config) ~= "table" then
        return self
    end

    if type(config.target_monitor_names) == "table" then
        self.target_monitor_names = config.target_monitor_names
    end
    if type(config.display_awake_monitor_names) == "table" then
        self.display_awake_monitor_names = config.display_awake_monitor_names
    elseif config.display_awake_monitor_names == nil then
        self.display_awake_monitor_names = nil
    end
    if type(config.allow_auto_on_battery) == "boolean" then
        self.allow_auto_on_battery = config.allow_auto_on_battery
    end
    if type(config.title_prefix) == "string" and config.title_prefix ~= "" then
        self.title_prefix = config.title_prefix
    end
    if type(config.status_tokens) == "table" then
        for key, value in pairs(config.status_tokens) do
            if type(value) == "string" and value ~= "" then
                self.status_tokens[key] = value
            end
        end
    end
    if type(config.debug) == "boolean" then
        self.debug = config.debug
    end

    return self
end

function obj:init()
    self:_reset_runtime_state()
    self:_rebuild_monitor_sets()
    self:_detect_power_source()
    self:_log("Spoon 初始化完成")
    return self
end

function obj:start()
    if self._started then
        return self
    end

    if not self.state then
        self:init()
    end

    self:_rebuild_monitor_sets()

    if not self.state.menubar then
        self.state.menubar = hs.menubar.new()
    end
    if self.state.menubar then
        self.state.menubar:setClickCallback(function()
            self:_on_menubar_click()
        end)
    end

    self.state.screen_watcher = hs.screen.watcher.new(function()
        self:_on_screen_change()
    end)
    self.state.screen_watcher:start()

    self.state.battery_watcher = hs.battery.watcher.new(function()
        self:_on_power_source_change()
    end)
    self.state.battery_watcher:start()

    self._started = true
    self:_sync_state("start")
    return self
end

function obj:stop()
    if not self._started then
        return self
    end

    if self.state.screen_watcher then
        self.state.screen_watcher:stop()
        self.state.screen_watcher = nil
    end

    if self.state.battery_watcher then
        self.state.battery_watcher:stop()
        self.state.battery_watcher = nil
    end

    if self.state.menubar then
        self.state.menubar:delete()
        self.state.menubar = nil
    end

    self.state.manual_override = nil
    self.state.has_target_monitor = false
    self.state.has_display_awake_monitor = false
    self:_apply_power_assertion(false, false)

    self._started = false
    self:_log("Spoon 已停止")
    return self
end

function obj:bindHotkeys(mapping)
    if not mapping then
        return self
    end

    local hotkeys = {
        toggle = function()
            self:_on_menubar_click()
        end,
    }

    hs.spoons.bindHotkeysToSpec(hotkeys, mapping)
    return self
end

return obj
