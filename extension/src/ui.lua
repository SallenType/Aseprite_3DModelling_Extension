-- Controller UI Object mode; tidak memakai API Aseprite.
return function(guiModule, primitives)
  local UI = {}
  UI.__index = UI
  local PRIMITIVE_NAMES = { "cube", "plane", "cylinder", "sphere", "cone" }

  function UI.new(scene, tools, camera)
    return setmetatable({ scene = scene, tools = tools, camera = camera, gui = guiModule.new(),
      primitiveIndex = 1, displayMode = "solid+wire", renderScale = 1 }, UI)
  end

  function UI:layout(width, height)
    return self.gui:layout(self.scene, width, height, PRIMITIVE_NAMES, self.tools.mode,
      self.displayMode, self.renderScale,
      self.camera.projection == "perspective" and "Perspective" or "Ortho")
  end

  function UI:draw(context)
    self.gui:draw(context, self.scene, guiModule.theme)
  end

  function UI:hitTest(x, y)
    return self.gui:hitTest(x, y)
  end

  function UI:containsPoint(x, y)
    return self.gui:containsPoint(x, y)
  end

  function UI:scroll(delta)
    self.gui:scrollBy(delta, #self.scene.objects)
  end

  function UI:handleClick(control)
    if not control then return { type = "empty" } end
    local id = control.id
    if id == "panel" or id == "objects_header" then return { type = "consumed" } end
    if id == "primitive" then
      self.primitiveIndex = self.primitiveIndex % #PRIMITIVE_NAMES + 1
      self.gui.primitiveIndex = self.primitiveIndex
      return { type = "redraw" }
    elseif id == "add" then
      local name = PRIMITIVE_NAMES[self.primitiveIndex]
      local mesh
      if name == "cube" then mesh = primitives.cube(2)
      elseif name == "plane" then mesh = primitives.plane(4)
      elseif name == "cylinder" then mesh = primitives.cylinder(1, 2, 16)
      elseif name == "sphere" then mesh = primitives.sphere(1, 16, 8)
      else mesh = primitives.cone(1, 2, 16) end
      self.scene:addObject(mesh, name)
      return { type = "changed" }
    elseif id:sub(1, 7) == "object:" then
      self.scene:select(control.value)
      return { type = "changed" }
    elseif id == "delete" then
      local selected = self.scene:getSelected()
      if selected then self.scene:removeObject(selected.id) end
      return { type = "changed" }
    elseif id == "duplicate" then
      local selected = self.scene:getSelected()
      if selected then self.scene:duplicateObject(selected.id) end
      return { type = "changed" }
    elseif id:sub(1, 5) == "tool:" then
      self.tools.mode = id:sub(6)
      self.tools.drag = nil
      return { type = "changed" }
    elseif id:sub(1, 8) == "display:" then
      self.displayMode = id:sub(9)
      return { type = "changed" }
    elseif id == "render_scale" then
      self.renderScale = self.renderScale % 4 + 1
      return { type = "changed" }
    elseif id == "projection" then
      self.camera:setProjection(self.camera.projection == "perspective" and "ortho" or "perspective")
      return { type = "changed" }
    elseif id == "reset_camera" then
      self.camera:reset()
      return { type = "changed" }
    elseif id:sub(1, 6) == "value:" then
      local selected = self.scene:getSelected()
      if not selected then return { type = "consumed" } end
      local key, axis = id:match("^value:([^:]+):(%d)$")
      axis = tonumber(axis)
      return { type = "edit_value", key = key, axis = axis, value = selected[key][axis] }
    elseif id == "name" then
      local selected = self.scene:getSelected()
      if selected then return { type = "edit_name", value = selected.name } end
    elseif id == "color" then
      return { type = "use_foreground_color" }
    end
    return { type = "consumed" }
  end

  function UI:setValue(key, axis, value)
    local selected = self.scene:getSelected()
    if not selected or type(value) ~= "number" then return false end
    local nextValue = { selected[key][1], selected[key][2], selected[key][3] }
    nextValue[axis] = value
    return self.scene:setTransform(selected.id, key, nextValue)
  end

  function UI:setName(name)
    local selected = self.scene:getSelected()
    if selected then return self.scene:setName(selected.id, name) end
    return false
  end

  function UI:setColor(color)
    local selected = self.scene:getSelected()
    if selected then return self.scene:setColor(selected.id, { color.red, color.green, color.blue }) end
    return false
  end

  return UI
end
