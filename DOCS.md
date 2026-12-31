# rsg-helitours: documentation

Version 1.1.0. The door, the pads, the roofs where tourists wait, the office and the helicopter come from the game's scripts `am_mp_sb_heli_tours.c` and `fm_content_helitours_tour.c`. The places of the landmarks are not in those scripts; they are estimates. The server decides about money, fuel, places and times; the client shows them.

## Files
| File | What it does |
|---|---|
| `shared/config.lua`, `shared/places.lua` | Settings; the door, pads, the office, the five tours and their landmarks |
| `server/main.lua` | The state, the good name, exports, staff command |
| `server/trade.lua` | Tourists who come by themselves, and fuel deliveries |
| `server/company.lua` | The page: buying, selling, safe, fuel, upgrades, team |
| `server/bookings.lua` | Tours that players book |
| `server/tours.lua` | Flown tours and the helicopters |
| `server/room.lua` | The office (routing bucket 49001) |
| `client/*.lua`, `html/` | Door, office, flown tour, page |

## Settings
| Setting | Meaning |
|---|---|
| `Price`, `SellBack`, `MaxTeam`, `BlockedJobs` | $200,000 before tax; half of it back when sold; 8 pilots; police and medics on duty cannot buy or fly here |
| `Upgrades` | `sign` $40,000 (25% more tourists), `tank` $40,000 (room for 600 more litres), `luxury` $120,000 (a Swift Deluxe, tourists on a flown tour pay 25% more) |
| `Tank`, `Order` | Room for 600 litres, 200 come with the company; 200 litres at $2.50 in 20 minutes |
| `Trade` | Every 10 minutes 1 to 4 tourists at $40, depending on the good name; 10 litres each; none come while the safe holds $50,000 |
| `Name` | Starts at 20%; +1 for a landmark after calm flying, -1 after rough flying, -0.5 every 10 minutes, -10 for a crash |
| `Round` | Flown tours: pay $25 + $6 for each km of the shortest way + $4 for each calm landmark; 30 litres; three tours at the same time; how near and how high a landmark is shown |
| `Booking` | $250, five open bookings, 15 minutes to find a pilot, 5 minutes to get in. `enabled = false` for none |
| `Reputation` | 2 `citizen` for a tour |

A landmark in `shared/places.lua` can have its own `radius`, `low` and `high` (metres above `at`).

## Tours
| Number | Landmarks |
|---|---|
| 1 | University, Land Act Dam, Sisyphus Theater, Backlot City, Legion Square |
| 2 | Del Perro Pier, Galileo Observatory, Vinewood Bowl, golf club, Marlowe Vineyards |
| 3 | Muscle Sands Gym, Diamond Casino, Maze Bank Tower, Richman mansion, Vinewood Sign |
| 4 | Wind farm, Palmer-Taylor Power Station, Redwood Lights Track, mine, Alamo Sea |
| 5 | Jetsam Terminal, Maze Bank Arena, City Hall, Kortz Center, Mirror Park |

## Rules
- The tickets of three tourists ($40 each) go into the safe when the helicopter is back. For a booking it is the price without the sales tax. The pilot's pay does not come out of the safe.
- Fuel comes back into the tank when a tour is cancelled before anybody flew.
- A pilot cannot book their own company's tour and fly it too. Another pilot has to fly.
- A guest who leaves the helicopter for more than a minute does not get the price back. The pilot is paid for the landmarks shown until then.
- A booking goes away after 15 minutes, or when the guest leaves the server. Nothing was paid yet.
- A tour ends when its pilot is offline for four minutes, or after 40 minutes.
- Steps that need impossible speed are refused and reported to rsg-anticheat.
- The helicopter starts full. rsg-fuel is used for it when it runs.
- The company cannot be sold during a tour. When the owner's character is deleted, it is for sale again.
- The office shares its room with rsg-weedshop. Each has a world of its own and switches the furniture for whoever is inside.

## Money (rsg-economy)
`shop:helitours` (the company), `service:helitours_upgrade`, `service:helitours` (bookings), `refund:helitours`, `business:helitours` (into and out of the safe), `job:helitours` (flown tours, in the automatic balance at $900 an hour).

## Tables
`rsg_helitours` (one row: owner, price, state as JSON), `rsg_helitours_team`, `rsg_helitours_log`.

## For other resources
`exports['rsg-helitours']:GetOwner()`: citizen ID or nil. `GetRole(src)`: `owner`, `team` or nil. `GetTaken()` and `TakeBack(key, owner)`: for rsg-admin.

## Commands
`/toursleave`, `/helitours fuel <litres> | name <0-100> | tour <1-5> | release` (`rsg.admin`).

## Discord log
Channel `helitours`: `set rsg_webhook_helitours "..."`. Events: `bought`, `sold`, `released`, `upgrade`, `hire`, `fire`, `withdraw`, `deposit`, `order`, `booked`, `guest`, `tour`, `admin`. Switches: `Config.LogOwner`, `LogMoney`, `LogRounds`, `LogBookings`, `LogAdmin`.

## To check in game
Tested outside the game only. Look at:
1. The office: that the furniture of the helicopter tours appears, where you stand when you come in, and the way out.
2. The person at the reception: where they stand, and which model the game has for them.
3. The laptop. It is found by its model; when that fails, an estimated place is used (`Room.desk`).
4. The helicopter: whether it stands well on the six pads, and starts.
5. The five roofs: that there is room to land, and that the tourists stand on the roof and get in.
6. The landmarks: whether the number on the map and the camera point at the right thing, and whether the height fits. Correct them in `shared/places.lua`.
7. Rough flying: whether 15 of 1,000 body damage is a fair limit.
8. The pay, the prices and the number of tourists.

## 1.0.1: fixes
- The money of a sale or a refund is no longer lost when the owner leaves the server at that moment. Needs rsg-core 2.24.0.
- A guest who leaves the server just before their tour is called off gets the price back (before, it could be lost).
- Unused styles are gone.

## Owner on the map (1.1.0)
The icon on the map shows who owns the business: Higgins Helitours (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. `Config.BlipOwner` sets how it is written; `false` leaves the owner out. The server sends the name saved with the purchase (`owner_name`). Not tested in game yet.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
