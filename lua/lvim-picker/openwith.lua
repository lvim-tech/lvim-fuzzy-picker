--- Open with… : the programs a file can be opened with, as the open plugin lists them (lvim-fuzzy-plugin-open, `want = "choices"`), in a
--- finder. Enter opens the file once with the chosen one; `d` makes it the default for the file's extension, written by the plugin into the
--- shared override file (`~/.config/lvim-plugins/lvim-fuzzy-plugin-open.toml`, its comments kept) — so lvc, lfz, the commander and the
--- picker open such files with it. The same list as lvc's `aO` and lfz's ctrl-o; the picker (`<C-o>`) and lvim-commander (`aO`) use it.
---@module "lvim-picker.openwith"

local M = {}

local PLUGIN = "lvim-fuzzy-plugin-open"

--- `'quoted'` for `sh -c`.
---@param s string
---@return string
local function quote(s)
    return "'" .. s:gsub("'", [['\'']]) .. "'"
end

--- A command line with the file in it: `{}` replaced by the quoted path, or the quoted path appended (as the plugins do it).
---@param cmd string
---@param path string
---@return string
function M.expand(cmd, path)
    local q = quote(path)
    if cmd:find("{}", 1, true) then
        return (cmd:gsub("{}", function()
            return q
        end))
    end
    return cmd .. " " .. q
end

--- The plugin's answer to `want = "choices"`: `{ ext, items = { { engine, label, command?, default } } }`, or nil and why not.
---@param ins table?
---@return table?, string?
function M.parse(ins)
    if type(ins) ~= "table" or ins.op ~= "choices" then
        return nil, PLUGIN .. " has no list of programs (update it)"
    end
    local items = {}
    for _, it in ipairs(type(ins.items) == "table" and ins.items or {}) do
        items[#items + 1] = {
            engine = tostring(it.engine or ""),
            label = tostring(it.label or "?"),
            command = type(it.command) == "string" and it.command or nil,
            default = it.default == true,
        }
    end
    return { ext = type(ins.ext) == "string" and ins.ext or "", items = items }
end

--- Start `cmd` for `path`, detached.
---@param cmd string
---@param path string
---@param label string
local function run(cmd, path, label)
    local job = vim.fn.jobstart({ "sh", "-c", M.expand(cmd, path) }, { detach = true })
    if job <= 0 then
        vim.notify("cannot start " .. label, vim.log.levels.ERROR)
    else
        vim.notify("opened " .. vim.fn.fnamemodify(path, ":t") .. " with " .. label, vim.log.levels.INFO)
    end
end

--- The list for `path`.
---@param path string  the file (absolute)
---@param o { host: LvimUtilsPluginHost, tool: string, editor: fun(path: string), restart?: fun() }
---  `host`: the plugin host client to ask; `tool`: the tool's name for the plugin; `editor`: opens the file in Neovim (the list's editor
---  entry); `restart`: after a default is written, set the plugin up again (stop the host clients: the next call starts them with it)
function M.open(path, o)
    if not (path and path ~= "" and vim.fn.filereadable(path) == 1) then
        return vim.notify("open with: choose a file", vim.log.levels.WARN)
    end
    if not o.host.available() then
        return vim.notify("open with: no plugin host (`lvim-plugin` is not on PATH)", vim.log.levels.WARN)
    end
    o.host.call(PLUGIN, "open", { path = path, host = o.tool, want = "choices" }, function(ins, err)
        vim.schedule(function()
            local list, why = M.parse(ins)
            if not list then
                return vim.notify("open with: " .. (err or why), vim.log.levels.ERROR)
            end
            if #list.items == 0 then
                return vim.notify("open with: no program found for this file", vim.log.levels.WARN)
            end
            M.show(path, list, o)
        end)
    end)
end

--- `d`: `c` becomes the default for the extension of `path`.
---@param path string
---@param ext string
---@param c table
---@param o table
local function set_default(path, ext, c, o)
    local params = { path = path, host = o.tool, want = "set_default", engine = c.engine, command = c.command or vim.NIL }
    o.host.call(PLUGIN, "open", params, function(ins, err)
        vim.schedule(function()
            if type(ins) == "table" and ins.op == "done" then
                if o.restart then
                    pcall(o.restart)
                end
                local what = ext ~= "" and ("." .. ext) or "this file name"
                vim.notify(c.label .. " is the default for " .. what .. " (in " .. tostring(ins.file or "") .. ")", vim.log.levels.INFO)
            else
                local msg = err or (type(ins) == "table" and (ins.message or ins.error or ins.text)) or "no answer"
                vim.notify("cannot set the default: " .. tostring(msg), vim.log.levels.ERROR)
            end
        end)
    end)
end

--- The list of the programs: a popup over the finder or the commander (which stays under it, and gets the focus back).
---@param path string
---@param list table
---@param o table
function M.show(path, list, o)
    local w = 0
    for _, c in ipairs(list.items) do
        w = math.max(w, vim.fn.strdisplaywidth(c.label))
    end
    local labels, spans = {}, {}
    for i, c in ipairs(list.items) do
        local cmd = c.command or "the editor (Neovim)"
        local mark = c.default and "★ " or "  "
        local name = c.label .. string.rep(" ", w - vim.fn.strdisplaywidth(c.label) + 2)
        labels[i] = mark .. name .. cmd
        -- as lvc and lfz draw it: the program that opens it now yellow, the others teal, the commands blue
        local n0, c0 = #mark, #mark + #name
        spans[i] = {
            { 0, #mark, "LvimUiChoiceDefault" },
            { n0, n0 + #c.label, c.default and "LvimUiChoiceDefault" or "LvimUiChoiceName" },
            { c0, c0 + #cmd, "LvimUiChoiceCommand" },
        }
    end
    local for_ext = list.ext ~= "" and ("." .. list.ext) or "this name"
    vim.cmd("stopinsert")
    require("lvim-ui").select({
        title = "Open " .. vim.fn.fnamemodify(path, ":t") .. " with",
        items = labels,
        item_hls = function(i)
            return spans[i]
        end,
        origin = vim.api.nvim_get_current_win(),
        actions = {
            {
                key = "d",
                name = "default for " .. for_ext,
                run = function(i)
                    local c = list.items[i]
                    if c then
                        set_default(path, list.ext, c, o)
                    end
                end,
            },
        },
        callback = function(ok, i)
            local c = ok and i and list.items[i]
            if not c then
                return
            end
            if c.command then
                run(c.command, path, c.label)
            else
                o.editor(path)
            end
        end,
    })
end

return M
