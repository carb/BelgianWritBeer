# BelgianWritBeer

Find affordable Craftsman's Writ turn-ins near mailboxes in World of Warcraft: Forever. Open `/bwb` or click the minimap mug to see turn-ins in your region.

To install, copy the `BelgianWritBeer` addon folder into `_forever_/Interface/AddOns/` and restart WoW. Scan the Auction House with Auctionator or SnapPrice to load prices.

<img width="630" height="424" alt="in-game" src="https://github.com/user-attachments/assets/bfb8b258-1f1c-43e9-a398-7c2f53c354af" />

<img width="588" height="346" alt="in-chat" src="https://github.com/user-attachments/assets/ff376103-389d-4381-9adb-7b3f050fc780" />

## Contribute

Run `lua5.1 tests/run.lua` and `lua5.1 tests/runtime.lua` from the repo root. GitHub Actions runs both on pull requests.

If you change a turn-in or mailbox, include the quest or object ID, map coordinates, and where you verified them. For bugs, open an issue with the steps to reproduce and any relevant output from `/bwb log`.

## Release

Run **Package for CurseForge** in GitHub Actions to build a test ZIP. Set the repository variable `CURSEFORGE_PROJECT_ID` and the Actions secret `CURSEFORGE_API_TOKEN` to enable uploads. Push a tag like `v0.1.0` or `v0.1.0-beta.1` to set the package version and submit it to CurseForge after tests pass.
