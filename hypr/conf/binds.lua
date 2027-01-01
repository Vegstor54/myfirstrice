local p = require("conf.programs")

---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Команды запуска файловых менеджеров, которым нужны особые флаги.
-- Остальные запускаются просто по имени.
local fileManagerCmds = {
    -- Без --new-window Nautilus не открывает второе окно, а лишь выводит на
    -- передний план уже открытое. Кроме того, после закрытия последнего окна он
    -- остаётся в фоне и потом игнорирует новые запуски. Поэтому, если окон
    -- Nautilus нет, а процесс есть, сначала завершаем его.
    -- (Если закрыть окно во время копирования, фоновое копирование оборвётся.)
    nautilus = "hyprctl clients | grep -q 'class: org.gnome.Nautilus' "
            .. "|| { pkill -x nautilus && sleep 0.3; }; nautilus --new-window",
    dolphin  = "dolphin --new-window",
}
local fileManagerCmd = fileManagerCmds[p.fileManager] or p.fileManager

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
hl.bind(mainMod .. " + return", hl.dsp.exec_cmd(p.terminal))
local closeWindowBind = hl.bind(mainMod .. " + W", hl.dsp.window.close())
-- closeWindowBind:set_enabled(false)
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.exec_cmd(fileManagerCmd))
hl.bind(mainMod .. " + T", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd("quickshell ipc call launcher toggle"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("quickshell ipc call clipboard toggle"))  -- история буфера обмена
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd(p.browser))
hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd(p.terminal .. " -e " .. p.editor))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))    -- dwindle only
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("quickshell ipc call panel toggle"))
 -- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

-- Magic workspace (scratchpad): скрытый стол, который выезжает поверх текущего.
-- SUPER+S занят панелью и скриншотами, поэтому клавиша ` (ё)
hl.bind(mainMod .. " + grave",         hl.dsp.workspace.toggle_special("magic"))                -- показать или спрятать
hl.bind(mainMod .. " + SHIFT + grave", hl.dsp.window.move({ workspace = "special:magic" }))     -- убрать окно туда

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Super + Print: начать запись монитора с фокусом или остановить и сохранить MP4.
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("python3 ~/.config/quickshell/scripts/record-screen.py toggle"))

-- Скриншоты (quickshell/scripts/screenshot.sh: grim + slurp + wl-clipboard).
-- Снимок сохраняется в ~/Pictures/Screenshots и копируется в буфер обмена.
local screenshot = "~/.config/quickshell/scripts/screenshot.sh"
hl.bind("Print",            hl.dsp.exec_cmd(screenshot .. " region"))  -- выбранная область
hl.bind("SHIFT + Print",    hl.dsp.exec_cmd(screenshot .. " screen"))  -- монитор с фокусом
hl.bind("CTRL + Print",     hl.dsp.exec_cmd(screenshot .. " all"))     -- все мониторы
hl.bind("ALT + Print",      hl.dsp.exec_cmd(screenshot .. " window"))  -- активное окно
-- Для клавиатур без Print: Super + S с модификаторами
hl.bind(mainMod .. " + SHIFT + S",        hl.dsp.exec_cmd(screenshot .. " region"))  -- выбранная область
hl.bind(mainMod .. " + CTRL + S",         hl.dsp.exec_cmd(screenshot .. " screen"))  -- монитор с фокусом
hl.bind(mainMod .. " + ALT + S",          hl.dsp.exec_cmd(screenshot .. " window"))  -- активное окно
hl.bind(mainMod .. " + CTRL + SHIFT + S", hl.dsp.exec_cmd(screenshot .. " all"))     -- все мониторы

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
