--[[
Ctrl+Q / Escape	Quit
Ctrl+S / F5	Scan and synchronize
Ctrl+F    Cycle All / Active / Inactive
Up / Down	Scroll
Typing	Search
Mouse click	Toggle
]]

local items = require("supaWdb")
local configPath = "config.json"

local function loadConfig()
    if fs.exists(configPath) then
        local file = fs.open(configPath, "r")
        local config = textutils.unserializeJSON(file.readAll())
        file.close()
        return config
    end

    write("Project URL: ")
    local url = read()

    write("API key: ")
    local key = read("*")

    local config = {url = url, key = key}
    local file = fs.open(configPath, "w")
    file.write(textutils.serializeJSON(config))
    file.close()

    return config
end

local config = loadConfig()
items.connect(config.url, config.key)

local database = {}
local filtered = {}
local search = ""
local offset = 0
local status = "Connecting..."
local running = true
local mode = 1
local modes = {"All", "Active", "Inactive"}

local function filter()
    filtered = {}

    for _, item in ipairs(database) do
        local matchesSearch = item.name:lower():find(
            search:lower(), 1, true
        )

        local matchesMode =
            mode == 1 or
            (mode == 2 and item.active) or
            (mode == 3 and not item.active)

        if matchesSearch and matchesMode then
            table.insert(filtered, item)
        end
    end

    local _, h = term.getSize()
    offset = math.max(0,
        math.min(offset, #filtered - math.max(1, h - 4)))
end

local function sync()
    local ok, err = pcall(function()
        items.scan()
        database = items.list()
        filter()
    end)

    status = ok and "Connected" or tostring(err)
end

local monitor

local function detectMonitor()
    monitor = peripheral.find("monitor")

    if monitor then
        monitor.setTextScale(0.5)
    end
end

detectMonitor()

local function render()
    local w, h = term.getSize()

    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.clear()

    local function line(y, text, fg, bg)
        term.setCursorPos(1, y)
        term.setBackgroundColor(bg or colors.black)
        term.setTextColor(fg or colors.white)
        term.clearLine()
        term.write(text:sub(1, w))
    end

    line(1, " ITEM MANAGER", colors.black, colors.cyan)
    line(2, "Search: " .. search)
    line(3, modes[mode] .. " | " .. #filtered .. " items",
        colors.yellow)

    for y = 4, h - 1 do
        local item = filtered[offset + y - 3]

        if item then
            line(y,
                (item.active and "[x] " or "[ ] ") .. item.name,
                item.active and colors.lime or colors.white)
        end
    end

    if status == "Connected" then
        line(h, "^F Filter | ^S Scan | ^Q Quit",
            colors.white, colors.gray)
    else
        line(h, status, colors.red)
    end

    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.setCursorPos(math.min(w, 9 + #search), 2)
    term.setCursorBlink(true)
end

local function draw()
    render()

    if monitor then
        local previous = term.redirect(monitor)
        render()
        monitor.setCursorBlink(false)
        term.redirect(previous)
    end
end

sync()

local timer = os.startTimer(10)
local held = {}

while running do
    draw()

    local event, a, b, c = os.pullEvent()
    local ctrl = held[keys.leftCtrl] or held[keys.rightCtrl]

    if event == "char" and not ctrl then
        search = search .. a
        offset = 0
        filter()

    elseif event == "paste" then
        search = search .. a
        offset = 0
        filter()

    elseif event == "key_up" then
        held[a] = nil

    elseif event == "key" then
        held[a] = true

        if ctrl and a == keys.q then
            running = false

        elseif ctrl and a == keys.s then
            sync()

        elseif a == keys.backspace then
            search = search:sub(1, -2)
            offset = 0
            filter()

        elseif a == keys.up then
            offset = offset - 1
            filter()

        elseif a == keys.down then
            offset = offset + 1
            filter()

        elseif a == keys.f5 then
            sync()

        elseif a == keys.escape then
            running = false
        
        elseif ctrl and a == keys.f then
            mode = mode % #modes + 1
            offset = 0
            filter()
        end

    elseif event == "mouse_scroll" then
        offset = offset + a
        filter()

    elseif event == "mouse_click" or
        (event == "monitor_touch" and monitor
        and a == peripheral.getName(monitor)) then
    
        local _, h = term.getSize()    
        
        if event == "monitor_touch" and monitor then
            _, h = monitor.getSize()
        end

        if c >= 4 and c < h then
            local item = filtered[offset + c - 3]

            if item then
                local ok, err = pcall(
                    items.setActive,
                    item.name,
                    not item.active
                )

                if ok then
                    item.active = not item.active
                    status = "Connected"
                    filter()
                else
                    status = tostring(err)
                end
            end
        end

    elseif event == "timer" and a == timer then
        sync()
        timer = os.startTimer(10)

    elseif event == "peripheral"
        or event == "peripheral_detach" then
        detectMonitor()
        sync()
    
    elseif event == "term_resize"
        or event == "monitor_resize" then
        filter()
    end
end

term.setCursorBlink(false)
term.clear()
term.setCursorPos(1, 1)
