-- Komponen UI murni: layout dan hit-test terpisah dari gambar Aseprite.
local GUI = {}
GUI.__index = GUI

GUI.theme = {
  background = { 30, 30, 40 }, panel = { 38, 40, 52 }, border = { 86, 91, 108 },
  text = { 225, 230, 240 }, muted = { 155, 162, 180 }, button = { 57, 61, 76 },
  active = { 80, 100, 139 }, selected = { 101, 73, 44 },
  x = { 255, 90, 90 }, y = { 105, 225, 125 }, z = { 95, 155, 255 },
  grid = { 80, 84, 98 }, gridMajor = { 125, 130, 148 },
  model = { 150, 175, 205 }, selectedModel = { 255, 153, 58 }, wire = { 255, 205, 100 }
}
-- Satu tabel pusat untuk pintasan kanvas.
GUI.keymap = {
  Delete = "delete", Escape = "clear_selection",
  KeyG = "move", KeyR = "rotate", KeyS = "scale"
}

local function contains(rect, x, y)
  return x >= rect.x and x <= rect.x + rect.width and y >= rect.y and y <= rect.y + rect.height
end

function GUI.new()
  return setmetatable({ controls = {}, scroll = 0, primitiveIndex = 1, width = 258, height = 0 }, GUI)
end

local function addControl(state, id, kind, x, y, width, height, text, value)
  local control = { id = id, kind = kind, x = x, y = y, width = width, height = height, text = text, value = value }
  state.controls[#state.controls + 1] = control
  return control
end

function GUI:layout(scene, width, height, primitiveNames, toolMode, displayMode, renderScale, projection)
  local controls = self.controls
  for i = #controls, 1, -1 do controls[i] = nil end
  self.height = height
  local x, y, w, gap = 8, 8, self.width - 16, 4
  addControl(self, "panel", "panel", x, y, w, height - 16)
  y = y + 8
  addControl(self, "title", "text", x + 6, y, w - 12, 18, "OBJECT MODE")
  y = y + 22
  local primitive = primitiveNames[self.primitiveIndex]
  addControl(self, "primitive", "button", x + 4, y, w - 60, 24, primitive)
  addControl(self, "add", "button", x + w - 50, y, 46, 24, "+ Tambah")
  y = y + 30
  addControl(self, "objects_header", "text", x + 6, y, w - 12, 18, "Objects")
  y = y + 18
  local visibleRows = 5
  local lastScroll = math.max(0, #scene.objects - visibleRows)
  self.scroll = math.max(0, math.min(self.scroll, lastScroll))
  addControl(self, "object_list", "list", x + 4, y, w - 8, visibleRows * 20)
  for row = 1, visibleRows do
    local object = scene.objects[row + self.scroll]
    if object then
      addControl(self, "object:" .. object.id, "list_item", x + 6, y + (row - 1) * 20,
        w - 12, 19, object.name, object.id)
    end
  end
  y = y + visibleRows * 20 + 4
  addControl(self, "delete", "button", x + 4, y, (w - gap - 8) / 2, 24, "Hapus")
  addControl(self, "duplicate", "button", x + 8 + (w - gap - 8) / 2, y, (w - gap - 8) / 2, 24, "Duplikat")
  y = y + 30
  addControl(self, "tool_header", "text", x + 6, y, w - 12, 18, "Tool")
  y = y + 18
  local modes = { "move", "rotate", "scale" }
  local modeWidth = (w - 8) / 3
  for i = 1, #modes do
    addControl(self, "tool:" .. modes[i], "button", x + 4 + (i - 1) * (modeWidth + 2), y,
      modeWidth, 23, modes[i], toolMode == modes[i])
  end
  y = y + 29
  addControl(self, "display_header", "text", x + 6, y, w - 12, 17, "Display / Render")
  y = y + 17
  local displays = { "wireframe", "solid", "solid+wire" }
  for i = 1, #displays do
    addControl(self, "display:" .. displays[i], "button", x + 4 + (i - 1) * (modeWidth + 2), y,
      modeWidth, 22, displays[i], displayMode == displays[i])
  end
  y = y + 26
  addControl(self, "render_scale", "button", x + 4, y, 72, 22, "Scale " .. renderScale)
  addControl(self, "projection", "button", x + 80, y, 102, 22, projection)
  addControl(self, "reset_camera", "button", x + 186, y, 60, 22, "Reset")
  y = y + 26

  local selected = scene:getSelected()
  if selected then
    addControl(self, "transform_header", "text", x + 6, y, w - 12, 17, "Transform  X       Y       Z")
    y = y + 17
    local keys, labels = { "position", "rotation", "scale" }, { "Pos", "Rot", "Scale" }
    local labelWidth, fieldGap = 44, 3
    local fieldWidth = (w - 12 - labelWidth - fieldGap * 2) / 3
    for group = 1, 3 do
      addControl(self, "field_label:" .. keys[group], "text", x + 5, y, labelWidth, 23, labels[group])
      for axis = 1, 3 do
        local fieldX = x + 5 + labelWidth + (axis - 1) * (fieldWidth + fieldGap)
        addControl(self, "value:" .. keys[group] .. ":" .. axis, "field", fieldX, y,
          fieldWidth, 23, string.format("%.2f", selected[keys[group]][axis]), keys[group] .. ":" .. axis)
      end
      y = y + 26
    end
    addControl(self, "name", "button", x + 4, y, w - 8, 23, "Nama: " .. selected.name)
    y = y + 28
    addControl(self, "color", "button", x + 4, y, w - 8, 23,
      "Warna objek  (klik = warna depan)", selected.color)
  end
  return controls
end

function GUI:hitTest(x, y)
  for i = #self.controls, 1, -1 do
    local control = self.controls[i]
    if control.kind ~= "text" and contains(control, x, y) then return control end
  end
  local panel = self.controls[1]
  if panel and contains(panel, x, y) then return panel end
  return nil
end

function GUI:containsPoint(x, y)
  local panel = self.controls[1]
  return panel and contains(panel, x, y) or false
end

function GUI:scrollBy(delta, objectCount)
  local visibleRows = 5
  local maximum = math.max(0, objectCount - visibleRows)
  self.scroll = math.max(0, math.min(maximum, self.scroll + (delta > 0 and -1 or 1)))
end

local function setColor(context, color)
  context.color = Color{ r = color[1], g = color[2], b = color[3], a = color[4] or 255 }
end

function GUI:draw(context, scene, theme)
  theme = theme or GUI.theme
  local panel = self.controls[1]
  if not panel then return end
  setColor(context, theme.panel)
  context:fillRect(Rectangle(panel.x, panel.y, panel.width, panel.height))
  setColor(context, theme.border)
  context:strokeRect(Rectangle(panel.x, panel.y, panel.width, panel.height))
  for i = 2, #self.controls do
    local control = self.controls[i]
    if control.kind == "text" then
      setColor(context, theme.text)
      context:fillText(control.text or "", control.x, control.y + 2)
    else
      local color = theme.button
      if control.id:sub(1, 7) == "object:" and control.value == scene.selectedId then color = theme.selected end
      if control.id:sub(1, 5) == "tool:" and control.value then color = theme.active end
      if control.id:sub(1, 7) == "display:" and control.value then color = theme.active end
      setColor(context, color)
      context:fillRect(Rectangle(control.x, control.y, control.width, control.height))
      setColor(context, theme.border)
      context:strokeRect(Rectangle(control.x, control.y, control.width, control.height))
      setColor(context, theme.text)
      context:fillText(control.text or "", control.x + 4, control.y + 4)
      if control.id == "color" and control.value then
        setColor(context, control.value)
        context:fillRect(Rectangle(control.x + control.width - 30, control.y + 4, 22, 15))
        setColor(context, theme.border)
        context:strokeRect(Rectangle(control.x + control.width - 30, control.y + 4, 22, 15))
      end
    end
  end
end

function GUI.drawGizmo(context, gizmo, theme)
  if not gizmo then return end
  theme = theme or GUI.theme
  for i = 1, #gizmo.axes do
    local axis = gizmo.axes[i]
    if axis then
      local color = theme[axis.color]
      setColor(context, color)
      context.strokeWidth = 2
      context:beginPath()
      if gizmo.mode == "rotate" then
        local previous
        for j = 1, #axis.points do
          local point = axis.points[j]
          if point then
            if previous then context:moveTo(previous[1], previous[2]); context:lineTo(point[1], point[2]) end
            previous = point
          else
            previous = nil
          end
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
          context:beginPath()
          context:moveTo(axis.x2, axis.y2)
          context:lineTo(bx - uy * 5, by + ux * 5)
          context:lineTo(bx + uy * 5, by - ux * 5)
          context:closePath()
          context:fill()
        end
      end
    end
  end
end

return GUI
