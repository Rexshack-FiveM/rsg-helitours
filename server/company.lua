-- Running the business: buying and selling it, the safe, orders, upgrades, and the team. The page at the laptop inside and at the door.
local core, fail = H.core, H.fail
local trading = false

local function buyPrice() return math.floor(Economy.Price('shop', Config.Price)) end
local function sellPrice() return math.floor(H.price * Config.SellBack) end
local function upgradePrice(name) return H.d[name] == 0 and math.floor(Economy.Price('service', Config.Upgrades[name].price)) or nil end
-- In the office, or at the door. The laptop is found by the client, so any place in the room is good.
local function here(src)
    if H.inside[src] then return H.near(src, Room.centre, Room.size) end
    return H.atPlace(src, Places.door, Config.DoorDistance + 2.5)
end

-- For requests of the page: by the owner (need = 'owner') or anybody of the team.
local function mine(src, need)
    local cid, err = H.who(src)
    if not cid then return nil, err end
    local role = H.role(cid)
    if not role or need == 'owner' and role ~= 'owner' then return nil, 'err_access' end
    if H.blocked(src) then return nil, 'err_job' end
    if not here(src) then return nil, 'err_far' end
    return cid
end
H.mine = mine

-- Whole minutes until a time, 0 when it is over.
local function left(at) return math.max(0, math.ceil((at - os.time()) / 60)) end

local function page(src)
    local cid, err = H.who(src)
    if not cid then return fail(err) end
    if not here(src) then return fail('err_far') end
    local role = H.role(cid)
    local out = { ok = true, mode = 'company', role = role, owner = H.owned() and H.ownerName or nil }
    if not H.owned() then
        out.sale = { price = buyPrice(), blocked = H.blocked(src) }
        return out
    end
    if not role or H.blocked(src) then out.role = nil return out end -- others only read whose it is
    local d = H.d
    out.safe, out.name, out.trade = d.safe, math.floor(d.name + 0.5), math.floor(H.tradePeople() * 60 / Config.Trade.minutes + 0.5)
    out.price, out.tourists, out.places, out.litres = H.ticketPrice(), Config.Round.tourists, #Tours[1].places, Config.Round.litres
    out.job, out.jobs, out.jobsMax = H.myTour(cid) ~= nil, H.tourCount(), Config.Round.max
    out.fuel, out.room, out.ordered, out.orderLeft = d.fuel, H.tankRoom(), d.ordered, left(d.order)
    out.bookings = H.bookingList(cid)
    out.log = MySQL.query.await('SELECT name, kind, amount, litres, created FROM rsg_helitours_log ORDER BY id DESC LIMIT ?', { Config.LogRows }) or {}
    if role ~= 'owner' then return out end
    out.upgrades = {}
    for _, name in ipairs({ 'sign', 'tank', 'luxury' }) do
        local u = Config.Upgrades[name]
        out.upgrades[#out.upgrades + 1] = { name = name, price = upgradePrice(name), amount = u.add or math.floor(u.more * 100 + 0.5) }
    end
    out.order = { count = Config.Order.count, price = H.orderPrice(), minutes = Config.Order.minutes }
    out.team, out.maxTeam, out.sale_price, out.sellBack = {}, Config.MaxTeam, sellPrice(), math.floor(Config.SellBack * 100 + 0.5)
    for id, name in pairs(H.team) do out.team[#out.team + 1] = { cid = id, name = name } end
    table.sort(out.team, function(a, b) return a.name < b.name end)
    return out
end
H.on('page', page)

H.on('buy', function(src, shown)
    local cid, err = H.who(src)
    if not cid then return fail(err) end
    if H.blocked(src) then return fail('err_job') end
    if not H.atPlace(src, Places.door, Config.DoorDistance + 2.5) then return fail('err_far') end
    if H.owned() or trading then return fail('err_sold') end
    local price = buyPrice()
    if price ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', price, 'shop:helitours') then return fail('err_bank') end
    trading = true
    local name, d = H.nameOf(src), H.fresh()
    local ok, n = pcall(MySQL.update.await, "UPDATE rsg_helitours SET owner = ?, owner_name = ?, price = ?, data = ? WHERE id = 1 AND owner = ''", { cid, name, price, json.encode(d) })
    trading = false
    if not ok or n ~= 1 then
        core:PayCharacter(cid, 'bank', price, 'refund:helitours')
        return fail('err_generic')
    end
    H.owner, H.ownerName, H.price, H.d = cid, name, price, d
    Economy.Collect(price, 'sales tax: helicopter tours')
    H.note(name, 'bought', price)
    H.log(Config.LogOwner, 'bought', src, 'Helicopter tours company bought', 'alert', { { name = 'Price', value = '$' .. price } })
    for _, id in ipairs(GetPlayers()) do H.sendMine(tonumber(id)) end
    return { ok = true, msg = 'bought' }
end)

H.on('sell', function(src, shown)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    if H.tourCount() > 0 then return fail('err_tour_busy') end
    local back, safe = sellPrice(), H.d.safe
    if back ~= shown then return fail('err_price') end
    if trading then return fail('err_wait') end
    trading = true
    H.d.safe = 0
    local ok, done = pcall(H.release)
    trading = false
    if not ok or not done then
        H.d.safe = H.d.safe + safe
        return fail('err_generic')
    end
    if back > 0 then core:PayCharacter(cid, 'bank', back, 'refund:helitours') end
    if safe > 0 then core:PayCharacter(cid, 'bank', safe, 'business:helitours') end
    H.log(Config.LogOwner, 'sold', src, 'Helicopter tours company sold', 'alert', { { name = 'Returned', value = '$' .. back }, { name = 'Safe', value = '$' .. safe } })
    return { ok = true, close = true, msg = 'sold', args = { back + safe } }
end)

H.on('withdraw', function(src, amount)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    amount = H.int(amount, 1, H.d.safe)
    if not amount then return fail('err_safe') end
    H.d.safe = H.d.safe - amount
    if not core:AddMoney(src, 'bank', amount, 'business:helitours') then
        H.d.safe = H.d.safe + amount
        return fail('err_generic')
    end
    H.save()
    H.note(H.nameOf(src), 'withdraw', amount)
    H.log(Config.LogMoney, 'withdraw', src, 'Money taken out of the safe', 'success', { { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'withdrawn', args = { amount } }
end)

-- The owner's own money, so that there is something to pay for fuel with.
H.on('deposit', function(src, amount)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    amount = H.int(amount, 1, 1000000)
    if not amount then return fail('err_amount') end
    if not core:RemoveMoney(src, 'bank', amount, 'business:helitours') then return fail('err_bank') end
    H.d.safe = H.d.safe + amount
    H.save()
    H.note(H.nameOf(src), 'deposit', amount)
    H.log(Config.LogMoney, 'deposit', src, 'Money put into the safe', 'info', { { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'saved' }
end)

-- Fuel for the company's tank.
H.on('order', function(src, shown)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    local d, O = H.d, Config.Order
    local price = H.orderPrice()
    if price ~= shown then return fail('err_price') end
    if d.ordered > 0 then return fail('err_ordered') end
    if d.fuel + O.count > H.tankRoom() then return fail('err_full') end
    if d.safe < price then return fail('err_safe') end
    d.safe, d.ordered, d.order = d.safe - price, O.count, os.time() + O.minutes * 60
    H.save()
    H.note(H.nameOf(src), 'order', price, O.count)
    H.log(Config.LogMoney, 'order', src, 'Fuel ordered', 'info', { { name = 'Litres', value = tostring(O.count) }, { name = 'Price', value = '$' .. price } })
    return { ok = true, msg = 'ordered', args = { O.minutes } }
end)

H.on('upgrade', function(src, name, shown)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    if type(name) ~= 'string' or not Config.Upgrades[name] then return fail('err_generic') end
    local price = upgradePrice(name)
    if not price or price ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', price, 'service:helitours_upgrade') then return fail('err_bank') end
    Economy.Collect(price, 'sales tax: helicopter tours upgrade')
    H.d[name] = H.d[name] + 1
    H.save()
    H.note(H.nameOf(src), 'upgrade', price)
    H.log(Config.LogOwner, 'upgrade', src, 'Helicopter tours company upgraded', 'info', { { name = 'Upgrade', value = name }, { name = 'Price', value = '$' .. price } })
    return { ok = true, msg = 'upgraded' }
end)

---------------------------------------------------------------- the team
H.on('nearby', function(src)
    if not mine(src, 'owner') then return fail('err_access') end
    local list = {} -- who waits at the door or stands in the office
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        local cid = id ~= src and core:GetCitizenId(id)
        if cid and not H.role(cid) and (H.inside[id] or H.atPlace(id, Places.door, 15.0)) then list[#list + 1] = { id = id, name = H.nameOf(id) } end
    end
    return { ok = true, people = list }
end)

H.on('hire', function(src, target)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    target = H.int(target, 1, 65535)
    local other = target and core:GetCitizenId(target)
    if not other or H.role(other) or not (H.inside[target] or H.atPlace(target, Places.door, 18.0)) then return fail('err_nobody') end
    local n = 0
    for _ in pairs(H.team) do n = n + 1 end
    if n >= Config.MaxTeam then return fail('err_team') end
    H.team[other] = H.nameOf(target)
    MySQL.update('INSERT INTO rsg_helitours_team (citizenid, name) VALUES (?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)', { other, H.team[other] })
    H.notify(target, 'hired', 'success')
    H.sendMine(target)
    H.log(Config.LogOwner, 'hire', src, 'Pilot added', 'info', { { name = 'Name', value = H.team[other] } })
    return { ok = true, msg = 'saved' }
end)

H.on('fire', function(src, other)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    local name = type(other) == 'string' and H.team[other]
    if not name then return fail('err_nobody') end
    H.endTourOf(other)
    H.team[other] = nil
    MySQL.update('DELETE FROM rsg_helitours_team WHERE citizenid = ?', { other })
    local target = H.srcOf[other]
    if target then
        H.notify(target, 'fired', 'warn')
        H.sendMine(target)
    end
    H.log(Config.LogOwner, 'fire', src, 'Pilot removed', 'info', { { name = 'Name', value = name } })
    return { ok = true, msg = 'saved' }
end)
