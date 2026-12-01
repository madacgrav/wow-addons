local ADDON, RUK = ...
-- Lock window: Route / Boxes / Chests tabs. Skin + MakeMovable like Settings.lua; PanelTemplates tabs like
-- BusinessCard/Panel.lua; fixed row pools like WarlockUtilityKit/Board.lua (tables are small, no scroll).
local win
local W, ROW, MAXROWS = 440, 22, 20 -- ponytail: 20-row cap, add a scroll box if the seed outgrows it
local TABS = { "Route", "Boxes", "Chests" }

local function Row(i)
  local r = CreateFrame("Button", nil, win); r:SetSize(W - 24, ROW); r:SetPoint("TOPLEFT", 12, -34 - (i - 1) * ROW)
  r:RegisterForClicks("LeftButtonUp")
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT")
  r.a = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.a:SetPoint("LEFT", 24, 0); r.a:SetWidth(34); r.a:SetJustifyH("LEFT")
  r.b = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.b:SetPoint("LEFT", 62, 0); r.b:SetWidth(W - 210)
  r.b:SetJustifyH("LEFT"); r.b:SetWordWrap(false)
  r.c = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.c:SetPoint("RIGHT", -4, 0); r.c:SetJustifyH("RIGHT")
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  return r
end

local function Bind(r, icon, a, b, c, onClick, tip)
  r.icon:SetTexture(icon); r.icon:SetDesaturated(false); r.a:SetText(a); r.b:SetText(b); r.c:SetText(c or "")
  r:SetScript("OnClick", onClick)
  if tip then RUK.AttachTooltip(r, tip) else r:SetScript("OnEnter", nil); r:SetScript("OnLeave", nil) end
  r:Show()
end

local function SpotText(spots)
  local t = {}
  for i, s in ipairs(spots) do
    t[i] = (s.busy and "|cffff6040" or (i == 1 and "|cffffffff" or "|cffaaaaaa")) .. s.spot.name .. "|r"
  end
  return table.concat(t, ", ")
end

local function MapName(map) local i = map and C_Map.GetMapInfo(map); return i and i.name or "?" end

local RENDER = {
  function() -- Route
    for i, r in ipairs(RUK.RouteRows(RUK.DATA.route, RUK.skill and RUK.skill.level, RUK.busy, GetTime())) do
      local first = r.spots[1].spot
      Bind(win.rows[i], "Interface\\Icons\\INV_Misc_Lockbox_1", tostring(r.req), SpotText(r.spots), r.current and "you" or "",
        function()
          if IsAltKeyDown() then RUK.ToggleBusy(first.key) else RUK.Waypoint(first.map, first.x, first.y) end
        end,
        function()
          GameTooltip:AddLine("Click: waypoint to " .. first.name)
          GameTooltip:AddLine("Alt-click: mark busy", 0.7, 0.7, 0.7)
        end)
      win.rows[i].icon:SetDesaturated(not r.current)
    end
    return #RUK.DATA.route
  end,
  function() -- Boxes
    local rows = RUK.BoxRows(RUK.DATA.lockboxes, RUK.db.lockReq, RUK.counts or {})
    for i, r in ipairs(rows) do
      if i > MAXROWS then break end
      local name = C_Item.GetItemNameByID(r.id) or ("item " .. r.id)
      Bind(win.rows[i], C_Item.GetItemIconByID(r.id), tostring(r.req), name,
        (r.count > 0 and (r.count .. " in bags · ") or "") .. (r.src == "tooltip" and "|cff40ff40tooltip|r" or "|cffaaaaaaClassic|r"),
        nil, function() GameTooltip:SetItemByID(r.id) end)
    end
    return math.min(#rows, MAXROWS)
  end,
  function() -- Chests
    local rows = RUK.ChestRows(RUK.pins or {}, RUK.db.chests)
    for i, r in ipairs(rows) do
      if i > MAXROWS then break end
      Bind(win.rows[i], "Interface\\Icons\\INV_Box_02", tostring(r.req), r.name .. " · " .. MapName(r.map),
        r.confirmed .. "/" .. r.pins .. " confirmed", nil, nil)
    end
    return math.min(#rows, MAXROWS)
  end,
}

local function Build()
  win = CreateFrame("Frame", "RUKLock", UIParent, "BackdropTemplate")
  win:SetSize(W, 34 + MAXROWS * ROW + 12); win:SetFrameStrata("DIALOG")
  RUK.Skin(win, "Lockpicking", { close = true })
  RUK.MakeMovable(win, "lock", -260, 0, true)
  tinsert(UISpecialFrames, "RUKLock") -- Escape closes it
  win.rows = {}
  for i = 1, MAXROWS do win.rows[i] = Row(i) end
  for i, label in ipairs(TABS) do
    local t = CreateFrame("Button", "RUKLockTab" .. i, win, "PanelTabButtonTemplate")
    t:SetText(label); t:SetID(i)
    if i == 1 then t:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 8, 2)
    else t:SetPoint("LEFT", _G["RUKLockTab" .. (i - 1)], "RIGHT", -14, 0) end
    t:SetScript("OnClick", function() RUK.db.lockTab = i; win:Sync() end)
    PanelTemplates_TabResize(t, 0)
  end
  PanelTemplates_SetNumTabs(win, #TABS)
  function win:Sync()
    if not RENDER[RUK.db.lockTab] then RUK.db.lockTab = 1 end
    PanelTemplates_SetTab(win, RUK.db.lockTab)
    local n = RENDER[RUK.db.lockTab]()
    for i = n + 1, MAXROWS do win.rows[i]:Hide() end
  end
  win:HookScript("OnShow", win.Sync) -- HookScript: keeps the skin's fade-in
  win:Hide()
end

function RUK.ToggleLock()
  if not win then Build() end
  win:SetShown(not win:IsShown())
end
-- live while open: busy, skill, confirmations and bag counts
table.insert(RUK.refreshers, function() if win and win:IsShown() then win:Sync() end end)
