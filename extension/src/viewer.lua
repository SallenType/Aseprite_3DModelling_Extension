local scriptPath = debug.getinfo(1, "S").source:sub(2)
local sourceDirectory = app.fs.filePath(scriptPath)
local function loadModule(name)
  return dofile(app.fs.joinPath(sourceDirectory, name .. ".lua"))
end

local math3d = loadModule("math3d")
local Camera = loadModule("camera")(math3d)
local render = loadModule("render")(math3d)
local Mesh = loadModule("mesh")
local primitives = loadModule("primitives")(Mesh)
local objects = loadModule("objects")(math3d)
local tools = loadModule("tools")(math3d)
local gui = loadModule("gui")
local UI = loadModule("ui")(gui, primitives)

local camera = Camera.new()
local scene = objects.new(gui.theme.model)
scene:addObject(primitives.cube(2), "cube")
local toolState = tools.new()
local ui = UI.new(scene, toolState, camera)
local renderState = render.new()
local dirty = true
local viewportWidth, viewportHeight = 1000, 650
local pointerMode, lastMouseX, lastMouseY, pressMouseX, pressMouseY
local pressShift, pickOnRelease, movedCamera

local dialog = Dialog("Model 3D")

local function invalidate()
  dirty, renderState.dirty = true, true
  dialog:repaint()
end

local function renderProfileText()
  local profile = renderState.profile or {}
  local triangleCount = renderState.triangleCount or 0
  local renderMs = renderState.renderMs or 0
  return string.format("Objects %d  Triangles %d  Render %.2f ms | Clear %.2f Raster %.2f Image %.2f Blit %.2f Grid %.2f ms",
    #scene.objects, triangleCount, renderMs, profile.clearMs or 0, profile.rasterMs or 0,
    profile.imageMs or 0, profile.imageDrawMs or 0, profile.gridDrawMs or 0)
end

local function showTextInput(title, initial, callback)
  local input = Dialog(title)
  input:entry{ id = "value", label = "Value", text = initial }
  input:button{ id = "ok", text = "OK" }
  input:show()
  local text = input.data.value
  if text and text ~= "" then callback(text) end
end

local function handleUIAction(action)
  if action.type == "edit_value" then
    showTextInput("Set " .. action.key, tostring(action.value), function(text)
      local value = tonumber(text)
      if value then ui:setValue(action.key, action.axis, value); invalidate() end
    end)
  elseif action.type == "edit_name" then
    showTextInput("Rename Object", action.value, function(text)
      ui:setName(text)
      invalidate()
    end)
  elseif action.type == "use_foreground_color" then
    ui:setColor(app.fgColor)
    invalidate()
  elseif action.type == "changed" or action.type == "redraw" then
    invalidate()
  end
end

local function pickAt(x, y, width, height)
  local view = camera:getViewMatrix()
  local projection = camera:getProjectionMatrix(width / height)
  local origin, direction = math3d.rayFromScreen(x, y, width, height, view, projection)
  local object = origin and objects.pickObject(scene, origin, direction)
  scene:select(object and object.id or nil)
  invalidate()
end

local function onKeyDown(event)
  if event.ctrlKey or event.metaKey or event.altKey then return end
  local action = gui.keymap and gui.keymap[event.code]
  if not action then return end
  if action == "delete" then
    local selected = scene:getSelected()
    if selected then scene:removeObject(selected.id); invalidate() end
  elseif action == "clear_selection" then
    scene:select(nil)
    invalidate()
  elseif action == "move" or action == "rotate" or action == "scale" then
    tools.setMode(toolState, action)
    invalidate()
  end
  event:stopPropagation()
end

dialog:canvas{
  id = "main_canvas",
  width = 1000,
  height = 650,
  autoscaling = false,
  onpaint = function(event)
    local context = event.context
    viewportWidth, viewportHeight = context.width, context.height
    local theme = gui.theme
    local background = theme.background
    context.color = Color{ r = background[1], g = background[2], b = background[3], a = 255 }
    context:fillRect(Rectangle(0, 0, context.width, context.height))
    ui:layout(context.width, context.height)
    if dirty or renderState.imageWidth ~= context.width or renderState.imageHeight ~= context.height then
      render.update(renderState, scene, camera, context.width, context.height,
        ui.renderScale, ui.displayMode, theme)
      dirty = false
    end
    local selected = scene:getSelected()
    local gizmo = selected and tools.buildGizmo(toolState, selected, camera, context.width, context.height)
    render.draw(renderState, context)
    gui.drawGizmo(context, gizmo, theme)
    ui:draw(context)
    context.color = Color{ r = theme.muted[1], g = theme.muted[2], b = theme.muted[3], a = 255 }
    context:fillText(renderProfileText(), 270, context.height - 20)
  end,
  onmousedown = function(event)
    if event.button ~= MouseButton.LEFT and event.button ~= MouseButton.MIDDLE then return end
    local control = ui:hitTest(event.x, event.y)
    if control then
      pointerMode = "ui"
      if event.button == MouseButton.LEFT then handleUIAction(ui:handleClick(control)) end
      return
    end
    if ui:containsPoint(event.x, event.y) then
      pointerMode = "ui"
      return
    end
    local selected = scene:getSelected()
    local gizmo = selected and tools.buildGizmo(toolState, selected, camera, viewportWidth, viewportHeight)
    if event.button == MouseButton.LEFT and selected
      and tools.beginDrag(toolState, selected, gizmo, event.x, event.y, 9) then
      pointerMode = "gizmo"
      invalidate()
      return
    end
    pointerMode = "camera_pending"
    lastMouseX, lastMouseY = event.x, event.y
    pressMouseX, pressMouseY = event.x, event.y
    pressShift = event.shiftKey
    pickOnRelease = event.button == MouseButton.LEFT
    movedCamera = event.button == MouseButton.MIDDLE
  end,
  onmousemove = function(event)
    if pointerMode == "gizmo" then
      local selected = scene:getSelected()
      if selected then tools.drag(toolState, scene, selected, event.x, event.y, event.ctrlKey) end
      invalidate()
    elseif pointerMode == "camera_pending" then
      local dx, dy = event.x - lastMouseX, event.y - lastMouseY
      lastMouseX, lastMouseY = event.x, event.y
      if movedCamera or (event.x - pressMouseX)^2 + (event.y - pressMouseY)^2 >= 9 then
        movedCamera = true
        if event.shiftKey or pressShift then camera:pan(dx, dy, viewportHeight)
        else camera:orbit(-dx, dy) end
        invalidate()
      end
    end
  end,
  onmouseup = function(event)
    if pointerMode == "gizmo" then
      tools.endDrag(toolState)
      invalidate()
    elseif pointerMode == "camera_pending" and pickOnRelease and not movedCamera then
      pickAt(event.x, event.y, viewportWidth, viewportHeight)
    end
    pointerMode = nil
    pickOnRelease, movedCamera = false, false
  end,
  onwheel = function(event)
    if ui:containsPoint(event.x, event.y) then
      ui:scroll(event.deltaY)
    else
      camera:zoom(event.deltaY)
    end
    invalidate()
  end,
  onkeydown = onKeyDown
}

dialog:show{ wait = false, bounds = Rectangle(163, 29, 1040, 710) }
print("[model3d] viewer dibuka")
