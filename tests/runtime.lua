-- Load the addon through its manifest and send the events WoW sends during play.
local addon = {}
local messages, timerQueue = {}, {}
local eventFrame, tick, catalogWrit, panel
local now, taxi, map, x, y = 100, false, 1446, .20, .20
local unitPrice = 100
local completed = {}

function CreateFrame()
    return {
        RegisterEvent = function() end,
        SetScript = function(self, script, handler)
            assert(script == "OnEvent")
            eventFrame = self
            self.handler = handler
        end,
    }
end

function date() return "2026-11-28" end
function GetServerTime() return now end
function GetBuildInfo() return "", "", "", 16001 end
function GetRealmName() return "Test realm" end
function UnitFactionGroup() return "Alliance" end
function UnitOnTaxi() return taxi end
function IsFlying() return false end
function GetSubZoneText() return "Test mailbox" end
function CreateVector2D(px, py) return { x = px, y = py } end

DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, message) messages[#messages + 1] = message end,
}
SlashCmdList = {}
C_DateAndTime = { GetSecondsUntilDailyReset = function() return now < 200 and 200 - now or 1000 end }
C_QuestLog = { IsQuestFlaggedCompleted = function(id) return completed[id] == true end }
C_Timer = {
    After = function(_, fn) timerQueue[#timerQueue + 1] = fn end,
    NewTicker = function(_, fn) tick = fn end,
}
C_Map = {
    GetBestMapForUnit = function() return map end,
    GetMapInfo = function(id) return { mapType = 3, name = "Region " .. id } end,
    GetPlayerMapPosition = function() return { x = x, y = y } end,
    GetWorldPosFromMapPos = function(_, point) return 1, { x = point.x * 4000, y = point.y * 3000 } end,
}
Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function(_, id)
        if catalogWrit and (id == catalogWrit.writID or id == catalogWrit.itemID) then return unitPrice end
    end,
    GetAuctionAgeByItemID = function() return 0 end,
} } }

local function loadAddon()
    local manifest = assert(io.open("BelgianWritBeer/BelgianWritBeer.toc"))
    for line in manifest:lines() do
        if line:match("%.lua$") then
            if line == "Main.lua" then
                -- Replace the WoW frames with a table so the test can inspect the panel.
                addon.newView = function(dependencies)
                    return {
                        visible = function() return panel ~= nil end,
                        render = function(region, rows, _, mailbox)
                            panel = { region = region, rows = rows, mailbox = mailbox }
                        end,
                        toggle = function()
                            if panel then panel = nil else panel = {}; dependencies.refresh() end
                        end,
                    }
                end
            end
            assert(loadfile("BelgianWritBeer/" .. line:gsub("\\", "/")))("BelgianWritBeer", addon)
        end
    end
    manifest:close()
    for _, writ in ipairs(addon.catalog) do
        if writ.questID == 94265 then
            catalogWrit = writ
            break
        end
    end
    assert(catalogWrit)
end

local function event(eventName, ...)
    eventFrame.handler(eventFrame, eventName, ...)
    while #timerQueue > 0 do table.remove(timerQueue, 1)() end
end

loadAddon()
event("PLAYER_LOGIN")
assert(#messages == 0, "should be quiet outside town")
x, y, taxi = .52, .28, true
tick()
assert(#messages == 0, "should be quiet in flight")
taxi = false
tick()
assert(#messages == 1 and messages[1]:find(catalogWrit.name, 1, true), "should alert when arriving")
assert(BelgianWritBeerCharacterDB.notified[catalogWrit.questID] == 200, "should save the daily notice")

loadAddon()
event("PLAYER_LOGIN")
assert(#messages == 1, "should stay quiet after reload")
event("QUEST_TURNED_IN", catalogWrit.questID)
assert(BelgianWritBeerCharacterDB.completed[catalogWrit.questID] == 200, "should record turn-in immediately")
SlashCmdList.BELGIANWRITBEER("")
local function testWritRow()
    for _, row in ipairs(panel.rows) do
        if row.writ.questID == catalogWrit.questID then return row end
    end
end
assert(testWritRow().done, "panel should show locally recorded completed quests")
assert(panel.mailbox.name == "Gadgetzan" and panel.mailbox.yards == 0, "panel should show nearest mailbox")
local previousDistance = testWritRow().yards

now = 201
completed[catalogWrit.questID] = true
tick()
assert(#messages == 1, "should respect server completion after reset")
completed[catalogWrit.questID], unitPrice = false, 6000
x, y = .62, .29
tick()
assert(panel.mailbox.yards > 400 and testWritRow().yards > previousDistance, "panel distances should update as you move")
event("MAIL_SHOW")
assert(#messages == 2, "opening an unmapped mailbox should check for nearby turn-ins")
assert(messages[2]:find("(None below 25s)", 1, true), "fallback alert should explain the threshold")
assert(panel.mailbox.name == "Test mailbox" and panel.mailbox.yards == 0, "open mailbox should count as known")
event("MAIL_CLOSED")

map = 1418
event("ZONE_CHANGED_NEW_AREA")
assert(panel.region == "Region 1418", "open panel should follow the player")
SlashCmdList.BELGIANWRITBEER("price 4396")
assert(messages[#messages]:find("4396", 1, true), "price command should inspect the requested ID")
assert(#BelgianWritBeerDB.log == 0, table.concat(BelgianWritBeerDB.log, "\n"))
print("PASS manifest, login, taxi, refresh, reload, completion, mailbox fallback and slash wiring")
