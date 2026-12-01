-- Bank marks: opening a bank moves every bank-marked stack into the bank tab or type the bank window shows.
local _, ns = ...

local ICON = "Interface\\Icons\\Achievement_GuildPerk_MobileBanking"

ns.addKind({
    key = "Bank",
    icon = ICON,
    color = {0.36, 0.74, 1.0},
    -- The game has no bank cursor, Pickup draws the same coin bag as selling, and it won't take an addon's own image,
    -- so the vault rides beside the hand to tell the bank apart.
    cursor = "Interface\\Cursor\\OpenHand",
    pointerIcon = ICON,
    title = "Mark for the bank",
    tooltip = "Click, then click items to mark them for the bank. Marked items move in the next time you open a bank.",
    action = "go to the bank",
})

local function isOpen() return BankFrame:IsShown() end

local function move(bag, slot)
    C_Container.UseContainerItem(bag, slot, nil, BankFrame:GetActiveBankType())
end

local function finish(movedStacks, leftStacks)
    ns.forgetGone("Bank")
    local message = "moved " .. ns.stacks(movedStacks) .. " into the bank."
    if leftStacks > 0 then message = message .. " " .. ns.stacks(leftStacks) .. " marked for the bank stayed in your bags." end
    ns.say(message)
end

local events = CreateFrame("Frame")
events:RegisterEvent("BANKFRAME_OPENED")
events:SetScript("OnEvent", function()
    -- BANKFRAME_OPENED can arrive before the bank window shows and picks its bank type.
    C_Timer.After(0, function() ns.moveMarked("Bank", {isOpen = isOpen, move = move, finish = finish}) end)
end)
