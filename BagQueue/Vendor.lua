-- Vendor marks: opening a vendor sells every vendor-marked stack, by the same rules as the game's own right-click.
local _, ns = ...

local function refusal(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info and info.hasNoValue then return "has no sell price" end
    if ns.isRefundable(bag, slot) then return "can still be refunded, so sell it yourself" end
end

local function tooltipSummary(slots)
    local total = 0
    for _, target in ipairs(slots) do
        local info = C_Container.GetContainerItemInfo(target.bag, target.slot)
        if info and not info.hasNoValue then
            local sellPrice = select(11, C_Item.GetItemInfo(target.itemID)) or 0
            total = total + sellPrice * (info.stackCount or 1)
        end
    end
    if total > 0 then return GetMoneyString(total, true) end
end

ns.addKind({
    key = "Vendor",
    icon = "Interface\\Icons\\INV_Misc_Coin_01",
    color = {1.0, 0.82, 0.18},
    cursor = "Interface\\Cursor\\Buy",
    title = "Mark to sell",
    tooltip = "Click, then click items to mark them for selling. Marked items sell the next time you open a vendor.",
    action = "sell",
    refusal = refusal,
    tooltipSummary = tooltipSummary,
})

-- The vendor's second tab is buyback, where the game's own right-click sells nothing.
local function isOpen() return MerchantFrame:IsShown() and MerchantFrame.selectedTab == 1 end

local function move(bag, slot) C_Container.UseContainerItem(bag, slot) end

local events = CreateFrame("Frame")
events:RegisterEvent("MERCHANT_SHOW")
events:SetScript("OnEvent", function()
    C_Timer.After(0, function()
        local moneyBefore = GetMoney()
        ns.moveMarked("Vendor", {isOpen = isOpen, move = move, finish = function(movedStacks, leftStacks)
            ns.forgetGone("Vendor")
            local message = ("sold %s for %s."):format(ns.stacks(movedStacks), GetMoneyString(GetMoney() - moneyBefore, true))
            if leftStacks > 0 then message = message .. " " .. ns.stacks(leftStacks) .. " marked to sell stayed in your bags." end
            ns.say(message)
        end})
    end)
end)
