# Project Guidelines

## Code Style
- Language: Lua (Hammerspoon runtime), keep files UTF-8.
- Prefer trivial modules under `modules/` and shared helpers under `utils/` for non-trivial logic. If a module grows beyond ~50 lines, you MUST consider making it a Spoon module under `Spoons/` for better organization and potential reuse, the official Hammerspoon Spoon docs' link is provided in the Architecture section below.
- Use snake_case for local variables and functions unless matching Hammerspoon API naming.

## Architecture
- Entry point is `init.lua`.
- Full Architecture:
    - `init.lua`: Main Entry: Keep it minimal, only used to load other and Spoons
    - `config.lua`: Global Variables: Store common settings (like animation speeds, margins). Using global Tables to avoid namespace pollution
    - `keybindings.lua`: Global Hotkeys: Store system-wide hotkeys not tied to specific Spoons
    - `spoons_setup.lua`: Spoon Manager: Dedicated file using `spoon.SpoonInstall:andUse` for all plugins
    - `Spoons/`: The actual directory storing .spoon folders
- Favor event-driven boundaries: watcher/input code emits events, controller code applies system actions.
- Do not duplicate Hammerspoon API behavior; wrap API calls only when adding project-specific policy.
- Official API reference: https://www.hammerspoon.org/docs/index.html
- Official Spoon repository (for reference and potential reuse): https://www.hammerspoon.org/Spoons
- Official Spoon reference: https://github.com/Hammerspoon/hammerspoon/blob/master/SPOONS.md
- For complex Spoons, consider adding a README.md inside the .spoon folder to document its specific configuration and usage.
- When creating new Spoons, follow the official Spoon structure and conventions to ensure consistency and maintainability. You can use `hs.spoons.newSpoon(name, basedir, metadata, [template]) -> string | nil` to create new Spoons based on the official template, which will help maintain a consistent structure across Spoons.

## Example Code

### `init.lua`
```lua
-- 1. Load global configurations
require("config")

-- 2. Load and configure all third-party Spoons
require("spoons_setup")

-- 3. Load custom global keybindings
require("keybindings")

-- Visual feedback when the config reloads
hs.alert.show("Hammerspoon Config Loaded!")
```

### `config.lua`
```lua
-- Create a global namespace for your personal config
GlobalConfig = {
    mod1 = {"cmd", "alt", "ctrl", "shift"}, -- A common 'hyper key' combination
    animationDuration = 0,
    margin = 10
}
```

### `spoons_setup.lua`
```lua
-- 1. Load the built-in SpoonInstall
hs.loadSpoon("SpoonInstall")

-- (Optional) Configure SpoonInstall to use synchronous initialization
spoon.SpoonInstall.use_syncinit = true

-- 2. Use the :andUse() magic
-- For example, let's install a popular window manager Spoon
spoon.SpoonInstall:andUse(
    "MiroWindowsManager", {
        -- repo = "default", (Downloads from the official repo by default, but you can specify custom ones)
        config = {
            grid = "6x4"
        },
        hotkeys = {
            up = { {"cmd", "alt", "ctrl"}, "Up" },
            down = { {"cmd", "alt", "ctrl"}, "Down" }
        },
        start = true
    }
)
```

## Build and Test
- No compile step; this workspace is interpreted by Hammerspoon.
- Primary validation loop:
    1. Edit Lua files.
    2. Reload Hammerspoon config.
    3. Verify behavior in Hammerspoon Console and macOS system behavior.
- For bug fixes, prefer adding small reproducible test helpers/scripts when practical (for example, monitor/event dump scripts) rather than broad refactors.

## Conventions
- Preserve user environment safety: avoid destructive system actions unless explicitly requested.
- Use configurable constants/tables for machine-specific values (monitor names, intervals, hotkeys), instead of hardcoding in multiple places.
- Keep logging conditional and concise so normal operation stays quiet.
- If introducing new dependencies or setup steps, document them in `README.md` when that file exists.
- **Use Chinese** as documents, comments, and outputs language.
- Use 4 subagents for every missions:
    1. **Planning Agent**: Responsible for breaking down the overall task into smaller, manageable subtasks and coordinating the efforts of the other agents.
    2. **Code Agent**: Focuses on writing and refactoring code, ensuring it adheres to the project's style and architecture guidelines.
    3. **Documentation Agent**: Responsible for maintaining clear and concise documentation, including comments in code and updates to `README.md` when necessary.
    4. **Testing Agent**: Ensures that any new code is properly tested, either through manual testing scripts or by adding test helpers to validate functionality. You HAVE TO confirm with the testing agent that the code is correct and meets the requirements. Each new feature or bug fix should be tested at least 3 times with different test cases to ensure reliability before being considered complete. 
- DO NOT finish the task and output the final code until the testing agent confirms the code is correct and meets the requirements. If the code is not correct, the testing agent should provide feedback and suggestions for improvement, and the code agent should make the necessary changes before proceeding to the next step.
