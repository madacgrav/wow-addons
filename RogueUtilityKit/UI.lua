local ADDON, RUK = ...
-- ring frame (core badge + text lines) and the plain coat alert; helpers copied from WarlockUtilityKit/UI.lua

-- key binding labels for Bindings.xml (CLICK bindings onto the secure orbit buttons)
BINDING_HEADER_RUK = "Rogue Utility Kit"
_G["BINDING_NAME_CLICK RUKCoat_mh:LeftButton"] = "Coat main hand"
_G["BINDING_NAME_CLICK RUKCoat_oh:LeftButton"] = "Coat off hand"
_G["BINDING_NAME_CLICK RUKLockbox:LeftButton"] = "Pick lockbox"
_G["BINDING_NAME_CLICK RUKTea:LeftButton"] = "Thistle Tea"
_G["BINDING_NAME_CLICK RUKPoisons:LeftButton"] = "Open Poisons"

-- rogue window theme: near-black body, gold edge + accents, dark gold title bar (copied from WarlockUtilityKit/UI.lua)
local WHITE = "Interface\\Buttons\\WHITE8x8"
RUK.THEME = {
  bg = { 0.05, 0.05, 0.04, 0.94 }, edge = { 1, 0.82, 0, 0.9 },
  bar = { 0.3, 0.25, 0.05, 1 }, barEnd = { 0.08, 0.07, 0.02, 1 },
  accent = { 1, 0.82, 0 }, text = { 0.92, 0.9, 0.8 },
  btn = { 0.15, 0.13, 0.05, 0.95 },
}

-- two-colour gradient with a flat fallback; colours are {r,g,b,a}
local function Gradient(t, orient, from, to)
  t:SetColorTexture(1, 1, 1, 1)
  if t.SetGradient and CreateColor then t:SetGradient(orient, CreateColor(unpack(from)), CreateColor(unpack(to)))
  else t:SetVertexColor(unpack(to)) end
end

local function Pulse(region, from, to, secs)
  local ag = region:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(from); a:SetToAlpha(to); a:SetDuration(secs)
  ag:Play()
  return ag
end

-- f must inherit BackdropTemplate and already be sized; opts = { close, swirl }; returns the title FontString
function RUK.Skin(f, title, opts)
  local T, A = RUK.THEME, RUK.THEME.accent
  opts = opts or {}
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  f:SetBackdropColor(unpack(T.bg)); f:SetBackdropBorderColor(unpack(T.edge))
  -- depth: warm haze at the top fading to black
  local shade = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  shade:SetPoint("TOPLEFT", 1, -1); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  Gradient(shade, "VERTICAL", { 0, 0, 0, 0.45 }, { 0.25, 0.2, 0.05, 0.45 })
  -- optional slow swirl behind the content
  if opts.swirl then
    local d = math.min(f:GetWidth(), f:GetHeight()) * 0.85
    local s = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    s:SetSize(d, d); s:SetPoint("CENTER", 0, -10)
    s:SetTexture("Interface\\Icons\\Spell_Shadow_Twilight"); s:SetBlendMode("ADD"); s:SetAlpha(0.13)
    local m = f:CreateMaskTexture(); m:SetAllPoints(s)
    m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    s:AddMaskTexture(m)
    local turn = s:CreateAnimationGroup(); turn:SetLooping("REPEAT")
    local rot = turn:CreateAnimation("Rotation"); rot:SetDegrees(-360); rot:SetDuration(120)
    turn:Play()
  end
  -- soft gold halo outside the edge, breathing
  local halo = CreateFrame("Frame", nil, f, "BackdropTemplate")
  halo:SetPoint("TOPLEFT", -4, 4); halo:SetPoint("BOTTOMRIGHT", 4, -4)
  halo:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  halo:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
  halo:SetBackdropBorderColor(A[1], A[2], A[3], 0.8)
  Pulse(halo, 0.25, 0.9, 1.8)
  -- title bar + gold underline
  local bar = f:CreateTexture(nil, "ARTWORK")
  bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(22)
  Gradient(bar, "HORIZONTAL", T.bar, T.barEnd)
  local line = f:CreateTexture(nil, "ARTWORK", nil, 1)
  line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT"); line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT"); line:SetHeight(1)
  Gradient(line, "HORIZONTAL", { A[1], A[2], A[3], 1 }, { A[1], A[2], A[3], 0.05 })
  -- rogue icon with a gold heartbeat
  local icon = f:CreateTexture(nil, "OVERLAY", nil, 2)
  icon:SetSize(16, 16); icon:SetPoint("LEFT", bar, "LEFT", 5, 0)
  icon:SetTexture("Interface\\Icons\\Ability_Rogue_DualWeild"); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local glow = f:CreateTexture(nil, "OVERLAY", nil, 1)
  glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.82, 0); glow:SetSize(36, 36); glow:SetPoint("CENTER", icon)
  Pulse(glow, 0.2, 0.85, 1.2)
  local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetPoint("LEFT", icon, "RIGHT", 6, 0); text:SetTextColor(unpack(A)); text:SetText(title)
  text:SetShadowColor(0.3, 0.2, 0, 1); text:SetShadowOffset(1, -1)
  if opts.close then
    local c = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    c:SetSize(24, 24); c:SetPoint("TOPRIGHT", 0, 0)
  end
  -- quick fade-in whenever the window opens
  local fade = f:CreateAnimationGroup()
  local fa = fade:CreateAnimation("Alpha"); fa:SetFromAlpha(0); fa:SetToAlpha(1); fa:SetDuration(0.18)
  f:HookScript("OnShow", function() fade:Play() end)
  f.titleBar, f.titleText = bar, text
  return text
end

-- gold line fading to the right
function RUK.Divider(parent, x, y, width)
  local A = RUK.THEME.accent
  local u = parent:CreateTexture(nil, "ARTWORK")
  u:SetPoint("TOPLEFT", x, y); u:SetSize(width, 1)
  Gradient(u, "HORIZONTAL", { A[1], A[2], A[3], 0.7 }, { A[1], A[2], A[3], 0 })
  return u
end

-- section/column label; width adds a divider under it
function RUK.Header(parent, text, x, y, width)
  local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  h:SetPoint("TOPLEFT", x, y); h:SetTextColor(unpack(RUK.THEME.accent)); h:SetText(text)
  h:SetShadowColor(0, 0, 0, 1); h:SetShadowOffset(1, -1)
  if width then RUK.Divider(parent, x, y - 13, width) end
  return h
end

-- themed push button: dark gold, gold edge that lights up on hover
function RUK.Button(parent, label, width, onClick)
  local T, A = RUK.THEME, RUK.THEME.accent
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(width, 22)
  b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  b:SetBackdropColor(unpack(T.btn)); b:SetBackdropBorderColor(A[1], A[2], A[3], 0.55)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetBlendMode("ADD")
  Gradient(hl, "VERTICAL", { A[1], A[2], A[3], 0.04 }, { A[1], A[2], A[3], 0.28 })
  b:SetNormalFontObject("GameFontHighlightSmall"); b:SetText(label)
  local fs = b:GetFontString(); fs:SetTextColor(unpack(T.text))
  b:SetPushedTextOffset(1, -1)
  b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.95, 0.5, 1); fs:SetTextColor(1, 1, 1) end)
  b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(A[1], A[2], A[3], 0.55); fs:SetTextColor(unpack(T.text)) end)
  b:SetScript("OnClick", onClick)
  return b
end

local R, CORE, BTN = 58, 44, 36 -- ring radius, core size, orbit size
RUK.R, RUK.BTN = R, BTN

-- Shift+drag unless locked; free = dialog window (plain drag, ignores the lock, clamped on screen)
function RUK.MakeMovable(f, key, x, y, free)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  if free then f:SetClampedToScreen(true) end
  f:SetScript("OnDragStart", function(self)
    if free or (IsShiftKeyDown() and not RUK.db.locked and not InCombatLockdown()) then self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, px, py = self:GetPoint()
    RUK.db.frames[key] = { p, rp, px, py }
  end)
  local pos = RUK.db.frames[key]
  f:ClearAllPoints()
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", x, y) end
end

-- pulsing gold border on a button; textures only, so safe in combat
function RUK.AddGlow(b)
  local g = b:CreateTexture(nil, "OVERLAY")
  g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); g:SetBlendMode("ADD")
  g:SetVertexColor(1, 0.82, 0); g:SetPoint("CENTER"); g:SetSize(b:GetWidth() * 1.8, b:GetHeight() * 1.8); g:Hide()
  local ag = g:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.15); a:SetToAlpha(1); a:SetDuration(0.6)
  b.glow, b.pulse = g, ag
end

function RUK.SetAlert(b, on)
  on = on and true or false
  if b.alerting == on then return end
  b.alerting = on
  if on then b.glow:Show(); b.pulse:Play() else b.pulse:Stop(); b.glow:Hide() end
end

function RUK.AttachTooltip(b, fill)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); fill(self); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
end

-- circular texture centred on the core (portrait mask cuts it round); same trick as WarlockUtilityKit/UI.lua
local function Disc(f, layer, sub, d)
  local t = f:CreateTexture(nil, layer, nil, sub)
  t:SetPoint("CENTER", 0, 15); t:SetSize(d, d)
  local m = f:CreateMaskTexture(); m:SetAllPoints(t)
  m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  t:AddMaskTexture(m)
  return t
end

-- rim colour: venom green when kitted, orange while a kit check fails
RUK.RIM = { ok = { 0.35, 0.85, 0.25, 0.6 }, fail = { 1, 0.55, 0.15, 0.7 } }

table.insert(RUK.inits, function()
  local size = 2 * (R + BTN / 2) + 8
  local f = CreateFrame("Frame", "RUKRing", UIParent)
  f:SetSize(size, size + 30)
  -- poison circle behind the buttons: green rim, dark venom disc, a slow green swirl
  local d = 2 * R + BTN + 8
  f.rim = Disc(f, "BACKGROUND", 0, d + 6); f.rim:SetColorTexture(unpack(RUK.RIM.ok))
  f.disc = Disc(f, "BACKGROUND", 1, d); f.disc:SetColorTexture(0.02, 0.05, 0.02, 0.8)
  f.swirl = Disc(f, "BORDER", 0, d - 6); f.swirl:SetTexture("Interface\\Icons\\Spell_Nature_NullifyPoison_02")
  f.swirl:SetBlendMode("ADD"); f.swirl:SetAlpha(0.3)
  local turn = f.swirl:CreateAnimationGroup(); turn:SetLooping("REPEAT")
  local rot = turn:CreateAnimation("Rotation"); rot:SetDegrees(-360); rot:SetDuration(120)
  turn:Play()
  f.core = CreateFrame("Button", "RUKCore", f) -- plain button: tooltip and drag only
  f.core:SetSize(CORE, CORE); f.core:SetPoint("CENTER", 0, 15); f.core:SetFrameLevel(f:GetFrameLevel() + 3)
  f.core.icon = f.core:CreateTexture(nil, "ARTWORK"); f.core.icon:SetAllPoints()
  f.core.icon:SetTexture("Interface\\Icons\\Ability_Rogue_DualWeild")
  f.core.count = f.core:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); f.core.count:SetPoint("CENTER")
  RUK.AddGlow(f.core)
  -- dragging the core moves the ring (Shift+drag, out of combat)
  f.core:RegisterForDrag("LeftButton")
  f.core:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
  f.core:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
  f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.line1:SetPoint("BOTTOM", 0, 18)
  f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.line2:SetPoint("BOTTOM", 0, 4)
  -- plain button over line2: Alt-click flags the suggested spot busy; plain click opens the Lock window
  local l2 = CreateFrame("Button", "RUKLine2", f)
  l2:SetPoint("BOTTOM", 0, 0); l2:SetSize(size, 16); l2:RegisterForClicks("LeftButtonUp")
  l2:SetScript("OnClick", function()
    if IsAltKeyDown() then RUK.ToggleBusy() elseif RUK.ToggleLock then RUK.ToggleLock() end
  end)
  RUK.AttachTooltip(l2, function()
    GameTooltip:AddLine("Lockpicking route")
    if RUK.spot then GameTooltip:AddLine(RUK.spot.name, 1, 1, 1) end
    GameTooltip:AddLine("Click: Lock window   Alt-click: spot busy", 0.7, 0.7, 0.7)
  end)
  f.icons = {}
  RUK.ring = f
  RUK.MakeMovable(f, "ring", 0, -200)
  RUK.AttachTooltip(f.core, function() RUK.KitTooltip() end)

  -- alert: plain frame on UIParent (not a ring child), so it can show and hide in combat
  local a = CreateFrame("Frame", "RUKAlert", UIParent)
  a:SetSize(220, 24); a:SetPoint("BOTTOM", f, "TOP", 0, 4)
  a.text = a:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); a.text:SetPoint("CENTER")
  a.text:SetTextColor(1, 0.3, 0.2)
  a.pulse = a:CreateAnimationGroup(); a.pulse:SetLooping("BOUNCE")
  local an = a.pulse:CreateAnimation("Alpha"); an:SetFromAlpha(0.3); an:SetToAlpha(1); an:SetDuration(0.5)
  a:Hide(); RUK.alert = a
end)

function RUK.SetCoatAlert(text)
  local a = RUK.alert
  if not a then return end
  if text then
    a.text:SetText(text)
    if not a:IsShown() then
      a:Show(); a.pulse:Play()
      if RUK.db.sound then PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master") end
    end
  elseif a:IsShown() then a.pulse:Stop(); a:Hide() end
end

-- orbit button on the ring; secure ones take macro/item attributes (set out of combat only)
function RUK.OrbitButton(key, secure)
  local f = RUK.ring
  local b = CreateFrame("Button", "RUK" .. key, f, secure and "SecureActionButtonTemplate" or nil)
  b:SetSize(BTN, BTN); b:SetFrameLevel(f:GetFrameLevel() + 1); RUK.AddGlow(b)
  if secure then b:RegisterForClicks("AnyUp", "AnyDown") end
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  f.icons[key] = b
  return b
end

-- orbit order clockwise from 12; keys without a button are skipped
RUK.ORBIT = { "Coat_mh", "Coat_oh", "Lockbox", "Tea", "Poisons", "Flash" }
function RUK.LayoutRing()
  if InCombatLockdown() then return end
  local keys = {}
  for _, k in ipairs(RUK.ORBIT) do if RUK.ring.icons[k] then keys[#keys + 1] = k end end
  for i, k in ipairs(keys) do
    local x, y = RUK.RingPoint(i, #keys, R, 0)
    local b = RUK.ring.icons[k]
    b:ClearAllPoints(); b:SetPoint("CENTER", RUK.ring.core, "CENTER", x, y)
  end
end

-- kit tooltip on the core: every check, green ok / red failing
function RUK.KitTooltip()
  GameTooltip:AddLine("Rogue Utility Kit")
  if RUK.ring.line1:GetText() and RUK.ring.line1:GetText() ~= "" then GameTooltip:AddLine(RUK.ring.line1:GetText(), 1, 1, 1) end
  for _, e in ipairs(RUK.kit or {}) do
    if e.ok then GameTooltip:AddLine(e.text, 0.4, 1, 0.4) else GameTooltip:AddLine(e.text, 1, 0.3, 0.3) end
  end
  GameTooltip:AddLine("Shift-drag: move   /ruk: settings", 0.7, 0.7, 0.7)
end

local MODS = { alt = IsAltKeyDown, ctrl = IsControlKeyDown, shift = IsShiftKeyDown }
-- hidden until needed; out of combat only (the ring parents secure buttons). Hide() also stops mouse input.
function RUK.ApplyVisibility()
  if not RUK.ring or InCombatLockdown() then return end
  local peekFn = MODS[RUK.db.peek]
  local want = RUK.RingVisible(RUK.kitFails or 0, peekFn and peekFn() or false, RUK.db.always, false, RUK.ring:IsShown())
  if want ~= RUK.ring:IsShown() then RUK.ring:SetShown(want) end
end

-- C_SpellBook.IsSpellKnown per the Forever index; IsPlayerSpell (used by WarlockCombatKit in game) as fallback
local function Known(ids)
  local f = (C_SpellBook and C_SpellBook.IsSpellKnown) or _G.IsPlayerSpell
  if not f then return true end -- no API: check the line rather than hide it
  for _, id in ipairs(ids) do
    local ok, known = pcall(f, id)
    if ok and known and not RUK.Secret(known) then return true end
  end
  return false
end

-- after the coat refresher (registered from an init, so it runs after Coats.lua's refresher)
function RUK.UpdateKit()
  local counts, coats = RUK.counts or {}, RUK.coats or {}
  local grace = RUK.InGrace(GetTime(), RUK.enteredAt, RUK.CONST.graceSec)
  local KS = RUK.DATA.kitSpells
  local list, fails = RUK.KitCheck({
    status = { mh = coats.mh and coats.mh[2] or "unknown", oh = coats.oh and coats.oh[2] or "unknown" },
    counts = counts, pref = RUK.char.pref, teaSeen = RUK.char.teaSeen, skill = RUK.skill,
  }, {
    spare = RUK.db.spare, flash = RUK.db.flash, blinding = RUK.db.blinding, kit = RUK.DATA.kit, poisons = RUK.DATA.poisons,
    known = { flash = Known(KS.flash), blinding = Known(KS.blinding), tools = Known(KS.tools) },
  })
  RUK.kit, RUK.kitFails = list, fails
  local core = RUK.ring.core
  if grace then core.count:SetText(""); core.icon:SetVertexColor(1, 1, 1)
  elseif fails == 0 then core.count:SetText(""); core.icon:SetVertexColor(0.5, 1, 0.5)
  else core.count:SetText(fails); core.icon:SetVertexColor(1, 0.6, 0.2) end
  RUK.SetAlert(core, not grace and fails > 0)
  RUK.ring.rim:SetColorTexture(unpack((not grace and fails > 0) and RUK.RIM.fail or RUK.RIM.ok))
  local icons, K = RUK.ring.icons, RUK.DATA.kit
  local tea, flash = counts[K.tea] or 0, counts[K.flash] or 0
  icons.Tea.count:SetText(tea); icons.Tea.icon:SetDesaturated(tea == 0)
  icons.Flash.count:SetText(flash); icons.Flash.icon:SetDesaturated(flash == 0)
  RUK.ApplyVisibility()
end

table.insert(RUK.inits, function()
  local K = RUK.DATA.kit
  local tea = RUK.OrbitButton("Tea", true)
  tea:SetAttribute("type", "item"); tea:SetAttribute("item", "item:" .. K.tea)
  tea.icon:SetTexture(C_Item.GetItemIconByID(K.tea) or "Interface\\Icons\\INV_Drink_Milk_05")
  RUK.AttachTooltip(tea, function() GameTooltip:SetItemByID(K.tea) end)

  local p = RUK.OrbitButton("Poisons", true)
  p.icon:SetTexture("Interface\\Icons\\Trade_BrewPoison")
  if RUK.CONST.poisonsForm == "cast" then p:SetAttribute("type", "macro"); p:SetAttribute("macrotext", "/cast Poisons")
  else p:SetScript("PostClick", function() C_TradeSkillUI.OpenTradeSkill(RUK.CONST.poisonsSkillLine) end) end
  RUK.AttachTooltip(p, function() GameTooltip:AddLine("Open Poisons") end)

  local fl = RUK.OrbitButton("Flash", false) -- count only, no action
  fl.icon:SetTexture(C_Item.GetItemIconByID(K.flash) or "Interface\\Icons\\INV_Misc_Powder_Purple")
  RUK.AttachTooltip(fl, function() GameTooltip:SetItemByID(K.flash) end)

  local lb = RUK.OrbitButton("Lockbox", true)
  lb:SetAttribute("type", "macro")
  RUK.AttachTooltip(lb, function()
    local box = RUK.pick
    if box then GameTooltip:SetBagItem(box.bag, box.slot) else GameTooltip:AddLine("No lockbox you can open") end
    if RUK.nextReq then GameTooltip:AddLine("Next box needs " .. RUK.nextReq, 0.7, 0.7, 0.7) end
    GameTooltip:AddLine("Click: Pick Lock", 0.4, 1, 0.4)
    if RUK.CONST.pickForm == "cast" then GameTooltip:AddLine("then click the box in your bags", 0.7, 0.7, 0.7) end
  end)

  table.insert(RUK.refreshers, RUK.UpdateKit)
  RUK.On("MODIFIER_STATE_CHANGED", RUK.ApplyVisibility)
end)
