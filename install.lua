local base = "https://raw.githubusercontent.com/rrenode/cc_iList/main/"

for _, name in ipairs({"supaWdb.lua", "ilist.lua"}) do
    print("Downloading " .. name)

    local response, err = http.get(
        base .. name .. "?t=" .. os.epoch("utc")
    )
    assert(response, err)

    local content = response.readAll()
    response.close()

    local file = fs.open(name, "w")
    file.write(content)
    file.close()
end

shell.run("ilist.lua")
