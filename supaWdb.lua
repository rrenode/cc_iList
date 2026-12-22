local items = {}
local url
local headers

function items.connect(projectURL, apiKey)
    url = projectURL:gsub("/$", "") .. "/rest/v1/items"

    headers = {
        ["apikey"] = apiKey,
        ["Content-Type"] = "application/json"
    }
end

local function request(method, query, data, prefer)
    assert(url, "Database not configured")

    local h = {}
    for k, v in pairs(headers) do
        h[k] = v
    end

    h["Prefer"] = prefer

    local options = {
        url = url .. (query or ""),
        method = method,
        headers = h
    }

    local response, err, failed

    if data then
        options.body = textutils.serializeJSON(data)
        response, err, failed = http.post(options)
    else
        response, err, failed = http.get(options)
    end

    if not response then
        if failed then
            err = err .. ": " .. failed.readAll()
            failed.close()
        end
        error(err)
    end

    local body = response.readAll()
    response.close()

    if body ~= "" then
        return textutils.unserializeJSON(body)
    end

    return true
end

function items.list()
    local result = {}
    local offset = 0

    while true do
        local page = request("GET",
            "?select=name,active&order=name" ..
            "&limit=500&offset=" .. offset)

        for _, item in ipairs(page) do
            table.insert(result, item)
        end

        if #page < 500 then break end
        offset = offset + #page
    end

    return result
end

function items.add(name)
    return request("POST", "?on_conflict=name",
        {name = name, active = false},
        "resolution=ignore-duplicates")
end

function items.setActive(name, active)
    return request("PATCH",
        "?name=eq." .. textutils.urlEncode(name),
        {active = active})
end

function items.scan()
    local found = {}

    for _, name in ipairs(peripheral.getNames()) do
        if peripheral.hasType(name, "inventory") then
            local inventory = peripheral.wrap(name)

            for _, item in pairs(inventory.list()) do
                found[item.name] = true
            end
        end
    end

    local batch = {}

    for name in pairs(found) do
        table.insert(batch, {
            name = name,
            active = false
        })
    end

    if #batch > 0 then
        request("POST", "?on_conflict=name", batch,
            "resolution=ignore-duplicates")
    end
end

return items