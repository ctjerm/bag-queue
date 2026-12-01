-- Runs the addon against named fakes of the bags, the bank, vendor and mail windows and the bag frames. From the repo root:
--   luajit BagQueue/tools/test_bag_queue.lua
local failures = 0
local function report(line) io.write(line .. "\n") end
local function check(name, got, want)
    if got == want then
        report("ok   " .. name)
    else
        failures = failures + 1
        report("FAIL " .. name .. ": got " .. tostring(got) .. " want " .. tostring(want))
    end
end

local BANK_TAB = 6
local HEARTHSTONE, REFUNDABLE = 6948, 7005
Enum = {
    BagIndex = {Backpack = 0},
    TooltipDataType = {Item = 0},
}
-- stack count and sell price (copper) of bag items; others default to common trade goods.
local itemData = {
    [2589] = {icon = 132889, stackCount = 5, sellPrice = 10},
}
local function itemOf(itemID) return itemData[itemID] or {icon = 132889, stackCount = 1, sellPrice = 0} end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
NUM_CONTAINER_FRAMES = 2

-- bags[bag][slot] = itemID; the bank tab is a bag the player can click but must not mark from.
local bags, bankHasRoom
local function resetBags()
    bags = {[0] = {2589, 2589, 118}, [1] = {2589, HEARTHSTONE, REFUNDABLE}, [BANK_TAB] = {4306}}
    bankHasRoom = true
end

BankFrame = {shown = false}
function BankFrame:IsShown() return self.shown end
function BankFrame:GetActiveBankType() return "Character" end

MerchantFrame = {shown = false, selectedTab = 1}

-- The mail takes what is on the cursor into its first free attachment, and the stack leaves the bag.
ATTACHMENTS_MAX_SEND = 2
local attachments, cursor = {}, nil
function HasSendMailItem(index) return attachments[index] ~= nil end
function CursorHasItem() return cursor ~= nil end
function ClearCursor() cursor = nil end
function ClickSendMailItemButton()
    if not cursor or #attachments >= ATTACHMENTS_MAX_SEND then return end
    attachments[#attachments + 1] = {itemID = bags[cursor.bag][cursor.slot], bag = cursor.bag, slot = cursor.slot}
    bags[cursor.bag][cursor.slot] = false
    cursor = nil
end
-- Closing the mailbox without sending puts every attachment back where it came from.
local function closeMailUnsent()
    for _, attached in ipairs(attachments) do bags[attached.bag][attached.slot] = attached.itemID end
    attachments = {}
    SendMailFrame:Hide()
end
function MerchantFrame:IsShown() return self.shown end
local money = 0
function GetMoney() return money end
-- Forever has GetMoneyString but no global GetCoinTextureString (only C_CurrencyInfo's), so the fake offers just that.
function GetMoneyString(copper) return copper .. "c" end

local moves = {}
C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
    GetContainerItemID = function(bag, slot) return bags[bag] and bags[bag][slot] or nil end,
    GetContainerItemLink = function(bag, slot) return "[item " .. bag .. ":" .. slot .. "]" end,
    GetContainerItemInfo = function(bag, slot)
        local itemID = C_Container.GetContainerItemID(bag, slot)
        local isHearthstone = itemID == HEARTHSTONE
        local item = itemOf(itemID)
        return {hasNoValue = isHearthstone, isBound = isHearthstone, itemID = itemID, quality = item.quality,
            iconFileID = item.icon, stackCount = item.stackCount, hyperlink = C_Container.GetContainerItemLink(bag, slot)}
    end,
    PickupContainerItem = function(bag, slot) cursor = {bag = bag, slot = slot} end,
    GetContainerItemPurchaseInfo = function(bag, slot)
        if C_Container.GetContainerItemID(bag, slot) ~= REFUNDABLE then return nil end
        return {refundSeconds = 3600, money = 500, itemCount = 0, currencyCount = 0}
    end,
    -- Like the game: a bank type deposits, otherwise an open vendor's goods tab buys the item.
    UseContainerItem = function(bag, slot, unit, bankType)
        moves[#moves + 1] = {bag = bag, slot = slot, bankType = bankType}
        if bankType then
            if bankHasRoom then bags[bag][slot] = false end
        elseif MerchantFrame.shown and MerchantFrame.selectedTab == 1 then
            bags[bag][slot] = false
            money = money + 25
        end
    end,
}
C_Item = {}
function C_Item.GetItemInfo(itemID)
    local item = itemOf(itemID)
    return "Item " .. tostring(itemID), "[item " .. tostring(itemID) .. "]", 1, 1, 1, "", "", 20,
        "", item.icon, item.sellPrice, 7, 0
end
function C_Item.GetItemCount(itemID)
    local count = 0
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for _, id in ipairs(bags[bag] or {}) do if id == itemID then count = count + 1 end end
    end
    return count
end

local timers = {}
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
local function runTimers()
    while #timers > 0 do table.remove(timers, 1)() end
end

-- The addon talks through print, so the test keeps what it said.
local said = {}
function print(message) said[#said + 1] = message end
local function lastSaid() return said[#said] or "" end

-- A fake frame keeps the state the test reads and accepts every other method call.
local Frame = {}
local function newFrame(fields)
    fields = fields or {}
    fields.scripts = {}
    fields.shown = fields.shown or false
    return setmetatable(fields, {__index = function(_, key)
        if Frame[key] then return Frame[key] end
        if key:match("^%u") then return function() end end
    end})
end
local listeners = {}
function Frame:RegisterEvent(event) listeners[event] = self end
function Frame:UnregisterEvent(event) if listeners[event] == self then listeners[event] = nil end end
function Frame:Show()
    if self.shown then return end
    self.shown = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:HookScript(name, hook)
    local original = self.scripts[name]
    self.scripts[name] = function(...) if original then original(...) end; hook(...) end
end
function Frame:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:SetShown(isShown) if isShown then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:SetScript(name, handler) self.scripts[name] = handler end
function Frame:GetScript(name) return self.scripts[name] end
local shiftDown = false
function IsShiftKeyDown() return shiftDown end
local secretValue = {}
function issecretvalue(value) return value == secretValue end

GameTooltip = {lines = {}, shown = false}
function GameTooltip:SetOwner(owner) self.owner = owner; self.lines = {}; self.shown = false end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:AddLine(text, r, g, b) self.lines[#self.lines + 1] = {left = text, color = {r, g, b}} end
function GameTooltip:AddDoubleLine(left, right) self.lines[#self.lines + 1] = {left = left, right = right} end
function GameTooltip:Show() self.shown = true end
function GameTooltip_SetTitle(tooltip, text) tooltip:AddLine(text) end
function GameTooltip_AddNormalLine(tooltip, text) tooltip:AddLine(text) end
function GameTooltip_AddHighlightLine(tooltip, text) tooltip:AddLine(text) end
function GameTooltip_Hide() GameTooltip.owner = nil; GameTooltip.shown = false end

local tooltipPostCalls = {}
TooltipDataProcessor = {
    AddTooltipPostCall = function(tooltipType, callback) tooltipPostCalls[tooltipType] = callback end,
}

function Frame:Click(mouseButton) self.scripts.OnClick(self, mouseButton or "LeftButton") end
function Frame:SetParent(parent) self.parent = parent end
function Frame:GetParent() return self.parent end
function Frame:SetPoint(point, relativeTo, relativePoint) self.anchor = {point, relativeTo, relativePoint} end
function Frame:GetFrameLevel() return 1 end
function Frame:LockHighlight() self.isHighlightLocked = true end
function Frame:UnlockHighlight() self.isHighlightLocked = false end
function Frame:SetWidth(width) self.width = width end
function Frame:GetWidth() return self.width end
function Frame:SetTexture(texture) self.texture = texture end
function Frame:SetAtlas(atlas) self.atlas = atlas end
function Frame:SetTexCoord(l, r, t, b) self.texCoord = {l, r, t, b} end
function Frame:SetVertexColor(r, g, b, a) self.vertexColor = {r, g, b, a} end
function Frame:SetColorTexture(r, g, b, a) self.colorTexture = {r, g, b, a} end
function Frame:SetAlpha(alpha) self.alpha = alpha end
function Frame:CreateTexture() return newFrame() end
function Frame:CreateMaskTexture() return newFrame() end
function Frame:CreateFontString() return newFrame() end
function Frame:SetPushedAtlas(atlas) self.pushed = newFrame({atlas = atlas}) end
function Frame:GetPushedTexture() return self.pushed end
function Frame:SetHighlightAtlas(atlas) self.highlight = newFrame({atlas = atlas}) end
function Frame:GetHighlightTexture() return self.highlight end
function Frame:SetText(text) self.text = text end
function Frame:IsVisible() return self.shown end
function Frame:SetAttribute(name, value) self.attributes = self.attributes or {}; self.attributes[name] = value end
function Frame:GetAttribute(name) return self.attributes and self.attributes[name] end
function Frame:GetLeft() return self.left end
function Frame:GetTop() return self.top end
function Frame:SetScale(scale) self.scale = scale end

function CreateFrame(_, name, parent)
    local created = newFrame({parent = parent})
    if name then _G[name] = created end
    return created
end
UIParent = newFrame({shown = true})
local function fire(event, ...)
    local frame = listeners[event]
    frame.scripts.OnEvent(frame, event, ...)
end

-- The pointer in screen pixels, on a UI drawn at half scale.
function GetCursorPosition() return 100, 300 end
function Frame:GetEffectiveScale() return 2 end
function Frame:SetPoint(point, relativeTo, relativePoint, x, y)
    self.anchor = {point, relativeTo, relativePoint}
    self.x, self.y = x, y
end

-- Like the game's bag item: entering, leaving and each tooltip refresh put the normal mouse cursor back.
local mouseCursor
function SetCursor(texture) mouseCursor = texture end
function ResetCursor() mouseCursor = nil end
local function newItemButton(bag, slot)
    local button = newFrame({bag = bag, slot = slot, shown = true})
    function button:GetBagID() return self.bag end
    function button:GetID() return self.slot end
    function button:UpdateTooltip() ResetCursor() end
    button.scripts.OnEnter = ResetCursor
    button.scripts.OnLeave = ResetCursor
    return button
end

-- The game moves the search box and the Clean Up button to the backpack's frame and resets the box's width.
local isGamepad = false
BagItemSearchBox = newFrame({shown = true})
BagItemAutoSortButton = newFrame()
local function newBagFrame(buttons, searchWidth)
    local container = newFrame({buttons = buttons, shown = true})
    function container:EnumerateValidItems() return ipairs(self.buttons) end
    function container:UpdateItems() end
    function container:UpdateSearchBox()
        if not searchWidth then return end
        BagItemSearchBox.anchorBag = self
        BagItemSearchBox:SetWidth(searchWidth)
        BagItemAutoSortButton.shown = not isGamepad
    end
    return container
end
local backpackButton = newItemButton(0, 1)
local emptySlotButton = newItemButton(0, 9)
local hearthstoneButton = newItemButton(1, 2)
local refundableButton = newItemButton(1, 3)
local bankTabButton = newItemButton(BANK_TAB, 1)
ContainerFrameCombinedBags = newBagFrame({backpackButton, emptySlotButton, newItemButton(0, 3), hearthstoneButton,
    refundableButton}, 330)
ContainerFrame1 = newBagFrame({bankTabButton})
-- With bags apart, the backpack's own frame holds a narrow search box.
ContainerFrame2 = newBagFrame({}, 96)
SendMailFrame = newFrame()

function hooksecurefunc(target, name, hook)
    local original = target[name]
    target[name] = function(...) original(...); hook(...) end
end

resetBags()
local ns = {}
for _, file in ipairs({"Style", "Marks", "Bank", "Vendor", "Mail"}) do
    assert(loadfile("BagQueue/" .. file .. ".lua"))("BagQueue", ns)
end
fire("ADDON_LOADED", "BagQueue")
local bankButton, vendorButton, mailButton = BagQueueBankButton, BagQueueVendorButton, BagQueueMailButton
check("saved marks start empty", next(BagQueueMarks), nil)

ContainerFrameCombinedBags:UpdateSearchBox()
check("the bank button shows with the bags", bankButton.shown, true)
check("the vendor button shows with the bags", vendorButton.shown, true)
check("the vendor button uses the gold coins icon", vendorButton.icon.texture, "Interface\\Icons\\INV_Misc_Coin_01")
check("the bank button sits left of Clean Up", bankButton.anchor[2] == BagItemAutoSortButton and bankButton.anchor[3], "LEFT")
check("the vendor button sits left of the bank button", vendorButton.anchor[2] == bankButton and vendorButton.anchor[3], "LEFT")
check("the mail button sits left of the vendor button", mailButton.anchor[2] == vendorButton and mailButton.anchor[3], "LEFT")
check("a subtle divider separates Bag Queue from Clean Up", BagQueueToolbarDivider.shown, true)
check("the search box makes room for all three", BagItemSearchBox.width, 238)
ContainerFrameCombinedBags:UpdateSearchBox()
check("the room is taken once per update", BagItemSearchBox.width, 238)
ContainerFrame1:UpdateSearchBox()
check("another bag's update leaves them alone", vendorButton.shown, true)
isGamepad = true
ContainerFrameCombinedBags:UpdateSearchBox()
check("they hide when Clean Up hides", bankButton.shown or vendorButton.shown or mailButton.shown, false)
check("the divider hides with them", BagQueueToolbarDivider.shown, false)
isGamepad = false
ContainerFrame2:UpdateSearchBox()
check("a lone backpack keeps its whole search box", BagItemSearchBox.width, 96)
check("the buttons stand outside its left edge", bankButton.anchor[2] == ContainerFrame2 and bankButton.anchor[3], "TOPLEFT")
check("in a column", mailButton.anchor[2] == vendorButton and mailButton.anchor[3], "BOTTOM")
check("the row divider stays hidden in column mode", BagQueueToolbarDivider.shown, false)
ContainerFrameCombinedBags:UpdateSearchBox()
check("they return to the row with combined bags", bankButton.anchor[2], BagItemAutoSortButton)

check("items take normal clicks before marking", backpackButton.bagQueueCover, nil)
bankButton:Click()
check("the pressed button stays full opacity with its active border and bar",
    bankButton.alpha == 1 and bankButton.activeBorder.shown and bankButton.activeBar.shown, true)
check("other toolbar buttons soften while marking", vendorButton.alpha, 0.6)
check("marking covers occupied bag items", backpackButton.bagQueueCover.shown, true)
check("empty bag slots get no cover while marking", emptySlotButton.bagQueueCover, nil)
check("items already in the bank get no cover", bankTabButton.bagQueueCover, nil)
local cover = backpackButton.bagQueueCover
cover.scripts.OnEnter(cover)
check("over an item the mouse cursor is the bank's hand", mouseCursor, "Interface\\Cursor\\OpenHand")
backpackButton:UpdateTooltip()
check("and stays through the item's tooltip refresh", mouseCursor, "Interface\\Cursor\\OpenHand")
cover.scripts.OnLeave(cover)
check("leaving the item gives the normal cursor back", mouseCursor, nil)
local cursorIcon = BagQueueCursorIcon
check("while marking, the bank icon rides beside the pointer", cursorIcon.shown, true)
check("it is the bank button's icon", cursorIcon.icon.texture, "Interface\\Icons\\Achievement_GuildPerk_MobileBanking")
cursorIcon.scripts.OnUpdate(cursorIcon)
check("it sits below and right of the pointer, in UI units", cursorIcon.anchor[1] == "TOPLEFT" and cursorIcon.x .. "," .. cursorIcon.y, "66,134")

backpackButton.bagQueueCover:Click()
check("clicking an item marks its ID for the bank", BagQueueMarks[2589], "Bank")
check("the marked item shows the bank badge icon", backpackButton.bagQueueMark.icon.texture, "Interface\\Icons\\Achievement_GuildPerk_MobileBanking")
check("items marked with the active tool glow while marking", backpackButton.bagQueueActiveGlow.shown, true)
check("the bank toolbar button shows how many stacks are marked", bankButton.count.text, "3")
check("and reveals the count badge", bankButton.count.shown, true)
backpackButton.bagQueueCover:Click()
check("a second click removes the mark", BagQueueMarks[2589], nil)
check("the mark hides again", backpackButton.bagQueueMark.shown, false)
check("its active-tool glow hides too", backpackButton.bagQueueActiveGlow.shown, false)
check("the toolbar count hides when nothing is marked", bankButton.count.shown, false)
backpackButton.bagQueueCover:Click()

local laterButton = newItemButton(1, 1)
table.insert(ContainerFrameCombinedBags.buttons, laterButton)
ContainerFrameCombinedBags:UpdateItems()
check("a bag update covers new item buttons too", laterButton.bagQueueCover.shown, true)
check("and marks a marked item in them", laterButton.bagQueueMark.shown, true)

vendorButton:Click()
check("pressing the other button switches to it", vendorButton.activeBorder.shown and vendorButton.alpha == 1, true)
check("and softens the first", bankButton.activeBorder.shown == false and bankButton.alpha == 0.6, true)
check("ineligible items dim while marking to sell", hearthstoneButton.bagQueueDim.shown, true)
check("eligible items stay bright", backpackButton.bagQueueDim, nil)
hearthstoneButton.bagQueueCover.scripts.OnEnter(hearthstoneButton.bagQueueCover)
check("hovering a dimmed ineligible item keeps the normal cursor", mouseCursor, nil)
cover.scripts.OnEnter(cover)
check("the mouse cursor follows the pressed button", mouseCursor, "Interface\\Cursor\\Buy")
check("selling has no icon beside the pointer", cursorIcon.shown, false)
backpackButton.bagQueueCover:Click()
check("a bank-marked item can be re-marked to sell", BagQueueMarks[2589], "Vendor")
check("it now shows the vendor coins icon", backpackButton.bagQueueMark.icon.texture, "Interface\\Icons\\INV_Misc_Coin_01")
hearthstoneButton.bagQueueCover:Click()
check("an item with no sell price can't be marked to sell", BagQueueMarks[HEARTHSTONE], nil)
check("the refusal says why", lastSaid():match("has no sell price") ~= nil, true)
refundableButton.bagQueueCover:Click()
check("a refundable item can't be marked to sell", BagQueueMarks[REFUNDABLE], nil)
check("that refusal says why", lastSaid():match("can still be refunded") ~= nil, true)
bankButton:Click()
check("dimming clears when switching to a kind with no refusal", hearthstoneButton.bagQueueDim.shown, false)
backpackButton.bagQueueCover:Click()
check("and back to the bank", BagQueueMarks[2589], "Bank")

bankButton:Click()
check("pressing again ends marking", backpackButton.bagQueueCover.shown, false)
check("all toolbar buttons return to full opacity", bankButton.alpha == 1 and vendorButton.alpha == 1, true)
check("its active border and bar hide", bankButton.activeBorder.shown == false and bankButton.activeBar.shown == false, true)
check("the active-tool slot glow clears when marking ends", backpackButton.bagQueueActiveGlow.shown, false)
check("the icon leaves the pointer", cursorIcon.shown, false)
bankButton:Click()
bankButton:Hide()
check("closing the bags ends marking", backpackButton.bagQueueCover.shown, false)
check("and takes the icon off the pointer", cursorIcon.shown, false)

MerchantFrame.shown = true
fire("MERCHANT_SHOW")
runTimers()
check("a vendor leaves bank-marked items alone", #moves, 0)
MerchantFrame.shown = false

BankFrame.shown = true
fire("BANKFRAME_OPENED")
runTimers()
check("every stack of the marked item moved", #moves, 3)
check("moves go to the bank's active type", moves[1].bankType, "Character")
check("the unmarked item stayed", bags[0][3], 118)
check("an item that all moved loses its mark", BagQueueMarks[2589], nil)
check("the report counts moved stacks", lastSaid():match("moved 3 stacks into the bank") ~= nil, true)

resetBags()
moves = {}
BagQueueMarks[2589] = "Bank"
bankHasRoom = false
fire("BANKFRAME_OPENED")
runTimers()
check("an item that could not move keeps its mark", BagQueueMarks[2589], "Bank")
check("the report says stacks stayed", lastSaid():match("3 stacks marked for the bank stayed") ~= nil, true)

resetBags()
moves = {}
BankFrame.shown = false
fire("BANKFRAME_OPENED")
runTimers()
check("nothing moves once the bank window is closed", #moves, 0)

resetBags()
moves = {}
for itemID in pairs(BagQueueMarks) do BagQueueMarks[itemID] = nil end
BagQueueMarks[2589], BagQueueMarks[118] = "Vendor", "Bank"
MerchantFrame.shown = true
MerchantFrame.selectedTab = 2
fire("MERCHANT_SHOW")
runTimers()
check("nothing sells from the buyback tab", #moves, 0)

MerchantFrame.selectedTab = 1
fire("MERCHANT_SHOW")
runTimers()
check("every stack marked to sell is sold", #moves, 3)
check("sells use no bank type", moves[1].bankType, nil)
check("the bank-marked item stayed", bags[0][3], 118)
check("a sold-out item loses its mark", BagQueueMarks[2589], nil)
check("the bank mark is kept", BagQueueMarks[118], "Bank")
check("the report counts stacks and money", lastSaid():match("sold 3 stacks for 75c%.$") ~= nil, true)

resetBags()
moves = {}
BagQueueMarks[REFUNDABLE] = "Vendor"
fire("MERCHANT_SHOW")
runTimers()
check("an item that became refundable is not sold", #moves, 0)
check("the report says it stayed", lastSaid():match("1 stack marked to sell stayed") ~= nil, true)

for itemID in pairs(BagQueueMarks) do BagQueueMarks[itemID] = nil end
MerchantFrame.shown = false
mailButton:Click()
cover.scripts.OnEnter(cover)
check("marking for mail shows the mail cursor", mouseCursor, "Interface\\Cursor\\Mail")
hearthstoneButton.bagQueueCover:Click()
check("a soulbound item can't be marked for mail", BagQueueMarks[HEARTHSTONE], nil)
check("the mail refusal says why", lastSaid():match("is soulbound") ~= nil, true)
backpackButton.bagQueueCover:Click()
mailButton:Click()
check("clicking an item marks it for mail", BagQueueMarks[2589], "Mail")

resetBags()
moves = {}
BagQueueMarks[118] = "Mail"
SendMailFrame:Show()
runTimers()
check("the Send Mail tab before any mailbox opened attaches nothing", #attachments, 0)
SendMailFrame:Hide()
fire("MAIL_SHOW")
SendMailFrame:Show()
runTimers()
check("opening Send Mail fills the mail", #attachments, ATTACHMENTS_MAX_SEND)
check("attaching leaves nothing on the cursor", cursor, nil)
check("the report says how many are attached", lastSaid():match("the mail holds 2 stacks%. Type a name and press Send%.") ~= nil, true)
check("and that the rest wait for this mail to go", lastSaid():match("The rest attach once this mail is sent") ~= nil, true)
check("an item with stacks left keeps its mark", BagQueueMarks[2589], "Mail")

attachments = {}
fire("MAIL_SEND_SUCCESS")
runTimers()
check("after sending, the rest attach", #attachments, 2)
check("sending nothing to the vendor or bank meanwhile", #moves, 0)
check("attached items keep their mark until their mail is sent", BagQueueMarks[118], "Mail")
check("the last report has no wait note", lastSaid():match("The rest") == nil, true)

closeMailUnsent()
check("closing the mailbox unsent keeps the marks", BagQueueMarks[2589] == "Mail" and BagQueueMarks[118], "Mail")
fire("MAIL_SHOW")
SendMailFrame:Show()
runTimers()
check("the next Send Mail attaches them again", #attachments, 2)
attachments = {}
fire("MAIL_SEND_SUCCESS")
runTimers()
check("sent items lose their mark", BagQueueMarks[2589] or BagQueueMarks[118], nil)

resetBags()
attachments = {}
BagQueueMarks[2589] = "Mail"
cursor = {bag = 0, slot = 3}
fire("MAIL_SEND_SUCCESS")
runTimers()
check("an item the player holds on the cursor blocks attaching", #attachments, 0)
check("and stays on the cursor", cursor and cursor.slot, 3)
cursor = nil
SendMailFrame:Hide()
fire("MAIL_SEND_SUCCESS")
runTimers()
check("nothing attaches once the Send Mail tab is closed", #attachments, 0)

-- Tooltip summaries, Shift-Right-Click clear, and item tooltip tags.
for itemID in pairs(BagQueueMarks) do BagQueueMarks[itemID] = nil end
resetBags()
BagQueueMarks[2589] = "Vendor"
BagQueueMarks[118] = "Bank"
ContainerFrameCombinedBags:UpdateItems()

vendorButton.scripts.OnEnter(vendorButton)
local function tooltipHas(pattern, side)
    for _, line in ipairs(GameTooltip.lines) do
        local text = side == "right" and line.right or line.left
        if text and text:match(pattern) then return true end
    end
    return false
end
check("hovering Sell lists the marked item with its combined stack count", tooltipHas("x15", "right"), true)
check("and estimates the total vendor payout", tooltipHas("150c", "right"), true)
check("and shows the Shift-right-click clear hint", tooltipHas("Shift%-right%-click to clear"), true)

local itemPostCall = tooltipPostCalls[Enum.TooltipDataType.Item]
GameTooltip:SetOwner(backpackButton)
itemPostCall(GameTooltip, {id = 2589})
check("hovering a marked item adds its Bag Queue tag", tooltipHas("Bag Queue: marked to sell"), true)
GameTooltip:SetOwner(backpackButton)
itemPostCall(GameTooltip, {id = HEARTHSTONE})
check("hovering an unmarked item adds no Bag Queue tag", #GameTooltip.lines, 0)
GameTooltip:SetOwner(backpackButton)
itemPostCall(GameTooltip, {id = secretValue})
check("secret tooltip item IDs are ignored safely", #GameTooltip.lines, 0)

vendorButton:Click("RightButton")
check("bare right-click on a toolbar button leaves marks and mode alone",
    BagQueueMarks[2589] == "Vendor" and vendorButton.activeBorder.shown == false, true)
shiftDown = true
vendorButton.scripts.OnEnter(vendorButton)
vendorButton:Click("RightButton")
shiftDown = false
check("Shift-right-click clears only that kind's marks", BagQueueMarks[2589] == nil and BagQueueMarks[118] == "Bank", true)
check("and clears its toolbar count", vendorButton.count.shown, false)
check("and updates the open tooltip immediately", tooltipHas("Shift%-right%-click to clear"), false)

if failures == 0 then report("ALL PASSED") else report(failures .. " FAILED") end
