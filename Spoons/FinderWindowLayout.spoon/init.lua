--- === FinderWindowLayout ===
---
--- 统一控制 Finder 窗口在打开时的默认大小与位置。
--- 布局设置与尺寸查询均通过 AppleScript 完成，避免 hs.window 行为差异。

---@diagnostic disable: undefined-field

local obj = {}
obj.__index = obj

obj.name = "FinderWindowLayout"
obj.version = "1.1"
obj.author = "Yue Wu <wuyue8848@gmail.com>"
obj.license = "MIT"
obj.homepage = ""

obj.target_screen = "main"
obj.unit_rect = {
    x = 0.10,
    y = 0.08,
    w = 0.80,
    h = 0.84,
}
obj.retry_delays = {0.05}
obj.poll_interval = 0.6
obj.match_tolerance = 2
obj.activation_window_seconds = 1.5
obj.min_queue_interval = 0.30
obj.enable_aspect_adaptive_width = true
obj.reference_screen_aspect_ratio = 16 / 9
obj.max_adaptive_width_ratio = 0.95
obj.skip_disk_image_window = true
obj.debug = false

local function shallow_copy_table(value)
    local copied = {}
    for key, item in pairs(value or {}) do
        copied[key] = item
    end
    return copied
end

local function looks_like_unit_rect(rect)
    if type(rect) ~= "table" then
        return false
    end
    return type(rect.x) == "number"
        and type(rect.y) == "number"
        and type(rect.w) == "number"
        and type(rect.h) == "number"
end

function obj:_log(message)
    if self.debug then
        hs.printf("[FinderWindowLayout] %s", message)
    end
end

function obj:_reset_runtime_state()
    self.state = {
        app_watcher = nil,
        poll_timer = nil,
        pending_timers = {},
        last_window_count = nil,
        last_finder_activated_at = nil,
        last_queue_at = nil,
    }
end

function obj:_is_in_activation_window(now_ts)
    if not self.state.last_finder_activated_at then
        return false
    end
    return (now_ts - self.state.last_finder_activated_at) <= self.activation_window_seconds
end

function obj:_run_applescript(script)
    local ok, result, err = hs.osascript.applescript(script)
    if not ok and err then
        self:_log(string.format("AppleScript 执行失败: %s", tostring(err)))
    end
    return ok, result
end

function obj:_resolve_target_screen()
    if self.target_screen == "main" or self.target_screen == nil then
        return hs.screen.mainScreen()
    end

    if type(self.target_screen) == "string" and self.target_screen ~= "" then
        local named_screen = hs.screen.find(self.target_screen)
        if named_screen then
            return named_screen
        end
    end

    return hs.screen.mainScreen()
end

function obj:_calculate_target_frame(screen)
    local screen_frame = screen:frame()
    local unit = self.unit_rect
    local width_ratio = unit.w

    if self.enable_aspect_adaptive_width and self.reference_screen_aspect_ratio > 0 then
        local current_aspect = screen_frame.w / screen_frame.h
        if current_aspect > 0 then
            width_ratio = (self.reference_screen_aspect_ratio * unit.w) / current_aspect
            if width_ratio < 0 then
                width_ratio = 0
            elseif width_ratio > self.max_adaptive_width_ratio then
                width_ratio = self.max_adaptive_width_ratio
            end
        end
    end

    return {
        x = screen_frame.x + (screen_frame.w * unit.x),
        y = screen_frame.y + (screen_frame.h * unit.y),
        w = screen_frame.w * width_ratio,
        h = screen_frame.h * unit.h,
    }
end

function obj:_get_front_window_target_path()
    local script = [[
        tell application "Finder"
            if (count of windows) is 0 then
                return "NO_WINDOW"
            end if
            try
                set p to POSIX path of (target of front window as alias)
                return p
            on error
                return "UNKNOWN_TARGET"
            end try
        end tell
    ]]

    local ok, result = self:_run_applescript(script)
    if ok and type(result) == "string" then
        return result
    end
    return nil
end

function obj:_is_front_window_disk_image_volume()
    if not self.skip_disk_image_window then
        return false
    end

    local target_path = self:_get_front_window_target_path()
    if not target_path or target_path == "NO_WINDOW" or target_path == "UNKNOWN_TARGET" then
        return false
    end

    if not target_path:match("^/Volumes/") then
        return false
    end

    -- diskutil info 对 /Volumes/卷名/子目录 可能无法返回协议信息，
    -- 统一提升到卷根路径进行识别，避免 dmg 子目录误判。
    local volume_root = target_path:match("^(/Volumes/[^/]+)")
    if not volume_root then
        return false
    end

    local quoted_path = string.format("%q", volume_root)

    local function read_protocol_key(key)
        local command = "/usr/sbin/diskutil info -plist "
            .. quoted_path
            .. " 2>/dev/null | /usr/bin/plutil -extract "
            .. key
            .. " raw -o - - 2>/dev/null"

        local output, status = hs.execute(command)
        if not status then
            return nil
        end
        return (output or ""):gsub("^%s+", ""):gsub("%s+$", "")
    end

    local protocol = read_protocol_key("Protocol")
    local bus_protocol = read_protocol_key("BusProtocol")

    local is_disk_image = (protocol == "Disk Image") or (bus_protocol == "Disk Image")
    self:_log(string.format(
        "dmg 识别 | target=%s | volume=%s | Protocol=%s | BusProtocol=%s | is_dmg=%s",
        target_path,
        volume_root,
        tostring(protocol),
        tostring(bus_protocol),
        tostring(is_disk_image)
    ))

    return is_disk_image
end

function obj:_frame_to_finder_bounds(frame)
    local x1 = math.floor(frame.x + 0.5)
    local y1 = math.floor(frame.y + 0.5)
    local x2 = math.floor((frame.x + frame.w) + 0.5)
    local y2 = math.floor((frame.y + frame.h) + 0.5)
    return x1, y1, x2, y2
end

function obj:_finder_window_count()
    local script = [[
        tell application "Finder"
            return (count of windows) as integer
        end tell
    ]]

    local ok, result = self:_run_applescript(script)
    if ok and type(result) == "number" then
        return result
    end
    return nil
end

function obj:_get_front_window_bounds_text()
    local script = [[
        tell application "Finder"
            if (count of windows) is 0 then
                return "NO_WINDOW"
            end if
            set b to bounds of front window
            return (item 1 of b as text) & "," & (item 2 of b as text) & "," & (item 3 of b as text) & "," & (item 4 of b as text)
        end tell
    ]]

    local ok, result = self:_run_applescript(script)
    if ok and type(result) == "string" then
        return result
    end
    return nil
end

function obj:_parse_bounds_text(text)
    if type(text) ~= "string" then
        return nil
    end

    local x1, y1, x2, y2 = text:match("^%s*(-?%d+)%s*,%s*(-?%d+)%s*,%s*(-?%d+)%s*,%s*(-?%d+)%s*$")
    if not x1 then
        return nil
    end

    return tonumber(x1), tonumber(y1), tonumber(x2), tonumber(y2)
end

function obj:_check_window_size(target_bounds)
    local text = self:_get_front_window_bounds_text()
    if text == nil then
        return false, "无法读取当前窗口尺寸"
    end
    if text == "NO_WINDOW" then
        return false, "当前没有 Finder 窗口"
    end

    local x1, y1, x2, y2 = self:_parse_bounds_text(text)
    if not x1 then
        return false, string.format("窗口 bounds 解析失败: %s", text)
    end

    local current_width = x2 - x1
    local current_height = y2 - y1
    local target_width = target_bounds.x2 - target_bounds.x1
    local target_height = target_bounds.y2 - target_bounds.y1
    local tolerance = self.match_tolerance

    local matched = math.abs(current_width - target_width) <= tolerance
        and math.abs(current_height - target_height) <= tolerance

    local detail = string.format(
        "当前=%dx%d, 目标=%dx%d, 容差=%dpx",
        current_width,
        current_height,
        target_width,
        target_height,
        tolerance
    )

    return matched, detail
end

function obj:_apply_layout_once(reason)
    local target_screen = self:_resolve_target_screen()
    if not target_screen then
        return false
    end

    if self:_is_front_window_disk_image_volume() then
        self:_log(string.format("跳过调整 | 触发=%s | 原因=当前窗口属于 dmg 挂载卷", reason or "unknown"))
        return true
    end

    local frame = self:_calculate_target_frame(target_screen)
    local x1, y1, x2, y2 = self:_frame_to_finder_bounds(frame)
    local target_bounds = {x1 = x1, y1 = y1, x2 = x2, y2 = y2}

    -- 仅按窗口大小判断是否需要调整：大小一致时不改位置。
    local matched_before, detail_before = self:_check_window_size(target_bounds)
    if matched_before then
        self:_log(string.format(
            "跳过调整 | 触发=%s | 原因=窗口大小已匹配（位置允许不同） | %s",
            reason or "unknown",
            detail_before
        ))
        return true
    end

    self:_log(string.format(
        "执行调整 | 触发=%s | 原因=窗口大小未匹配 | %s",
        reason or "unknown",
        detail_before
    ))

    local script = string.format([[
        tell application "Finder"
            if (count of windows) > 0 then
                set bounds of front window to {%d, %d, %d, %d}
                return "OK"
            end if
            return "NO_WINDOW"
        end tell
    ]], x1, y1, x2, y2)

    local ok, result = self:_run_applescript(script)
    if not ok then
        self:_log(string.format("调整失败 | 触发=%s | 原因=AppleScript 执行失败", reason or "unknown"))
        return false
    end

    if result == "NO_WINDOW" then
        self:_log(string.format("调整跳过 | 触发=%s | 原因=当前没有 Finder 窗口", reason or "unknown"))
        return false
    end

    if result ~= "OK" then
        self:_log(string.format("调整失败 | 触发=%s | 原因=AppleScript 返回异常: %s", reason or "unknown", tostring(result)))
        return false
    end

    local matched_after, detail_after = self:_check_window_size(target_bounds)
    if matched_after then
        self:_log(string.format("调整完成 | 触发=%s | 结果=窗口大小已匹配 | %s", reason or "unknown", detail_after))
        return true
    end

    self:_log(string.format("调整后未达预期 | 触发=%s | %s", reason or "unknown", detail_after))
    return false
end

function obj:_queue_apply(reason)
    local now_ts = hs.timer.secondsSinceEpoch()
    if self.state.last_queue_at and (now_ts - self.state.last_queue_at) < self.min_queue_interval then
        self:_log(string.format("跳过排队 | 触发=%s | 原因=触发过于频繁", reason or "unknown"))
        return
    end

    -- 新触发到来时清理旧重试，避免队列堆积导致重复 AppleScript 调用。
    self:_cancel_all_pending_timers()
    self.state.last_queue_at = now_ts

    self:_log(string.format("进入排队 | 触发=%s | 重试次数=%d", reason or "unknown", #self.retry_delays))
    for _, delay in ipairs(self.retry_delays) do
        local timer = hs.timer.doAfter(delay, function()
            self:_apply_layout_once(reason)
        end)
        table.insert(self.state.pending_timers, timer)
    end
end

function obj:_cancel_all_pending_timers()
    for _, timer in ipairs(self.state.pending_timers) do
        timer:stop()
    end
    self.state.pending_timers = {}
end

function obj:_on_poll_tick()
    local count = self:_finder_window_count()
    local now_ts = hs.timer.secondsSinceEpoch()
    local in_activation_window = self:_is_in_activation_window(now_ts)

    local changed = false
    if self.state.last_window_count == nil then
        changed = true
    elseif count ~= self.state.last_window_count then
        changed = true
    end

    if count and count > 0 then
        if changed or in_activation_window then
            self:_queue_apply("poll")
        end
    end

    self.state.last_window_count = count
end

function obj:_on_finder_app_event(event_type)
    if event_type == hs.application.watcher.launched then
        self:_queue_apply("finder launched")
        return
    end

    if event_type == hs.application.watcher.activated then
        self.state.last_finder_activated_at = hs.timer.secondsSinceEpoch()
        self:_queue_apply("finder activated")
    end
end

function obj:apply_config(config)
    if type(config) ~= "table" then
        return self
    end

    if (config.target_screen == "main") or (type(config.target_screen) == "string" and config.target_screen ~= "") then
        self.target_screen = config.target_screen
    end

    if looks_like_unit_rect(config.unit_rect) then
        self.unit_rect = shallow_copy_table(config.unit_rect)
    end

    if type(config.retry_delays) == "table" and #config.retry_delays > 0 then
        local validated_delays = {}
        for _, delay in ipairs(config.retry_delays) do
            if type(delay) == "number" and delay >= 0 then
                table.insert(validated_delays, delay)
            end
        end
        if #validated_delays > 0 then
            self.retry_delays = validated_delays
        end
    end

    if type(config.poll_interval) == "number" and config.poll_interval >= 0.2 then
        self.poll_interval = config.poll_interval
    end

    if type(config.activation_window_seconds) == "number" and config.activation_window_seconds >= 0 then
        self.activation_window_seconds = config.activation_window_seconds
    end

    if type(config.min_queue_interval) == "number" and config.min_queue_interval >= 0 then
        self.min_queue_interval = config.min_queue_interval
    end

    if type(config.enable_aspect_adaptive_width) == "boolean" then
        self.enable_aspect_adaptive_width = config.enable_aspect_adaptive_width
    end

    if type(config.reference_screen_aspect_ratio) == "number" and config.reference_screen_aspect_ratio > 0 then
        self.reference_screen_aspect_ratio = config.reference_screen_aspect_ratio
    end

    if type(config.max_adaptive_width_ratio) == "number" and config.max_adaptive_width_ratio > 0 then
        self.max_adaptive_width_ratio = config.max_adaptive_width_ratio
    end

    if type(config.skip_disk_image_window) == "boolean" then
        self.skip_disk_image_window = config.skip_disk_image_window
    end

    if type(config.match_tolerance) == "number" and config.match_tolerance >= 0 then
        self.match_tolerance = config.match_tolerance
    end

    if type(config.debug) == "boolean" then
        self.debug = config.debug
    end

    return self
end

function obj:init()
    self:_reset_runtime_state()
    return self
end

function obj:start()
    if self._started then
        return self
    end

    if not self.state then
        self:init()
    end

    self.state.app_watcher = hs.application.watcher.new(function(app_name, event_type)
        if app_name == "Finder" then
            self:_on_finder_app_event(event_type)
        end
    end)
    self.state.app_watcher:start()

    self.state.poll_timer = hs.timer.doEvery(self.poll_interval, function()
        self:_on_poll_tick()
    end)
    self.state.poll_timer:start()

    self._started = true
    self:_queue_apply("spoon start")
    self:_log("Spoon 已启动")
    return self
end

function obj:stop()
    if not self._started then
        return self
    end

    self:_cancel_all_pending_timers()

    if self.state.poll_timer then
        self.state.poll_timer:stop()
        self.state.poll_timer = nil
    end

    if self.state.app_watcher then
        self.state.app_watcher:stop()
        self.state.app_watcher = nil
    end

    self._started = false
    self:_log("Spoon 已停止")
    return self
end

return obj
