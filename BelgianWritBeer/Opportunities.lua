local _, addon = ...

local function estimate(writ, quote)
    local paper = quote(writ.writID, 1)
    local delivery = quote(writ.itemID, writ.quantity)
    if not paper or not delivery then return end

    local net = paper.total + delivery.total - writ.pouch
    return {
        paper = paper, delivery = delivery, net = net,
        ratio = net > 0 and writ.reputation * 10000 / net or math.huge,
        fresh = paper.fresh and delivery.fresh,
    }
end

local function precedes(a, b)
    if a.done ~= b.done then return not a.done end
    if (a.price ~= nil) ~= (b.price ~= nil) then return a.price ~= nil end
    if a.price and b.price then
        if a.price.fresh ~= b.price.fresh then return a.price.fresh end
        if a.price.ratio ~= b.price.ratio then return a.price.ratio > b.price.ratio end
        if a.price.net ~= b.price.net then return a.price.net < b.price.net end
    end
    if a.nearby ~= b.nearby then return a.nearby end
    return a.writ.questID < b.writ.questID
end

function addon.regionalRows(catalog, position, town, dependencies)
    local rows = {}
    if not position then return rows end

    for _, writ in ipairs(catalog) do
        local destination = writ.destination
        if destination and destination.map == position.map then
            local mailboxDistance = town and dependencies.distance(town, destination)
            rows[#rows + 1] = {
                writ = writ,
                price = estimate(writ, dependencies.quote),
                done = dependencies.completed(writ.questID) == true,
                reachable = not destination.faction or destination.faction == position.faction,
                nearby = mailboxDistance ~= nil and mailboxDistance <= dependencies.nearbyRadius,
                yards = dependencies.distance(position, destination),
            }
        end
    end
    table.sort(rows, precedes)
    return rows
end

function addon.nearestMailbox(towns, position, distance)
    if not position then return end
    local best
    for _, entry in ipairs(towns[position.map] or {}) do
        if not entry[4] or entry[4] == position.faction then
            local mailbox = { map = position.map, name = entry[1], x = entry[2], y = entry[3] }
            mailbox.yards = distance(position, mailbox)
            if mailbox.yards and (not best or mailbox.yards < best.yards) then
                best = mailbox
            end
        end
    end
    return best
end
