-- lvim-picker.help: the finder's keymap CHEATSHEET, built from the LIVE `config.keys` so a rebind is
-- reflected and a disabled key ("" / {}) drops its row; the fixed keys of the list are listed beside them. The
-- window itself — the rows, the column alignment, the odd/even striping, the hidden cursor and the colours —
-- is the shared `lvim-ui.help` component's; nothing is themed or laid out here.
--
-- Every key it lists is a NORMAL-mode key (`<Esc>` off the query first) unless it says otherwise: while you are
-- typing, the query owns the keyboard, so `g?` is a normal-mode chord like the picker's other plain keys.
--
---@module "lvim-picker.help"

local config = require("lvim-picker.config")

local M = {}

-- The rows, in display order: a key id in `config.keys` (an OPEN-METHOD row is keyed by its
-- `open_methods.<id>.n`, the list key), or a FIXED key of the list (`fixed = "<lhs>"`).
---@type { [1]: string, [2]: string, [3]: boolean?, fixed?: string }[]
local HELP = {
    { "accept", "open the focused item", fixed = "<CR>" },
    { "open_keep", "open the file and stay in the finder" },
    { "vsplit", "open in a vertical split", true }, -- true = an open_methods entry (its `n` key)
    { "hsplit", "open in a horizontal split", true },
    { "mark", "toggle the row's mark (multi-select)" },
    { "quickfix", "send the marked rows to the quickfix list" },
    { "preview", "scroll the preview down / up", fixed = "<C-d> / <C-u>" },
    { "preview_line_down", "scroll the preview one line down" },
    { "preview_line_up", "scroll the preview one line up" },
    { "preview_next", "turn the preview: right → left → above" },
    { "preview_prev", "turn the preview the other way" },
    { "preview_toggle", "hide / show the preview, wherever it is" },
    { "play", "a sound or a video in the preview: its player (lvim-player)" },
    { "open_with", "open the file with a program of your choice (d: the default for its extension)" },
    { "grep_filter", "live grep: toggle GREP ⇄ FILTER" },
    { "grep_scope", "grep filter: scope line → path → file" },
    { "move", "move the selection (C-j / C-k while typing)", fixed = "j / k" },
    { "focus", "back to typing", fixed = "/ or <C-f>" },
    { "abort", "close the finder", fixed = "q / <Esc>" },
}

--- A config key value (a single key or a LIST of keys) → the label shown in the cheatsheet; "" / {} (a
--- disabled action) → nil, so the row is dropped.
---@param v string|string[]|nil
---@return string?
local function label(v)
    if type(v) == "table" then
        local parts = {}
        for _, k in ipairs(v) do
            if type(k) == "string" and k ~= "" then
                parts[#parts + 1] = k
            end
        end
        return #parts > 0 and table.concat(parts, " / ") or nil
    end
    if type(v) == "string" and v ~= "" then
        return v
    end
    return nil
end

--- Open the finder's keymap cheatsheet (both backends). Only the LIVE, ENABLED keys appear.
---
--- `actions` are the CURRENT finder's per-call row actions (`opts.keys` — e.g. the LSP diagnostics list's
--- code-action / yank keys): they are as much a key of the open finder as the shared ones, so they get their
--- own rows (named after the action, which is also its footer chip's label). An unnamed action is skipped —
--- it has nothing to say in a sheet.
---@param actions? { key: string, name?: string }[]
function M.show(actions)
    local k = config.keys or {}
    local om = k.open_methods or {}
    local items = {}
    for _, e in ipairs(HELP) do
        local lhs = e[3] and (type(om[e[1]]) == "table" and om[e[1]].n or nil) or k[e[1]]
        local lbl = e.fixed or label(lhs)
        if lbl then
            items[#items + 1] = { lbl, e[2] }
        end
    end
    for _, a in ipairs(actions or {}) do
        local lbl = label(a.key)
        if lbl and a.name and a.name ~= "" then
            items[#items + 1] = { lbl, a.name .. " (this finder)" }
        end
    end
    local hl_key = label(k.help)
    if hl_key then
        items[#items + 1] = { hl_key, "this help" }
    end
    -- The help key(s) close the sheet too — each one on its own: `keys.help` may be a LIST, and its joined
    -- LABEL ("g? / ?") is a row caption, not a key.
    local close_keys = { "q", "<Esc>" }
    local hk = k.help
    for _, key in ipairs(type(hk) == "table" and hk or { hk }) do
        if type(key) == "string" and key ~= "" then
            close_keys[#close_keys + 1] = key
        end
    end
    require("lvim-ui").help({
        title = "Picker keymaps",
        items = items,
        close_keys = close_keys,
    })
end

return M
