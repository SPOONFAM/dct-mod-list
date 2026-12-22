-- Lists installed mods. A mod shows its own picture if its folder has icon.png/.jpg/.jpeg/.ico.
local kit = require("dctmk.kit") -- shortcut: ModKit internal, recheck on ModKit updates
local ICONS = { "icon.png", "icon.jpg", "icon.jpeg", "icon.ico" }
local MENUS = { "DCTMainMenuWidget", "DCTPauseMenuWidget" }

local count = 0
local function new(class, outer)
  count = count + 1
  return StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer,
    FName(string.format("ModList_%x_%s_%d", os.time(), class, count)))
end

local function icon_path(dir)
  for _, name in ipairs(ICONS) do
    local path = dir .. "/" .. name
    local f = io.open(path, "rb")
    if f then f:close(); return path end
  end
end

local function sorted_mods()
  local list = {}
  for _, m in pairs(kit.mods_by_id) do
    if not (m.id:match("^Example") or m.id == "ModKitSelfTest") then list[#list + 1] = m end -- hide the ModKit's samples and self test
  end
  table.sort(list, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)
  return list
end

local CLEAR = { R = 0, G = 0, B = 0, A = 0 }
local selected -- id of the mod shown on the right

local function pad(l, t, r, b) return { Left = l, Top = t or l, Right = r or l, Bottom = b or t or l } end

-- a picture from a file as a square widget, nil if it can't be read
local function image(tree, path, size)
  if not path then return nil end
  local ok, widget = pcall(function()
    local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    local texture = krl:ImportFileAsTexture2D(FindFirstOf("PlayerController"), path) -- exists on the title screen too
    if not DCT.valid(texture) then error("not a readable picture", 0) end
    local picture = new("Image", tree)
    picture:SetBrushFromTexture(texture, false)
    local frame = new("SizeBox", tree)
    frame:SetWidthOverride(size)
    frame:SetHeightOverride(size)
    frame:SetContent(picture)
    return frame
  end)
  if ok then return widget end
  DCT.warn("picture %s can't be loaded: %s", path, tostring(widget))
end

local function mod_icon(tree, mod, size)
  local found = image(tree, mod.dir and icon_path(mod.dir), size)
  if found then return found end
  local s = DCT.ui.style() -- first letter as a stand-in
  local box = DCT.ui.box(tree, s.InputOutline, s.InputOutline, size / 5, 0, pad(0))
  box:SetHorizontalAlignment(2)
  box:SetVerticalAlignment(2)
  local name = tostring(mod.name or mod.id)
  box:SetContent(DCT.ui.text(tree, (name:match(utf8.charpattern) or "?"):upper(), size / 2, s.Text, "Bold"))
  local frame = new("SizeBox", tree)
  frame:SetWidthOverride(size)
  frame:SetHeightOverride(size)
  frame:SetContent(box)
  return frame
end

local function put(column, child, top)
  local slot = column:AddChildToVerticalBox(child)
  slot:SetPadding(pad(0, top or 0, 0, 0))
  slot:SetHorizontalAlignment(1)
end

local function beside(row, child, left)
  local slot = row:AddChildToHorizontalBox(child)
  slot:SetPadding(pad(left or 0, 0, 0, 0))
  slot:SetVerticalAlignment(2)
  return slot
end

local function show_details(m, column, mod)
  local s = DCT.ui.style()
  local on = mod.state == "loaded"
  column:ClearChildren()

  local head, titles = new("HorizontalBox", m.tree), new("VerticalBox", m.tree)
  beside(head, mod_icon(m.tree, mod, 88))
  local title = DCT.ui.text(m.tree, tostring(mod.name or mod.id), s.PageTitleSize, s.Text, "Bold")
  title:SetAutoWrapText(true)
  titles:AddChildToVerticalBox(title)
  if mod.author then put(titles, DCT.ui.text(m.tree, "by " .. tostring(mod.author), s.SmallSize, s.TextSubtle), 4) end
  if mod.version ~= "0.0.0" then -- the ModKit's stand-in for "no version"
    put(titles, DCT.ui.text(m.tree, "Version " .. tostring(mod.version), s.CaptionSize, s.TextMuted), 4)
  end
  beside(head, titles, 18):SetSize({ SizeRule = 1, Value = 1 })
  column:AddChildToVerticalBox(head)

  local color = on and s.Success or s.Warning
  local chip = DCT.ui.box(m.tree, s.InputFill, color, 6, 1, pad(12, 4))
  chip:SetContent(DCT.ui.text(m.tree, on and "Enabled" or (mod.state == "disabled" and "Disabled" or "Not loaded"),
    s.CaptionSize, color, "SemiBold"))
  put(column, chip, 18)

  local line = DCT.ui.box(m.tree, s.InputOutline, CLEAR, 0, 0, pad(0))
  local rule = new("SizeBox", m.tree)
  rule:SetHeightOverride(1)
  rule:SetContent(line)
  column:AddChildToVerticalBox(rule):SetPadding(pad(0, 18, 0, 0))

  local text = DCT.ui.text(m.tree, tostring(mod.description or "No description."), s.BodySize, s.TextSubtle)
  text:SetAutoWrapText(true)
  column:AddChildToVerticalBox(text):SetPadding(pad(0, 18, 0, 0))
end

local function build(m)
  local s = DCT.ui.style()
  local look = s.buttons[1] or { fill = s.InputFill, hover = s.InputOutline }
  local mods = sorted_mods()

  local body = new("HorizontalBox", m.tree)
  local list = new("ScrollBox", m.tree)
  local left = new("SizeBox", m.tree)
  left:SetWidthOverride(320)
  left:SetContent(list)
  body:AddChildToHorizontalBox(left)

  local details = new("VerticalBox", m.tree)
  local panel = DCT.ui.box(m.tree, s.InputFill, s.InputOutline, s.CornerRadius, 1, pad(24))
  panel:SetContent(details)
  local slot = body:AddChildToHorizontalBox(panel)
  slot:SetPadding(pad(16, 0, 0, 0))
  slot:SetSize({ SizeRule = 1, Value = 1 })

  local cards = {}
  local function select(mod)
    selected = mod.id
    for id, c in pairs(cards) do
      local me = id == selected
      c.fill, c.state = me and look.hover or s.InputFill, nil
      c.hover = look.hover
      c.box:SetBrushColor(c.fill)
      c.bar:SetBrushColor(me and s.AccentBright or CLEAR)
    end
    show_details(m, details, mod)
  end

  for _, mod in ipairs(mods) do
    local line = new("HorizontalBox", m.tree)
    local bar = DCT.ui.box(m.tree, CLEAR, CLEAR, 2, 0, pad(0))
    local thin = new("SizeBox", m.tree)
    thin:SetWidthOverride(4)
    thin:SetHeightOverride(40)
    thin:SetContent(bar)
    beside(line, thin)
    beside(line, mod_icon(m.tree, mod, 44), 10)
    local label = DCT.ui.text(m.tree, tostring(mod.name or mod.id), s.BodySize,
      mod.state == "loaded" and s.Text or s.TextMuted, "SemiBold")
    pcall(function() label:SetTextOverflowPolicy(1) end) -- ellipsis for long names
    beside(line, label, 14):SetSize({ SizeRule = 1, Value = 1 })
    local card = DCT.ui.box(m.tree, s.InputFill, s.InputOutline, 8, 1, pad(6, 8))
    card:SetContent(line)
    card:SetVisibility(0) -- takes the mouse, for hover and clicks
    local gap = DCT.ui.box(m.tree, CLEAR, CLEAR, 0, 0, pad(0, 0, 10, 8))
    gap:SetContent(card)
    list:AddChild(gap)
    cards[mod.id] = { box = card, bar = bar, fn = function() select(mod) end }
    m.controls[#m.controls + 1] = cards[mod.id]
  end

  local first = mods[1]
  for _, mod in ipairs(mods) do
    if mod.id == selected then first = mod end
  end
  if first then select(first) end

  local frame = new("SizeBox", m.tree)
  frame:SetHeightOverride(440)
  frame:SetContent(body)
  m.top:AddChildToVerticalBox(frame):SetPadding(pad(0, 18, 0, 0))
end

local menu = DCT.ui.menu({ title = "Mods", width = 920, height = 600, over_game_ui = true, build = build })

local function open_list()
  local mods = sorted_mods()
  menu.opts.subtitle = #mods == 1 and "1 mod installed" or (#mods .. " mods installed")
  return menu:open()
end

-- A "Mods" row inside the game's own title and pause lists, right under "Settings"
local rows = {} -- menu address -> { box, hovered }
local logged = {}

local function children(w)
  local list = {}
  if w:IsA("/Script/UMG.UserWidget") then
    local tree = w.WidgetTree
    if DCT.valid(tree) and DCT.valid(tree.RootWidget) then list[1] = tree.RootWidget end
  elseif w:IsA("/Script/UMG.PanelWidget") then
    for i = 0, w:GetChildrenCount() - 1 do list[#list + 1] = w:GetChildAt(i) end
  end
  return list
end

-- the widgets from w down to the text "Settings", nil if there is none
-- shortcut: English only, use the menus' button properties if other languages matter
local function path_to_settings(w)
  if not DCT.valid(w) then return nil end
  if w:IsA("/Script/UMG.TextBlock") then
    return w:GetText():ToString():lower() == "settings" and { w } or nil
  end
  for _, child in ipairs(children(w)) do
    local path = path_to_settings(child)
    if path then table.insert(path, 1, w); return path end
  end
end

local function insert_after(list, index, widget)
  local after = {}
  for i = index + 1, list:GetChildrenCount() - 1 do
    local child = list:GetChildAt(i)
    local slot = child.Slot
    local p = slot.Padding
    after[#after + 1] = { child = child, h = slot.HorizontalAlignment, v = slot.VerticalAlignment,
      pad = { Left = p.Left, Top = p.Top, Right = p.Right, Bottom = p.Bottom } }
  end
  for i = #after, 1, -1 do list:RemoveChild(after[i].child) end
  local mine = list:AddChildToVerticalBox(widget)
  for _, a in ipairs(after) do
    local slot = list:AddChildToVerticalBox(a.child)
    slot:SetPadding(a.pad)
    slot:SetHorizontalAlignment(a.h)
    slot:SetVerticalAlignment(a.v)
  end
  return mine
end

local function add_row_to(menu_widget)
  local path = path_to_settings(menu_widget)
  if not path then return end
  -- the closest vertical list with several entries, and the entry that holds "Settings"
  for i = #path - 1, 1, -1 do
    local list, entry = path[i], path[i + 1]
    if list:IsA("/Script/UMG.VerticalBox") and list:GetChildrenCount() >= 3 then
      local s = DCT.ui.style()
      local look = s.buttons[1] or { fill = s.InputFill, hover = s.Accent, outline = s.InputOutline, text = s.Text }
      local tree = menu_widget.WidgetTree
      local box = DCT.ui.box(tree, look.fill, look.outline, 8, 1, { Left = 16, Top = 0, Right = 16, Bottom = 0 })
      box:SetHorizontalAlignment(2)
      box:SetVerticalAlignment(2)
      local label = new("HorizontalBox", tree)
      -- same text size and height as the game's own entry
      local size, height = 15, 56
      pcall(function() size = path[#path].Font.Size end)
      pcall(function() local y = entry:GetDesiredSize().Y; if y > 0 then height = y end end)
      local me = kit.mods_by_id.ModList
      local glyph = me and image(tree, me.dir .. "/button.png", 20)
      if glyph then beside(label, glyph) end
      beside(label, DCT.ui.text(tree, "Mods", size, look.text, "SemiBold"), glyph and 10 or 0)
      box:SetContent(label)
      box:SetVisibility(0)
      local frame = new("SizeBox", tree)
      frame:SetHeightOverride(height)
      frame:SetContent(box)
      local old = entry.Slot.Padding
      local padding = { Left = old.Left, Top = old.Top, Right = old.Right, Bottom = old.Bottom }
      local slot = insert_after(list, list:GetChildIndex(entry), frame)
      slot:SetPadding(padding)
      slot:SetHorizontalAlignment(0)
      DCT.log("Mods button added to %s", menu_widget:GetClass():GetFName():ToString())
      return { box = box, frame = frame, look = look }
    end
  end
end

local found, ticks = {}, 0 -- menus on screen; searching the game is slow, so only twice a second
DCT.on("map_loaded", function() rows, found = {}, {} end) -- a load destroys widgets

DCT.every(100, function()
  ticks = ticks + 1
  if ticks % 5 == 1 then
    found = {}
    for _, class in ipairs(MENUS) do
      for _, w in ipairs(FindAllOf(class) or {}) do found[#found + 1] = { w, class } end
    end
  end
  for _, f in ipairs(found) do
    local w, class = f[1], f[2]
    if DCT.valid(w) and w:IsVisible() then
      local key = w:GetAddress()
      local r = rows[key]
      if r and DCT.valid(r.box) and DCT.valid(r.frame:GetParent()) then -- re-add if the game rebuilt the list
        local hovered = r.box:IsHovered()
        if hovered ~= r.hovered then
          r.hovered = hovered
          r.box:SetBrushColor(hovered and r.look.hover or r.look.fill)
        end
      else
        local ok, result = pcall(add_row_to, w)
        rows[key] = ok and result or nil
        if not (ok and result) and not logged[class] then
          logged[class] = true
          DCT.warn("%s: Mods button not added: %s", class, tostring(ok and "no list with 'Settings' found" or result))
        end
      end
    end
  end
end)

DCT.key("LEFT_MOUSE_BUTTON", function()
  if menu:is_open() then return end
  for _, r in pairs(rows) do
    if DCT.valid(r.box) and r.box:IsHovered() then open_list(); return end
  end
end)

DCT.key("F3", function()
  if menu:is_open() then menu:close() elseif not open_list() then DCT.warn("mod list could not open") end
end)
