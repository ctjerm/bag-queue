-- Marks bag items by item ID for a kind of trip (each kind adds itself with ns.addKind), with one button per kind
-- left of the bags' Clean Up button. While a kind's button is pressed, clicking a bag item marks or unmarks it.
-- Marking by item ID keeps a mark through bag sorting; an ID loses its mark once none of it is left in the bags.
local _, ns = ...

-- Moves one stack at a time, as the game's own right-click does; a gap lets each move's lock clear.
local MOVE_INTERVAL = 0.15
local SETTLE_DELAY = 1
-- Matches the visible metal bezel of BagItemAutoSortButton (~24x24 with the 1 px bezel outset).
local BUTTON_SIZE = 22
local BUTTON_GAP = 4
-- Extra gap before Clean Up Bags groups the marking toggles together and reduces accidental sort clicks.
local SORT_GAP = 10
local SEARCH_GAP = 8
local TOOLBAR_Y_OFFSET = -1
local INACTIVE_ALPHA = 0.6
local MIN_SEARCH_WIDTH = 96
local MAX_TOOLTIP_ITEMS = 8

local marks
local kinds, kindsByKey = {}, {}
local activeKey

function ns.say(message) print("|cff33ccffBag Queue|r: " .. message) end

-- The game asks before selling or mailing an item it would still refund, so kinds leave those to the player.
function ns.isRefundable(bag, slot)
    local purchase = C_Container.GetContainerItemPurchaseInfo(bag, slot, false)
    return purchase and purchase.refundSeconds
        and (purchase.money > 0 or purchase.itemCount > 0 or purchase.currencyCount > 0) or false
end

local function isPlayerBag(bag)
    return bag >= Enum.BagIndex.Backpack and bag <= NUM_TOTAL_EQUIPPED_BAG_SLOTS
end

local function bagFrames()
    local frames = {ContainerFrameCombinedBags}
    for index = 1, NUM_CONTAINER_FRAMES do frames[#frames + 1] = _G["ContainerFrame" .. index] end
    return frames
end

local refreshAll

local function toggleSlot(bag, slot)
    local itemID = C_Container.GetContainerItemID(bag, slot)
    if not itemID then return end
    local kind = kindsByKey[activeKey]
    local link = C_Container.GetContainerItemLink(bag, slot) or itemID
    if marks[itemID] == kind.key then
        marks[itemID] = nil
        ns.say(("%s is no longer marked to %s."):format(link, kind.action))
    else
        local refusal = kind.refusal and kind.refusal(bag, slot)
        if refusal then
            ns.say(("%s %s."):format(link, refusal))
            return
        end
        marks[itemID] = kind.key
        ns.say(("marked %s to %s."):format(link, kind.action))
    end
    refreshAll()
end

local function createMark(itemButton)
    return ns.createMarkBadge(itemButton, 16)
end

local function createActiveGlow(itemButton)
    return ns.createIconBorder(itemButton, 5, nil, "OVERLAY")
end

local function showSlotCursor(itemButton)
    local kind = kindsByKey[activeKey]
    local cover = itemButton.bagQueueCover
    if kind and cover and cover:IsShown() and not cover.isRefused then SetCursor(kind.cursor) end
end

-- While marking, a click on an item lands on this cover instead of using or picking up the item.
local function createCover(itemButton)
    local cover = CreateFrame("Button", nil, itemButton)
    cover:SetAllPoints()
    cover:SetFrameLevel(itemButton:GetFrameLevel() + 10)
    cover:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cover:SetHighlightAtlas(ns.ACTION_FRAME_HOVER, "ADD")
    local highlight = cover:GetHighlightTexture()
    if highlight then
        highlight:ClearAllPoints()
        highlight:SetPoint("TOPLEFT", -1, 1)
        highlight:SetPoint("BOTTOMRIGHT", 1, -1)
    end
    cover.highlight = highlight
    cover:SetScript("OnClick", function() toggleSlot(itemButton:GetBagID(), itemButton:GetID()) end)
    for _, script in ipairs({"OnEnter", "OnLeave"}) do
        cover:SetScript(script, function()
            local handler = itemButton:GetScript(script)
            if handler then handler(itemButton) end
            if script == "OnEnter" then showSlotCursor(itemButton) end
        end)
    end
    -- The item's own enter script and each tooltip refresh reset the cursor (ContainerFrameItemButtonMixin:OnUpdate).
    hooksecurefunc(itemButton, "UpdateTooltip", function() showSlotCursor(itemButton) end)
    return cover
end

local function showPart(itemButton, key, isShown, create)
    if not isShown and not itemButton[key] then return end
    itemButton[key] = itemButton[key] or create(itemButton)
    itemButton[key]:SetShown(isShown)
end

local function refreshSlot(itemButton)
    local bag, slot = itemButton:GetBagID(), itemButton:GetID()
    local itemID = isPlayerBag(bag) and C_Container.GetContainerItemID(bag, slot) or nil
    local kind = itemID and kindsByKey[marks[itemID]]
    showPart(itemButton, "bagQueueMark", kind ~= nil, createMark)
    if kind then ns.setMarkBadgeKind(itemButton.bagQueueMark, kind) end
    local activeKind = activeKey and kindsByKey[activeKey]
    local hasCover = activeKind ~= nil and itemID ~= nil
    showPart(itemButton, "bagQueueCover", hasCover, createCover)
    local isRefused = hasCover and activeKind.refusal ~= nil and activeKind.refusal(bag, slot) ~= nil
    showPart(itemButton, "bagQueueDim", isRefused, ns.createDimOverlay)
    if hasCover then
        itemButton.bagQueueCover.isRefused = isRefused
        if itemButton.bagQueueCover.highlight then
            itemButton.bagQueueCover.highlight:SetAlpha(isRefused and 0 or 1)
        end
    end
    local isActiveMarked = activeKind ~= nil and kind == activeKind
    showPart(itemButton, "bagQueueActiveGlow", isActiveMarked, createActiveGlow)
    if isActiveMarked then
        local color = activeKind.color or {1, 0.82, 0.2}
        itemButton.bagQueueActiveGlow:SetVertexColor(color[1], color[2], color[3], 0.85)
    end
end

local function refreshCounts()
    local counts = {}
    for bag = Enum.BagIndex.Backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            local key = itemID and marks[itemID]
            if key then counts[key] = (counts[key] or 0) + 1 end
        end
    end
    for _, kind in ipairs(kinds) do
        local count = counts[kind.key] or 0
        kind.queuedCount = count
        if kind.button and kind.button.count then
            kind.button.count:SetText(count > 0 and tostring(count) or "")
            kind.button.count:SetShown(count > 0)
        end
    end
end

local function refreshFrame(container)
    for _, itemButton in container:EnumerateValidItems() do refreshSlot(itemButton) end
    refreshCounts()
end

refreshAll = function()
    for _, container in ipairs(bagFrames()) do
        if container:IsShown() then
            for _, itemButton in container:EnumerateValidItems() do refreshSlot(itemButton) end
        end
    end
    refreshCounts()
end

-- The game draws only its own cursor art (docs/api/cursor.md), so a kind without a fitting cursor gives a pointerIcon
-- that rides beside the pointer, like an item being dragged.
local CURSOR_ICON_SIZE = 24
local CURSOR_ICON_OFFSET = 16
local cursorIcon = CreateFrame("Frame", "BagQueueCursorIcon", UIParent)
cursorIcon:SetSize(CURSOR_ICON_SIZE, CURSOR_ICON_SIZE)
cursorIcon:SetFrameStrata("TOOLTIP")
ns.buildFramedIcon(cursorIcon, 1, false)
cursorIcon:Hide()
cursorIcon:SetScript("OnUpdate", function(self)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + CURSOR_ICON_OFFSET, y / scale - CURSOR_ICON_OFFSET)
end)

local function setActive(key)
    activeKey = key
    for _, kind in ipairs(kinds) do
        local isOn = kind.key == key
        kind.button:SetAlpha((key == nil or isOn) and 1 or INACTIVE_ALPHA)
        if kind.button.activeBorder then kind.button.activeBorder:SetShown(isOn) end
        if kind.button.activeBar then kind.button.activeBar:SetShown(isOn) end
    end
    local activeKind = key and kindsByKey[key]
    local pointerIcon = activeKind and activeKind.pointerIcon
    if pointerIcon then ns.applyIcon(cursorIcon.icon, pointerIcon) end
    cursorIcon:SetShown(pointerIcon ~= nil)
    refreshAll()
end

local function showButtonTooltip(button, kind)
    GameTooltip:SetOwner(button)
    GameTooltip_SetTitle(GameTooltip, kind.title, HIGHLIGHT_FONT_COLOR)
    GameTooltip_AddNormalLine(GameTooltip, activeKey == kind.key and "Click to stop marking." or kind.tooltip)
    local slots = ns.markedSlots(kind.key)
    if #slots > 0 then
        GameTooltip:AddLine(" ")
        local entries, byID = {}, {}
        for _, target in ipairs(slots) do
            local info = C_Container.GetContainerItemInfo(target.bag, target.slot)
            local entry = byID[target.itemID]
            if not entry then
                entry = {
                    link = (info and info.hyperlink) or C_Container.GetContainerItemLink(target.bag, target.slot)
                        or ("Item " .. target.itemID),
                    icon = info and info.iconFileID,
                    count = 0,
                }
                byID[target.itemID] = entry
                entries[#entries + 1] = entry
            end
            entry.count = entry.count + (info and info.stackCount or 1)
        end
        for index = 1, math.min(#entries, MAX_TOOLTIP_ITEMS) do
            local entry = entries[index]
            local label = entry.icon and ("|T%s:14:14:0:0:64:64:5:59:5:59|t %s"):format(entry.icon, entry.link) or entry.link
            GameTooltip:AddDoubleLine(label, entry.count > 1 and ("x" .. entry.count) or "", 1, 1, 1, 0.85, 0.85, 0.85)
        end
        if #entries > MAX_TOOLTIP_ITEMS then
            GameTooltip:AddLine(("... and %d more"):format(#entries - MAX_TOOLTIP_ITEMS), 0.65, 0.65, 0.65)
        end
        local summary = kind.tooltipSummary and kind.tooltipSummary(slots)
        local left = ns.stacks(#slots) .. " marked"
        if summary then
            GameTooltip:AddDoubleLine(left, summary, 1, 1, 1, 1, 1, 1)
        else
            GameTooltip_AddHighlightLine(GameTooltip, left .. ".")
        end
        GameTooltip:AddLine("Shift-right-click to clear.", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

local function clearKind(kind)
    local cleared = 0
    for itemID, markedKey in pairs(marks) do
        if markedKey == kind.key then
            marks[itemID] = nil
            cleared = cleared + 1
        end
    end
    if cleared == 0 then return end
    ns.say(("cleared all marks to %s."):format(kind.action))
    refreshAll()
end

local function createKindButton(kind)
    local button = CreateFrame("Button", "BagQueue" .. kind.key .. "Button", UIParent)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    ns.buildFramedIcon(button, 1, true)
    ns.applyIcon(button.icon, kind)

    local color = kind.color or {1, 0.82, 0.2}
    local activeBorder = ns.createIconBorder(button, 3, color)
    activeBorder:Hide()
    button.activeBorder = activeBorder

    local activeBar = button:CreateTexture(nil, "OVERLAY")
    activeBar:SetSize(BUTTON_SIZE - 4, 2)
    activeBar:SetPoint("TOP", button, "BOTTOM", 0, -2)
    activeBar:SetColorTexture(color[1], color[2], color[3], 1)
    activeBar:Hide()
    button.activeBar = activeBar

    local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", -1, 1)
    count:SetJustifyH("RIGHT")
    count:Hide()
    button.count = count

    button:Hide()
    button:SetScript("OnMouseDown", function()
        button.icon:SetPoint("TOPLEFT", 2, -2)
        button.icon:SetPoint("BOTTOMRIGHT", 0, 0)
    end)
    button:SetScript("OnMouseUp", function()
        button.icon:SetPoint("TOPLEFT", 1, -1)
        button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            if IsShiftKeyDown() then
                clearKind(kind)
                if GameTooltip:GetOwner() == self then showButtonTooltip(self, kind) end
            end
            return
        end
        setActive(activeKey ~= kind.key and kind.key or nil)
        if GameTooltip:GetOwner() == self then showButtonTooltip(self, kind) end
    end)
    button:SetScript("OnHide", function() if activeKey then setActive(nil) end end)
    button:SetScript("OnEnter", function(self) showButtonTooltip(self, kind) end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

-- kind = {key, icon, color?, cursor, pointerIcon?, title, tooltip, action, refusal?, tooltipSummary?}.
-- cursor is a file under Interface\Cursor: the game draws icons and addon images as a black square or not at all when
-- set as the cursor. action finishes "marked [item] to ..."; refusal(bag, slot) returns why an item can't take this
-- mark, or nil.
function ns.addKind(kind)
    kind.button = createKindButton(kind)
    kinds[#kinds + 1] = kind
    kindsByKey[kind.key] = kind
end

local toolbarDivider = CreateFrame("Frame", "BagQueueToolbarDivider", UIParent)
toolbarDivider:SetSize(1, 16)
local dividerLine = toolbarDivider:CreateTexture(nil, "ARTWORK")
dividerLine:SetAllPoints()
dividerLine:SetColorTexture(0.82, 0.68, 0.42, 0.35)
toolbarDivider:Hide()

-- Follows the Clean Up button, which the game moves to whichever bag frame holds the search box.
local function placeKindButtons(container)
    if BagItemSearchBox.anchorBag ~= container or not BagItemAutoSortButton:IsShown() then
        for _, kind in ipairs(kinds) do
            if kind.button:GetParent() == container then kind.button:Hide() end
        end
        if toolbarDivider:GetParent() == container then toolbarDivider:Hide() end
        return
    end
    local room = #kinds > 0 and (SORT_GAP + #kinds * BUTTON_SIZE + (#kinds - 1) * BUTTON_GAP + SEARCH_GAP) or 0
    local fitsInRow = BagItemSearchBox:GetWidth() - room >= MIN_SEARCH_WIDTH
    local previous
    for _, kind in ipairs(kinds) do
        local button = kind.button
        button:SetParent(container)
        button:ClearAllPoints()
        if fitsInRow then
            if previous then
                button:SetPoint("RIGHT", previous, "LEFT", -BUTTON_GAP, 0)
            else
                button:SetPoint("RIGHT", BagItemAutoSortButton, "LEFT", -SORT_GAP, TOOLBAR_Y_OFFSET)
            end
        elseif previous then
            button:SetPoint("TOP", previous, "BOTTOM", 0, -BUTTON_GAP)
        else
            -- A lone backpack's search box is too narrow to share, so the buttons stand in a column outside its left edge.
            button:SetPoint("TOPRIGHT", container, "TOPLEFT", -4, -34)
        end
        button:Show()
        previous = button
    end
    if fitsInRow and #kinds > 0 then
        BagItemSearchBox:SetWidth(BagItemSearchBox:GetWidth() - room)
        toolbarDivider:SetParent(container)
        toolbarDivider:ClearAllPoints()
        toolbarDivider:SetPoint("RIGHT", BagItemAutoSortButton, "LEFT", -math.floor(SORT_GAP / 2), TOOLBAR_Y_OFFSET)
        toolbarDivider:Show()
    else
        toolbarDivider:Hide()
    end
    refreshCounts()
end

function ns.markedSlots(key)
    local slots = {}
    for bag = Enum.BagIndex.Backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            if itemID and marks[itemID] == key then slots[#slots + 1] = {bag = bag, slot = slot, itemID = itemID} end
        end
    end
    return slots
end

local busyKeys = {}

-- Forgets this kind's marks on IDs with nothing left in the bags. Each kind calls it once its items are surely gone.
function ns.forgetGone(key)
    for itemID, markedKey in pairs(marks) do
        if markedKey == key and C_Item.GetItemCount(itemID) == 0 then marks[itemID] = nil end
    end
end

-- trip = {isOpen(), move(bag, slot), finish(movedStacks, leftStacks)}.
-- Moves every stack marked with key while isOpen() holds, skipping those the kind refuses, then reports.
function ns.moveMarked(key, trip)
    if busyKeys[key] then return end
    local refusal = kindsByKey[key].refusal
    local slots = ns.markedSlots(key)
    if #slots == 0 then return end
    busyKeys[key] = true
    local function settle()
        busyKeys[key] = nil
        local leftStacks = #ns.markedSlots(key)
        trip.finish(#slots - leftStacks, leftStacks)
        refreshAll()
    end
    local function moveFrom(index)
        local target = slots[index]
        if not target or not trip.isOpen() then
            C_Timer.After(SETTLE_DELAY, settle)
            return
        end
        if C_Container.GetContainerItemID(target.bag, target.slot) == target.itemID
            and not (refusal and refusal(target.bag, target.slot)) then
            trip.move(target.bag, target.slot)
        end
        C_Timer.After(MOVE_INTERVAL, function() moveFrom(index + 1) end)
    end
    moveFrom(1)
end

function ns.stacks(count) return ("%d stack%s"):format(count, count == 1 and "" or "s") end

local function addItemTooltipMark(tooltip, data)
    if tooltip ~= GameTooltip or not marks or not data then return end
    local itemID = data.id
    if not itemID or (issecretvalue and issecretvalue(itemID)) then return end
    local kind = kindsByKey[marks[itemID]]
    if not kind then return end
    local color = kind.color or {1, 0.82, 0.2}
    tooltip:AddLine(("|T%s:14:14:0:0:64:64:5:59:5:59|t Bag Queue: marked to %s"):format(kind.icon, kind.action),
        color[1], color[2], color[3])
    tooltip:Show()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, name)
    if name ~= "BagQueue" then return end
    BagQueueMarks = BagQueueMarks or {}
    marks = BagQueueMarks
    for _, container in ipairs(bagFrames()) do
        hooksecurefunc(container, "UpdateItems", refreshFrame)
        hooksecurefunc(container, "UpdateSearchBox", placeKindButtons)
    end
    if TooltipDataProcessor and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addItemTooltipMark)
    end
    loader:UnregisterEvent("ADDON_LOADED")
end)
