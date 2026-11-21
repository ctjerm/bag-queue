-- Marks bag items by item ID for a kind of trip (each kind adds itself with ns.addKind), with one button per kind
-- left of the bags' Clean Up button. While a kind's button is pressed, clicking a bag item marks or unmarks it.
-- Marking by item ID keeps a mark through bag sorting; an ID loses its mark once none of it is left in the bags.
local _, ns = ...

-- Moves one stack at a time, as the game's own right-click does; a gap lets each move's lock clear.
local MOVE_INTERVAL = 0.15
local SETTLE_DELAY = 1
local HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square"
-- Each button's width and its gap, taken off the search box that otherwise runs up to the Clean Up button.
local BUTTON_ROOM = 32
local MIN_SEARCH_WIDTH = 96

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
    local mark = itemButton:CreateTexture(nil, "OVERLAY", nil, 7)
    mark:SetSize(16, 16)
    mark:SetPoint("TOPLEFT", 1, -1)
    return mark
end

local function showKindCursor()
    local kind = kindsByKey[activeKey]
    if kind then SetCursor(kind.cursor) end
end

-- While marking, a click on an item lands on this cover instead of using or picking up the item.
local function createCover(itemButton)
    local cover = CreateFrame("Button", nil, itemButton)
    cover:SetAllPoints()
    cover:SetFrameLevel(itemButton:GetFrameLevel() + 10)
    cover:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cover:SetHighlightTexture(HIGHLIGHT, "ADD")
    cover:SetScript("OnClick", function() toggleSlot(itemButton:GetBagID(), itemButton:GetID()) end)
    for _, script in ipairs({"OnEnter", "OnLeave"}) do
        cover:SetScript(script, function()
            local handler = itemButton:GetScript(script)
            if handler then handler(itemButton) end
            if script == "OnEnter" then showKindCursor() end
        end)
    end
    -- The item's own enter script and each tooltip refresh reset the cursor (ContainerFrameItemButtonMixin:OnUpdate).
    hooksecurefunc(itemButton, "UpdateTooltip", showKindCursor)
    return cover
end

local function showPart(itemButton, key, isShown, create)
    if not isShown and not itemButton[key] then return end
    itemButton[key] = itemButton[key] or create(itemButton)
    itemButton[key]:SetShown(isShown)
end

local function refreshSlot(itemButton)
    local bag, slot = itemButton:GetBagID(), itemButton:GetID()
    local itemID = isPlayerBag(bag) and C_Container.GetContainerItemID(bag, slot)
    local kind = itemID and kindsByKey[marks[itemID]]
    showPart(itemButton, "bagQueueMark", kind ~= nil, createMark)
    if kind then itemButton.bagQueueMark:SetTexture(kind.icon) end
    showPart(itemButton, "bagQueueCover", activeKey ~= nil and isPlayerBag(bag), createCover)
end

local function refreshFrame(container)
    for _, itemButton in container:EnumerateValidItems() do refreshSlot(itemButton) end
end

refreshAll = function()
    for _, container in ipairs(bagFrames()) do
        if container:IsShown() then refreshFrame(container) end
    end
end

-- The game draws only its own cursor art (docs/api/cursor.md), so a kind without a fitting cursor gives a pointerIcon
-- that rides beside the pointer, like an item being dragged.
local CURSOR_ICON_SIZE = 24
local CURSOR_ICON_OFFSET = 16
local cursorIcon = CreateFrame("Frame", "BagQueueCursorIcon", UIParent)
cursorIcon:SetSize(CURSOR_ICON_SIZE, CURSOR_ICON_SIZE)
cursorIcon:SetFrameStrata("TOOLTIP")
cursorIcon.icon = cursorIcon:CreateTexture(nil, "OVERLAY")
cursorIcon.icon:SetAllPoints()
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
        if kind.key == key then kind.button:LockHighlight() else kind.button:UnlockHighlight() end
    end
    local pointerIcon = key and kindsByKey[key].pointerIcon
    if pointerIcon then cursorIcon.icon:SetTexture(pointerIcon) end
    cursorIcon:SetShown(pointerIcon ~= nil)
    refreshAll()
end

local function createKindButton(kind)
    local button = CreateFrame("Button", "BagQueue" .. kind.key .. "Button", UIParent)
    button:SetSize(28, 26)
    button:SetNormalTexture(kind.icon)
    button:SetHighlightTexture(HIGHLIGHT, "ADD")
    button:Hide()
    button:SetScript("OnClick", function() setActive(activeKey ~= kind.key and kind.key or nil) end)
    button:SetScript("OnHide", function() if activeKey then setActive(nil) end end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self)
        GameTooltip_SetTitle(GameTooltip, kind.title, HIGHLIGHT_FONT_COLOR)
        GameTooltip_AddNormalLine(GameTooltip, activeKey == kind.key and "Click to stop marking." or kind.tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

-- kind = {key, icon, cursor, pointerIcon?, title, tooltip, action, refusal?}. cursor is a file under Interface\Cursor:
-- the game draws icons and addon images as a black square or not at all when set as the cursor. action finishes
-- "marked [item] to ...";
-- refusal(bag, slot) returns why an item can't take this mark, or nil.
function ns.addKind(kind)
    kind.button = createKindButton(kind)
    kinds[#kinds + 1] = kind
    kindsByKey[kind.key] = kind
end

-- Follows the Clean Up button, which the game moves to whichever bag frame holds the search box.
local function placeKindButtons(container)
    if BagItemSearchBox.anchorBag ~= container or not BagItemAutoSortButton:IsShown() then
        for _, kind in ipairs(kinds) do
            if kind.button:GetParent() == container then kind.button:Hide() end
        end
        return
    end
    local room = BUTTON_ROOM * #kinds
    local fitsInRow = BagItemSearchBox:GetWidth() - room >= MIN_SEARCH_WIDTH
    local previous
    for _, kind in ipairs(kinds) do
        local button = kind.button
        button:SetParent(container)
        button:ClearAllPoints()
        if fitsInRow then
            button:SetPoint("RIGHT", previous or BagItemAutoSortButton, "LEFT", -4, 0)
        elseif previous then
            button:SetPoint("TOP", previous, "BOTTOM", 0, -4)
        else
            -- A lone backpack's search box is too narrow to share, so the buttons stand in a column outside its left edge.
            button:SetPoint("TOPRIGHT", container, "TOPLEFT", -2, -34)
        end
        button:Show()
        previous = button
    end
    if fitsInRow then BagItemSearchBox:SetWidth(BagItemSearchBox:GetWidth() - room) end
end

local function markedSlots(key)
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
    local slots = markedSlots(key)
    if #slots == 0 then return end
    busyKeys[key] = true
    local function settle()
        busyKeys[key] = nil
        local leftStacks = #markedSlots(key)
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
    loader:UnregisterEvent("ADDON_LOADED")
end)
