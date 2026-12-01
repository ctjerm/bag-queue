-- Mail marks: opening the Send Mail tab attaches mail-marked stacks; the player types the name and presses Send.
local _, ns = ...

local function refusal(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info and info.isBound then return "is soulbound, so it can't be mailed" end
    if ns.isRefundable(bag, slot) then return "can still be refunded, so attach it yourself" end
end

ns.addKind({
    key = "Mail",
    icon = "Interface\\Icons\\Achievement_GuildPerk_GMail",
    color = {0.94, 0.92, 0.86},
    cursor = "Interface\\Cursor\\Mail",
    title = "Mark for mail",
    tooltip = "Click, then click items to mark them for mail. Marked items attach when you open the Send Mail tab; you type the name and press Send.",
    action = "mail",
    refusal = refusal,
})

local function attachedCount()
    local count = 0
    for index = 1, ATTACHMENTS_MAX_SEND do
        if HasSendMailItem(index) then count = count + 1 end
    end
    return count
end

local function isOpen() return SendMailFrame:IsShown() and attachedCount() < ATTACHMENTS_MAX_SEND end

-- The same pickup-and-drop the game does when an item is dragged onto the mail.
local function move(bag, slot)
    if CursorHasItem() then return end
    C_Container.PickupContainerItem(bag, slot)
    if not CursorHasItem() then return end
    ClickSendMailItemButton()
    -- A mail that refused the stack leaves it on the cursor; dropping the pickup puts it back in its slot.
    if CursorHasItem() then ClearCursor() end
end

local function finish(_, leftStacks)
    local attached = attachedCount()
    local message = ("the mail holds %s. Type a name and press Send."):format(ns.stacks(attached))
    if leftStacks > 0 and attached == ATTACHMENTS_MAX_SEND then
        message = message .. " The rest attach once this mail is sent."
    end
    ns.say(message)
end

local function attachMarked()
    C_Timer.After(0, function()
        if SendMailFrame:IsShown() then ns.moveMarked("Mail", {isOpen = isOpen, move = move, finish = finish}) end
    end)
end

local isHooked = false
local events = CreateFrame("Frame")
events:RegisterEvent("MAIL_SHOW")
events:RegisterEvent("MAIL_SEND_SUCCESS")
events:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SEND_SUCCESS" then
        -- Attached items go back to the bags if the mailbox closes unsent, so marks are forgotten only once a mail goes.
        C_Timer.After(0, function() ns.forgetGone("Mail") end)
        attachMarked()
    elseif not isHooked then
        SendMailFrame:HookScript("OnShow", attachMarked)
        isHooked = true
    end
end)
