local _, addon = ...

-- Mailbox locations checked against HandyNotes Mailboxes.
-- https://www.curseforge.com/wow/addons/handynotes-mailboxes/files/9807539
-- One mailbox per settlement. Each entry gives the name, map coordinates from 0 to 1, and optional faction.
addon.towns = {
    [1416] = { { "Dalaran", .18, .65, "Alliance" } },
    [1417] = { { "Hammerfall", .74, .33, "Horde" } },
    [1418] = { { "Kargath", .04, .47, "Horde" } },
    [1419] = { { "Nethergarde Keep", .64, .19, "Alliance" } },
    [1423] = { { "Light's Hope Chapel", .71, .49 } },
    [1424] = { { "Southshore", .50, .59, "Alliance" }, { "Tarren Mill", .62, .20, "Horde" } },
    [1425] = { { "Aerie Peak", .14, .46, "Alliance" }, { "Revantusk Village", .79, .81, "Horde" } },
    [1431] = { { "Darkshire", .74, .46, "Alliance" } },
    [1434] = { { "Booty Bay", .27, .77 }, { "Grom'gol Base Camp", .33, .29, "Horde" } },
    [1435] = { { "Stonard", .45, .55, "Horde" } },
    [1437] = { { "Menethil Harbor", .11, .60, "Alliance" } },
    [1440] = { { "Astranaar", .36, .50, "Alliance" }, { "Splintertree Post", .74, .61, "Horde" } },
    [1441] = { { "Freewind Post", .46, .51, "Horde" } },
    [1442] = { { "Stonetalon Peak", .36, .07, "Alliance" }, { "Sun Rock Retreat", .48, .61, "Horde" } },
    [1443] = { { "Nijel's Point", .65, .07, "Alliance" }, { "Shadowprey Village", .25, .69, "Horde" } },
    [1444] = { { "Feathermoon Stronghold", .31, .44, "Alliance" }, { "Camp Mojache", .75, .44, "Horde" } },
    [1445] = { { "Theramore Isle", .66, .45, "Alliance" } },
    [1446] = { { "Gadgetzan", .52, .28 } },
    [1451] = { { "Cenarion Hold", .52, .38 } },
    [1452] = { { "Everlook", .61, .39 } },
    [2482] = { { "Summit of Eternity", .70, .49 } },
    [2548] = { { "Farholde Keep", .65, .84, "Alliance" }, { "Powderfuse Port", .79, .54 },
               { "Rog'mar", .59, .45, "Horde" } },
}
