local ADDON, WCK = ...
-- settings window + minimap button; tabs via WCK.settingsTabs
local win
WCK.settingsTabs = {} -- { title, hint, build = function(page, win) }; build pushes its syncs into win.syncs
local ROW = 26

StaticPopupDialogs.WCK_COPY_SPEC = {
  text = "Overwrite Spec %d with a copy of Spec %d?",
  button1 = YES, button2 = NO,
  OnAccept = function() WCK.CopyFromOtherSpec() end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function WCK.Check(parent, label, y, get, onClick, tip)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", 16, y)
  local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("LEFT", cb, "RIGHT", 4, 0); text:SetText(label)
  cb:SetScript("OnClick", function(self) onClick(self:GetChecked()); self:SetChecked(get()) end)
  cb.Sync = function(self) self:SetChecked(get()) end
  if tip then WCK.Tip(cb, label, tip) end
  return cb
end

-- Rotation rule editor: pooled rows over WCK.spec.rules
-- ponytail: 10 rules max, add a ScrollBox if users want more
local MAX_RULES = 10
-- one submenu per spellbook tab; radios inside
local function SpellMenu(root, isChecked, pick)
  for _, tab in ipairs(WCK.spellTabs) do
    local sub = root:CreateButton(tab.name)
    for _, name in ipairs(tab.spells) do
      sub:CreateRadio(name, function() return isChecked(name) end, function() pick(name) end)
    end
  end
end

table.insert(WCK.settingsTabs, { title = "General", hint = "Panel, nameplate and alert options.", build = function(page, win)
  local y = -22
  local function Group(name) WCK.Header(page, name, 16, y, 428); y = y - 20 end
  local function Add(label, get, set, tip)
    table.insert(win.syncs, WCK.Check(page, label, y, get, set, tip)); y = y - ROW
  end
  Group("DISPLAY")
  Add("Show panel", function() return WCK.db.shown end,
    function(on) WCK.db.shown = on; WCK.Refresh() end, "Summoning-circle panel with your enemy bands.")
  Add("Show rotation buttons", function() return WCK.db.showBar end,
    function(on) WCK.db.showBar = on; WCK.Refresh()
      if InCombatLockdown() then WCK.Print("rotation bar change applies after combat") end end,
    "Spell buttons docked right of the panel. Applies after combat.")
  Add("Lock panel (no Shift+drag)", function() return WCK.db.locked end,
    function(on) WCK.db.locked = on end, "Stops Shift+drag moving the panel and bar.")
  y = y - 8; Group("NAMEPLATES")
  Add("Mark CC'd mobs on nameplates (open world)", function() return WCK.db.plateMarker end,
    function(on) WCK.db.plateMarker = on; WCK.Refresh() end, "Fear icon above the nameplate of each mob you CC'd. Open world only.")
  y = y - 8; Group("ALERTS")
  Add("Proc alerts (Nightfall)", function() return WCK.db.procAlerts end,
    function(on) WCK.db.procAlerts = on; WCK.Refresh() end, "Flash when Nightfall makes Shadow Bolt instant.")
  Add("Proc sound", function() return WCK.db.procSound end,
    function(on) WCK.db.procSound = on end, "Play a sound with the proc alert.")
  local reset = WCK.Button(page, "Reset positions", 130, function()
    wipe(WCK.db.frames); WCK.Print("positions reset - /reload to apply") end)
  reset:SetPoint("BOTTOMLEFT", 16, 16)
  WCK.Tip(reset, "Reset positions", "Recentre panel, bar and this window. /reload to apply.")
end })

table.insert(WCK.settingsTabs, { title = "Rotation", hint = "First matching rule lights the core button.", build = function(page, win)
  local y = -22
  local rows = {}
  local function Changed() win:Sync(); WCK.Refresh() end -- all syncs: the alt-click rows follow the bar spells
  for i = 1, MAX_RULES do
    local r = CreateFrame("Frame", nil, page); r:SetSize(428, 24); r:SetPoint("TOPLEFT", 14, y - (i - 1) * ROW)
    r.num = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); r.num:SetPoint("LEFT", 0, 0); r.num:SetText(i .. ".")
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 14, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.spell = CreateFrame("DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    r.spell:SetWidth(120); r.spell:SetPoint("LEFT", 38, 0)
    r.spell:SetupMenu(function(_, root)
      SpellMenu(root, function(name) return WCK.spec.rules[i] and WCK.spec.rules[i].spell == name end,
        function(name) WCK.spec.rules[i].spell = name; Changed() end)
    end)
    r.cond = CreateFrame("DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    r.cond:SetWidth(150); r.cond:SetPoint("LEFT", r.spell, "RIGHT", 4, 0)
    r.cond:SetupMenu(function(_, root)
      for _, c in ipairs(WCK.DATA.conds) do
        if c ~= "usable" or WCK.USABLE_OK then
          root:CreateRadio(WCK.DATA.condLabels[c], function() return WCK.spec.rules[i] and WCK.spec.rules[i].cond == c end,
            function() WCK.spec.rules[i].cond = c; Changed() end)
        end
      end
    end)
    r.n = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
    r.n:SetSize(26, 20); r.n:SetPoint("LEFT", r.cond, "RIGHT", 8, 0); r.n:SetAutoFocus(false); r.n:SetNumeric(true); r.n:SetMaxLetters(3)
    local function SetN(self) if WCK.spec.rules[i] then WCK.spec.rules[i].n = tonumber(self:GetText()) or 0; WCK.Refresh() end end
    r.n:SetScript("OnEnterPressed", function(self) SetN(self); self:ClearFocus() end)
    r.n:SetScript("OnEditFocusLost", SetN)
    r.sfx = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); r.sfx:SetPoint("LEFT", r.n, "RIGHT", 2, 0); r.sfx:SetText("s")
    r.del  = WCK.IconButton(r, "remove", 18, "Remove rule", nil, function() table.remove(WCK.spec.rules, i); Changed() end)
    r.down = WCK.IconButton(r, "down", 18, "Move down", "Lower priority", function() WCK.MoveRule(WCK.spec.rules, i, 1); Changed() end)
    r.up   = WCK.IconButton(r, "up", 18, "Move up", "Higher priority", function() WCK.MoveRule(WCK.spec.rules, i, -1); Changed() end)
    r.del:SetPoint("RIGHT", 0, 0); r.down:SetPoint("RIGHT", -20, 0); r.up:SetPoint("RIGHT", -40, 0)
    WCK.Tip(r.spell, "Spell", "Cast when this rule's condition is met.")
    WCK.Tip(r.cond, "Condition")
    WCK.Tip(r.n, "Seconds", "Rule fires when you have not cast it on the target this long.")
    rows[i] = r
  end
  local by = y - MAX_RULES * ROW - 4
  local add = WCK.Button(page, "Add rule", 100, function()
    table.insert(WCK.spec.rules, { spell = "Shadow Bolt", cond = "ready" }); Changed() end)
  add:SetPoint("TOPLEFT", 16, by)
  local def = WCK.Button(page, "Restore defaults", 120, function()
    WCK.spec.rules = WCK.CopyRules(WCK.DATA.defaultRules); Changed() end)
  def:SetPoint("LEFT", add, "RIGHT", 8, 0)

  function win:SyncRules()
    local rules = WCK.spec.rules
    for i, r in ipairs(rows) do
      local rule = rules[i]
      r:SetShown(rule ~= nil)
      if rule then
        r.spell:GenerateMenu(); r.cond:GenerateMenu()
        r.n:SetShown(rule.cond == "notRecent"); r.n:SetText(tostring(rule.n or 0))
        r.icon:SetTexture(WCK.SpellIcon(rule.spell) or "Interface\\Icons\\INV_Misc_QuestionMark")
        local rb = WCK.RowButtons(i, #rules); r.up:SetEnabled(rb.up); r.down:SetEnabled(rb.down)
        r.sfx:SetShown(rule.cond == "notRecent")
      end
    end
    add:SetEnabled(#rules < MAX_RULES)
  end
  table.insert(win.syncs, { Sync = function() win:SyncRules() end })
end })

-- Mouseover cast slots: pick a spell per slot here, bind the key in Blizzard's Key Bindings
table.insert(WCK.settingsTabs, { title = "Cast slots", hint = "Bind keys: Esc > Options > Keybindings > AddOns > Warlock Combat Kit", build = function(page, win)
  local y = -22
  local rows = {}
  for i = 1, WCK.SLOTS do
    local r = CreateFrame("Frame", nil, page); r:SetSize(428, 24); r:SetPoint("TOPLEFT", 14, y - (i - 1) * ROW)
    r.key = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.key:SetPoint("LEFT", 4, 0)
    r.key:SetWidth(110); r.key:SetJustifyH("LEFT")
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 124, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.spell = CreateFrame("DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    r.spell:SetWidth(200); r.spell:SetPoint("LEFT", 148, 0)
    WCK.Tip(r.spell, "Slot " .. i, "Casts on the hostile mob under your mouse, else your target.")
    local function Set(name)
      WCK.spec.slots[i] = name; win:Sync(); WCK.Refresh()
      if InCombatLockdown() then WCK.Print("slot change applies after combat") end
    end
    r.spell:SetupMenu(function(_, root)
      root:CreateRadio("(none)", function() return WCK.spec.slots[i] == nil end, function() Set(nil) end)
      SpellMenu(root, function(name) return WCK.spec.slots[i] == name end, Set)
    end)
    rows[i] = r
  end
  table.insert(win.syncs, { Sync = function()
    for i, r in ipairs(rows) do
      local key = GetBindingKey("CLICK WCKCast" .. i .. ":LeftButton")
      r.key:SetText("Slot " .. i .. "  " .. (key and ("|cffffffff" .. key .. "|r") or "|cff808080unbound|r"))
      local s = WCK.spec.slots[i]
      r.icon:SetShown(s ~= nil)
      if s then r.icon:SetTexture(WCK.SpellIcon(s) or "Interface\\Icons\\INV_Misc_QuestionMark") end
      r.spell:GenerateMenu()
    end
  end })
end })

-- Alt clicks: a situational spell per bar spell; keyed by spell name so it follows rule reorders
table.insert(WCK.settingsTabs, { title = "Alt clicks", hint = "Extra spells on the rotation bar buttons.", build = function(page, win)
  local y = -22
  WCK.Header(page, "RIGHT-CLICK", 14 + 148, y - 2)
  WCK.Header(page, "SHIFT+CLICK", 14 + 148 + 134, y - 2)
  local rows = {}
  local function Set(spell, key, name)
    local a = WCK.spec.alts[spell] or {}
    a[key] = name
    WCK.spec.alts[spell] = next(a) and a or nil
    WCK.Refresh()
    if InCombatLockdown() then WCK.Print("alt click change applies after combat") end
  end
  local function AltMenu(dd, key)
    dd:SetupMenu(function(_, root)
      local spell = dd:GetParent().spell
      if not spell then return end
      local function cur() local a = WCK.spec.alts[spell]; return a and a[key] end
      root:CreateRadio("(none)", function() return cur() == nil end, function() Set(spell, key, nil) end)
      SpellMenu(root, function(name) return cur() == name end, function(name) Set(spell, key, name) end)
    end)
  end
  for i = 1, WCK.BAR_MAX do
    local r = CreateFrame("Frame", nil, page); r:SetSize(428, 24); r:SetPoint("TOPLEFT", 14, y - 18 - (i - 1) * ROW)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 4, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.label:SetPoint("LEFT", 28, 0)
    r.label:SetWidth(112); r.label:SetJustifyH("LEFT")
    r.right = CreateFrame("DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    r.right:SetWidth(130); r.right:SetPoint("LEFT", 148, 0); AltMenu(r.right, "right")
    r.shift = CreateFrame("DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    r.shift:SetWidth(130); r.shift:SetPoint("LEFT", r.right, "RIGHT", 4, 0); AltMenu(r.shift, "shift")
    WCK.Tip(r.right, "Right-click", "Spell cast when you right-click this bar button.")
    WCK.Tip(r.shift, "Shift+click", "Spell cast when you Shift+click this bar button.")
    rows[i] = r
  end
  table.insert(win.syncs, { Sync = function()
    local list = WCK.BarSpells(WCK.spec.rules, WCK.DATA.tail, WCK.spellSet, WCK.DATA.core)
    for i, r in ipairs(rows) do
      local e = list[i]
      r.spell = e and e.spell
      r:SetShown(e ~= nil)
      if e then
        r.label:SetText(e.spell); r.right:GenerateMenu(); r.shift:GenerateMenu()
        r.icon:SetTexture(WCK.SpellIcon(e.spell) or "Interface\\Icons\\INV_Misc_QuestionMark")
      end
    end
  end })
end })

local function Build()
  win = CreateFrame("Frame", "WCKSettings", UIParent, "BackdropTemplate")
  win:SetSize(460, 520); win:SetFrameStrata("DIALOG")
  WCK.Skin(win, "Warlock Combat Kit", { close = true })
  WCK.MakeDialogMovable(win, "settings", 0, 0)
  tinsert(UISpecialFrames, "WCKSettings") -- Escape closes it
  win.syncs = {}
  -- spec row: which set the Rotation / Cast slots / Alt clicks tabs edit
  local specRow = { btn = {} }
  local label = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  label:SetPoint("TOPLEFT", 14, -33); label:SetText("SPEC")
  for i = 1, 2 do
    local b = WCK.Button(win, "Spec " .. i, 64, function() WCK.SetSpec(i) end)
    b:SetPoint("TOPLEFT", 46 + (i - 1) * 68, -28)
    b.line = b:CreateTexture(nil, "OVERLAY"); b.line:SetColorTexture(unpack(WCK.THEME.accent))
    b.line:SetPoint("BOTTOMLEFT", 1, 1); b.line:SetPoint("BOTTOMRIGHT", -1, 1); b.line:SetHeight(2)
    b:HookScript("OnLeave", function(self)
      if self.line:IsShown() then self:GetFontString():SetTextColor(unpack(WCK.THEME.accent)) end
    end)
    WCK.Tip(b, "Spec " .. i, "Edit and use the Spec " .. i .. " rules, cast slots and alt clicks.")
    specRow.btn[i] = b
  end
  local copy = WCK.Button(win, "Copy other spec", 120, function()
    local a = WCK.char.activeSpec
    StaticPopup_Show("WCK_COPY_SPEC", a, 3 - a)
  end)
  copy:SetPoint("TOPRIGHT", -12, -28)
  WCK.Tip(copy, "Copy other spec",
    "Replace this spec's rules, cast slots and alt clicks with a copy of the other spec.")
  local follow = WCK.Check(win, "Follow game spec", -28,
    function() return WCK.char.followSpec end, WCK.SetFollowSpec,
    "Switch with your talent spec automatically. Greyed out if this client does not report one.")
  follow:ClearAllPoints(); follow:SetPoint("TOPLEFT", 186, -26)
  specRow.follow = follow
  function specRow:Sync()
    local on_follow, api = WCK.char.followSpec, WCK.GameSpecGroup() ~= nil
    for i, b in ipairs(self.btn) do
      local on = WCK.char.activeSpec == i
      b:SetEnabled(not on_follow); b:SetAlpha(on_follow and 0.35 or 1) -- Button has no disabled look
      b.line:SetShown(on)
      b:GetFontString():SetTextColor(unpack(on and WCK.THEME.accent or WCK.THEME.text))
    end
    self.follow:SetChecked(on_follow); self.follow:SetEnabled(api or on_follow) -- a ticked box can always be unticked
  end
  table.insert(win.syncs, specRow)
  win.specRow = specRow
  local tabs, pages, n = {}, {}, #WCK.settingsTabs
  local tw = (460 - 24 - (n - 1) * 4) / n
  local function Select(i)
    if not pages[i] then i = 1 end
    for j, p in ipairs(pages) do
      p:SetShown(j == i); tabs[j].line:SetShown(j == i)
      tabs[j]:GetFontString():SetTextColor(unpack(j == i and WCK.THEME.accent or WCK.THEME.text))
    end
    WCK.db.settingsTab = i
  end
  for i, t in ipairs(WCK.settingsTabs) do
    local b = WCK.Button(win, t.title, tw, function() Select(i) end)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * (tw + 4), -56)
    b.line = b:CreateTexture(nil, "OVERLAY"); b.line:SetColorTexture(unpack(WCK.THEME.accent))
    b.line:SetPoint("BOTTOMLEFT", 1, 1); b.line:SetPoint("BOTTOMRIGHT", -1, 1); b.line:SetHeight(2)
    -- Button's OnLeave resets the text colour; keep the active tab green
    b:HookScript("OnLeave", function(self)
      if self.line:IsShown() then self:GetFontString():SetTextColor(unpack(WCK.THEME.accent)) end
    end)
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", 0, -84); p:SetPoint("BOTTOMRIGHT", 0, 0)
    local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 16, -4); hint:SetPoint("RIGHT", -16, 0); hint:SetJustifyH("LEFT"); hint:SetText(t.hint)
    t.build(p, win)
    tabs[i], pages[i] = b, p
  end
  function win:Sync() for _, s in ipairs(self.syncs) do s:Sync() end end
  win:HookScript("OnShow", win.Sync) -- hook: Skin already hooked the fade-in
  Select(WCK.db.settingsTab)
  win:Hide()
end

function WCK.SyncSettings() if win then win:Sync() end end

function WCK.ToggleSettings()
  if not win then Build() end
  win:SetShown(not win:IsShown())
end

table.insert(WCK.inits, function()
  local b = CreateFrame("Button", "WCKMinimapButton", Minimap)
  b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20); icon:SetPoint("CENTER", 0, 1); icon:SetTexture("Interface\\Icons\\Spell_Shadow_DeathCoil")
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53); border:SetPoint("TOPLEFT"); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  local function Place()
    local a, r = math.rad(WCK.db.minimapAngle), Minimap:GetWidth() / 2 + 8
    b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
  end
  Place()

  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      WCK.db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
      Place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then WCK.db.shown = not WCK.db.shown; WCK.Refresh() else WCK.ToggleSettings() end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Warlock Combat Kit")
    GameTooltip:AddLine("Click: settings   Right-click: panel   Drag: move", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
end)
