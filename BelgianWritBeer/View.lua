local name, addon = ...
local icon = "Interface\\Icons\\INV_Drink_05"

function addon.money(copper)
    local amount = math.abs(copper)
    local gold, silver = math.floor(amount / 10000), math.floor(amount / 100) % 100
    local text
    if gold > 0 then
        text = string.format("%dg %02ds %02dc", gold, silver, amount % 100)
    elseif silver > 0 then
        text = string.format("%ds %02dc", silver, amount % 100)
    else
        text = string.format("%dc", amount)
    end
    return copper < 0 and "-" .. text or text
end

function addon.netGold(netCost)
    if netCost < 0 then return "|cff73ff73+" .. addon.money(-netCost) .. "|r" end
    if netCost > 0 then return "|cffff7373" .. addon.money(-netCost) .. "|r" end
    return addon.money(0)
end

function addon.efficiency(price)
    if not price then return "—" end
    if price.net < 0 then return "Profit" end
    if price.net == 0 then return "Break-even" end
    return string.format("%.0f", price.ratio)
end

local function distanceText(yards)
    return yards and string.format("%.0f yd", yards) or "—"
end

function addon.newView(dependencies)
    local frame = CreateFrame("Frame", name .. "Window", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(642, 418)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, frame:GetName())

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 12, -7)
    title:SetText(name)

    local zone = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    zone:SetPoint("TOPLEFT", 15, -33)
    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    status:SetPoint("TOPLEFT", 15, -55)
    local mailboxLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mailboxLabel:SetPoint("TOPLEFT", 15, -75)

    local refresh = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    refresh:SetSize(76, 22)
    refresh:SetPoint("TOPRIGHT", -14, -32)
    refresh:SetText("Refresh")
    refresh:SetScript("OnClick", dependencies.refresh)

    local width = 590
    local offsets = { 5, 199, 350, 422, 524 }
    for i, text in ipairs({ "Delivery item", "Turn-in", "Distance", "Net gold", "Rep / gold" }) do
        local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", 15 + offsets[i], -98)
        label:SetText(text)
    end

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 15, -116)
    scroll:SetPoint("BOTTOMRIGHT", -32, 13)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 1)
    scroll:SetScrollChild(content)
    local pool = {}

    local function createRow(index)
        local button = CreateFrame("Button", nil, content)
        button:SetPoint("TOPLEFT", 0, -(index - 1) * 24)
        button:SetSize(width, 24)
        button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        button.columns = {}
        for i, columnWidth in ipairs({ 187, 144, 66, 98, 65 }) do
            local column = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            column:SetPoint("LEFT", offsets[i], 0)
            column:SetWidth(columnWidth)
            column:SetJustifyH("LEFT")
            column:SetWordWrap(false)
            button.columns[i] = column
        end
        button:SetScript("OnEnter", function(self)
            local row = self.row
            local writ, place, price = row.writ, row.writ.destination, row.price
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(writ.name .. " ×" .. writ.quantity)
            GameTooltip:AddLine(string.format("%s (%.1f, %.1f)", place.name, place.x * 100, place.y * 100))
            if row.yards then GameTooltip:AddLine(distanceText(row.yards) .. " from you in a straight line") end
            GameTooltip:AddLine(writ.reputation .. " base reputation")
            GameTooltip:AddLine("Expected pouch +" .. addon.money(writ.pouch))
            if row.done then GameTooltip:AddLine("Completed today") end
            if not row.reachable then GameTooltip:AddLine("Turn-in for the other faction") end
            if row.nearby then GameTooltip:AddLine("Near the current mailbox", .45, 1, .45) end
            if price then
                GameTooltip:AddLine("Writ " .. addon.money(-price.paper.total) .. " · " .. price.paper.source)
                GameTooltip:AddLine("Delivery " .. addon.money(-price.delivery.total) .. " · " .. price.delivery.source)
                GameTooltip:AddLine("Net gold " .. addon.netGold(price.net))
                if not price.fresh then GameTooltip:AddLine("Price age exceeds 3 days or is unknown.", 1, .65, .2) end
            end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return button
    end

    local view = {}

    function view.render(region, rows, sourceAvailable, nearestMailbox)
        local regionText = region or "Current region unavailable"
        if zone:GetText() ~= regionText then scroll:SetVerticalScroll(0) end
        zone:SetText(regionText)
        mailboxLabel:SetText(nearestMailbox and ("Closest known mailbox · " .. nearestMailbox.name
            .. " · " .. distanceText(nearestMailbox.yards)) or "Closest known mailbox unavailable")
        if #rows == 0 then
            status:SetText("No known Writ turn-ins in this region.")
        elseif sourceAvailable then
            local hasPrice
            for _, row in ipairs(rows) do
                if row.price then
                    hasPrice = true
                    break
                end
            end
            status:SetText(hasPrice and "Cached auction estimates · base reputation" or "Scan the Auction House to load prices.")
        else
            status:SetText("Enable Auctionator or SnapPrice and scan your Auction House.")
        end

        for index, row in ipairs(rows) do
            local button = pool[index] or createRow(index)
            pool[index], button.row = button, row
            local writ, price = row.writ, row.price
            button.columns[1]:SetText((writ.quantity > 1 and writ.quantity .. " × " or "") .. writ.name)
            button.columns[2]:SetText(writ.destination.name)
            button.columns[3]:SetText(distanceText(row.yards))
            button.columns[4]:SetText(price and (addon.netGold(price.net) .. (price.fresh and "" or "*")) or "Unknown")
            button.columns[5]:SetText(addon.efficiency(price))
            button.columns[2]:SetTextColor(row.nearby and .65 or 1, 1, row.nearby and .65 or 1)
            button:SetAlpha(row.done and .55 or 1)
            button:Show()
        end
        for index = #rows + 1, #pool do pool[index]:Hide() end
        content:SetHeight(math.max(1, #rows * 24))
    end

    function view.visible() return frame:IsShown() end

    function view.toggle()
        if frame:IsShown() then
            frame:Hide()
        else
            frame:Show()
            dependencies.refresh()
        end
    end

    local mini = CreateFrame("Button", name .. "MinimapButton", Minimap)
    mini:SetSize(31, 31)
    mini:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    local texture = mini:CreateTexture(nil, "BACKGROUND")
    texture:SetPoint("CENTER")
    texture:SetSize(19, 19)
    texture:SetTexture(icon)
    local border = mini:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local function anchor()
        local angle = dependencies.settings.minimapAngle or math.rad(33)
        mini:ClearAllPoints()
        mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * Minimap:GetWidth() / 2,
            math.sin(angle) * Minimap:GetHeight() / 2)
    end
    anchor()
    mini:RegisterForDrag("LeftButton")
    mini:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            dependencies.settings.minimapAngle = math.atan2(y / scale - my, x / scale - mx)
            anchor()
        end)
    end)
    mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mini:SetScript("OnClick", view.toggle)
    mini:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(name)
        GameTooltip:AddLine("Click to view regional Writs. Drag to move.", 1, 1, 1)
        GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return view
end
