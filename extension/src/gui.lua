-- Komponen kanvas: state, layout, dan hit-test murni dipisahkan dari gambar.
local GUI = {}
GUI.__index = GUI

GUI.theme = {
  background = { 43, 42, 54 }, toolbar = { 48, 47, 60, 224 }, panel = { 48, 47, 60, 214 },
  panelHeader = { 171, 169, 184 }, button = { 61, 60, 74, 235 }, hover = { 83, 81, 99, 250 },
  pressed = { 96, 92, 111, 255 }, active = { 79, 88, 112, 245 }, disabled = { 66, 65, 75, 190 },
  border = { 104, 102, 117, 220 }, text = { 224, 222, 230, 255 }, muted = { 164, 162, 174, 255 },
  selected = { 116, 76, 48 }, status = { 38, 37, 48, 210 }, popup = { 51, 50, 64, 248 },
  model = { 150, 175, 205 }, selectedModel = { 255, 153, 58 }, selectionOutline = { 255, 151, 58 },
  grid = { 79, 80, 91 }, gridMajor = { 112, 112, 124 },
  x = { 232, 96, 91 }, y = { 117, 196, 120 }, z = { 108, 148, 221 }, wire = { 206, 198, 176 }
}

GUI.keymap = {
  Home = "reset_camera", KeyH = "toggle_toolbar", Tab = "toggle_panel", F3 = "toggle_debug",
  KeyG = "toggle_grid", Delete = "delete_selection", Escape = "clear_selection",
  KeyM = "tool:move", KeyR = "tool:rotate", KeyS = "tool:scale"
}

local function contains(rect, x, y)
  if type(rect) ~= "table" then return false end
  x, y = tonumber(x), tonumber(y)
  local left, top = tonumber(rect.x), tonumber(rect.y)
  local width, height = tonumber(rect.width) or tonumber(rect.w), tonumber(rect.height) or tonumber(rect.h)
  if not x or not y or not left or not top or not width or not height then return false end
  return x >= left and y >= top and x <= left + width and y <= top + height
end

function GUI.component(kind, id, properties)
  local component = properties or {}
  component.kind, component.id = kind, id
  component.w = tonumber(component.w) or tonumber(component.width) or 80
  component.h = tonumber(component.h) or tonumber(component.height) or 24
  component.x, component.y = tonumber(component.x) or 0, tonumber(component.y) or 0
  return component
end

-- Menata item secara berurutan, membungkus item yang tidak muat ke baris berikutnya.
function GUI.layoutRow(items, x, y, width, options)
  options = options or {}
  x, y = tonumber(x) or 0, tonumber(y) or 0
  width = math.max(0, tonumber(width) or 0)
  if type(items) ~= "table" then return {}, y end
  if width == 0 then return {}, y end
  local gap = options.gap or 4
  local rowGap = options.rowGap or gap
  local align = options.align or "left"
  local wrap = options.wrap ~= false
  local rows, row, rowWidth, rowHeight = {}, {}, 0, options.rowHeight or 24
  local function placeRow()
    if #row == 0 then return end
    local startX = align == "right" and (x + width - rowWidth) or x
    local cursor = startX
    for i = 1, #row do
      local item = row[i]
      item.x, item.y = cursor, y
      cursor = cursor + item.w + gap
    end
    rows[#rows + 1] = row
    y = y + rowHeight + rowGap
    row, rowWidth, rowHeight = {}, 0, options.rowHeight or 24
  end
  for i = 1, #items do
    local item = items[i]
    item.w = math.min(tonumber(item.w) or tonumber(item.width) or 80, width)
    item.h = tonumber(item.h) or tonumber(item.height) or options.rowHeight or 24
    local required = item.w + (#row > 0 and gap or 0)
    if wrap and #row > 0 and rowWidth + required > width then placeRow() end
    if #row > 0 then rowWidth = rowWidth + gap end
    row[#row + 1] = item
    rowWidth = rowWidth + item.w
    rowHeight = math.max(rowHeight, item.h)
  end
  placeRow()
  return rows, y - (options.rowGap or gap)
end

function GUI.new()
  return setmetatable({ components = {}, width = 0, height = 0, hoverId = nil,
    pressedId = nil, popupId = nil, popupRects = {} }, GUI)
end

function GUI:beginFrame(width, height)
  self.width, self.height = math.max(0, tonumber(width) or 0), math.max(0, tonumber(height) or 0)
  self.previous = {}
  for i = 1, #self.components do
    local item = self.components[i]
    if item.editing then self.previous[item.id] = { editing = true, editText = item.editText } end
  end
  for i = #self.components, 1, -1 do self.components[i] = nil end
  for i = #self.popupRects, 1, -1 do self.popupRects[i] = nil end
end

function GUI:add(component)
  local old = self.previous and self.previous[component.id]
  if old then component.editing, component.editText = old.editing, old.editText end
  self.components[#self.components + 1] = component
  return component
end

function GUI:find(id)
  for i = #self.components, 1, -1 do
    if self.components[i].id == id then return self.components[i] end
  end
  return nil
end

function GUI:popupItems()
  local parent = self.popupId and self:find(self.popupId)
  if not parent or parent.kind ~= "dropdown" or type(parent.options) ~= "table" then return nil end
  local optionHeight = parent.optionHeight or 22
  local popupHeight = #parent.options * optionHeight
  local py = parent.y + parent.h
  if py + popupHeight > self.height then py = math.max(0, parent.y - popupHeight) end
  local px = math.max(0, math.min(parent.x, self.width - parent.w))
  for i = 1, #parent.options do
    self.popupRects[i] = { kind = "popup_option", id = parent.id, value = parent.options[i],
      x = px, y = py + (i - 1) * optionHeight, w = parent.w, h = optionHeight }
  end
  return self.popupRects
end

function GUI:hitTest(x, y)
  local popup = self:popupItems()
  if popup then
    for i = #popup, 1, -1 do if contains(popup[i], x, y) then return popup[i] end end
  end
  for i = #self.components, 1, -1 do
    local component = self.components[i]
    if component.visible ~= false and contains(component, x, y) then return component end
  end
  return nil
end

function GUI:mouseMove(x, y)
  local component = self:hitTest(x, y)
  self.hoverId = component and component.id or nil
  return component
end

function GUI:mouseDown(x, y)
  local component = self:hitTest(x, y)
  if component and self.popupId and component.kind ~= "popup_option" then
    self.popupId = nil
  end
  if not component and self.popupId then
    self.popupId = nil
    self.pressedId = nil
    local focused = self.focusedId and self:find(self.focusedId)
    if focused then focused.editing, focused.editText = false, nil end
    self.focusedId = nil
    return { consumed = false, closedPopup = true }
  end
  if not component then
    self.pressedId = nil
    local focused = self.focusedId and self:find(self.focusedId)
    if focused then focused.editing, focused.editText = false, nil end
    self.focusedId = nil
    return { consumed = false }
  end
  self.pressedId = component.id
  return { consumed = true, id = component.id }
end

function GUI:mouseUp(x, y)
  local component = self:hitTest(x, y)
  local pressedId = self.pressedId
  self.pressedId = nil
  if not component or not pressedId or component.id ~= pressedId or component.disabled then
    return { consumed = component ~= nil, changed = false }
  end
  if component.kind == "popup_option" then
    local dropdown = self:find(component.id)
    if dropdown then dropdown.value = component.value end
    self.popupId = nil
    return { consumed = true, changed = true, id = component.id, value = component.value }
  end
  if component.kind == "textinput" then
    local previous = self.focusedId and self:find(self.focusedId)
    if previous and previous.id ~= component.id then previous.editing, previous.editText = false, nil end
    component.editing = true
    component.editText = component.value or ""
    self.focusedId = component.id
    return { consumed = true, changed = false, id = component.id }
  end
  local previous = self.focusedId and self:find(self.focusedId)
  if previous then previous.editing, previous.editText = false, nil end
  if component.kind ~= "stepper" then self.focusedId = nil end
  if component.kind == "toggle" then
    component.value = not component.value
    return { consumed = true, changed = true, id = component.id, value = component.value }
  elseif component.kind == "stepper" then
    local direction = x < component.x + component.w * 0.34 and -1
      or (x > component.x + component.w * 0.66 and 1 or 0)
    if direction ~= 0 then
      component.editing, self.focusedId = false, nil
      component.value = math.max(component.min, math.min(component.max,
        component.value + direction * component.step))
      return { consumed = true, changed = true, id = component.id, value = component.value }
    end
    component.editing = true
    component.editText = ""
    self.focusedId = component.id
    return { consumed = true, changed = false, id = component.id, value = component.value }
  elseif component.kind == "dropdown" then
    self.popupId = self.popupId == component.id and nil or component.id
    return { consumed = true, changed = true, id = component.id, value = component.value, opened = self.popupId ~= nil }
  elseif component.kind == "button" then
    return { consumed = true, changed = true, id = component.id, value = component.value }
  end
  return { consumed = true, changed = false, id = component.id, value = component.value }
end

-- Inline input memakai KeyEvent dari kanvas, tanpa dialog tambahan.
function GUI:keyDown(event)
  local component = self.focusedId and self:find(self.focusedId)
  if not component or not component.editing then return { consumed = false } end
  local key = event.key or ""
  if event.code == "Escape" then
    component.editing, component.editText, self.focusedId = false, nil, nil
    return { consumed = true, changed = true }
  elseif event.code == "Enter" then
    local value = component.kind == "stepper" and tonumber(component.editText) or component.editText
    component.editing, component.editText, self.focusedId = false, nil, nil
    if value ~= nil and value ~= "" then
      if component.kind == "stepper" then
        value = math.max(component.min, math.min(component.max, value))
        component.value = value
      else component.value = value end
      return { consumed = true, changed = true, commit = true, id = component.id, value = value }
    end
    return { consumed = true, changed = true }
  elseif event.code == "Backspace" then
    component.editText = (component.editText or ""):sub(1, -2)
  elseif #key == 1 and not event.ctrlKey and not event.metaKey and not event.altKey then
    component.editText = (component.editText or "") .. key
  end
  return { consumed = true, changed = true }
end

function GUI:panelScroll(delta, amount, maximum)
  return math.max(0, math.min(maximum, (amount or 0) + (delta > 0 and -24 or 24)))
end

local function color(context, value)
  context.color = Color{ r = value[1], g = value[2], b = value[3], a = value[4] or 255 }
end

local function drawRect(context, value, rect, stroke)
  local oldOpacity = context.opacity
  context.opacity = value[4] or 255
  context.color = Color{ r=value[1], g=value[2], b=value[3], a=255 }
  if stroke then context:strokeRect(Rectangle(rect.x, rect.y, rect.w, rect.h))
  else context:fillRect(Rectangle(rect.x, rect.y, rect.w, rect.h)) end
  context.opacity = oldOpacity
end

function GUI:draw(context, theme)
  theme = theme or GUI.theme
  for i = 1, #self.components do
    local item = self.components[i]
    if item.visible ~= false then
      local rect = { x = item.x, y = item.y, w = item.w, h = item.h }
      if item.kind == "panel" or item.kind == "toolbar" or item.kind == "statusbar" then
        local fill = item.kind == "statusbar" and theme.status or item.kind == "toolbar" and theme.toolbar or theme.panel
        drawRect(context, fill, rect, false)
        if item.kind ~= "statusbar" then drawRect(context, theme.border, rect, true) end
        if item.text then color(context, theme.text); context:fillText(item.text, item.x + 7, item.y + 5) end
      elseif item.kind == "section" then
        color(context, theme.muted)
        context:fillText(item.text or "", item.x, item.y+1)
        drawRect(context, theme.border, {x=item.x,y=item.y+item.h-2,w=item.w,h=1}, false)
      elseif item.kind == "separator" then
        drawRect(context, theme.border, { x = item.x, y = item.y + math.floor(item.h / 2), w = item.w, h = 1 }, false)
      elseif item.kind == "label" then
        color(context, item.muted and theme.muted or theme.text)
        context:fillText(item.text or "", item.x, item.y + math.floor((item.h - 10) / 2))
      elseif item.kind == "swatch" then
        drawRect(context, item.value or theme.button, rect, false)
        drawRect(context, theme.border, rect, true)
      else
        local fill = theme.button
        if item.disabled then fill = theme.disabled
        elseif item.active then fill = theme.active
        elseif self.pressedId == item.id then fill = theme.pressed
        elseif self.hoverId == item.id then fill = theme.hover end
        if item.kind == "dropdown" and self.popupId == item.id then fill = theme.active end
        drawRect(context, fill, rect, false)
        drawRect(context, theme.border, rect, true)
        local text = item.text or ""
        if item.kind == "toggle" then text = text .. (item.value and "  ON" or "  OFF")
        elseif item.kind == "stepper" then
          local value = string.format("%g", tonumber(item.value) or 0)
          text = item.editing and (item.editText ~= "" and item.editText or "|" .. value)
            or (self.hoverId==item.id and "<"..value..">" or value)
        elseif item.kind == "dropdown" then
          if item.compact then
            local value=item.value
            if value=="wireframe" then value="Wire" elseif value=="solid+wire" then value="Solid+Wire" elseif value=="solid" then value="Solid" end
            text=tostring(value or item.text).." v"
          else text = text .. ": " .. tostring(item.value) .. "  v" end
        end
        if item.kind == "textinput" then text = item.editing and (item.editText or "") or tostring(item.value or "") end
        color(context, item.disabled and theme.muted or theme.text)
        context:fillText(text, item.x + 5, item.y + math.floor((item.h - 10) / 2))
      end
    end
  end
  local popup = self:popupItems()
  if popup then
    for i = 1, #popup do
      local item = popup[i]
      local fill = item.value == (self:find(item.id) or {}).value and theme.active or theme.popup
      drawRect(context, fill, item, false)
      drawRect(context, theme.border, item, true)
      color(context, theme.text)
      context:fillText(tostring(item.value), item.x + 6, item.y + 5)
    end
  end
end

function GUI.measureText(context, text)
  return context:measureText(text)
end

function GUI.drawGizmo(context, gizmo, theme)
  if not gizmo then return end
  theme = theme or GUI.theme
  for i = 1, #gizmo.axes do
    local axis = gizmo.axes[i]
    if axis then
      color(context, theme[axis.color])
      context.strokeWidth = 2
      context:beginPath()
      if gizmo.mode == "rotate" then
        local previous
        for j = 1, #axis.points do
          local point = axis.points[j]
          if point then
            if previous then context:moveTo(previous[1], previous[2]); context:lineTo(point[1], point[2]) end
            previous = point
          else previous = nil end
        end
      else
        context:moveTo(axis.x1, axis.y1)
        context:lineTo(axis.x2, axis.y2)
      end
      context:stroke()
      if gizmo.mode == "scale" then
        context:fillRect(Rectangle(axis.x2 - 4, axis.y2 - 4, 8, 8))
      elseif gizmo.mode == "move" then
        local dx, dy = axis.x2 - axis.x1, axis.y2 - axis.y1
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 1e-6 then
          local ux, uy = dx / length, dy / length
          local bx, by = axis.x2 - ux * 9, axis.y2 - uy * 9
          context:beginPath(); context:moveTo(axis.x2, axis.y2)
          context:lineTo(bx - uy * 5, by + ux * 5); context:lineTo(bx + uy * 5, by - ux * 5)
          context:closePath(); context:fill()
        end
      end
    end
  end
end

return GUI
