--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- and https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Ref https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Layer rules also return a handle.
-- local overlayLayerRule = hl.layer_rule({
--     name  = "no-anim-overlay",
--     match = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })
-- overlayLayerRule:set_enabled(false)

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

hl.window_rule({
    name  = "rice-package-updates",
    match = { class = "^rice-updates$" },

    float  = true,
    size   = "760 440",
    center = true,
})

-- Приложения без прозрачности и размытия. Список меняется в панели: Style → Исключения
-- (scripts/set-opaque.sh); пока файла нет, действует список по умолчанию.
local function opaque_apps()
    local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
    local file = io.open(config .. "/hypr/opaque-apps", "r")
    if not file then return { "discord", "vesktop" } end
    local list = {}
    for line in file:lines() do
        if line ~= "" then list[#list + 1] = line end
    end
    file:close()
    return list
end

for _, class in ipairs(opaque_apps()) do
    -- Спецсимволы регулярных выражений в имени класса экранируются, регистр не важен
    local escaped = class:gsub("[%^%$%(%)%.%[%]%*%+%?%{%}%|\\]", "\\%0")
    hl.window_rule({
        match   = { class = "(?i)^(" .. escaped .. ")$" },
        opacity = "1.0 override 1.0 override",
        no_blur = true,
    })
end

-- Жидкое стекло само берёт обои и считает размытие в ShaderEffect. Размытие того же
-- слоя в Hyprland дублирует работу GPU, поэтому compositor blur для меню отключён.
hl.layer_rule({
    name  = "rice-menu-glass",
    match = { namespace = "^rice-menu$" },

    blur = false,
})
