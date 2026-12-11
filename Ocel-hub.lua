-- Language: Luau; file: Ocel-hub.lua; runtime: Roblox client / Delta; target: dump 110901334477993.
-- Live execution in Delta is not verified. Uses the game's cached modules; no external UI downloads.
local env = (getgenv and getgenv()) or _G
if env.OcelHub and env.OcelHub.unload then env.OcelHub.unload() end

local Players = game:GetService("Players")
local Collection = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Storage = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local player = Players.LocalPlayer
assert(player, "Ocel-hub: run on the client")
local hub = {alive = true, connections = {}, patches = {}, errors = {}, modules = {}}
env.OcelHub = hub
local cfg = {
    esp = false, box = "Corners", skeleton = true, health = true, names = true,
    weapon_image = true, armor_image = true, distance = true, max_distance = 1500,
    team_check = true, esp_color = Color3.new(1, 1, 1), skeleton_color = Color3.new(1, 1, 1),
    aim = false, silent = false, aim_hold = true, aim_part = "Head", fov = 160,
    smooth = 14, prediction = false, visible_only = true, fov_show = true,
    fov_color = Color3.fromRGB(180, 180, 180), enemy_chams = false,
    hands_chams = false, weapon_chams = false, chams_alpha = 0.45,
    enemy_color = Color3.new(1, 1, 1), hands_color = Color3.new(1, 1, 1),
    weapon_color = Color3.new(1, 1, 1), chams_material = "Neon",
    no_recoil = false, no_spread = false, fullbright = false, world_tint = false,
    custom_fov = false, camera_fov = 90,
    light_color = Color3.new(1, 1, 1), world_color = Color3.new(1, 1, 1),
    tracers = false, tracer_color = Color3.new(1, 1, 1), tracer_life = 0.5,
    skins = false, selected_skins = {}, accent = Color3.new(1, 1, 1),
    theme = "Obsidian", roundness = 8, ui_scale = 1,
}
hub.config = cfg
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(hub.connections, c)
    return c
end
local function report(key, err)
    if hub.errors[key] ~= tostring(err) then
        hub.errors[key] = tostring(err)
        warn("Ocel-hub / " .. key .. ": " .. tostring(err))
    end
end
local function create(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local shared = Storage:FindFirstChild("Shared")
local scripts = player:FindFirstChild("PlayerScripts")
local client = scripts and scripts:FindFirstChild("Client")
local function load_module(key, root, name, recursive)
    local obj = root and root:FindFirstChild(name, recursive or false)
    if not obj or not obj:IsA("ModuleScript") then
        report(key, "module missing: " .. name)
        return
    end
    local ok, result = pcall(require, obj)
    if ok and type(result) == "table" then hub.modules[key] = result else report(key, result) end
end
-- Load in a task: a game module can yield while waiting for its own assets.
task.spawn(function()
    local list = {
        {"recoil", shared, "Recoil"}, {"ammo", shared, "AmmoRules"},
        {"weapons", shared, "Weapons"}, {"images", client, "ItemImages"},
        {"armor", shared, "Armor"}, {"skin_data", shared, "SkinData"}, {"paint_kit", shared, "PaintKit"},
        {"skin_kit", shared, "SkinKit"}, {"scope", client, "Scope"},
        {"viewmodel", client, "Viewmodel"}, {"loadout", client, "Loadout"},
        {"skin_view", client, "SkinView", true},
    }
    for _, row in ipairs(list) do
        local entry = row
        task.spawn(function()
            if hub.alive then load_module(unpack(entry)) end
        end)
    end
end)

local gui = create("ScreenGui", {Name = "OcelHub", ResetOnSpawn = false,
    IgnoreGuiInset = true, DisplayOrder = 900, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
-- Keep weapon previews in the player's GUI rendering context.
gui.Parent = player:WaitForChild("PlayerGui")
local overlay = create("Frame", {Name = "Overlay", BackgroundTransparency = 1,
    Size = UDim2.fromScale(1, 1), ClipsDescendants = true}, gui)
local effects = create("Folder", {Name = "OcelEffects"}, workspace)
local tint = create("ColorCorrectionEffect", {Name = "OcelWorld", Enabled = false}, Lighting)
local saved_light = {}
local themed, corners, refreshers = {}, {}, {}
local themes = {
    Obsidian = {bg = Color3.fromRGB(12,12,14), panel = Color3.fromRGB(20,20,23),
        row = Color3.fromRGB(28,28,32), text = Color3.fromRGB(244,244,247), muted = Color3.fromRGB(146,146,156)},
    Graphite = {bg = Color3.fromRGB(29,29,31), panel = Color3.fromRGB(38,38,41),
        row = Color3.fromRGB(47,47,51), text = Color3.new(1,1,1), muted = Color3.fromRGB(170,170,180)},
    Paper = {bg = Color3.fromRGB(236,236,239), panel = Color3.fromRGB(250,250,252),
        row = Color3.fromRGB(220,220,226), text = Color3.fromRGB(22,22,26), muted = Color3.fromRGB(90,90,101)},
}
local function paint(obj, prop, token)
    table.insert(themed, {obj, prop, token})
    obj[prop] = token == "accent" and cfg.accent or themes[cfg.theme][token]
end
local function rounded(obj)
    table.insert(corners, create("UICorner", {CornerRadius = UDim.new(0, cfg.roundness)}, obj))
end
local function apply_theme()
    for _, row in ipairs(themed) do
        if row[1].Parent then row[1][row[2]] = row[3] == "accent" and cfg.accent or themes[cfg.theme][row[3]] end
    end
    for _, c in ipairs(corners) do if c.Parent then c.CornerRadius = UDim.new(0, cfg.roundness) end end
    for _, fn in ipairs(refreshers) do fn() end
end
local function text(parent, value, size, props)
    local p = {BackgroundTransparency = 1, Text = value, TextSize = size or 13,
        Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0}
    for k, v in pairs(props or {}) do p[k] = v end
    local obj = create("TextLabel", p, parent)
    paint(obj, "TextColor3", "text")
    return obj
end
local window = create("Frame", {Name = "Window", Size = UDim2.fromOffset(730, 530),
    Position = UDim2.new(0.5,-365,0.5,-265), BorderSizePixel = 0, Active = true}, gui)
paint(window, "BackgroundColor3", "bg"); rounded(window)
create("UIStroke", {Color = Color3.fromRGB(80,80,88), Thickness = 1, Transparency = 0.4}, window)
local scale = create("UIScale", {Scale = 1}, window)
local header = create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1,0,0,64), Active = true}, window)
text(header, "OCEL / HUB", 22, {Position = UDim2.fromOffset(22,13), Size = UDim2.fromOffset(280,26), Font = Enum.Font.GothamBold})
local subtitle = text(header, "MONOCHROME / PERSONAL CONTROL", 10,
    {Position = UDim2.fromOffset(23,41), Size = UDim2.fromOffset(420,16)})
paint(subtitle, "TextColor3", "muted")
local function button(parent, title, props, fn)
    local b = create("TextButton", {Text = title, TextSize = 12, Font = Enum.Font.GothamMedium,
        AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.fromOffset(100,30)}, parent)
    for k,v in pairs(props or {}) do b[k] = v end
    paint(b,"BackgroundColor3","row"); paint(b,"TextColor3","text"); rounded(b)
    connect(b.Activated, fn)
    return b
end
button(header, "—", {Position = UDim2.new(1,-82,0,18), Size = UDim2.fromOffset(28,28)}, function() window.Visible = false end)
button(header, "×", {Position = UDim2.new(1,-46,0,18), Size = UDim2.fromOffset(28,28)}, function() hub.unload() end)
local launcher_suppress_until = 0
local launcher = button(gui, "OCEL", {Position = UDim2.new(0,14,0.5,-22), Size = UDim2.fromOffset(62,38)}, function()
    if os.clock() >= launcher_suppress_until then window.Visible = not window.Visible end
end)
local launcher_input, launcher_start, launcher_position, launcher_moved
connect(launcher.InputBegan,function(i)
    if not launcher_input and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
        launcher_input = i;launcher_start = i.Position
        launcher_position = launcher.AbsolutePosition-overlay.AbsolutePosition;launcher_moved = false
    end
end)
connect(Input.InputChanged,function(i)
    if not launcher_input or not (i == launcher_input or i.UserInputType == Enum.UserInputType.MouseMovement and launcher_input.UserInputType == Enum.UserInputType.MouseButton1) then return end
    local delta = i.Position-launcher_start
    if not launcher_moved and Vector2.new(delta.X,delta.Y).Magnitude < 6 then return end
    launcher_moved = true;launcher_suppress_until = math.huge
    local bounds = overlay.AbsoluteSize-launcher.AbsoluteSize
    launcher.Position = UDim2.fromOffset(math.clamp(launcher_position.X+delta.X,0,math.max(0,bounds.X)),math.clamp(launcher_position.Y+delta.Y,0,math.max(0,bounds.Y)))
end)
connect(Input.InputEnded,function(i)
    if i == launcher_input then
        if launcher_moved then launcher_suppress_until = os.clock()+0.2 end
        launcher_input = nil
    end
end)
local sidebar = create("Frame", {Position = UDim2.fromOffset(14,77), Size = UDim2.fromOffset(132,396), BorderSizePixel = 0}, window)
paint(sidebar,"BackgroundColor3","panel"); rounded(sidebar)
create("UIListLayout", {Padding = UDim.new(0,7), SortOrder = Enum.SortOrder.LayoutOrder}, sidebar)
create("UIPadding", {PaddingTop = UDim.new(0,10), PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8)}, sidebar)
local status = text(window,"Подключение к модулям…",10,{Position = UDim2.fromOffset(22,495), Size = UDim2.new(1,-44,0,20), TextTruncate = Enum.TextTruncate.AtEnd})
paint(status,"TextColor3","muted")
local pages, tabs = {}, {}
local active_page = "ESP"
local function page(name, title)
    local p = create("ScrollingFrame", {Name = name, Position = UDim2.fromOffset(162,77),
        Size = UDim2.new(1,-178,1,-124), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = name == active_page}, window)
    create("UIListLayout",{Padding = UDim.new(0,8), SortOrder = Enum.SortOrder.LayoutOrder},p)
    create("UIPadding",{PaddingRight = UDim.new(0,7), PaddingBottom = UDim.new(0,12)},p)
    pages[name] = p
    local tab = button(sidebar,title,{Size = UDim2.new(1,0,0,39)},function()
        active_page = name
        for k,v in pairs(pages) do v.Visible = k == name end
        apply_theme()
    end)
    tabs[name] = tab
    table.insert(refreshers,function()
        tab.BackgroundColor3 = active_page == name and cfg.accent or themes[cfg.theme].panel
        tab.TextColor3 = active_page == name and (cfg.accent.R*0.299+cfg.accent.G*0.587+cfg.accent.B*0.114 > 0.55 and Color3.new(0,0,0) or Color3.new(1,1,1)) or themes[cfg.theme].text
    end)
    return p
end
local function section(p,title)
    local t = text(p,title,11,{Size = UDim2.new(1,0,0,25),Font = Enum.Font.GothamBold})
    paint(t,"TextColor3","muted")
end
local function row(p,label,height)
    local r = create("Frame",{Size = UDim2.new(1,0,0,height or 42),BorderSizePixel = 0},p)
    paint(r,"BackgroundColor3","panel"); rounded(r)
    text(r,label,12,{Position = UDim2.fromOffset(12,0),Size = UDim2.new(0.61,-12,1,0)})
    return r
end
local function toggle(p,label,key)
    local r = row(p,label)
    local b = button(r,"",{Position = UDim2.new(1,-66,0.5,-13),Size = UDim2.fromOffset(54,26)},function()
        cfg[key] = not cfg[key]; apply_theme()
    end)
    table.insert(refreshers,function()
        b.Text = cfg[key] and "ON" or "OFF"
        b.BackgroundColor3 = cfg[key] and cfg.accent or themes[cfg.theme].row
        b.TextColor3 = cfg[key] and (cfg.accent.R+cfg.accent.G+cfg.accent.B > 1.65 and Color3.new(0,0,0) or Color3.new(1,1,1)) or themes[cfg.theme].muted
    end)
end
local function choice(p,label,key,values,changed)
    local r = row(p,label)
    local b = button(r,tostring(cfg[key]),{Position = UDim2.new(0.62,0,0.5,-14),Size = UDim2.new(0.38,-12,0,28)},function()
        local index = table.find(values,cfg[key]) or 0
        cfg[key] = values[index % #values + 1]
        if changed then changed() end
        apply_theme()
    end)
    table.insert(refreshers,function() b.Text = tostring(cfg[key]) end)
end
local function slider(p,label,key,min,max,step,changed)
    local r = row(p,label,58)
    local val = text(r,"",12,{Position = UDim2.new(1,-76,0,7),Size = UDim2.fromOffset(62,19),TextXAlignment = Enum.TextXAlignment.Right})
    local bar = create("TextButton",{Text = "",AutoButtonColor = false,BorderSizePixel = 0,
        Position = UDim2.new(0,12,1,-19),Size = UDim2.new(1,-24,0,8)},r)
    paint(bar,"BackgroundColor3","row"); rounded(bar)
    local fill = create("Frame",{BorderSizePixel = 0,Size = UDim2.fromScale(0,1)},bar)
    paint(fill,"BackgroundColor3","accent"); rounded(fill)
    local dragging = nil
    local function update(x)
        local f = math.clamp((x-bar.AbsolutePosition.X)/math.max(bar.AbsoluteSize.X,1),0,1)
        cfg[key] = math.clamp(math.floor((min+(max-min)*f)/step+0.5)*step,min,max)
        if changed then changed() end
        apply_theme()
    end
    connect(bar.InputBegan,function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = i; update(i.Position.X) end
    end)
    connect(Input.InputChanged,function(i)
        if dragging and (i == dragging or i.UserInputType == Enum.UserInputType.MouseMovement and dragging.UserInputType == Enum.UserInputType.MouseButton1) then update(i.Position.X) end
    end)
    connect(Input.InputEnded,function(i) if i == dragging then dragging = nil end end)
    table.insert(refreshers,function()
        val.Text = step < 1 and string.format("%.2f",cfg[key]) or tostring(math.floor(cfg[key]))
        fill.Size = UDim2.fromScale((cfg[key]-min)/(max-min),1)
    end)
end
local swatches = {"FFFFFF","B5B5C0","555561","151518","FF5D73","FFB454","FFF08A","70E0B1","69BFFF","AF91FF"}
local function color(p,label,key)
    local r = row(p,label,74)
    local input = create("TextBox",{Position = UDim2.new(1,-100,0,8),Size = UDim2.fromOffset(88,24),
        Font = Enum.Font.Code,TextSize = 12,ClearTextOnFocus = false,BorderSizePixel = 0},r)
    paint(input,"BackgroundColor3","row");paint(input,"TextColor3","text");rounded(input)
    connect(input.FocusLost,function()
        local hex = input.Text:gsub("#", "")
        if #hex == 6 and hex:match("^%x+$") then cfg[key] = Color3.fromHex(hex) end
        apply_theme()
    end)
    for i,hex in ipairs(swatches) do
        local b = button(r,"",{Position = UDim2.new(0,12+(i-1)*29,0,45),Size = UDim2.fromOffset(23,19)},function() cfg[key] = Color3.fromHex(hex);apply_theme() end)
        -- Palette swatches stay independent of the active theme.
        table.remove(themed,#themed);table.remove(themed,#themed)
        b.BackgroundColor3 = Color3.fromHex(hex)
    end
    table.insert(refreshers,function() if not input:IsFocused() then input.Text = "#"..cfg[key]:ToHex() end end)
end
local esp_page = page("ESP","01 / ESP")
section(esp_page,"PLAYER OVERLAY")
toggle(esp_page,"ESP", "esp")
choice(esp_page,"Стиль боксов", "box", {"Corners","2D","3D","Off"})
toggle(esp_page,"Скелет / R6 + R15", "skeleton")
toggle(esp_page,"Здоровье", "health")
toggle(esp_page,"Ник", "names")
toggle(esp_page,"Изображение оружия", "weapon_image")
toggle(esp_page,"Изображения брони", "armor_image")
toggle(esp_page,"Дистанция", "distance")
toggle(esp_page,"Исключать союзников", "team_check")
slider(esp_page,"Дальность / studs", "max_distance",100,3000,50)
color(esp_page,"Цвет боксов", "esp_color")
color(esp_page,"Цвет скелета", "skeleton_color")
local aim_page = page("Aim","02 / AIM")
section(aim_page,"TARGETING")
toggle(aim_page,"Обычный Aim", "aim")
toggle(aim_page,"Silent Aim", "silent")
toggle(aim_page,"Aim при удержании ПКМ", "aim_hold")
choice(aim_page,"Точка наведения", "aim_part", {"Head","UpperTorso","HumanoidRootPart"})
toggle(aim_page,"Проверять видимость", "visible_only")
toggle(aim_page,"Упреждение снаряда", "prediction")
slider(aim_page,"Радиус FOV / px", "fov",30,500,5)
slider(aim_page,"Скорость Aim", "smooth",1,35,1)
toggle(aim_page,"Круг FOV", "fov_show")
color(aim_page,"Цвет FOV", "fov_color")
local chams_page = page("Chams","03 / CHAMS")
section(chams_page,"MATERIAL & SILHOUETTE")
toggle(chams_page,"Враги сквозь стены", "enemy_chams")
toggle(chams_page,"Мои руки", "hands_chams")
toggle(chams_page,"Моё оружие", "weapon_chams")
choice(chams_page,"Материал рук / оружия", "chams_material", {"Neon","ForceField","SmoothPlastic","Glass"})
slider(chams_page,"Прозрачность", "chams_alpha",0,0.9,0.05)
color(chams_page,"Цвет врагов", "enemy_color")
color(chams_page,"Цвет рук", "hands_color")
color(chams_page,"Цвет оружия", "weapon_color")
local misc_page = page("Misc","04 / WORLD")
section(misc_page,"WEAPON & WORLD")
toggle(misc_page,"No Recoil", "no_recoil")
toggle(misc_page,"No Spread / включая дробь", "no_spread")
toggle(misc_page,"Кастомный FOV камеры", "custom_fov")
slider(misc_page,"FOV камеры / градусы", "camera_fov",1,120,1)
toggle(misc_page,"Fullbright", "fullbright")
color(misc_page,"Цвет освещения", "light_color")
toggle(misc_page,"Тонировка мира", "world_tint")
color(misc_page,"Цвет мира", "world_color")
toggle(misc_page,"Bullet Tracers", "tracers")
slider(misc_page,"Время трассера / сек", "tracer_life",0.1,2,0.1)
color(misc_page,"Цвет трассера", "tracer_color")
local skins_page = page("Skins","05 / SKINS")
section(skins_page,"LIVE WEAPON / SKIN LIBRARY")
toggle(skins_page,"Skin Changer / локально", "skins")
local skin_title = text(skins_page,"Возьми оружие в руки",15,{Size = UDim2.new(1,0,0,28),Font = Enum.Font.GothamBold})
local skin_hint = text(skins_page,"Превью строятся из игровых моделей и материалов.",11,{Size = UDim2.new(1,0,0,30),TextWrapped = true})
paint(skin_hint,"TextColor3","muted")
local skin_search = create("TextBox",{Size = UDim2.new(1,0,0,35),PlaceholderText = "Поиск скина…",Text = "",
    TextSize = 12,Font = Enum.Font.Gotham,ClearTextOnFocus = false,BorderSizePixel = 0},skins_page)
paint(skin_search,"BackgroundColor3","panel");paint(skin_search,"TextColor3","text");rounded(skin_search)
local skin_grid = create("Frame",{Size = UDim2.new(1,0,0,440),BackgroundTransparency = 1},skins_page)
create("UIGridLayout",{CellSize = UDim2.new(0.5,-5,0,102),CellPadding = UDim2.fromOffset(8,8),SortOrder = Enum.SortOrder.LayoutOrder},skin_grid)
local pager = create("Frame",{Size = UDim2.new(1,0,0,34),BackgroundTransparency = 1},skins_page)
local page_label = text(pager,"1 / 1",12,{Position = UDim2.fromScale(0.3,0),Size = UDim2.fromScale(0.4,1),TextXAlignment = Enum.TextXAlignment.Center})
local skin_page, skin_signature, skin_views = 1, "", {}
local rebuild_skins
button(pager,"←",{Size = UDim2.fromOffset(65,30)},function() skin_page = math.max(1,skin_page-1);skin_signature = "" end)
button(pager,"→",{Position = UDim2.new(1,-65,0,0),Size = UDim2.fromOffset(65,30)},function() skin_page = skin_page+1;skin_signature = "" end)
connect(skin_search:GetPropertyChangedSignal("Text"),function() skin_page = 1;skin_signature = "" end)
local settings_page = page("Settings","06 / STYLE")
section(settings_page,"APPEARANCE & SESSION")
choice(settings_page,"Тема", "theme", {"Obsidian","Graphite","Paper"})
color(settings_page,"Акцент интерфейса", "accent")
slider(settings_page,"Скругление", "roundness",0,16,1)
slider(settings_page,"Масштаб", "ui_scale",0.65,1.3,0.05)
local diagnostic = text(settings_page,"",11,{Size = UDim2.new(1,0,0,145),TextYAlignment = Enum.TextYAlignment.Top,TextWrapped = true})
paint(diagnostic,"TextColor3","muted")
local config_path = "Ocel-hub-config.json"
button(settings_page,"Сохранить настройки",{Size = UDim2.new(1,0,0,36)},function()
    if not writefile then status.Text = "Delta не предоставляет writefile";return end
    local out = {}
    for k,v in pairs(cfg) do out[k] = typeof(v) == "Color3" and {color = v:ToHex()} or v end
    local ok,err = pcall(function() writefile(config_path,Http:JSONEncode(out)) end)
    status.Text = ok and "Настройки сохранены" or tostring(err)
end)
button(settings_page,"Загрузить настройки",{Size = UDim2.new(1,0,0,36)},function()
    if not readfile then status.Text = "Delta не предоставляет readfile";return end
    local ok,data = pcall(function() return Http:JSONDecode(readfile(config_path)) end)
    if ok and type(data) == "table" then
        for k,v in pairs(data) do
            local old = cfg[k]
            if typeof(old) == "Color3" and type(v) == "table" and type(v.color) == "string" and v.color:match("^%x%x%x%x%x%x$") then cfg[k] = Color3.fromHex(v.color)
            elseif type(old) == "boolean" and type(v) == "boolean" then cfg[k] = v
            elseif type(old) == "number" and type(v) == "number" and v == v and math.abs(v) < 1e6 then cfg[k] = v
            elseif k == "theme" and themes[v] then cfg[k] = v
            elseif k == "box" and table.find({"Corners","2D","3D","Off"},v) then cfg[k] = v
            elseif k == "aim_part" and table.find({"Head","UpperTorso","HumanoidRootPart"},v) then cfg[k] = v
            elseif k == "chams_material" and table.find({"Neon","ForceField","SmoothPlastic","Glass"},v) then cfg[k] = v
            elseif k == "selected_skins" and type(v) == "table" then
                cfg.selected_skins = {}
                for gun,id in pairs(v) do if type(gun) == "string" and type(id) == "string" then cfg.selected_skins[gun] = id end end
            end
        end
        local bounds = {fov={30,500},camera_fov={1,120},smooth={1,35},max_distance={100,3000},chams_alpha={0,0.9},tracer_life={0.1,2},roundness={0,16},ui_scale={0.65,1.3}}
        for k,b in pairs(bounds) do cfg[k] = math.clamp(cfg[k],b[1],b[2]) end
        skin_signature = "";apply_theme();status.Text = "Настройки загружены"
    else status.Text = "Не удалось прочитать конфиг: "..tostring(data) end
end)
button(settings_page,"Выгрузить Ocel-hub",{Size = UDim2.new(1,0,0,36)},function() hub.unload() end)

local drag, drag_start, window_start
connect(header.InputBegan,function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        drag = i; drag_start = i.Position; window_start = window.Position
    end
end)
connect(Input.InputChanged,function(i)
    if drag and (i == drag or i.UserInputType == Enum.UserInputType.MouseMovement and drag.UserInputType == Enum.UserInputType.MouseButton1) then
        local d = i.Position-drag_start
        window.Position = UDim2.new(window_start.X.Scale,window_start.X.Offset+d.X,window_start.Y.Scale,window_start.Y.Offset+d.Y)
    end
end)
connect(Input.InputEnded,function(i) if i == drag then drag = nil end end)
connect(Input.InputBegan,function(i,processed)
    if not processed and i.KeyCode == Enum.KeyCode.RightShift then window.Visible = not window.Visible end
end)

local function character(p)
    return p:IsA("Player") and p.Character or (p:IsA("Model") and p or nil)
end
local function targets()
    local list = Players:GetPlayers()
    for _,bot in ipairs(Collection:GetTagged("AkBot")) do
        if bot:IsA("Model") and bot:IsDescendantOf(workspace) and not Players:GetPlayerFromCharacter(bot) then
            table.insert(list,bot)
        end
    end
    return list
end
local function held_weapon(p)
    if p == player and hub.modules.loadout then
        local ok,gun = pcall(hub.modules.loadout.gun)
        if ok and gun then return gun end
    end
    local char = character(p)
    return (char and (char:GetAttribute("S8Held") or char:GetAttribute("HeldGun"))) or p:GetAttribute("S8Held") or p:GetAttribute("HeldGun")
end
local function attr(p,key)
    local v = p:GetAttribute(key)
    local char = character(p)
    if v == nil and char and char ~= p then v = char:GetAttribute(key) end
    return v
end
local function enemy(p)
    if p == player or character(p) == player.Character then return false end
    local mine_scope, their_scope = attr(player,"Scope"), attr(p,"Scope")
    if mine_scope ~= nil and their_scope ~= nil and mine_scope ~= their_scope then return false end
    if cfg.team_check then
        if p:IsA("Player") and player.Team and p.Team == player.Team and not player.Neutral and not p.Neutral then return false end
        local mine_team, their_team = attr(player,"Team"), attr(p,"Team")
        if mine_team ~= nil and mine_team ~= "" and mine_team ~= 0 and mine_team == their_team then return false end
        local mine, theirs = attr(player,"TeamId"), attr(p,"TeamId")
        if mine ~= nil and mine ~= 0 and mine ~= "" and mine == theirs then return false end
    end
    return true
end
local function health(p,char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hp = tonumber(attr(p,"HP")) or (hum and hum.Health) or 0
    local max = tonumber(attr(p,"HPMax")) or tonumber(attr(p,"MaxHP")) or (hum and hum.MaxHealth) or 100
    return hp,math.max(max,1)
end
local target_part, target_position
local silent_x, silent_y
local ray_params = RaycastParams.new()
ray_params.FilterType = Enum.RaycastFilterType.Exclude
local function visible(camera,char,part)
    ray_params.FilterDescendantsInstances = {player.Character, camera, effects}
    local result = workspace:Raycast(camera.CFrame.Position,part.Position-camera.CFrame.Position,ray_params)
    return not result or result.Instance:IsDescendantOf(char)
end
local function predict(part,camera)
    local pos = part.Position
    if cfg.prediction and hub.modules.weapons then
        local ok,spec = pcall(hub.modules.weapons.of,held_weapon(player))
        local speed = ok and spec and tonumber(spec.velocity)
        if speed and speed > 0 then
            local time = math.min((pos-camera.CFrame.Position).Magnitude/speed,2)
            pos = pos+part.AssemblyLinearVelocity*time+Vector3.new(0,(tonumber(spec.bulletGravity) or 0)*time*time*0.5,0)
        end
    end
    return pos
end
local function find_target(camera,list)
    local center = camera.ViewportSize/2
    local best = cfg.fov
    target_part,target_position = nil,nil
    for _,p in ipairs(list) do
        local char = character(p)
        if not enemy(p) or not char or attr(p,"Dead") or attr(p,"Protected") then continue end
        local hp = health(p,char)
        local part = char:FindFirstChild(cfg.aim_part) or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
        if hp <= 0 or not part or not part:IsA("BasePart") then continue end
        if (part.Position-camera.CFrame.Position).Magnitude > cfg.max_distance then continue end
        local pos = predict(part,camera)
        local screen,on = camera:WorldToViewportPoint(pos)
        local distance = (Vector2.new(screen.X,screen.Y)-center).Magnitude
        if on and distance < best and (not cfg.visible_only or visible(camera,char,part)) then
            best = distance;target_part = part;target_position = pos
        end
    end
end
local function patch(mod,key,make)
    if not mod or type(mod[key]) ~= "function" then return false end
    for _,p in ipairs(hub.patches) do if p.mod == mod and p.key == key then return true end end
    local original = mod[key]
    local replacement = make(original)
    local ok,err = pcall(function() mod[key] = replacement end)
    if not ok then report("patch "..key,err);return false end
    table.insert(hub.patches,{mod = mod,key = key,original = original,replacement = replacement})
    return true
end
local visual_write_depth = 0
local owns_weapon_visual
local function install_patches()
    local m = hub.modules
    for _,entry in ipairs({{m.skin_kit,"clear",1},{m.skin_kit,"apply",2},{m.paint_kit,"apply",2},{m.paint_kit,"overSkin",2}}) do
        local module,key,list_index = entry[1],entry[2],entry[3]
        patch(module,key,function(old) return function(...)
            if not hub.alive or visual_write_depth > 0 or not owns_weapon_visual then return old(...) end
            local args = table.pack(...)
            local parts = args[list_index]
            if type(parts) ~= "table" then return old(...) end
            local remaining,removed = {},false
            for _,part in ipairs(parts) do
                if owns_weapon_visual(part) then removed = true else table.insert(remaining,part) end
            end
            if not removed then return old(...) end
            if #remaining == 0 then return key ~= "clear" end
            args[list_index] = remaining
            return old(table.unpack(args,1,args.n))
        end end)
    end
    for _,key in ipairs({"kick","kickNew"}) do
        patch(m.recoil,key,function(old) return function(...)
            if hub.alive and cfg.no_recoil then return 0,0 end
            return old(...)
        end end)
    end
    patch(m.recoil,"cone",function(old) return function(...)
        if hub.alive and cfg.no_spread then return 0 end
        return old(...)
    end end)
    patch(m.ammo,"spread",function(old) return function(...)
        if hub.alive and cfg.no_spread then return 0 end
        return old(...)
    end end)
    for _,mod in ipairs({m.viewmodel or {},m.scope or {}}) do
        patch(mod,"kick",function(old) return function(...)
            if hub.alive and cfg.no_recoil then return end
            return old(...)
        end end)
    end
    -- Keep the shot callback free of Instance access and projection errors.
    hub.silent_ready = patch(m.scope,"reticleOffset",function(old) return function(...)
        if hub.alive and cfg.silent and type(silent_x) == "number" and type(silent_y) == "number" then
            return silent_x,silent_y
        end
        local ok,x,y = pcall(old,...)
        if ok and type(x) == "number" and type(y) == "number" then return x,y end
        return 0,0
    end end)
end

local records = {}
local function make_line(parent)
    return create("Frame",{AnchorPoint = Vector2.new(0.5,0.5),BorderSizePixel = 0,Visible = false},parent)
end
local function line(obj,a,b,color_value,width,alpha)
    local delta = b-a
    obj.Position = UDim2.fromOffset((a.X+b.X)/2,(a.Y+b.Y)/2)
    obj.Size = UDim2.fromOffset(delta.Magnitude,width or 1)
    obj.Rotation = math.deg(math.atan2(delta.Y,delta.X))
    obj.BackgroundColor3 = color_value;obj.BackgroundTransparency = alpha or 0;obj.Visible = true
end
local function project(camera,pos)
    local v = camera:WorldToViewportPoint(pos)
    return Vector2.new(v.X,v.Y),v.Z > 0.05
end
local function record(p)
    if records[p] then return records[p] end
    local root = create("Frame",{Name = p:IsA("Player") and tostring(p.UserId) or "Bot_"..tostring(p:GetAttribute("BotId") or p.Name),BackgroundTransparency = 1,Size = UDim2.fromScale(1,1)},overlay)
    local r = {root = root,lines = {},pool = 0,used = 0,char = nil,motors = {}}
    r.name = text(root,"",12,{TextStrokeTransparency = 0.25,TextColor3 = Color3.new(1,1,1),TextXAlignment = Enum.TextXAlignment.Center,Visible = false})
    r.info = text(root,"",11,{TextStrokeTransparency = 0.25,TextColor3 = Color3.new(1,1,1),TextXAlignment = Enum.TextXAlignment.Center,Visible = false})
    r.hp_bg = create("Frame",{BackgroundColor3 = Color3.new(0,0,0),BorderSizePixel = 0,Visible = false},root)
    r.hp_fill = create("Frame",{BorderSizePixel = 0},r.hp_bg)
    r.weapon = create("ImageLabel",{BackgroundTransparency = 1,ScaleType = Enum.ScaleType.Fit,Visible = false},root)
    r.armor = {}
    for i = 1,7 do r.armor[i] = create("ImageLabel",{BackgroundTransparency = 1,ScaleType = Enum.ScaleType.Fit,Visible = false},root) end
    r.highlight = create("Highlight",{Enabled = false,DepthMode = Enum.HighlightDepthMode.AlwaysOnTop},effects)
    records[p] = r
    return r
end
local function segment(r,a,b,c,width)
    r.used = r.used+1
    if not r.lines[r.used] then r.lines[r.used] = make_line(r.root) end
    line(r.lines[r.used],a,b,c,width)
end
local function world_segment(r,camera,a,b,c,width)
    -- Clip against the camera near plane to avoid inverted screen lines.
    local ca,cb = camera.CFrame:PointToObjectSpace(a),camera.CFrame:PointToObjectSpace(b)
    if ca.Z >= -0.05 and cb.Z >= -0.05 then return end
    if ca.Z >= -0.05 then ca = ca:Lerp(cb,(-0.05-ca.Z)/(cb.Z-ca.Z));a = camera.CFrame:PointToWorldSpace(ca) end
    if cb.Z >= -0.05 then cb = cb:Lerp(ca,(-0.05-cb.Z)/(ca.Z-cb.Z));b = camera.CFrame:PointToWorldSpace(cb) end
    segment(r,project(camera,a),project(camera,b),c,width)
end
local function hide_record(r)
    r.root.Visible = false;r.highlight.Enabled = false
end
local function box_corners(char)
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    -- Bounding boxes exclude gun models and accessories, which can extend far past the body.
    local min,max = Vector3.new(math.huge,math.huge,math.huge),Vector3.new(-math.huge,-math.huge,-math.huge)
    for _,part in ipairs(char:GetChildren()) do
        if not part:IsA("BasePart") then continue end
        local half = part.Size/2
        for x = -1,1,2 do for y = -1,1,2 do for z = -1,1,2 do
            local v = root.CFrame:PointToObjectSpace(part.CFrame*Vector3.new(half.X*x,half.Y*y,half.Z*z))
            min = min:Min(v);max = max:Max(v)
        end end end
    end
    if min.X == math.huge then return end
    local points = {}
    for _,v in ipairs({Vector3.new(min.X,min.Y,min.Z),Vector3.new(max.X,min.Y,min.Z),Vector3.new(max.X,max.Y,min.Z),Vector3.new(min.X,max.Y,min.Z),
        Vector3.new(min.X,min.Y,max.Z),Vector3.new(max.X,min.Y,max.Z),Vector3.new(max.X,max.Y,max.Z),Vector3.new(min.X,max.Y,max.Z)}) do
        table.insert(points,root.CFrame*v)
    end
    return points
end
local edges = {{1,2},{2,3},{3,4},{4,1},{5,6},{6,7},{7,8},{8,5},{1,5},{2,6},{3,7},{4,8}}
local function draw_record(p,r,camera)
    local char = character(p)
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not enemy(p) or not root or attr(p,"Dead") then hide_record(r);return end
    local hp,max_hp = health(p,char)
    local distance = (root.Position-camera.CFrame.Position).Magnitude
    if hp <= 0 or distance > cfg.max_distance then hide_record(r);return end
    r.highlight.Adornee = char;r.highlight.Enabled = cfg.enemy_chams
    r.highlight.FillColor = cfg.enemy_color;r.highlight.OutlineColor = cfg.enemy_color
    r.highlight.FillTransparency = cfg.chams_alpha;r.highlight.OutlineTransparency = 0.15
    r.root.Visible = cfg.esp
    if not cfg.esp then return end
    r.used = 0
    local points = box_corners(char)
    if not points then r.root.Visible = false;return end
    local min,max = Vector2.new(math.huge,math.huge),Vector2.new(-math.huge,-math.huge)
    local all_front = true
    for _,v in ipairs(points) do
        local point,front = project(camera,v)
        all_front = all_front and front
        min = Vector2.new(math.min(min.X,point.X),math.min(min.Y,point.Y))
        max = Vector2.new(math.max(max.X,point.X),math.max(max.Y,point.Y))
    end
    local screen = camera.ViewportSize
    if not all_front or max.X < 0 or max.Y < 0 or min.X > screen.X or min.Y > screen.Y then r.root.Visible = false;return end
    local w,h = max.X-min.X,max.Y-min.Y
    if cfg.box == "3D" then
        for _,e in ipairs(edges) do world_segment(r,camera,points[e[1]],points[e[2]],cfg.esp_color,1.5) end
    elseif cfg.box == "2D" then
        local a,b,c,d = min,Vector2.new(max.X,min.Y),max,Vector2.new(min.X,max.Y)
        for _,e in ipairs({{a,b},{b,c},{c,d},{d,a}}) do segment(r,e[1],e[2],cfg.esp_color,1.5) end
    elseif cfg.box == "Corners" then
        for _,corner in ipairs({min,Vector2.new(max.X,min.Y),max,Vector2.new(min.X,max.Y)}) do
            local sx = corner.X == min.X and 1 or -1
            local sy = corner.Y == min.Y and 1 or -1
            segment(r,corner,corner+Vector2.new(sx*w*0.25,0),cfg.esp_color,1.5)
            segment(r,corner,corner+Vector2.new(0,sy*h*0.2),cfg.esp_color,1.5)
        end
    end
    if r.char ~= char then
        r.char = char;r.motors = {};r.next_rig_scan = 0
    end
    if os.clock() >= (r.next_rig_scan or 0) then
        r.motors = {}
        for _,m in ipairs(char:GetDescendants()) do
            if m:IsA("Motor6D") and m.Part0 and m.Part1 and m.Part0.Parent == char and m.Part1.Parent == char and m.Part1.Name ~= "HumanoidRootPart" then table.insert(r.motors,m) end
        end
        r.next_rig_scan = os.clock()+2
    end
    if cfg.skeleton then
        for _,m in ipairs(r.motors) do
            if m.Parent and m.Part0 and m.Part1 then
                local a,b = m.Part0.Position,m.Part1.Position
                if m.Part0.Name == "HumanoidRootPart" then a = root.Position end
                world_segment(r,camera,a,b,cfg.skeleton_color,1.4)
            end
        end
    end
    for i = r.used+1,#r.lines do r.lines[i].Visible = false end
    r.name.Visible = cfg.names
    r.name.Text = p:IsA("Player") and (p.DisplayName.." @"..p.Name) or (tostring(attr(p,"DisplayName") or p.Name).." [BOT]")
    r.name.Position = UDim2.fromOffset(min.X-65,min.Y-22);r.name.Size = UDim2.fromOffset(w+130,19)
    r.hp_bg.Visible = cfg.health
    r.hp_bg.Position = UDim2.fromOffset(min.X-7,min.Y-1);r.hp_bg.Size = UDim2.fromOffset(4,h+2)
    local ratio = math.clamp(hp/max_hp,0,1)
    r.hp_fill.AnchorPoint = Vector2.new(0,1);r.hp_fill.Position = UDim2.new(0,1,1,-1)
    r.hp_fill.Size = UDim2.fromOffset(2,math.max(0,h*ratio));r.hp_fill.BackgroundColor3 = Color3.fromHSV(ratio*0.33,0.75,1)
    local y = max.Y+4
    local info = {}
    if cfg.health then table.insert(info,tostring(math.ceil(hp)).." HP") end
    if cfg.distance then table.insert(info,tostring(math.floor(distance)).." st") end
    r.info.Visible = #info > 0;r.info.Text = table.concat(info," / ")
    r.info.Position = UDim2.fromOffset(min.X-40,y);r.info.Size = UDim2.fromOffset(w+80,16)
    if #info > 0 then y = y+18 end
    local images = hub.modules.images or {}
    local gun = held_weapon(p)
    r.weapon.Visible = cfg.weapon_image and type(images[gun]) == "string"
    if r.weapon.Visible then
        r.weapon.Image = images[gun];r.weapon.Position = UDim2.fromOffset((min.X+max.X)/2-35,y)
        r.weapon.Size = UDim2.fromOffset(70,30);y = y+31
    end
    local armor_keys = {}
    if cfg.armor_image then
        local armor = hub.modules.armor
        local ok,equipped = false,nil
        if armor and type(armor.get) == "function" then
            -- Armor.get supplies the default kit when attributes are absent.
            ok,equipped = pcall(armor.get,{GetAttribute = function(_,key) return attr(p,key) end})
        end
        local seen = {}
        for _,slot in ipairs({{"head","ArmorHead"},{"face","ArmorFace"},{"chest","ArmorChest"},{"legs","ArmorLegs"},{"suit","ArmorSuit"},{"top","WearTop"},{"pants","WearPants"}}) do
            local kind = ok and type(equipped) == "table" and equipped[slot[1]] or attr(p,slot[2])
            if type(kind) == "string" and type(images[kind]) == "string" and not seen[kind] then
                seen[kind] = true;table.insert(armor_keys,kind)
            end
        end
    end
    for i,img in ipairs(r.armor) do
        img.Visible = armor_keys[i] ~= nil
        if img.Visible then
            img.Image = images[armor_keys[i]];img.Size = UDim2.fromOffset(23,23)
            img.Position = UDim2.fromOffset((min.X+max.X)/2-#armor_keys*12+(i-1)*24,y)
        end
    end
end
connect(Players.PlayerRemoving,function(p)
    local r = records[p]
    if r then r.root:Destroy();r.highlight:Destroy();records[p] = nil end
end)
connect(Collection:GetInstanceRemovedSignal("AkBot"),function(bot)
    local r = records[bot]
    if r then r.root:Destroy();r.highlight:Destroy();records[bot] = nil end
end)
local fov_ring = create("Frame",{BackgroundTransparency = 1,AnchorPoint = Vector2.new(0.5,0.5),Visible = false},overlay)
create("UICorner",{CornerRadius = UDim.new(1,0)},fov_ring)
local fov_stroke = create("UIStroke",{Thickness = 1,Transparency = 0.3},fov_ring)

local function vm_root()
    local camera = workspace.CurrentCamera
    return (camera and camera:FindFirstChild("Viewmodel")) or workspace:FindFirstChild("Viewmodel")
end
local function is_arm(part)
    local name = part.Name:lower()
    local ancestor = part.Parent
    while ancestor and ancestor ~= workspace do
        if ancestor.Name == "R15Arms" then return true end
        ancestor = ancestor.Parent
    end
    return name:find("arm",1,true) ~= nil or name:find("hand",1,true) ~= nil or name:find("sleeve",1,true) ~= nil
end
local function is_sight_visual(part)
    local ancestor = part
    while ancestor and ancestor ~= workspace do
        local name = ancestor.Name:lower()
        if name:find("reticle",1,true) or name:find("lens",1,true) or name:find("glass",1,true) then return true end
        ancestor = ancestor.Parent
    end
    -- A sight housing can carry a GUI; only optical surfaces and reticles are excluded.
    return false
end
local materials = setmetatable({},{__mode = "k"})
local function restore_part(part,old)
    if part.Parent then
        part.Color = old.color;part.Material = old.material;part.MaterialVariant = old.variant
        part.Reflectance = old.reflectance
        if old.texture ~= nil then part.TextureID = old.texture end
        if old.mesh and old.mesh.Parent then old.mesh.TextureId = old.mesh_texture;old.mesh.VertexColor = old.vertex_color end
        for obj,value in pairs(old.decals or {}) do if obj.Parent then obj.Transparency = value end end
        for _,obj in ipairs(old.surfaces or {}) do if obj.Parent == nil then obj.Parent = part end end
    else
        for _,obj in ipairs(old.surfaces or {}) do obj:Destroy() end
    end
end
local function apply_part_chams(part,arm)
    if is_sight_visual(part) then return end
    local old = materials[part]
    if not old then
        old = {color = part.Color,material = part.Material,variant = part.MaterialVariant,reflectance = part.Reflectance,decals = {},surfaces = {}}
        if part:IsA("MeshPart") then old.texture = part.TextureID end
        old.mesh = part:FindFirstChildOfClass("SpecialMesh")
        if old.mesh then old.mesh_texture = old.mesh.TextureId;old.vertex_color = old.mesh.VertexColor end
        materials[part] = old
    end
    -- The game can recreate texture layers without replacing the weapon part.
    for _,child in ipairs(part:GetChildren()) do
        if child:IsA("SurfaceAppearance") then
            if not table.find(old.surfaces,child) then table.insert(old.surfaces,child) end
        elseif (child:IsA("Decal") or child:IsA("Texture")) and old.decals[child] == nil then
            old.decals[child] = child.Transparency
        end
    end
    for _,obj in ipairs(old.surfaces) do obj.Parent = nil end
    for obj in pairs(old.decals) do if obj.Parent then obj.Transparency = 1 end end
    if old.texture ~= nil then part.TextureID = "" end
    if old.mesh and old.mesh.Parent then old.mesh.TextureId = "";old.mesh.VertexColor = Vector3.new(1,1,1) end
    part.MaterialVariant = "";part.Color = arm and cfg.hands_color or cfg.weapon_color
    part.Material = Enum.Material[cfg.chams_material];part.Reflectance = 0
end
local skin_parts, skin_active_key, skin_active_root, skin_active_count = {},nil,nil,0
local skin_visuals, skin_needs_refresh = {},false
owns_weapon_visual = function(part)
    if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return false end
    if is_sight_visual(part) then return false end
    local root = vm_root()
    if not root or not part:IsDescendantOf(root) then return false end
    if is_arm(part) then return cfg.hands_chams end
    local gun = held_weapon(player)
    return cfg.weapon_chams or (cfg.skins and gun ~= nil and cfg.selected_skins[gun] ~= nil)
end
local function skin_appearance(part)
    local state = {Color = part.Color,Material = part.Material,MaterialVariant = part.MaterialVariant,Reflectance = part.Reflectance}
    if part:IsA("MeshPart") then state.TextureID = part.TextureID end
    local layers = {}
    for _,child in ipairs(part:GetChildren()) do
        if child:IsA("Decal") or child:IsA("Texture") then
            -- Skin animation and visibility synchronization legitimately change these properties.
            layers[child] = {}
        elseif child:IsA("SurfaceAppearance") then
            layers[child] = {}
        elseif child:IsA("SpecialMesh") then
            layers[child] = {TextureId = child.TextureId,VertexColor = child.VertexColor}
        end
    end
    local kit = hub.modules.skin_kit
    return {properties = state,layers = layers,touched = kit and kit.touched and kit.touched(part) or false}
end
local function skin_changed(part,state)
    if not part.Parent then return true end
    for key,value in pairs(state.properties) do if part[key] ~= value then return true end end
    for layer,properties in pairs(state.layers) do
        if layer.Parent ~= part then return true end
        for key,value in pairs(properties) do if layer[key] ~= value then return true end end
    end
    return false
end
local preview_template, preview_template_gun, preview_template_root, preview_template_count
local preview_revision = 0
local function clear_skin()
    if hub.modules.skin_kit and #skin_parts > 0 then pcall(hub.modules.skin_kit.clear,skin_parts) end
    skin_parts = {};skin_active_key = nil;skin_active_root = nil;skin_active_count = 0
    skin_visuals = {};skin_needs_refresh = false
end
local function update_viewmodel_impl()
    local root = vm_root()
    local parts,weapon_parts = {},{}
    if root then
        for _,part in ipairs(root:GetDescendants()) do
            if part:IsA("BasePart") and not is_sight_visual(part) then
                local arm = is_arm(part)
                table.insert(parts,{part,arm})
                -- ADS and reloads change visibility without changing the weapon's identity.
                if not arm then table.insert(weapon_parts,part) end
            end
        end
    end
    local gun = held_weapon(player)
    local id = gun and cfg.selected_skins[gun]
    local key = cfg.skins and gun and id and gun..":"..id or nil
    local same_parts = #weapon_parts == skin_active_count
    if same_parts and skin_active_key then
        for _,part in ipairs(weapon_parts) do if not skin_visuals[part] then same_parts = false;break end end
    end
    if skin_needs_refresh or key ~= skin_active_key or root ~= skin_active_root or not same_parts then
        -- Only restore chams during an actual skin transition, never on every heartbeat.
        for part,old in pairs(materials) do restore_part(part,old);materials[part] = nil end
        clear_skin()
        if gun and #weapon_parts > 0 and (root ~= preview_template_root or gun ~= preview_template_gun or #weapon_parts ~= preview_template_count) then
            local template = Instance.new("Model")
            template.Name = "OcelPreviewTemplate"
            local camera = workspace.CurrentCamera
            local rotation = camera and camera.CFrame.Rotation:Inverse() or CFrame.new()
            for _,part in ipairs(weapon_parts) do
                local ok,copy = pcall(function()
                    if part.Transparency >= 1 or part.LocalTransparencyModifier >= 0.99 then return nil end
                    return part:Clone()
                end)
                if ok and copy then
                    for _,child in ipairs(copy:GetDescendants()) do
                        if child:IsA("JointInstance") or child:IsA("Constraint") or child:IsA("LuaSourceContainer") then child:Destroy() end
                    end
                    copy.Anchored = true;copy.CanCollide = false;copy.CanTouch = false;copy.CanQuery = false
                    copy.LocalTransparencyModifier = 0;copy.CFrame = rotation*copy.CFrame;copy.Parent = template
                end
            end
            if #template:GetChildren() > 0 then
                local bounds = template:GetBoundingBox()
                for _,part in ipairs(template:GetChildren()) do part.CFrame = bounds:ToObjectSpace(part.CFrame) end
                if preview_template then preview_template:Destroy() end
                preview_template,preview_template_gun = template,gun
                preview_template_root,preview_template_count = root,#weapon_parts
                preview_revision = preview_revision+1
            else template:Destroy() end
        end
        if key and #weapon_parts > 0 and hub.modules.skin_kit and hub.modules.skin_data and hub.modules.skin_data.valid(gun,id) then
            local ok,result = pcall(hub.modules.skin_kit.apply,gun,weapon_parts,id)
            if ok and result then
                skin_parts = weapon_parts;skin_active_key = key;skin_active_root = root;skin_active_count = #weapon_parts
                for _,part in ipairs(weapon_parts) do skin_visuals[part] = skin_appearance(part) end
            elseif not ok then report("skin apply",result) end
        end
        if not key then skin_active_root = root;skin_active_count = #weapon_parts end
    end
    for _,pair in ipairs(parts) do
        local part,arm = pair[1],pair[2]
        if arm and cfg.hands_chams or not arm and cfg.weapon_chams then
            apply_part_chams(part,arm)
        end
    end
end
local function update_viewmodel()
    visual_write_depth = visual_write_depth+1
    local ok,err = pcall(update_viewmodel_impl)
    visual_write_depth = visual_write_depth-1
    if not ok then error(err,0) end
end
local function maintain_weapon_visuals()
    if skin_active_key and cfg.skins then
        for part,state in pairs(skin_visuals) do
            local kit = hub.modules.skin_kit
            if not part.Parent or (state.touched and kit and kit.touched and not kit.touched(part)) or (not cfg.weapon_chams and not materials[part] and skin_changed(part,state)) then
                skin_needs_refresh = true
                break
            end
        end
        if skin_needs_refresh then update_viewmodel() end
    end
    -- Discover sight/attachment parts before rendering, including parts hidden during ADS transitions.
    local root = vm_root()
    if root and (cfg.hands_chams or cfg.weapon_chams) then
        for _,part in ipairs(root:GetDescendants()) do
            if part:IsA("BasePart") and not is_sight_visual(part) then
                local arm = is_arm(part)
                if (arm and cfg.hands_chams) or (not arm and cfg.weapon_chams) then apply_part_chams(part,arm) end
            end
        end
    end
    for part in pairs(materials) do
        local arm = is_arm(part)
        if not root or not part:IsDescendantOf(root) or is_sight_visual(part) or not ((arm and cfg.hands_chams) or (not arm and cfg.weapon_chams)) then
            restore_part(part,materials[part]);materials[part] = nil
        end
    end
end
local function show_preview_model(preview,model)
    if not preview.Parent or not hub.alive then model:Destroy();return false end
    local world = preview:FindFirstChildOfClass("WorldModel") or create("WorldModel",{},preview)
    world:ClearAllChildren()
    model.Parent = world
    local camera = preview.CurrentCamera or create("Camera",{FieldOfView = 26},preview)
    preview.CurrentCamera = camera
    local bounds,size = model:GetBoundingBox()
    local center = bounds.Position
    local direction = size.X < size.Z and Vector3.new(1,0.08,-0.08) or Vector3.new(0.08,0.08,1)
    local function fit()
        if not preview.Parent then return end
        local aspect = preview.AbsoluteSize.X/math.max(preview.AbsoluteSize.Y,1)
        if aspect <= 0 then aspect = 3 end
        local radius = math.max(size.Magnitude/2,0.01)
        local half_angle = math.atan(math.tan(math.rad(camera.FieldOfView/2))*math.min(aspect,1))
        camera.CFrame = CFrame.lookAt(center+direction.Unit*(radius/math.sin(half_angle)*1.08),center)
    end
    fit()
    preview:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    return true
end
local function fallback_preview(preview,gun,id)
    if not preview_template or preview_template_gun ~= gun then return false end
    if id and (not hub.modules.skin_kit or type(hub.modules.skin_kit.apply) ~= "function") then return false end
    local model = preview_template:Clone()
    if id then
        local ok,result = pcall(hub.modules.skin_kit.apply,gun,model:GetChildren(),id)
        if not ok or not result then model:Destroy();return false end
    end
    return show_preview_model(preview,model)
end
local function clear_previews()
    for _,v in ipairs(skin_views) do
        if hub.modules.skin_view then pcall(hub.modules.skin_view.clear,v) end
        if v.Parent then v:Destroy() end
    end
    skin_views = {}
    for _,v in ipairs(skin_grid:GetChildren()) do if v:IsA("GuiObject") then v:Destroy() end end
end
rebuild_skins = function()
    local gun = held_weapon(player)
    local data,view = hub.modules.skin_data,hub.modules.skin_view
    local signature = tostring(gun).."|"..skin_search.Text.."|"..skin_page.."|"..tostring(data).."|"..tostring(view).."|"..preview_revision.."|"..cfg.theme.."|"..cfg.accent:ToHex().."|"..cfg.roundness.."|"..tostring(gun and cfg.selected_skins[gun])
    if signature == skin_signature then return end
    skin_signature = signature
    clear_previews()
    skin_title.Text = gun and ("В руках: "..string.upper(tostring(gun))) or "Возьми оружие в руки"
    if not gun or not data then
        skin_hint.Text = not gun and "Каталог появится для оружия в руках." or "Ожидание игрового модуля SkinData…"
        return
    end
    local list = {{id = false,name = "DEFAULT",rarity = "STANDARD"}}
    local query = skin_search.Text:lower()
    for _,design in ipairs(data.DESIGNS or {}) do
        if data.fits(design,gun) and (query == "" or (tostring(design.name).." "..tostring(design.id).." "..tostring(design.rarity)):lower():find(query,1,true)) then table.insert(list,design) end
    end
    local total = math.max(1,math.ceil(#list/8))
    skin_page = math.clamp(skin_page,1,total)
    page_label.Text = skin_page.." / "..total
    skin_hint.Text = (#list-1).." скинов • Выбран: "..tostring(cfg.selected_skins[gun] or "DEFAULT").." • Видишь только ты"
    for i = (skin_page-1)*8+1,math.min(skin_page*8,#list) do
        local design = list[i]
        local card = create("TextButton",{Text = "",AutoButtonColor = false,BorderSizePixel = 0,BackgroundColor3 = themes[cfg.theme].panel},skin_grid)
        create("UICorner",{CornerRadius = UDim.new(0,cfg.roundness)},card)
        create("UIStroke",{Thickness = 1,Color = (cfg.selected_skins[gun] or false) == design.id and cfg.accent or themes[cfg.theme].row},card)
        local preview = create("ViewportFrame",{Size = UDim2.new(1,-8,0,68),Position = UDim2.fromOffset(4,2),BackgroundTransparency = 1,
            Ambient = Color3.fromRGB(190,190,190),LightColor = Color3.new(1,1,1),LightDirection = Vector3.new(-1,-1,-1)},card)
        table.insert(skin_views,preview)
        local preview_status = text(card,"Загрузка…",10,{Size = UDim2.new(1,0,0,65),TextXAlignment = Enum.TextXAlignment.Center})
        -- The game builder uses canonical offsets; held models include camera and animation rotation.
        task.spawn(function()
            local fallback_ok,shown
            task.delay(1,function()
                if not hub.alive or not preview.Parent or not preview_status.Visible then return end
                fallback_ok,shown = pcall(fallback_preview,preview,gun,design.id or nil)
                if fallback_ok and shown then preview_status.Visible = false end
                if not fallback_ok then report("preview fallback",shown) end
            end)
            for attempt = 1,3 do
                if not hub.alive or not preview.Parent then return end
                local ok,result = false,nil
                if view and type(view.build) == "function" then ok,result = pcall(view.build,gun,design.id or nil,1) end
                if not hub.alive or not preview.Parent then
                    if ok and typeof(result) == "Instance" then result:Destroy() end
                    return
                end
                if ok and typeof(result) == "Instance" and result:IsA("Model") then
                    local fitted,visible = pcall(show_preview_model,preview,result)
                    if fitted and visible then preview_status.Visible = false;return end
                    result:Destroy()
                end
                if not ok then report("preview "..tostring(gun),result) end
                fallback_ok,shown = pcall(fallback_preview,preview,gun,design.id or nil)
                if fallback_ok and shown then preview_status.Visible = false;return end
                if not fallback_ok then report("preview fallback",shown) end
                if attempt < 3 then task.wait(1) end
            end
            preview_status.Text = "Превью недоступно"
        end)
        create("TextLabel",{BackgroundTransparency = 1,Text = tostring(design.name),TextSize = 10,Font = Enum.Font.GothamBold,
            TextColor3 = themes[cfg.theme].text,Position = UDim2.fromOffset(8,70),Size = UDim2.new(1,-16,0,15),TextTruncate = Enum.TextTruncate.AtEnd},card)
        create("TextLabel",{BackgroundTransparency = 1,Text = tostring(design.rarity),TextSize = 9,Font = Enum.Font.Gotham,
            TextColor3 = themes[cfg.theme].muted,Position = UDim2.fromOffset(8,85),Size = UDim2.new(1,-16,0,14)},card)
        -- Card connections are owned by the card and released when its page is destroyed.
        card.Activated:Connect(function()
            cfg.selected_skins[gun] = design.id or nil
            cfg.skins = true;skin_signature = "";apply_theme()
        end)
    end
end
local function update_lighting()
    local values = {Brightness = 3,ClockTime = 14,GlobalShadows = false,
        Ambient = cfg.light_color,OutdoorAmbient = cfg.light_color,FogEnd = 100000}
    if cfg.fullbright then
        for k,v in pairs(values) do
            if saved_light[k] == nil then saved_light[k] = Lighting[k] end
            Lighting[k] = v
        end
    else
        for k,v in pairs(saved_light) do Lighting[k] = v;saved_light[k] = nil end
    end
    tint.Enabled = cfg.world_tint;tint.TintColor = cfg.world_color
end
local tracer_live = {}
local shot_handles = setmetatable({},{__mode = "k"})
local function tracer(a,b)
    if not hub.alive or not cfg.tracers or typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then return end
    if #tracer_live >= 40 then tracer_live[1].part:Destroy();table.remove(tracer_live,1) end
    local length = (b-a).Magnitude
    if length < 0.01 then return end
    local part = create("Part",{Name = "BulletTracer",Anchored = true,CanCollide = false,CanTouch = false,CanQuery = false,
        CastShadow = false,Material = Enum.Material.Neon,Color = cfg.tracer_color,
        Size = Vector3.new(0.025,0.025,length),CFrame = CFrame.lookAt((a+b)/2,b)},effects)
    table.insert(tracer_live,{part = part,born = os.clock(),life = cfg.tracer_life})
end
-- Use the game's local tracer emitter: only actual shots create a hub tracer.
task.spawn(function()
    load_module("tracers",client,"Tracers")
    if not hub.alive then return end
    patch(hub.modules.tracers,"fire",function(old) return function(origin,direction,muzzle,...)
        local handle = old(origin,direction,muzzle,...)
        if handle and hub.alive and cfg.tracers then shot_handles[handle] = {origin = muzzle or origin} end
        return handle
    end end)
    patch(hub.modules.tracers,"move",function(old) return function(handle,pos,velocity,...)
        local result = old(handle,pos,velocity,...)
        local shot = handle and shot_handles[handle]
        if shot then shot.last = pos end
        return result
    end end)
    patch(hub.modules.tracers,"stop",function(old) return function(handle,pos,...)
        local shot = handle and shot_handles[handle]
        if shot then
            tracer(shot.origin,pos or shot.last or handle.pos)
            shot_handles[handle] = nil
        end
        return old(handle,pos,...)
    end end)
end)
local function update_tracers(now)
    for i = #tracer_live,1,-1 do
        local t = tracer_live[i]
        local age = (now-t.born)/t.life
        if age >= 1 or not t.part.Parent then t.part:Destroy();table.remove(tracer_live,i)
        else t.part.Transparency = age end
    end
end
local render_name = "OcelHubRender"
local heartbeat_time, patch_time = 0,0
local fov_camera, saved_fov
local function restore_camera_fov()
    if fov_camera then
        pcall(function() fov_camera.FieldOfView = saved_fov end)
        fov_camera, saved_fov = nil,nil
    end
end
local function update_camera_fov(camera)
    if fov_camera and (not cfg.custom_fov or camera ~= fov_camera) then restore_camera_fov() end
    if cfg.custom_fov and camera then
        if not fov_camera then fov_camera, saved_fov = camera,camera.FieldOfView end
        camera.FieldOfView = math.clamp(cfg.camera_fov,1,120)
    end
end
function hub.unload()
    if not hub.alive then return end
    hub.alive = false
    RunService:UnbindFromRenderStep(render_name)
    restore_camera_fov()
    for _,c in ipairs(hub.connections) do c:Disconnect() end
    for i = #hub.patches,1,-1 do
        local p = hub.patches[i]
        if p.mod[p.key] == p.replacement then pcall(function() p.mod[p.key] = p.original end) end
    end
    for part,old in pairs(materials) do pcall(restore_part,part,old) end
    clear_skin();clear_previews()
    if preview_template then preview_template:Destroy();preview_template = nil end
    for k,v in pairs(saved_light) do pcall(function() Lighting[k] = v end) end
    tint:Destroy();effects:Destroy();gui:Destroy()
    if env.OcelHub == hub then env.OcelHub = nil end
end
connect(RunService.Heartbeat,function(dt)
    heartbeat_time = heartbeat_time+dt;patch_time = patch_time+dt
    update_tracers(os.clock())
    if heartbeat_time < 0.15 then return end
    heartbeat_time = 0
    local ok,err = pcall(function()
        update_lighting();update_viewmodel()
        if window.Visible and active_page == "Skins" then rebuild_skins() end
        local camera = workspace.CurrentCamera
        if camera then
            scale.Scale = math.min(cfg.ui_scale,math.max(0.35,(camera.ViewportSize.X-30)/730),math.max(0.35,(camera.ViewportSize.Y-30)/530))
        end
    end)
    if not ok then report("update",err) end
    if patch_time >= 1 then
        patch_time = 0;install_patches()
        local m = hub.modules
        local missing = {}
        for _,key in ipairs({"recoil","scope","viewmodel","images","armor","skin_data","skin_kit","skin_view"}) do if not m[key] then table.insert(missing,key) end end
        diagnostic.Text = "Дамп: 110901334477993\nSilent: "..(hub.silent_ready and "Scope.reticleOffset подключён" or "ожидание Scope")..
            "\nМодули: "..(#missing == 0 and "подключены" or "нет "..table.concat(missing,", "))..
            "\nRightShift / OCEL — открыть меню\nПКМ — обычный Aim с удержанием\nСкинченжер меняет только локальный вид.\nDelta: требуется доступ к require игровых модулей."
        subtitle.Text = "MONOCHROME / "..(#missing == 0 and "MODULES CONNECTED" or "WAITING FOR MODULES")
        if m.skin_view and m.skin_view.flush then pcall(m.skin_view.flush) end
    end
end)
RunService:BindToRenderStep(render_name,Enum.RenderPriority.Last.Value+2,function(dt)
    silent_x,silent_y = nil,nil
    if not hub.alive then return end
    local camera = workspace.CurrentCamera
    update_camera_fov(camera)
    if not camera then return end
    local visuals_ok,visuals_err = pcall(maintain_weapon_visuals)
    if not visuals_ok then report("weapon visuals",visuals_err) end
    local ok,err = pcall(function()
        local list = targets()
        if cfg.aim or cfg.silent then find_target(camera,list) else target_part,target_position = nil,nil end
        if cfg.silent and not window.Visible and target_part and target_part.Parent and target_position then
            local offset = camera.CFrame:PointToObjectSpace(target_position)
            if offset.Z < -0.05 then
                local focal = camera.ViewportSize.Y*0.5/math.tan(math.rad(camera.FieldOfView)*0.5)
                local x,y = offset.X/-offset.Z*focal,-offset.Y/-offset.Z*focal
                if x == x and y == y and math.abs(x) < 1e6 and math.abs(y) < 1e6 then silent_x,silent_y = x,y end
            end
        end
        local holding = not cfg.aim_hold or Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        if cfg.aim and holding and not window.Visible and target_position then
            camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(camera.CFrame.Position,target_position),1-math.exp(-cfg.smooth*dt))
        end
        fov_ring.Visible = cfg.fov_show and (cfg.aim or cfg.silent)
        fov_ring.Position = UDim2.fromOffset(camera.ViewportSize.X/2,camera.ViewportSize.Y/2)
        fov_ring.Size = UDim2.fromOffset(cfg.fov*2,cfg.fov*2);fov_stroke.Color = cfg.fov_color
        local present = {}
        for _,p in ipairs(list) do
            present[p] = true
            if p ~= player then
                local r = records[p]
                if cfg.esp or cfg.enemy_chams then
                    r = r or record(p);draw_record(p,r,camera)
                elseif r then hide_record(r) end
            end
        end
        for p,r in pairs(records) do
            if not present[p] then r.root:Destroy();r.highlight:Destroy();records[p] = nil end
        end
    end)
    if not ok then report("render",err) end
end)
apply_theme()
status.Text = "Ocel-hub • RightShift / OCEL — меню • Версия дампа: 110901334477993"
