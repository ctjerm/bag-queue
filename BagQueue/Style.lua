-- Shared native Forever chrome for Bag Queue: cropped icons, bronze button bezels, circular corner badges and dims.
local _, ns = ...

local ICON_CROP = 0.08
local ICON_MASK = "Interface\\Common\\common-iconmask"
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WHITE_BORDER = "Interface\\Common\\WhiteIconFrame"
local ACTION_FRAME = "UI-HUD-ActionBar-IconFrame"
local ACTION_FRAME_DOWN = "UI-HUD-ActionBar-IconFrame-Down"
local ACTION_FRAME_HOVER = "UI-HUD-ActionBar-IconFrame-Mouseover"
local ACTION_FRAME_BG = "UI-HUD-ActionBar-IconFrame-Background"

ns.ACTION_FRAME_HOVER = ACTION_FRAME_HOVER

-- Crops the baked-in dark edge off Blizzard icons so all kinds fill their masks and bezels cleanly.
function ns.applyIcon(texture, source)
    texture:SetTexture(type(source) == "table" and source.icon or source)
    texture:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
end

-- Gives a frame or button Forever's dark slot backing, rounded icon mask, bronze bezel and (for buttons) press/hover states.
function ns.buildFramedIcon(frame, bezelOutset, isButton)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAtlas(ACTION_FRAME_BG)
    bg:SetAllPoints()

    local icon = frame:CreateTexture(nil, "BORDER")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    frame.icon = icon

    local bezel = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    bezel:SetAtlas(ACTION_FRAME)
    bezel:SetVertexColor(1.0, 0.90, 0.72, 1)
    bezel:SetPoint("TOPLEFT", -bezelOutset, bezelOutset)
    bezel:SetPoint("BOTTOMRIGHT", bezelOutset, -bezelOutset)
    frame.bezel = bezel

    if isButton then
        frame:SetPushedAtlas(ACTION_FRAME_DOWN)
        local pushed = frame:GetPushedTexture()
        if pushed then
            pushed:ClearAllPoints()
            pushed:SetPoint("TOPLEFT", -bezelOutset, bezelOutset)
            pushed:SetPoint("BOTTOMRIGHT", bezelOutset, -bezelOutset)
        end
        frame:SetHighlightAtlas(ACTION_FRAME_HOVER, "ADD")
        local highlight = frame:GetHighlightTexture()
        if highlight then
            highlight:ClearAllPoints()
            highlight:SetPoint("TOPLEFT", -bezelOutset, bezelOutset)
            highlight:SetPoint("BOTTOMRIGHT", bezelOutset, -bezelOutset)
        end
    end
end

function ns.createIconBorder(parent, subLevel, color, layer)
    local border = parent:CreateTexture(nil, layer or "ARTWORK", nil, subLevel)
    border:SetTexture(WHITE_BORDER)
    border:SetAllPoints()
    if color then border:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
    return border
end

-- Circular high-contrast corner badge drawn on marked bag slots.
-- Anchored TOPRIGHT so it stays clear of Blizzard's TOPLEFT icons and BOTTOMRIGHT stack counts.
function ns.createMarkBadge(parent, size)
    size = size or 16
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(size, size)
    badge:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -1, -1)
    badge:SetFrameLevel(parent:GetFrameLevel() + 6)
    badge:EnableMouse(false)

    local shadow = badge:CreateTexture(nil, "BACKGROUND", nil, -1)
    shadow:SetPoint("TOPLEFT", -1, 1)
    shadow:SetPoint("BOTTOMRIGHT", 1, -1)
    shadow:SetColorTexture(0, 0, 0, 0.65)
    local shadowMask = badge:CreateMaskTexture()
    shadowMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    shadowMask:SetAllPoints(shadow)
    shadow:AddMaskTexture(shadowMask)

    local mask = badge:CreateMaskTexture()
    mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints()

    local ring = badge:CreateTexture(nil, "BACKGROUND", nil, 0)
    ring:SetAllPoints()
    ring:SetColorTexture(1, 1, 1, 1)
    ring:AddMaskTexture(mask)
    badge.ring = ring

    local fill = badge:CreateTexture(nil, "BACKGROUND", nil, 1)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.06, 0.06, 0.08, 0.94)
    local fillMask = badge:CreateMaskTexture()
    fillMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    fillMask:SetAllPoints(fill)
    fill:AddMaskTexture(fillMask)

    local icon = badge:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    local iconMask = badge:CreateMaskTexture()
    iconMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    iconMask:SetAllPoints(icon)
    icon:AddMaskTexture(iconMask)
    badge.icon = icon

    return badge
end

function ns.setMarkBadgeKind(badge, kind)
    ns.applyIcon(badge.icon, kind)
    local color = kind.color or {1, 0.82, 0.2}
    badge.ring:SetVertexColor(color[1], color[2], color[3], 1)
end

function ns.createDimOverlay(itemButton)
    local dim = itemButton:CreateTexture(nil, "OVERLAY", nil, 6)
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.65)
    local mask = itemButton:CreateMaskTexture()
    mask:SetTexture(ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(dim)
    dim:AddMaskTexture(mask)
    return dim
end
