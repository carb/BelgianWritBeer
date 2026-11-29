local addon = {}
local function loadModule(path)
    assert(loadfile("BelgianWritBeer/" .. path .. ".lua"))("BelgianWritBeer", addon)
end

for _, module in ipairs({ "Data/Catalog", "Data/Towns", "Prices", "Opportunities", "Alerts", "WoW", "View" }) do
    loadModule(module)
end

local passed = 0
local function equal(actual, expected)
    assert(actual == expected, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function test(name, fn)
    local ok, reason = pcall(fn)
    if not ok then error(name .. ": " .. reason, 0) end
    passed = passed + 1
    print("PASS " .. name)
end

local function failure(source, reason)
    error(source .. ": " .. reason)
end

test("net gold displays wallet gains, spending and break-even", function()
    equal(addon.netGold(-1250), "|cff73ff73+12s 50c|r")
    equal(addon.netGold(1250), "|cffff7373-12s 50c|r")
    equal(addon.netGold(0), "0c")
end)

test("catalog has unique quest and writ IDs and maps coordinate-bearing destinations", function()
    local quests, writs, mapped, dragonling = {}, {}, 0
    for _, writ in ipairs(addon.catalog) do
        assert(not quests[writ.questID] and not writs[writ.writID])
        quests[writ.questID], writs[writ.writID] = true, true
        assert(addon.questIDs[writ.questID] and writ.quantity >= 1 and writ.reputation > 0 and writ.pouch > 0)
        local place = writ.destination
        if place then
            assert(place.map > 0 and place.x > 0 and place.x < 1 and place.y > 0 and place.y < 1)
            mapped = mapped + 1
        end
        if writ.itemID == 4396 then dragonling = writ end
    end
    equal(#addon.catalog, 150)
    equal(mapped, 140)
    equal(dragonling.quantity, 1)
    equal(dragonling.destination.map, 1418)
end)

test("Auctionator is queried by exact item ID and converts unit quotes once", function()
    local calls = 0
    local provider = addon.auctionatorProvider(function()
        return {
            GetAuctionPriceByItemID = function(caller, id)
                equal(caller, "BelgianWritBeer")
                calls = calls + 1
                return ({ [4396] = 20000, [8069] = 12 })[id]
            end,
            GetAuctionAgeByItemID = function() return 1 end,
        }
    end)
    local quote = addon.priceSnapshot({ provider }, 3, failure)
    equal(quote(4396, 1).total, 20000)
    equal(quote(4396, 1).total, 20000)
    equal(quote(8069, 200).total, 2400)
    equal(quote(8069, 10).total, 120)
    equal(quote(1, 1), nil)
    equal(quote(1, 1), nil)
    equal(calls, 4)
end)

test("fresh fallback beats old, undated, broken and invalid price sources", function()
    local errors = 0
    local now = 500000
    local other = addon.snapPriceProvider(function()
        return { lastScan = now - 3 * 86400, prices = { [1] = 190, [2] = 330 } }
    end, function() return now end)
    local quote = addon.priceSnapshot({
        { name = "Broken", quote = function() error("unavailable") end },
        { name = "Invalid", quote = function() return math.huge, 0 end },
        { name = "Stale", quote = function() return 3, 4 end },
        { name = "Undated", quote = function() return 7 end },
        other,
    }, 3, function(source, reason)
        equal(source, "Broken")
        assert(reason:find("unavailable", 1, true))
        errors = errors + 1
    end)
    equal(quote(1, 2).total, 380)
    equal(quote(2, 1).source, "SnapPrice")
    equal(quote(3, 1).fresh, false)
    equal(quote(3, 1).source, "Stale")
    equal(errors, 1)
end)

local position = { map = 42, x = .50, y = .50, faction = "Alliance" }
local function distance(a, b)
    if not (a.x and b.x) then return end
    return math.abs(a.x - b.x) * 10000
end

local function makeWrit(id, dest, rep)
    return {
        questID = id, writID = id + 100, itemID = id + 200, quantity = 2,
        destination = dest, name = "Writ " .. id, pouch = 3490, reputation = rep or 75,
    }
end

local function place(x, map, faction)
    return { map = map or 42, x = x, y = .50, faction = faction, name = "Turn-in" }
end

test("only this region and known destinations appear; unknown prices stay visible", function()
    local town = { map = 42, name = "Town", x = .50, y = .50 }
    local rows = addon.regionalRows({
        makeWrit(1, place(.51)), makeWrit(2, place(.90)), makeWrit(3, place(.51, 9)),
        makeWrit(4), makeWrit(5, place(.50, 42, "Horde")), makeWrit(6, place(.52)),
    }, position, town, {
        distance = distance, nearbyRadius = 700,
        completed = function(id) return id == 6 end,
        quote = function(id, quantity)
            if id == 202 then return end
            return { total = 1000 * quantity, fresh = true }
        end,
    })
    equal(#rows, 4)
    equal(rows[1].writ.questID, 1)
    equal(rows[1].price.net, -490)
    equal(rows[1].price.ratio, math.huge)
    equal(math.floor(rows[1].yards + .5), 100)
    equal(rows[2].reachable, false)
    equal(rows[3].writ.questID, 2)
    equal(rows[3].price, nil)
    equal(rows[3].nearby, false)
    equal(math.floor(rows[3].yards + .5), 4000)
    equal(rows[4].done, true)
end)

test("mailbox matching uses faction, distance and nearest anchor", function()
    local towns = { [42] = {
        { "Wrong faction", .50, .50, "Horde" }, { "Too far", .60, .50 },
        { "Second", .485, .50 }, { "Nearest", .51, .50, "Alliance" },
    } }
    local nearest = addon.nearestMailbox(towns, position, distance)
    equal(nearest.name, "Nearest")
    equal(math.floor(nearest.yards + .5), 100)
    equal(addon.nearestMailbox(towns, { map = 42 }, distance), nil)
end)

test("ranking puts profit first, then reputation per gold", function()
    local net = { 100, 200, -10, 0 }
    local rows = addon.regionalRows({
        makeWrit(1, place(.5), 75), makeWrit(2, place(.5), 200),
        makeWrit(3, place(.5)), makeWrit(4, place(.5)),
    }, position, nil, {
        distance = distance, nearbyRadius = 700, completed = function() return false end,
        quote = function(id)
            local total = id < 200 and 1000 or (2490 + net[id - 200])
            return { total = total, fresh = true }
        end,
    })
    equal(rows[1].writ.questID, 3)
    equal(rows[2].writ.questID, 4)
    equal(rows[3].writ.questID, 2)
    equal(rows[4].writ.questID, 1)
    equal(addon.efficiency(rows[2].price), "Break-even")
end)

test("alerts are strict under 25 silver, capped, deduplicated and reset daily", function()
    local notified = {}
    local config = { maximumNet = 2500, limit = 5, notified = notified }
    local alerts = addon.newAlerts(config)
    local town = { map = 42, name = "Town" }
    local function row(id, net, done, nearby, fresh, reachable)
        return { writ = { questID = id }, done = done, nearby = nearby, reachable = reachable,
            price = { net = net, fresh = fresh } }
    end
    local rows = {
        row(1, -1, true, true, true, true), row(2, -1, false, false, true, true),
        row(3, -1, false, true, false, true), row(4, 2500, false, true, true, true),
        row(5, -1, false, true, true, false), row(6, 2499, false, true, true, true),
    }
    for id = 7, 11 do rows[#rows + 1] = row(id, 100, false, true, true, true) end
    local function getRows() return rows end
    equal(#alerts.check(town, getRows, 1, nil), 0)
    equal(#alerts.check(town, getRows, 1, 10), 5)
    equal(notified[6], 10)
    equal(notified[11], nil)
    equal(#alerts.check(town, getRows, 2, 10), 0)
    local reloaded = addon.newAlerts(config)
    local picked = reloaded.check(town, getRows, 2, 10)
    equal(#picked, 1)
    equal(picked[1].writ.questID, 11)
    equal(#reloaded.check(town, getRows, 10, 20), 5)
end)

test("one fallback is shown only when no nearby eligible price is below 25 silver", function()
    local notified = {}
    local alerts = addon.newAlerts({ maximumNet = 2500, limit = 5, notified = notified })
    local town = { map = 42, name = "Town" }
    local rows = {
        { writ = { questID = 1 }, reachable = true, nearby = false, price = { net = 10, fresh = true } },
        { writ = { questID = 2 }, reachable = true, nearby = true, price = { net = 2500, fresh = true } },
        { writ = { questID = 3 }, reachable = true, nearby = true, price = { net = 3000, fresh = true } },
    }
    local function getRows() return rows end
    local picked, fallback = alerts.check(town, getRows, 1, 10)
    equal(fallback, true)
    equal(#picked, 1)
    equal(picked[1].writ.questID, 2)
    equal(notified[2], 10)
    equal(#alerts.check(town, getRows, 2, 10), 0)

    rows[1].nearby = true
    notified[1] = 10
    alerts.check(nil, getRows, 3, 10)
    equal(#alerts.check(town, getRows, 3, 10), 0)
    equal(notified[3], nil)
end)

test("WoW adapter climbs child maps, respects daily reset and projects yard distances", function()
    local api = {
        C_Map = {
            GetBestMapForUnit = function() return 43 end,
            GetMapInfo = function(id) return { parentMapID = 42, name = "Region", mapType = id == 42 and 3 or 5 } end,
            GetPlayerMapPosition = function(id) equal(id, 42); return { x = .4, y = .5 } end,
            GetWorldPosFromMapPos = function(_, point) return 1, { x = point.x * 1000, y = point.y * 1000 } end,
        },
        UnitFactionGroup = function() return "Horde" end,
        C_DateAndTime = { GetSecondsUntilDailyReset = function() return 0 end },
        GetQuestResetTime = function() return 500 end,
        CreateVector2D = function(x, y) return { x = x, y = y } end,
    }
    local wow = addon.wowAdapter(api, { [42] = true })
    local here = wow.position()
    equal(here.map, 42)
    equal(here.faction, "Horde")
    equal(wow.distance(here, place(.5)), 100)
    equal(wow.distance(here, place(.5, 43)), nil)
    equal(wow.resetAt(100), 600)
end)

local helper = arg[1]
if helper then
    test("Craftman's Helper estimates whole buyouts and rejects insufficient scan quantities", function()
        local ns, scanner = { Writs = { [10] = { item = 4396, count = 2, tier = "EXPERT" } } }, {}
        local found = {}
        ns.CH = {
            NewModule = function() return scanner end,
            db = { global = { scans = { ["Realm - Alliance"] = found } } },
        }
        GetRealmName = function() return "Realm" end
        UnitFactionGroup = function() return "Alliance" end
        time = function() return 1000 end
        assert(loadfile(helper .. "/AHScan.lua"))("CraftmansHelper", ns)
        assert(loadfile(helper .. "/Prices.lua"))("CraftmansHelper", ns)
        local function record(id, whole, listings)
            found[id] = scanner.Summarize(listings, whole)
            found[id].v, found[id].t = scanner.VERSION, 950
        end
        record(10, true, { { price = 500, count = 1 } })
        record(4396, true, { { price = 20000, count = 1 }, { price = 26000, count = 1 } })
        equal(ns.Prices.GetWritBuyEstimate(10).cost, 46500)
        equal(ns.Prices.GetWritEstimate(10, true).cost, 46500)
        record(4396, true, { { price = 20000, count = 1 } })
        equal(ns.Prices.GetWritBuyEstimate(10).cost, nil)
        equal(ns.Prices.GetWritEstimate(10, true), nil)
        record(4396, false, { { price = 15, count = 1 }, { price = 40, count = 3 } })
        equal(ns.Prices.GetWritBuyEstimate(10).cost, 555)
    end)
end

print(string.format("%d tests passed", passed))
