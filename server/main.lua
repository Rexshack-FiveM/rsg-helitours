-- The state of the helicopter tours, and what the other server files share (table H). There is one company, kept in memory; every change is saved at once.
H = {
    core = exports['rsg-core'],
    ready = false,
    owner = '', ownerName = '', price = 0,
    team = {},     -- [citizenid] = name, without the owner
    srcOf = {},    -- [citizenid] = src; cleared on logout because server IDs are reused
    inside = {},   -- [src] = { at }
    d = nil,       -- everything that is saved as JSON, see fresh()
}
local core, RES = H.core, GetCurrentResourceName()
local busy, blocked = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end

-- fuel: litres in the company's tank. ordered, order: litres on their way and when they come. sign, tank, luxury: upgrades, 0 or 1.
local function fresh()
    return { safe = 0, name = Config.Name.start + 0.0, fuel = Config.Tank.start, ordered = 0, order = 0, sign = 0, tank = 0, luxury = 0 }
end
H.fresh = fresh

function H.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
local fail = H.fail
function H.notify(src, key, kind, ...)
    if src then core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'briefcase' }) end
end
function H.log(on, event, src, title, level, fields)
    if on then core:Log('helitours', event, { src = src, title = title, level = level or 'info', fields = fields }) end
end
function H.flag(src, what, weight)
    if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'helitours', what, weight or 3) end
end
function H.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-helitours] %s^0'):format(tostring(err))) end
    return ok
end
function H.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
function H.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end
function H.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
function H.flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
function H.near(src, at, dist)
    local pos = H.posOf(src)
    return pos ~= nil and H.flat(pos, at) <= dist and math.abs(pos.z - at.z) < 4.0
end
-- On foot in the normal world, close to a place.
function H.atPlace(src, at, dist)
    local _, ped = H.posOf(src)
    return ped ~= nil and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and H.near(src, at, dist)
end
function H.blocked(src)
    local j = core:GetJob(src)
    return j ~= nil and blocked[j.name] == true
end
function H.cuffed(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, held = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and held == true
end
-- The player's citizen id when they can do something now, or nil and an error key.
function H.who(src)
    if not H.ready then return nil, 'err_generic' end
    local cid = core:GetCitizenId(src)
    if not cid then return nil, 'err_generic' end
    if core:IsDead(src) ~= false then return nil, 'err_dead' end
    if H.cuffed(src) then return nil, 'err_cuffed' end
    return cid
end
function H.owned() return H.owner ~= '' end
-- 'owner', 'team' or nil.
function H.role(cid)
    if not cid or not H.owned() then return nil end
    return H.owner == cid and 'owner' or H.team[cid] and 'team' or nil
end
function H.teamList()
    local list = { H.srcOf[H.owner] }
    for cid in pairs(H.team) do list[#list + 1] = H.srcOf[cid] end
    return list
end
function H.tell(key, kind, ...) for _, src in ipairs(H.teamList()) do H.notify(src, key, kind, ...) end end

function H.reputation(src, tracks, reason)
    if type(tracks) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(tracks) do
            H.guard(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, reason)
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, reason) end
            end)
        end
    end)
end

-- One request at a time for each player: some of them wait for the database.
function H.on(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_wait') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if ok then return res end
        print(('^1[rsg-helitours] %s failed: %s^0'):format(name, tostring(res)))
        return fail('err_generic')
    end)
end

---------------------------------------------------------------- database
function H.save() MySQL.update('UPDATE rsg_helitours SET data = ? WHERE id = 1', { json.encode(H.d) }) end
function H.note(name, kind, amount, litres)
    MySQL.insert('INSERT INTO rsg_helitours_log (name, kind, amount, litres, created) VALUES (?, ?, ?, ?, ?)', { name or '', kind, amount or 0, litres or 0, os.time() })
end
local function clean(data)
    local out = fresh()
    for k, v in pairs(type(data) == 'table' and data or {}) do if type(out[k]) == type(v) then out[k] = v end end
    return out
end

---------------------------------------------------------------- the good name
function H.addName(n) H.d.name = math.max(0.0, math.min(100.0, H.d.name + n)) end

-- Takes the company away from its owner. Yields.
function H.release()
    if not H.owned() then return false end
    H.endTours()
    H.dropBookings()
    local old, d = H.owner, fresh()
    if MySQL.update.await("UPDATE rsg_helitours SET owner = '', owner_name = '', price = 0, data = ? WHERE id = 1 AND owner = ?", { json.encode(d), old }) ~= 1 then return false end
    H.owner, H.ownerName, H.price, H.team, H.d = '', '', 0, {}, d
    MySQL.update('DELETE FROM rsg_helitours_team')
    MySQL.update('DELETE FROM rsg_helitours_log')
    for _, id in ipairs(GetPlayers()) do H.sendMine(tonumber(id)) end
    return true
end

---------------------------------------------------------------- players
function H.sendMine(src)
    local cid = core:GetCitizenId(src)
    if cid then TriggerClientEvent('rsg-helitours:client:mine', src, { role = H.role(cid), owned = H.owned(), owner = H.owned() and H.ownerName or nil }) end
end
local function arrived(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    H.srcOf[cid] = src
    H.sendMine(src)
    H.sendTour(src)
end
local function gone(src)
    for cid, s in pairs(H.srcOf) do if s == src then H.srcOf[cid] = nil end end
    H.guard(H.dropGoneGuests)
    H.clear(src)
end
AddEventHandler('rsg-core:server:playerLoaded', function(src) if H.ready then arrived(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    gone(src)
    TriggerClientEvent('rsg-helitours:client:mine', src, {})
end)
AddEventHandler('playerDropped', function()
    gone(source)
    busy[source] = nil
end)
RegisterNetEvent('rsg-helitours:server:hello', function() if H.ready then arrived(source) end end)
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if type(cid) ~= 'string' then return end
    if H.owner == cid then H.release()
    elseif H.team[cid] then H.team[cid] = nil MySQL.update('DELETE FROM rsg_helitours_team WHERE citizenid = ?', { cid }) end
end)

---------------------------------------------------------------- the start
MySQL.ready(function()
    local ok = H.guard(function()
        if Config.AutoDatabase then
            for statement in (LoadResourceFile(RES, 'sql/rsg-helitours.sql') or ''):gmatch('[^;]+') do
                if statement:find('CREATE') then MySQL.query.await(statement) end
            end
        end
        local r = MySQL.single.await('SELECT * FROM rsg_helitours WHERE id = 1')
        if not r then
            MySQL.query.await('INSERT IGNORE INTO rsg_helitours (id, data) VALUES (1, ?)', { json.encode(fresh()) })
            r = { owner = '', owner_name = '', price = 0 }
        end
        local good, data = pcall(json.decode, r.data or '')
        H.owner, H.ownerName, H.price, H.d = r.owner, r.owner_name, r.price, clean(good and data or nil)
        for _, t in ipairs(MySQL.query.await('SELECT * FROM rsg_helitours_team') or {}) do H.team[t.citizenid] = t.name end
        MySQL.update('DELETE FROM rsg_helitours_log WHERE created < ?', { os.time() - Config.LogKeepDays * 86400 })
    end)
    if not ok then return end
    H.ready = true
    for _, id in ipairs(GetPlayers()) do arrived(tonumber(id)) end
    local next = os.time() + Config.Trade.minutes * 60
    while true do
        Wait(5000)
        H.guard(H.tickOrder, os.time())
        H.guard(H.tickBookings, os.time())
        if os.time() >= next then
            next = os.time() + Config.Trade.minutes * 60
            H.guard(H.trade)
        end
    end
end)

---------------------------------------------------------------- staff
exports('GetTaken', function()
    if not H.ready or not H.owned() then return {} end
    return { { key = 'higgins', label = L('company_name'), owner = H.owner, name = H.ownerName, price = H.price, safe = H.d.safe } }
end)
-- owner: who has it according to the caller. Nothing is paid back to the owner.
exports('TakeBack', function(key, owner)
    if key ~= 'higgins' or not H.ready or not H.owned() or H.owner ~= owner then return false end
    local name = H.ownerName
    if not H.release() then return false end
    H.log(Config.LogOwner, 'released', nil, 'Helicopter tours company taken back by staff', 'admin', { { name = 'Owner', value = name } })
    return true
end)
exports('GetOwner', function() return H.owned() and H.owner or nil end)
exports('GetRole', function(src) return H.role(core:GetCitizenId(tonumber(src))) end)

if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return H.notify(src, 'err_access', 'error') end
        if not H.ready then return end
        local what, n = args[1], tonumber(args[2])
        if what ~= 'fuel' and what ~= 'name' and what ~= 'tour' and what ~= 'release' then return src == 0 and print('helitours [fuel <litres> | name <0-100> | tour <1-5> | release]') or H.notify(src, 'err_usage', 'info') end
        if not H.owned() then return src == 0 and print('Nobody owns the helicopter tours.') or H.notify(src, 'err_unowned', 'warn') end
        if what == 'tour' then
            if src == 0 then return end
            local res = H.startTour(src, nil, H.int(n, 1, #Tours) or math.random(#Tours))
            if not res.ok then return H.notify(src, res.err, 'error', table.unpack(res.args or {})) end
        elseif what == 'release' then H.release()
        elseif what == 'fuel' then -- it also brings an order at once
            H.tickOrder(math.huge)
            H.d.fuel = math.min(H.d.fuel + (H.int(n, 1, 10000) or 200), H.tankRoom())
            H.save()
        else
            H.d.name = math.max(0, math.min(100, n or 0)) + 0.0
            H.save()
        end
        H.log(Config.LogAdmin, 'admin', src ~= 0 and src or nil, 'Staff command', 'admin', { { name = 'Command', value = table.concat(args, ' '):sub(1, 60) } })
        if src == 0 then print('Done.') else H.notify(src, 'saved', 'success') end
    end, false)
end
