--[[
Author       : Yue Wu <wuyue8848@gmail.com>
Date         : 2026-03-21 22:52:02
LastEditors  : Yue Wu <wuyue8848@gmail.com>
LastEditTime : 2026-03-29 00:00:00
FilePath     : /init.lua
Description  : Hammerspoon 配置入口，按顺序加载配置、Spoon 与全局快捷键。
--]]

-- 1. 加载全局配置
require("config")

-- 2. 加载并配置 Spoon
require("spoons_setup")

-- 3. 加载全局快捷键
require("keybindings")

-- 4. 重载提示
hs.alert.show("Hammerspoon Config Loaded!")