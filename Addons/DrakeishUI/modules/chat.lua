local addon = select(2,...);
local config = addon.config;
local pairs = pairs;
local gsub = string.gsub;
local UIParent = UIParent;
local hooksecurefunc = hooksecurefunc;
local _G = _G;


local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("DISPLAY_SIZE_CHANGED")
f:RegisterEvent("UI_SCALE_CHANGED")

-- SavedVariables setup
if type(MinimalChatDB) ~= "table" then MinimalChatDB = {} end
if MinimalChatDB.view ~= "combat" then
    MinimalChatDB.view = "chat"
end

-- Anchor frame for moving chat (BACKGROUND strata so its backdrop never draws over ChatFrame text)
local chatAnchor = CreateFrame("Frame", "MinimalChatAnchor", UIParent)
chatAnchor:SetFrameStrata("BACKGROUND")
chatAnchor:SetFrameLevel(1)
chatAnchor:SetSize(300, 100)
chatAnchor:SetMovable(true)
chatAnchor:SetUserPlaced(false)
chatAnchor:EnableMouse(false)
chatAnchor:SetClampedToScreen(true)
chatAnchor:RegisterForDrag("LeftButton")

-- Border visuals
chatAnchor:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
})
-- Shared 9-slice rounded/beveled panel helper for chat box, typing box, and footer.
local ROUND_BG = "Interface\\AddOns\\DrakeishUI\\assets\\ChatPanelBg.tga"
local ROUND_BD = "Interface\\AddOns\\DrakeishUI\\assets\\ChatPanelBorder.tga"
local SLICE = 0.25 -- 16 / 64

local function buildNineSlice(frame, layer, path, r, padTop, padBottom)
    local p = {}
    local function mk(x0, x1, y0, y1)
        local t = frame:CreateTexture(nil, layer)
        t:SetTexture(path)
        t:SetTexCoord(x0, x1, y0, y1)
        return t
    end
    local a, b = SLICE, 1 - SLICE
    p.tl = mk(0, a, 0, a); p.t = mk(a, b, 0, a); p.tr = mk(b, 1, 0, a)
    p.l  = mk(0, a, a, b); p.c = mk(a, b, a, b); p.r  = mk(b, 1, a, b)
    p.bl = mk(0, a, b, 1); p.b = mk(a, b, b, 1); p.br = mk(b, 1, b, 1)

    local pt, pb = padTop or 0, padBottom or 0
    p.tl:SetSize(r, r); p.tl:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, pt)
    p.tr:SetSize(r, r); p.tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, pt)
    p.bl:SetSize(r, r); p.bl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, -pb)
    p.br:SetSize(r, r); p.br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, -pb)

    p.t:SetPoint("TOPLEFT", p.tl, "TOPRIGHT"); p.t:SetPoint("BOTTOMRIGHT", p.tr, "BOTTOMLEFT")
    p.b:SetPoint("TOPLEFT", p.bl, "TOPRIGHT"); p.b:SetPoint("BOTTOMRIGHT", p.br, "BOTTOMLEFT")
    p.l:SetPoint("TOPLEFT", p.tl, "BOTTOMLEFT"); p.l:SetPoint("BOTTOMRIGHT", p.bl, "TOPRIGHT")
    p.r:SetPoint("TOPLEFT", p.tr, "BOTTOMLEFT"); p.r:SetPoint("BOTTOMRIGHT", p.br, "TOPRIGHT")
    p.c:SetPoint("TOPLEFT", p.tl, "BOTTOMRIGHT"); p.c:SetPoint("BOTTOMRIGHT", p.br, "TOPLEFT")
    return p
end

local function tintSlice(p, r, g, b, a)
    local show = a and a > 0.001
    for _, t in pairs(p) do
        if show then
            t:SetVertexColor(r, g, b, a)
            t:Show()
        else
            t:Hide()
        end
    end
end

function addon.CreateRoundedPanel(parent, radius, insetX, insetY)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetFrameLevel(math.max(0, parent:GetFrameLevel() - 1))
    local ix, iy = insetX or 0, insetY or 0
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", ix, -iy)
    holder:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -ix, iy)
    local r = radius or 5
    local shadow = buildNineSlice(holder, "BACKGROUND", ROUND_BG, r, 0, 2)
    local fill = buildNineSlice(holder, "BORDER", ROUND_BG, r, 0, 0)
    local border = buildNineSlice(holder, "ARTWORK", ROUND_BD, r, 0, 0)
    tintSlice(shadow, 0, 0, 0, 0)
    tintSlice(fill, 0, 0, 0, 0)
    tintSlice(border, 1, 1, 1, 0)
    function holder:SetFillColor(cr, cg, cb, ca) tintSlice(fill, cr, cg, cb, ca) end
    function holder:SetBorderColor(cr, cg, cb, ca) tintSlice(border, cr, cg, cb, ca) end
    function holder:SetShadowAlpha(sa) tintSlice(shadow, 0, 0, 0, sa) end
    return holder
end

-- Rounded panel behind the chat box, matching the 3px inset so it lines up flush with typing box and footer.
chatAnchor._drakeishPanel = addon.CreateRoundedPanel(chatAnchor, 6, 3, 3)
chatAnchor:SetBackdropColor(0, 0, 0, 0)
chatAnchor:SetBackdropBorderColor(0, 0, 0, 0)
-- Keep the positioning frame alive when locked. The integrated layout editor
-- supplies its mouse handle; hiding this frame used to move the status footer.
chatAnchor:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",16,40)
chatAnchor:Show()

-- Register slash command AFTER everything is loaded
SLASH_MINIMALCHAT1 = "/chatanchor"
SlashCmdList["MINIMALCHAT"] = function()
    if addon.Layout then addon.Layout:SetEditing(not addon.Layout.editing) end
end

local chromeStyled = false
local applyingView = false
local applyingGeometry = false
local geometryPending = {}
local geometryDriver = CreateFrame("Frame", "DrakeishUIChatPlacement")

-- Fully hide UI chrome elements (once)
local function kill(frame)
    if not frame or frame.drakeishKilled then return end
    frame.drakeishKilled = true
    frame:Hide()
    frame.Show = function() end
    frame:SetAlpha(0)
    frame:SetScale(0.001)
    frame:SetParent(chatAnchor)
end

local function GetCombatLogFrame()
    return _G.ChatFrame2 or _G.COMBATLOG
end

local function GetActiveChatFrame()
    if MinimalChatDB.view == "combat" then
        return GetCombatLogFrame() or ChatFrame1
    end
    return ChatFrame1
end

local function ApplyChatGeometry(chat)
    applyingGeometry = true
    chat:ClearAllPoints()
    local inset = addon.ChatOptions and addon.ChatOptions:GetInset() or 0
    chat:SetPoint("BOTTOMLEFT", chatAnchor, "BOTTOMLEFT", inset, inset)
    chat:SetScale(chatAnchor:GetScale())
    chat:SetSize(math.max(1, chatAnchor:GetWidth() - 2 * inset),
        math.max(1, chatAnchor:GetHeight() - 2 * inset))
    -- Docked secondary windows cannot accept SetUserPlaced in the native API.
    -- Their geometry still follows our anchor; the stock dock owns their flags.
    if chat:IsMovable() or chat:IsResizable() then
        chat:SetUserPlaced(false)
    end
    applyingGeometry = false
end

local function QueueChatGeometry(chat)
    if applyingGeometry or geometryPending[chat] then return end
    geometryPending[chat] = true
    geometryDriver:SetScript("OnUpdate", function(self)
        self:SetScript("OnUpdate", nil)
        for frame in pairs(geometryPending) do
            geometryPending[frame] = nil
            ApplyChatGeometry(frame)
        end
    end)
end

local function PlaceChatFrame(chat)
    if not chat then return end
    ApplyChatGeometry(chat)
    if chat._drakeishGeometryOwned then return end
    chat._drakeishGeometryOwned = true
    -- Preserve the stock movement capabilities: its primary-window restore
    -- calls SetUserPlaced even while locked. The anchor and hidden chat chrome
    -- own movement here; changing both flags breaks that restore contract.
    chat:EnableMouse(true)
    chat:EnableMouseWheel(true)
    -- Stock chat windows do not take the mouse, so their whole-window title region never
    -- fires. With the mouse on, dragging the text would pull the window away from its
    -- anchor, so move that region far off screen. Only Move UI repositions chat here.
    if chat.CreateTitleRegion then
        local region = chat:CreateTitleRegion()
        if region then
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", chat, "TOPLEFT", -10000, 10000)
            region:SetSize(1, 1)
        end
    end
    if chat.SetHyperlinksEnabled then chat:SetHyperlinksEnabled(true) end
    chat:SetClampedToScreen(false)
    chat:SetJustifyH("LEFT")
    -- Stock dock changes can make several writes in one call. Restore only the
    -- geometry, once after the call completes, without changing the active tab.
    for _, method in ipairs({"ClearAllPoints", "SetPoint", "SetAllPoints", "SetSize",
        "SetWidth", "SetHeight", "SetScale", "SetUserPlaced"}) do
        hooksecurefunc(chat, method, QueueChatGeometry)
    end
end

-- The typing line sits above the chat, with the stock input border removed.
-- Combat log uses its own edit box, which Blizzard anchors to the bottom and
-- paints with UI-ChatInputBorder. Put every box on the same spot and strip it.
local EDITBOX_BORDERS = { "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }

-- GetRegions also returns the box's own cursor and selection textures, so only
-- the border art may be cleared there.
local function IsEditBoxBorder(region)
    local path = region.GetTexture and region:GetTexture()
    return type(path) == "string" and path:lower():find("chatinputborder", 1, true) ~= nil
end

local function StripEditBoxTextures(editBox)
    if not editBox then return end
    local name = editBox.GetName and editBox:GetName()
    if name then
        for _, suffix in ipairs(EDITBOX_BORDERS) do
            local tex = _G[name .. suffix]
            if tex then
                tex:SetTexture(nil)
                tex:Hide()
                tex.Show = function() end
            end
        end
    end
    for i = 1, select("#", editBox:GetRegions()) do
        local region = select(i, editBox:GetRegions())
        if region and region.GetObjectType and region:GetObjectType() == "Texture" and IsEditBoxBorder(region) then
            region:SetTexture(nil)
            region:Hide()
        end
    end
end

local function StyleEditBoxBackdrop(editBox)
    if not editBox._drakeishBackdropStyled then
        editBox._drakeishBackdropStyled = true
        editBox._drakeishPanel = addon.CreateRoundedPanel(editBox, 5, 0, 0)
    end
    local alpha = 0.88
    local r, g, b = 0.05, 0.045, 0.04
    local S = addon.Settings
    if S and S:IsReady() then
        local a = S:Get("chat.editOpacity")
        if type(a) == "number" then alpha = a end
    end
    editBox._drakeishPanel:SetFillColor(r, g, b, alpha)
    editBox._drakeishPanel:SetBorderColor(0.45, 0.38, 0.26, alpha > 0 and math.min(1, alpha + 0.12) or 0)
    editBox._drakeishPanel:SetShadowAlpha(alpha * 0.48)
end

local function PlaceEditBox(editBox)
    if not editBox then return end
    if not editBox._drakeishStripped then
        editBox._drakeishStripped = true
        StripEditBoxTextures(editBox)
    end
    StyleEditBoxBackdrop(editBox)
    editBox:SetScale(chatAnchor:GetScale())
    editBox:SetHeight(24)
    editBox:SetWidth(math.max(1, chatAnchor:GetWidth() - 6))
    editBox:ClearAllPoints()
    editBox:SetPoint("BOTTOMLEFT", chatAnchor, "TOPLEFT", 3, -1)
    editBox:SetPoint("BOTTOMRIGHT", chatAnchor, "TOPRIGHT", -3, -1)
    if not editBox._drakeishPlaced then
        editBox._drakeishPlaced = true
        editBox:HookScript("OnShow", function(self)
            PlaceEditBox(self)
        end)
    end
end

local function PlaceAllChatEditBoxes()
    local count = NUM_CHAT_WINDOWS or 10
    for i = 1, count do
        PlaceEditBox(_G["ChatFrame" .. i .. "EditBox"])
    end
end
addon.RefreshChatEditBox = PlaceAllChatEditBoxes

local function StyleChatChromeOnce()
    if chromeStyled then return end
    chromeStyled = true

    kill(ChatFrameMenuButton)
    kill(QuickJoinToastButton)
    kill(ChatFrameChannelButton)
    kill(ChatFrameToggleVoiceDeafenButton)
    kill(ChatFrameToggleVoiceMuteButton)
    kill(FriendsMicroButton)
    kill(CombatLogQuickButtonFrame)
    kill(CombatLogQuickButtonFrame_Custom)

    for i = 1, NUM_CHAT_WINDOWS do
        kill(_G["ChatFrame"..i.."Tab"])
        kill(_G["ChatFrame"..i.."ScrollBar"])
        kill(_G["ChatFrame"..i.."UpButton"])
        kill(_G["ChatFrame"..i.."DownButton"])
        kill(_G["ChatFrame"..i.."ButtonFrame"])

        local chat = _G["ChatFrame"..i]
        if chat then
            for _, region in ipairs({chat:GetRegions()}) do
                if region.GetTexture and region:GetTexture() then
                    region:SetTexture(nil)
                end
            end
        end
    end

    local editBox = ChatFrame1EditBox
    if editBox then
        for i = 1, select("#", editBox:GetRegions()) do
            local region = select(i, editBox:GetRegions())
            if IsEditBoxBorder(region) then
                region:SetTexture(nil)
            end
        end
    end
end

-- Lightweight show/hide only — never call from OnShow of the frames it toggles
local function ApplyChatView()
    if applyingView then return end
    applyingView = true

    local combat = GetCombatLogFrame()
    local hidden = (chat_state == 1)
    local wantCombat = (MinimalChatDB.view == "combat")

    if hidden then
        if ChatFrame1 then ChatFrame1:Hide() end
        if combat then combat:Hide() end
        if ChatFrame1EditBox then ChatFrame1EditBox:Hide() end
        if _G.UnifiedInfoFrame then _G.UnifiedInfoFrame:Hide() end
        applyingView = false
        return
    end

    if wantCombat and combat then
        -- Prefer Blizzard dock select so combat log stays the active window
        if FCF_SelectDockFrame then
            pcall(FCF_SelectDockFrame, combat)
        end
        if ChatFrame1 then ChatFrame1:Hide() end
        PlaceChatFrame(combat)
        combat:SetAlpha(1)
        combat:Show()
    else
        if FCF_SelectDockFrame and ChatFrame1 then
            pcall(FCF_SelectDockFrame, ChatFrame1)
        end
        if combat then combat:Hide() end
        PlaceChatFrame(ChatFrame1)
        ChatFrame1:SetAlpha(1)
        ChatFrame1:Show()
    end

    if _G.UnifiedInfoFrame then
        _G.UnifiedInfoFrame:Show()
    end

    PlaceAllChatEditBoxes()
    applyingView = false
end

_G.DrakeishUI_ApplyChatView = ApplyChatView
_G.DrakeishUI_SetChatView = function(view)
    if view ~= "combat" then view = "chat" end
    MinimalChatDB.view = view
    ApplyChatView()
end
_G.DrakeishUI_ToggleChatView = function()
    if MinimalChatDB.view == "combat" then
        MinimalChatDB.view = "chat"
    else
        MinimalChatDB.view = "combat"
    end
    ApplyChatView()
    return MinimalChatDB.view
end

-- One-shot layout (position + chrome). Safe to call a few times at login.
local function ApplyChatPositioning()
    local chat = ChatFrame1
    local editBox = ChatFrame1EditBox
    if not chat or not editBox then return end

    if addon.Layout then
        local db=addon.Layout:DB()
        local width,height=UIParent:GetWidth(),UIParent:GetHeight()
        if width>0 and height>0 and type(db.bars.MinimalChatAnchor)~="table" then
            local function valid(v) return type(v)=="number" and v==v and math.abs(v)<100000 end
            local x=valid(MinimalChatDB.x) and MinimalChatDB.x or 16
            local y=valid(MinimalChatDB.y) and MinimalChatDB.y or 40
            db.bars.MinimalChatAnchor={x=(x+150)/width,y=(y+50)/height,scale=1}
            MinimalChatDB.x=nil;MinimalChatDB.y=nil
        end
        if addon.Layout.entries.MinimalChatAnchor then addon.Layout:ApplyBar(chatAnchor)
        else addon.Layout:RefreshBars() end
    end

    StyleChatChromeOnce()
    PlaceChatFrame(ChatFrame1)
    PlaceChatFrame(GetCombatLogFrame())

    PlaceAllChatEditBoxes()

    ApplyChatView()
end

-- Bars and chat frames are siblings under UIParent, so an anchor scale does
-- not automatically resize the chat or its edit boxes.
chatAnchor._drakeishLayoutChanged=function()
    PlaceChatFrame(ChatFrame1);PlaceChatFrame(GetCombatLogFrame());PlaceAllChatEditBoxes()
    if _G.DrakeishUI_PositionChatInfo then _G.DrakeishUI_PositionChatInfo() end
end

f:SetScript("OnEvent", ApplyChatPositioning)

local chatToggleButton
local chatViewButton
do
	chatToggleButton = CreateFrame('CheckButton', 'chattoggle', UIParent)
	chatToggleButton:SetSize(10, 14)
	chatToggleButton:SetPoint("LEFT", chatAnchor, "TOPLEFT", 2, 17)
	chatToggleButton:SetAlpha(0.3)
	chatToggleButton:SetFrameStrata('HIGH')
	chatToggleButton:SetFrameLevel(100)
	chatToggleButton:SetNormalTexture''
	chatToggleButton:SetPushedTexture''
	chatToggleButton:SetHighlightTexture''
	chatToggleButton:RegisterForClicks('LeftButtonUp')
	chatToggleButton:EnableMouse(true)

	local normal = chatToggleButton:GetNormalTexture()
	normal:set_atlas('bag-arrow-2x')

	local pushed = chatToggleButton:GetPushedTexture()
	pushed:set_atlas('bag-arrow-2x')

	local highlight = chatToggleButton:GetHighlightTexture()
	highlight:set_atlas('bag-arrow-2x')
	highlight:SetAlpha(.4)
	highlight:SetBlendMode('ADD')

	-- Chat / Combat Log switcher (WotLK gossip icons: bubble + battlemaster swords)
	chatViewButton = CreateFrame('Button', 'DrakeishUI_ChatViewToggle', UIParent)
	chatViewButton:SetSize(18, 18)
	chatViewButton:SetPoint("LEFT", chatToggleButton, "RIGHT", 6, 0)
	chatViewButton:SetAlpha(0.3) -- match arrow / swords idle transparency
	chatViewButton:SetFrameStrata('TOOLTIP')
	chatViewButton:SetFrameLevel(200)
	chatViewButton:EnableMouse(true)
	chatViewButton:RegisterForClicks('AnyUp')

	local viewIcon = chatViewButton:CreateTexture(nil, 'OVERLAY')
	viewIcon:SetPoint('CENTER', chatViewButton, 'CENTER', 0, 0)
	viewIcon:SetSize(18, 18)
	chatViewButton.icon = viewIcon

	-- These paths exist in 3.3.5 (ChatBubbleGossipIcon does not)
	local CHAT_ICON = "Interface\\GossipFrame\\GossipGossipIcon"
	local COMBAT_ICON = "Interface\\GossipFrame\\BattleMasterGossipIcon"

	local function UpdateChatViewButtonVisibility()
		if chat_state == 1 then
			chatViewButton:Hide()
		else
			chatViewButton:Show()
		end
	end

	local function UpdateChatViewButtonIcon()
		-- Icon is the view the click switches TO, not the one on screen.
		if MinimalChatDB.view == "combat" then
			viewIcon:SetTexture(CHAT_ICON)
			-- Bubble: rotate 180°
			viewIcon:SetTexCoord(1, 0, 1, 0)
			viewIcon:SetVertexColor(1, 1, 1, 0.65)
			chatViewButton:SetAlpha(0.22)
		else
			viewIcon:SetTexture(COMBAT_ICON)
			-- Swords: normal orientation
			viewIcon:SetTexCoord(0, 1, 0, 1)
			viewIcon:SetVertexColor(1, 1, 1, 1)
			chatViewButton:SetAlpha(0.3)
		end
		viewIcon:Show()
		UpdateChatViewButtonVisibility()
	end

	chatViewButton:SetScript('OnClick', function(self, button)
		if MinimalChatDB.view == "combat" then
			MinimalChatDB.view = "chat"
		else
			MinimalChatDB.view = "combat"
		end
		UpdateChatViewButtonIcon()
		ApplyChatView()
	end)

	chatViewButton:SetScript("OnEnter", function(self)
		self:SetAlpha(1.0)
		viewIcon:SetVertexColor(1, 1, 1, 1)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if MinimalChatDB.view == "combat" then
			GameTooltip:SetText("Chat")
			GameTooltip:AddLine("Click to switch to Chat.", 1, 1, 1, true)
		else
			GameTooltip:SetText("Combat Log")
			GameTooltip:AddLine("Click to switch to Combat Log.", 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	chatViewButton:SetScript("OnLeave", function(self)
		UpdateChatViewButtonIcon()
		GameTooltip:Hide()
	end)

	UpdateChatViewButtonIcon()
	
	chatToggleButton:SetScript('OnClick',function(self)
		local checked = self:GetChecked();
		if checked then
			normal:set_atlas('bag-arrow-invert-2x')
			pushed:set_atlas('bag-arrow-invert-2x')
			highlight:set_atlas('bag-arrow-invert-2x')
			chat_state = 1
			ApplyChatView()
			UpdateChatViewButtonVisibility()
			if ChatFrame1EditBox then ChatFrame1EditBox:Hide() end
			if _G.UnifiedInfoFrame then
				_G.UnifiedInfoFrame:Hide()
			end
		else
			normal:set_atlas('bag-arrow-2x')
			pushed:set_atlas('bag-arrow-2x')
			highlight:set_atlas('bag-arrow-2x')
			chat_state = 0
			ApplyChatView()
			UpdateChatViewButtonVisibility()
			if _G.UnifiedInfoFrame then
				_G.UnifiedInfoFrame:Show()
			end
		end
	end)
	
	chatToggleButton:SetScript("OnEnter", function(self)
		self:SetAlpha(1.0)
	end)
	chatToggleButton:SetScript("OnLeave", function(self)
		self:SetAlpha(0.3)
	end)
	
	local initTimer = CreateFrame("Frame")
	initTimer:SetScript("OnUpdate", function(self, delta)
		self.elapsed = (self.elapsed or 0) + delta
		if self.elapsed >= 0.1 then
			self:SetScript("OnUpdate", nil)
			if not chat_state then chat_state = 0 end
			UpdateChatViewButtonIcon()
			if chat_state == 1 then
				if ChatFrame1EditBox then ChatFrame1EditBox:Hide() end
				if _G.UnifiedInfoFrame then
					_G.UnifiedInfoFrame:Hide()
				end
				normal:set_atlas('bag-arrow-invert-2x')
				pushed:set_atlas('bag-arrow-invert-2x')
				highlight:set_atlas('bag-arrow-invert-2x')
				chatToggleButton:SetChecked(1)
			else
				if _G.UnifiedInfoFrame then
					_G.UnifiedInfoFrame:Show()
				end
				normal:set_atlas('bag-arrow-2x')
				pushed:set_atlas('bag-arrow-2x')
				highlight:set_atlas('bag-arrow-2x')
				chatToggleButton:SetChecked(nil)
			end
			ApplyChatView()
			UpdateChatViewButtonVisibility()
		end
	end)
end

-- Screen-message positions are owned by native_notifications.lua and its
-- per-character settings, rather than an unconditional raise at login.
