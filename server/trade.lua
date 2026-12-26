-- The fuel tank, the prices, and tourists who come by themselves and fly with the company's own pilots.
local T, O = Config.Trade, Config.Order

-- 'cost' keeps these prices out of the automatic balance of the pay for flown tours.
local function price(base) return math.max(1, math.floor(Economy.Price('fare', base, 'cost'))) end
function H.ticketPrice() return price(T.price) end
function H.orderPrice() return price(O.price * O.count) end
function H.tankRoom() return Config.Tank.room + (H.d.tank > 0 and Config.Upgrades.tank.add or 0) end

function H.tickOrder(now)
    local d = H.d
    if d.ordered < 1 or now < d.order then return end
    local n = d.ordered
    d.fuel, d.ordered, d.order = d.fuel + n, 0, 0
    H.save()
    H.tell('order_here', 'success', n)
end

function H.tradePeople() return (T.low + (T.high - T.low) * H.d.name / 100) * (H.d.sign > 0 and 1 + Config.Upgrades.sign.more or 1) end
function H.trade()
    if not H.owned() then return end
    local d = H.d
    local n = math.min(math.floor(H.tradePeople() + math.random()), d.fuel // T.litres) -- 2.3 is 2, and sometimes 3
    if n > 0 and d.safe < T.safe then
        d.fuel, d.safe = d.fuel - n * T.litres, d.safe + n * H.ticketPrice()
    end
    H.addName(-Config.Name.lose)
    H.save()
end
