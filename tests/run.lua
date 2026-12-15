-- Test runner: luajit tests/run.lua
-- Loads the pure addon modules into one fake namespace, then runs tests/*_spec.lua.
local print = print   -- the smoke test replaces the global
local PURE = { "DB.lua", "Engine.lua", "Data/Voices.lua", "Sound.lua", "Data/Spells.lua", "Tracker.lua" }
local SPECS = { "db", "engine", "data", "sound", "tracker" }

local ns = {}
for _, file in ipairs(PURE) do
    local chunk = loadfile("ZugAlert/" .. file)
    if chunk then chunk("ZugAlert", ns) end
end

local passed, failed = 0, 0
local current = "?"

local function show(v, depth)
    depth = depth or 0
    if type(v) ~= "table" or depth > 4 then return tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k], depth + 1) end
    return "{" .. table.concat(out, ", ") .. "}"
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function record(ok, label, detail)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        print(("FAIL [%s] %s%s"):format(current, label or "", detail or ""))
    end
end

local t = {}
function t.eq(actual, expected, label)
    record(same(actual, expected), label, ("\n   expected %s\n   actual   %s"):format(show(expected), show(actual)))
end
function t.ok(value, label) record(value and true or false, label) end
t.show = show

for _, name in ipairs(SPECS) do
    local chunk = loadfile("tests/" .. name .. "_spec.lua")
    if chunk then
        current = name
        local ok, err = pcall(function() chunk()(ns, t) end)
        if not ok then record(false, "spec crashed", "\n   " .. tostring(err)) end
    end
end

do
    current = "smoke"
    local chunk, loadErr = loadfile("tests/smoke.lua")
    if chunk then
        local ok, err = pcall(function() chunk()(t) end)
        if not ok then record(false, "smoke crashed", "\n   " .. tostring(err)) end
        -- Again on a client without widget templates or a settings panel.
        current = "smoke (plain)"
        ok, err = pcall(function() chunk()(t, true) end)
        if not ok then record(false, "smoke crashed", "\n   " .. tostring(err)) end
    elseif not tostring(loadErr):find("No such file") then
        record(false, "smoke does not load", "\n   " .. tostring(loadErr))
    end
end

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
