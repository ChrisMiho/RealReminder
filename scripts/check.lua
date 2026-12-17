-- Pass/fail check for the addon. Run from the repo root:  luajit scripts/check.lua
-- Verifies that every file in the TOC exists and compiles (LuaJIT parses Lua 5.1,
-- the same dialect WoW runs) and that no tracked addon .lua file is missing from the TOC.

local TOC = "RealReminder.toc"
local failures = 0

local function fail(message)
    failures = failures + 1
    io.stderr:write("FAIL  " .. message .. "\n")
end

local function exists(path)
    local handle = io.open(path, "r")
    if handle then handle:close() return true end
    return false
end

local tocHandle = io.open(TOC, "r")
if not tocHandle then
    io.stderr:write("FAIL  " .. TOC .. " not found - run this from the repo root\n")
    os.exit(1)
end

local listed = {}
for line in tocHandle:lines() do
    line = line:gsub("\r", ""):match("^%s*(.-)%s*$")
    if line ~= "" and line:sub(1, 1) ~= "#" then
        local path = line:gsub("\\", "/")
        listed[path] = true
        local isLib = path:match("^Libs/") ~= nil
        if not exists(path) then
            if isLib then
                -- Libs/ is not committed; the packager downloads it at release time
                print("skip  " .. path .. " (not fetched locally)")
            else
                fail(path .. " is listed in " .. TOC .. " but does not exist")
            end
        elseif not isLib and path:match("%.lua$") then
            local chunk, err = loadfile(path)
            if chunk then
                print("ok    " .. path)
            else
                fail(err)
            end
        end
    end
end
tocHandle:close()

local git = io.popen('git ls-files "*.lua"')
if git then
    for path in git:lines() do
        path = path:gsub("\r", "")
        if not path:match("^scripts/") and not path:match("^Libs/") and not listed[path] then
            fail(path .. " is tracked but not listed in " .. TOC .. ", so the game will never load it")
        end
    end
    git:close()
end

if failures > 0 then
    io.stderr:write(failures .. " problem(s) found\n")
    os.exit(1)
end
print("All checks passed")
