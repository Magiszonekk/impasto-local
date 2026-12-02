-- Local keybinds (magiszonek). Loaded after the author's modules/keybinds.lua;
-- `setup update` never touches this directory. Copied here by apply.sh.
local mainMod = "SUPER"

-- · applications
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("spotify"), { description = "Applications · Open Spotify" })
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("vesktop"), { description = "Applications · Open Discord (Vesktop)" })
hl.bind(mainMod .. " + ALT + P", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/phone"),
        { description = "Applications · Phone (scrcpy over adb)" })
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("kitty --class impasto-btop -e btop"),
        { description = "Applications · Open btop" })

-- · notes move from SUPER+S (the author's) to SUPER+N; SUPER+S becomes my
-- · scratchpad toggle, SUPER+ALT+S sends the focused window into it.
-- · (the author's own scratchpad stays on SUPER+Z / SUPER+SHIFT+Z)
hl.unbind(mainMod .. " + S")
hl.bind(mainMod .. " + N", hl.dsp.global("quickshell:notes"),
        { description = "Shell · Open the notes" })
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("scratchpad"),
        { description = "Workspaces · Show or hide the scratchpad (SUPER+S)" })
hl.bind(mainMod .. " + ALT + S", hl.dsp.window.move({ workspace = "special:scratchpad" }),
        { description = "Workspaces · Move the window to the scratchpad (SUPER+ALT+S)" })

-- · fullscreen without the app knowing (the browser keeps its tabs). The
-- · author's bind has to be removed, since the one from custom/ only runs after it.
hl.unbind(mainMod .. " + F")
hl.bind(mainMod .. " + F",
        hl.dsp.window.fullscreen_state({ internal = 2, client = 0, action = "toggle" }),
        { description = "Windows · Full screen (app unaware, so browser keeps its tabs)" })

-- · resize mode: SUPER+R, then arrows or h/j/k/l, Esc/Enter leaves
local RESIZE_STEP = 40
local function resize_by(x, y)
    return hl.dsp.window.resize({ x = x, y = y, relative = true })
end

hl.bind(mainMod .. " + R", hl.dsp.submap("resize"), { description = "Windows · Resize mode" })

hl.define_submap("resize", function()
    hl.bind("left",  resize_by(-RESIZE_STEP, 0), { repeating = true })
    hl.bind("right", resize_by(RESIZE_STEP, 0),  { repeating = true })
    hl.bind("up",    resize_by(0, -RESIZE_STEP), { repeating = true })
    hl.bind("down",  resize_by(0, RESIZE_STEP),  { repeating = true })
    hl.bind("h",     resize_by(-RESIZE_STEP, 0), { repeating = true })
    hl.bind("l",     resize_by(RESIZE_STEP, 0),  { repeating = true })
    hl.bind("k",     resize_by(0, -RESIZE_STEP), { repeating = true })
    hl.bind("j",     resize_by(0, RESIZE_STEP),  { repeating = true })
    hl.bind(mainMod .. " + R", hl.dsp.submap("reset"))
    hl.bind("escape", hl.dsp.submap("reset"))
    hl.bind("Return", hl.dsp.submap("reset"))
end)

-- · SUPER + SHIFT + [1-9,0] sends the window to that workspace (the author moved it
-- · to SUPER+ALT+number). Same numbering as the author's modules/keybinds.lua:
-- · a screen's own ten when the shell writes "screen" to the workspaces file,
-- · otherwise the shared ten. Copy of his screen_order/screen_base, as his are local.
local function screen_order()
    local state = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
    local file  = io.open(state .. "/quickshell/workspaces")
    if not file then
        return nil
    end
    local lines = {}
    for line in file:lines() do
        if line ~= "" and line:sub(1, 1) ~= "#" then
            lines[#lines + 1] = line
        end
    end
    file:close()
    if lines[1] ~= "screen" then
        return nil
    end
    return { table.unpack(lines, 2) }
end

local function screen_base(monitor)
    local order = monitor and screen_order()
    for position, name in ipairs(order or {}) do
        if name == monitor.name then
            return (position - 1) * 10
        end
    end
    return 0
end

for i = 1, 10 do
    local key = i % 10  -- 10 maps to the 0 key
    hl.bind(mainMod .. " + SHIFT + " .. key, function()
        hl.dispatch(hl.dsp.window.move({ workspace = screen_base(hl.get_active_monitor()) + i }))
    end, { description = "Workspaces · Move the window to workspace " .. i .. " (SUPER+SHIFT)" })
end
