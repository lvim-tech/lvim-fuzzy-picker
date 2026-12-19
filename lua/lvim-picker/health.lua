-- lvim-picker.health: `:checkhealth lvim-picker` — reports that the finders are loadable, their required
-- deps (lvim-ui toolkit, lvim-utils base, the lvim-fuzzy matching engine) are present, and which optional integrations exist (lvim-hud for the statusline title overlay,
-- lvim-msgarea for the area dock).
--
---@module "lvim-picker.health"

local M = {}

local health = vim.health
local start = health.start
local ok = health.ok
local warn = health.warn
local err = health.error
local info = health.info

---@param mod string
---@return boolean
local function has(mod)
    return (pcall(require, mod))
end

function M.check()
    start("lvim-picker")

    if vim.fn.has("nvim-0.13") == 1 then
        ok("Neovim >= 0.13")
    else
        err("Neovim >= 0.13 required")
    end

    if has("lvim-utils.utils") then
        ok("lvim-utils (base) is available")
    else
        err("lvim-utils not found — lvim-picker requires it")
    end

    if has("lvim-ui.surface") then
        ok("lvim-ui toolkit is available")
    else
        err("lvim-ui not found — lvim-picker builds its finders on it")
    end

    -- The matching engine of the tint (Lua-list) backend: prepared-context ranking through lvim-fuzzy.
    if has("lvim-fuzzy") then
        local lf = require("lvim-fuzzy")
        if lf.native_loaded() then
            ok(("lvim-fuzzy engine is available (backend: %s)"):format(lf.backend()))
        else
            err(
                "lvim-fuzzy's native library is not loaded: "
                    .. tostring(lf.load_error and lf.load_error() or "?")
                    .. " — every finder needs it (see :checkhealth lvim-fuzzy)"
            )
        end
    else
        err("lvim-fuzzy not found — lvim-picker ranks every finder through it (install lvim-tech/lvim-fuzzy-nvim)")
    end

    if has("lvim-picker") and has("lvim-picker.fuzzy") then
        ok("lvim-picker loaded (finders + fuzzy engine)")
    else
        err("lvim-picker modules failed to load")
    end

    -- Optional integrations.
    if has("lvim-utils.dock") and has("lvim-picker.config") then
        ok(
            "lvim-utils.dock present — each finder KIND is a dock-stack entry; "
                .. "natural close parks+remembers (cycle <Leader>n/p, kill <Leader>x, menu <Leader>m)"
        )
        -- Report the picker's own docking mode + any per-layout force overrides (a caller can still override
        -- either per call via opts.dock_stack / opts.force).
        local cfg = require("lvim-picker.config")
        if cfg.dock.dock_stack == false then
            info("config.dock.dock_stack = false — finders open geometry-only (standalone), NOT in the dock stack")
        else
            ok("config.dock.dock_stack = true — finders join the managed dock stack")
        end
        for _, lay in ipairs({ "float", "area", "bottom" }) do
            local f = (cfg.dock.force or {})[lay]
            if type(f) == "table" and next(f) then
                info(
                    ("config.dock.force.%s set — anchored geometry override over the central dock geometry"):format(
                        lay
                    )
                )
            end
        end
    else
        err("lvim-utils.dock or lvim-picker.config failed to load — lvim-utils is required (update it)")
    end
    -- the plugin host: the picture / PDF / archive previews and the open rule come from the shared plugins
    local has_host, host = pcall(require, "lvim-utils.pluginhost")
    local which = has_host and host.which or function()
        return nil
    end
    if which("lvim-plugin") then
        ok("lvim-plugin found — the picture / PDF / archive / table previews and the open rule come from the shared plugins")
    else
        info("lvim-plugin is not installed — no picture / PDF / archive previews; text previews work as before (optional; install: sh scripts/install.sh)")
    end
    if which("lvim-player") then
        ok("lvim-player found — sound and video in the preview (<C-]>)")
    else
        info("lvim-player is not installed — no sound or video in the preview (optional; install: sh scripts/install.sh)")
    end
    -- the modes (git log, processes, docker, …) are defined once, in the modes plugin, served by the plugin host
    if which("lvim-plugin") then
        local modes
        require("lvim-picker.modes").list(function(m)
            modes = m
        end)
        vim.wait(3000, function()
            return modes ~= nil
        end, 20)
        if modes and #modes > 0 then
            ok(("lvim-fuzzy-plugin-modes found — %d modes as finders (`:LvimPicker mode <name>`)"):format(#modes))
        else
            info("the modes plugin is not installed (sh scripts/install.sh) — the modes (git log, processes, docker, …) are off; the native finders work as before (optional)")
        end
    else
        info("lvim-plugin is not installed (sh scripts/install.sh) — the modes (git log, processes, docker, …) are off; the native finders work as before (optional)")
    end
    if has("lvim-hud.overlay") then
        ok("lvim-hud present — a finder title can publish to the statusline overlay")
    else
        info("lvim-hud not installed — statusline title overlay is disabled (optional)")
    end
    if has("lvim-msgarea") then
        ok("lvim-msgarea present — the `area` layout docks in the message zone")
    else
        info("lvim-msgarea not installed — the `area` layout grows cmdheight on its own (optional)")
    end
end

return M
