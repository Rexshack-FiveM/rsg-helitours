-- Tours that players book, at the reception or at the door. Nothing is paid until the guest sits in the helicopter (see server/tours.lua).
local core, fail, B = H.core, H.fail, Config.Booking
local list, last, nextId = {}, {}, 0 -- list: { id, cid, name, tour, price, till }, the oldest first; last[citizenid]: when they booked

local function price() return math.floor(Economy.Price('service', B.price)) end
local function find(cid) for i, b in ipairs(list) do if b.cid == cid then return b, i end end end
-- Pilots who are online, without the guest.
local function pilots(cid)
    local n = 0
    for id, src in pairs(H.srcOf) do if id ~= cid and H.role(id) and not H.blocked(src) then n = n + 1 end end
    return n
end
local function at(src)
    if H.inside[src] then return H.near(src, Room.seller, Config.Reach + 2.5) end
    return H.atPlace(src, Places.door, Config.DoorDistance + 2.5)
end

-- For the page of the pilots. cid: who looks; nobody flies their own booking.
function H.bookingList(cid)
    local out = {}
    for _, b in ipairs(list) do out[#out + 1] = { id = b.id, name = b.name, tour = Tours[b.tour].key, price = b.price, mine = b.cid == cid or nil } end
    return out
end
-- Takes a booking out of the list, for the pilot who flies it.
function H.takeBooking(id)
    for i, b in ipairs(list) do if b.id == id then return table.remove(list, i) end end
end
function H.getBooking(id) for _, b in ipairs(list) do if b.id == id then return b end end end
-- Guests who left the server.
function H.dropGoneGuests()
    for i = #list, 1, -1 do if H.srcOf[list[i].cid] == nil then table.remove(list, i) end end
end
function H.dropBookings()
    for _, b in ipairs(list) do H.notify(H.srcOf[b.cid], 'booking_dropped', 'warn') end
    list = {}
end
function H.tickBookings(now)
    for i = #list, 1, -1 do
        local b = list[i]
        if now > b.till then
            table.remove(list, i)
            H.notify(H.srcOf[b.cid], 'booking_dropped', 'warn')
        end
    end
end

if not B.enabled then return end

H.on('counter', function(src)
    local cid, err = H.who(src)
    if not cid then return fail(err) end
    if not at(src) then return fail('err_far') end
    if not H.owned() then return fail('err_unowned') end
    local mine, place = find(cid)
    local out = { ok = true, mode = 'counter', owner = H.ownerName, price = price(), pilots = pilots(cid), minutes = B.minutes, tours = {} }
    if mine then out.mine = { tour = Tours[mine.tour].key, price = mine.price, place = place } end
    if H.guestOf(cid) then out.flying = true end
    for i, t in ipairs(Tours) do
        out.tours[i] = { key = t.key, places = {} }
        for k, p in ipairs(t.places) do out.tours[i].places[k] = p.key end
    end
    return out
end)

H.on('book', function(src, tour, shown)
    local cid, err = H.who(src)
    if not cid then return fail(err) end
    if not at(src) then return fail('err_far') end
    if not H.owned() then return fail('err_unowned') end
    tour = H.int(tour, 1, #Tours)
    if not tour then return fail('err_generic') end
    if find(cid) or H.guestOf(cid) then return fail('err_booked') end
    local wait = (last[cid] or 0) + B.again - os.time()
    if wait > 0 then return fail('err_book_wait', wait) end
    if #list >= B.max then return fail('err_book_full') end
    if pilots(cid) < 1 then return fail('err_no_pilots') end
    local cost = price()
    if cost ~= shown then return fail('err_price') end
    if (core:GetMoney(src, 'bank') or 0) < cost then return fail('err_bank') end
    nextId, last[cid] = nextId + 1, os.time()
    list[#list + 1] = { id = nextId, cid = cid, name = H.nameOf(src), tour = tour, price = cost, till = os.time() + B.minutes * 60 }
    for _, id in ipairs(H.teamList()) do if id ~= src then H.notify(id, 'booking_new', 'info', H.nameOf(src)) end end
    H.log(Config.LogBookings, 'booked', src, 'Helicopter tour booked', 'info', { { name = 'Tour', value = Tours[tour].key }, { name = 'Price', value = '$' .. cost } })
    return { ok = true, msg = 'booked' }
end)

H.on('bookCancel', function(src)
    local cid = core:GetCitizenId(src)
    local b, i = find(cid or '')
    if not b then return fail('err_generic') end
    table.remove(list, i)
    return { ok = true, msg = 'booking_cancelled' }
end)
