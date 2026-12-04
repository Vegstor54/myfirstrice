-- Пресеты анимации переключения рабочих столов.
-- Выбранный пресет записан в ~/.config/hypr/workspace-preset (одно слово, в git не попадает).
-- Меняется в панели SUPER+S → Style → Анимации столов (scripts/set-workspace-preset.sh).
-- Magic-стол (special) своей настройки не имеет и берёт анимацию отсюда же.
--
-- Новый пресет: запись здесь и строка с тем же id в quickshell/panel/AnimationsTab.qml.

hl.curve("wsSmooth",    { type = "bezier", points = { {0.22, 1},    {0.36, 1} } })
-- Вторая координата больше 1: стол проскакивает мимо и возвращается
hl.curve("wsOvershoot", { type = "bezier", points = { {0.34, 1.35}, {0.64, 1} } })

-- speed — длительность в десятых долях секунды (4 = 400 мс)
local presets = {
    ["fade"]          = { speed = 1.94, bezier = "almostLinear", style = "fade", speedIn = 1.21 },
    ["slide"]         = { speed = 4,    bezier = "wsSmooth",     style = "slide" },
    ["slidevert"]     = { speed = 4,    bezier = "wsSmooth",     style = "slidevert" },
    ["slidefade"]     = { speed = 3.5,  bezier = "wsSmooth",     style = "slidefade 20%" },
    ["slidefadevert"] = { speed = 3.5,  bezier = "wsSmooth",     style = "slidefadevert 20%" },
    ["bounce"]        = { speed = 5,    bezier = "wsOvershoot",  style = "slide" },
    ["none"]          = { enabled = false },
}
local default = "fade"

local function selected()
    local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
    local file = io.open(config .. "/hypr/workspace-preset", "r")
    if not file then return default end
    local name = file:read("*l")
    file:close()
    return presets[name] and name or default
end

local p = presets[selected()]

for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do
    if p.enabled == false then
        hl.animation({ leaf = leaf, enabled = false })
    else
        local speed = leaf == "workspacesIn" and p.speedIn or p.speed
        hl.animation({ leaf = leaf, enabled = true, speed = speed, bezier = p.bezier, style = p.style })
    end
end
