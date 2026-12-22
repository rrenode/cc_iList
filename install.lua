local base = "https://raw.githubusercontent.com/USER/REPO/main/"

for _, name in ipairs({"supaWdb.lua", "ilist.lua"}) do
    print("Downloading " .. name)

    local response, err = http.get(base .. name)
    assert(response, err)

    local content = response.readAll()
    response.close()

    local file = fs.open(name, "w")
    file.write(content)
    file.close()
end

shell.run("ilist.lua")