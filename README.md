# rsg-helitours

One player owned helicopter tour company for FiveM for GTA V Enhanced: Higgins Helitours at the heliport in La Puerta, with its office from the game's Money Fronts update. The owner buys fuel and hires pilots, tourists pay for flights past the sights of the city, and players can book a tour for themselves and their friends.

It is a legal business. Everything it earns is clean money, and the police have no reason to search it.

## How it works
- **Fuel.** Every flight takes fuel out of the tank of the company. The owner orders it on the page (200 litres for $500 out of the safe, after 20 minutes). Without fuel nobody flies.
- **Tourists** come by themselves every 10 minutes and pay $40 each. More of them come when the good name is better.
- **Flown tours.** Somebody of the team starts a tour at the door or at the laptop. The helicopter waits on one of the pads. The pilot fetches three tourists from a roof, flies past five landmarks in any order, brings the tourists back to their roof, and lands at the heliport to be paid.
- **Landmarks.** Fly close to one, not too low and not too high, and press E. The camera turns to it for six seconds. Everybody in the helicopter sees it. Flying without damage brings a tip and a better name.
- **Bookings.** Any player can book one of the five tours at the door or at the reception inside, when a pilot of the company is online. It costs $250 for the whole helicopter, and friends fly along for free. The price is taken when the guest sits in the helicopter. The guest gets it back when the pilot ends the tour or crashes.
- **Crashes** cost the company 10% of its good name, and the pilot waits 10 minutes for the next tour.
- A helicopter is never taken away while somebody sits in it. When a tour ends in the air, there are 10 minutes to land before the fuel runs out.

## Install
1. Needs rsg-core 2.22.2, oxmysql and rsg-ipl (its module `money_fronts` loads the office). rsg-economy 1.7.2, rsg-target, rsg-fuel, rsg-reputation 1.3.5, rsg-admin 1.15.2, rsg-chat 1.2.5, rsg-cctv 1.0.4 and rsg-anticheat are used when they run.
2. Add `ensure rsg-helitours` to server.cfg after rsg-weedshop.
3. The tables are created by themselves. By hand: `sql/rsg-helitours.sql`.

Settings: `shared/config.lua`, places: `shared/places.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it (permission `rsg.admin`), when somebody owns the company: `/helitours fuel 600` fills the tank and brings an order at once, `/helitours name 80` sets the good name, `/helitours tour [1-5]` starts that tour for somebody of the team without waiting, and `/helitours release` takes the company away from its owner. `/toursleave` brings you outside when the door does not work.

See DOCS.md for details.

## Discord log
Channel `helitours`: `set rsg_webhook_helitours "https://discord.com/api/webhooks/..."` in server.cfg, or the default `rsg_webhook`. See DOCS.md for what is logged.

## 1.0.1: fixes
- The money of a sale or a refund is no longer lost when the owner leaves the server at that moment. Needs rsg-core 2.24.0.
- A guest who leaves the server just before their tour is called off gets the price back (before, it could be lost).
- Unused styles are gone.

## 1.1.0: the owner on the map
The icon on the map shows who owns the business: Higgins Helitours (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. `Config.BlipOwner` sets how it is written; `false` leaves the owner out.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
