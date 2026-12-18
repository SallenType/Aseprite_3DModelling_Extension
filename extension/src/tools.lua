-- Hit-test dan drag gizmo murni, tidak bergantung pada event Aseprite.
return function(math3d)
  local M = {}
  local AXES = {
    { name = "x", vector = { 1, 0, 0 }, color = "x" },
    { name = "y", vector = { 0, 1, 0 }, color = "y" },
    { name = "z", vector = { 0, 0, 1 }, color = "z" }
  }

  local function projectPoint(viewProjection, point, width, height)
    local x, y, depth, _, visible = math3d.projectToScreen(viewProjection, point, width, height)
    if not visible then return nil end
    return { x, y, depth }
  end

  local function distanceToSegment(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local length2 = dx * dx + dy * dy
    if length2 <= 1e-12 then return math.sqrt((px - ax)^2 + (py - ay)^2) end
    local t = math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / length2))
    local x, y = ax + t * dx, ay + t * dy
    return math.sqrt((px - x)^2 + (py - y)^2)
  end

  local function snapValue(value, step)
    local scaled = value / step
    local snapped = scaled >= 0 and math.floor(scaled + 0.5) or math.ceil(scaled - 0.5)
    return snapped * step
  end

  function M.new()
    return { mode = "move", drag = nil }
  end

  function M.setMode(state, mode)
    if mode == "move" or mode == "rotate" or mode == "scale" then
      state.mode = mode
      state.drag = nil
      return true
    end
    return false
  end

  function M.buildGizmo(state, object, camera, width, height)
    if not object then return nil end
    local view = camera:getViewMatrix()
    local projection = camera:getProjectionMatrix(width / height)
    local viewProjection = math3d.mat4_multiply(projection, view)
    local center = projectPoint(viewProjection, object.position, width, height)
    if not center then return nil end
    local gizmo = { mode = state.mode, center = center, axes = {} }
    for axisIndex = 1, 3 do
      local axis = AXES[axisIndex]
      local endWorld = {
        object.position[1] + axis.vector[1] * 1.5,
        object.position[2] + axis.vector[2] * 1.5,
        object.position[3] + axis.vector[3] * 1.5
      }
      local endpoint = projectPoint(viewProjection, endWorld, width, height)
      if endpoint then
        gizmo.axes[axisIndex] = {
          name = axis.name, color = axis.color,
          x1 = center[1], y1 = center[2], x2 = endpoint[1], y2 = endpoint[2],
          points = {}
        }
        if state.mode == "rotate" then
          local u, v
          if axis.name == "x" then u, v = { 0, 1, 0 }, { 0, 0, 1 }
          elseif axis.name == "y" then u, v = { 1, 0, 0 }, { 0, 0, 1 }
          else u, v = { 1, 0, 0 }, { 0, 1, 0 } end
          local ring = gizmo.axes[axisIndex].points
          for step = 0, 32 do
            local angle = step * math.pi * 2 / 32
            local point = {
              object.position[1] + (u[1] * math.cos(angle) + v[1] * math.sin(angle)) * 1.2,
              object.position[2] + (u[2] * math.cos(angle) + v[2] * math.sin(angle)) * 1.2,
              object.position[3] + (u[3] * math.cos(angle) + v[3] * math.sin(angle)) * 1.2
            }
            ring[#ring + 1] = projectPoint(viewProjection, point, width, height) or false
          end
        end
      end
    end
    return gizmo
  end

  function M.hitTest(gizmo, x, y, tolerance)
    if not gizmo then return nil end
    tolerance = tolerance or 9
    local bestAxis, bestDistance
    for i = 1, #gizmo.axes do
      local axis = gizmo.axes[i]
      if axis then
        if gizmo.mode == "rotate" then
          for j = 1, #axis.points - 1 do
            local a, b = axis.points[j], axis.points[j + 1]
            if a and b then
              local distance = distanceToSegment(x, y, a[1], a[2], b[1], b[2])
              if distance <= tolerance and (not bestDistance or distance < bestDistance) then
                bestAxis, bestDistance = axis.name, distance
              end
            end
          end
        else
          local distance = distanceToSegment(x, y, axis.x1, axis.y1, axis.x2, axis.y2)
          if distance <= tolerance and (not bestDistance or distance < bestDistance) then
            bestAxis, bestDistance = axis.name, distance
          end
        end
      end
    end
    return bestAxis
  end

  function M.beginDrag(state, object, gizmo, x, y, tolerance)
    local axis = M.hitTest(gizmo, x, y, tolerance)
    if not axis then state.drag = nil; return false end
    local axisData
    for i = 1, #gizmo.axes do
      if gizmo.axes[i] and gizmo.axes[i].name == axis then axisData = gizmo.axes[i]; break end
    end
    local index = axis == "x" and 1 or (axis == "y" and 2 or 3)
    local value = object[state.mode == "move" and "position" or (state.mode == "rotate" and "rotation" or "scale")][index]
    state.drag = {
      axis = axis, axisIndex = index, startX = x, startY = y, startValue = value,
      x1 = axisData.x1, y1 = axisData.y1, x2 = axisData.x2, y2 = axisData.y2,
      mode = state.mode
    }
    return true
  end

  function M.drag(state, scene, object, x, y, snap)
    local drag = state.drag
    if not drag or not object then return false end
    local value
    if drag.mode == "rotate" then
      value = drag.startValue + (x - drag.startX) * 0.75
      if snap then value = snapValue(value, 15) end
    else
      local dx, dy = drag.x2 - drag.x1, drag.y2 - drag.y1
      local length = math.sqrt(dx * dx + dy * dy)
      local projected = ((x - drag.startX) * dx + (y - drag.startY) * dy) / math.max(length, 1)
      value = drag.startValue + projected * 1.5 / math.max(length, 1)
      if drag.mode == "scale" then value = math.max(0.01, value) end
      if snap then value = snapValue(value, 0.25) end
      if drag.mode == "scale" then value = math.max(snap and 0.25 or 0.01, value) end
    end
    local current = object[drag.mode == "move" and "position" or (drag.mode == "rotate" and "rotation" or "scale")]
    local nextValue = { current[1], current[2], current[3] }
    nextValue[drag.axisIndex] = value
    return scene:setTransform(object.id,
      drag.mode == "move" and "position" or (drag.mode == "rotate" and "rotation" or "scale"), nextValue)
  end

  function M.endDrag(state)
    state.drag = nil
  end

  return M
end
