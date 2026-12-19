inCombat = false
local function noop() end
function newFrame(kind, name, parent, template)
  local f = {attrs = {}, scripts = {}, name = name, shown = false, template = template}
  setmetatable(f, {__index = function(_, k) if k == "TitleText" or k == "Text" or k == "text" then return nil end return noop end})
  function f:SetAttribute(k, v)
    if inCombat and template and template:find("Secure") then error("protected SetAttribute in combat") end
    self.attrs[k] = v end
  function f:GetAttribute(k) return self.attrs[k] end
  function f:SetScript(n, fn) self.scripts[n] = fn end
  function f:GetScript(n) return self.scripts[n] end
  function f:GetWidth() return 45 end
  function f:GetName() return self.name end
  function f:GetFrameLevel() return 1 end
  function f:CreateFontString() return newFrame() end
  function f:CreateTexture() return newFrame() end
  function f:GetPoint() return "CENTER", nil, "CENTER", 10, 20 end
  function f:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
  function f:Hide() self.shown = false end
  function f:SetShown(v) if v then self:Show() else self:Hide() end end
  function f:IsShown() return self.shown end
  function f:SetChecked(v) self.checked = v end
  function f:GetChecked() return self.checked end
  function f:SetText(t) self.text = t end
  function f:SetValue(v) self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
  function f:GetValue() return self.value end
  function f:GetCenter() return 100, 100 end
  function f:GetEffectiveScale() return 1 end
  f.HotKey = {SetText=noop, Show=noop, Hide=noop}
  table.insert(ALL, f)
  if name then _G[name] = f end
  return f
end
ALL = {}
CreateFrame = newFrame
UIParent = newFrame("Frame", "UIParent")
Minimap = newFrame("Frame", "Minimap")
GameTooltip = newFrame("Frame", "GameTooltip")
GameTooltip_Hide = noop
UISpecialFrames = {}
tinsert = table.insert
UnitClass = function() return "Rogue", "ROGUE" end
InCombatLockdown = function() return inCombat end
GetBindingKey = function(a) if a:match("^ACTIONBUTTON") then return a:sub(13) end end
GetBindingText = function(k) return k end
IsAltKeyDown = function() return false end
IsControlKeyDown = function() return false end
IsShiftKeyDown = function() return SHIFT end
GetCursorPosition = function() return 150, 100 end
RegisterStateDriver = function(f, s, c) f.driver = c end
UnregisterStateDriver = noop
CopyTable = function(t) local r = {} for k,v in pairs(t) do r[k]=v end return r end
SlashCmdList = {}
print = function(...) LAST = table.concat({...}, " ") end
local ns = {}
for _, file in ipairs({"Core.lua", "Options.lua", "Minimap.lua"}) do
  assert(loadfile(ADDON_DIR .. "/" .. file))("StealthOnlyBar", ns)
end
NS = ns
