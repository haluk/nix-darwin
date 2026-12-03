-- Shortcuts tab for Control Center (nix-darwin addition, not upstream OmniWM).
-- Rows come from ./shortcuts, generated at `make switch` by modules/omniwm-shortcuts.nix
-- from dotfiles/omniwm-settings.toml: assigned, non-Niri hotkeys only.

local look = require("../lib/look")
local data = require("./shortcuts")

local ORDER = { "Workspace", "Focus", "Move", "Monitor", "Layout", "Container" }
local GAP = 4
local MAX_ROWS = 14

-- Sections in fixed order, leaving out any with no rows.
local function sections(): ({ string }, { [string]: { any } })
    local bySection = {}
    for _, row in data do
        bySection[row.section] = bySection[row.section] or {}
        table.insert(bySection[row.section], row)
    end
    local names = {}
    for _, name in ORDER do
        if bySection[name] then
            table.insert(names, name)
        end
    end
    return names, bySection
end

return function(ctx: Context, width: number)
    local names, bySection = sections()
    if #names == 0 then
        return look.group{ w = width,
            look.text{ text = omniwm.l10n("No shortcuts"), size = 12, color = "secondaryForeground" } }
    end

    -- A remembered section can disappear after a rebuild; fall back to the first one.
    local current = ctx.state.shortcutSection
    if not bySection[current] then
        current = names[1]
    end

    local tabWidth = (width - GAP * (#names - 1)) / #names
    local tabs = { w = width, gap = GAP }
    for _, name in names do
        local active = name == current
        tabs[#tabs + 1] = ui.stack{ w = tabWidth, h = 24, radius = look.radius(6), hover = look.hover,
            fill = if active then "foreground/0.10" else nil,
            onClick = function(state)
                state.state.shortcutSection = name
            end,
            look.text{ text = omniwm.l10n(name), size = 11, weight = if active then "semibold" else nil } }
    end

    local inner = width - 24
    -- Long sections scroll instead of stretching the panel (rows are ~20pt each).
    local list = bySection[current]
    local rows = { w = width, gap = 6, scroll = true,
        h = if #list > MAX_ROWS then MAX_ROWS * 20 + 24 else nil }
    for _, row in list do
        rows[#rows + 1] = ui.row{ w = inner, gap = 8,
            look.text{ text = row.title, size = 12, color = "secondaryForeground", grow = 1,
                maxWidth = inner - 90 },
            look.text{ text = row.keys, size = 12, style = "mono" } }
    end

    return ui.column{ gap = 8, ui.row(tabs), look.group(rows) }
end
