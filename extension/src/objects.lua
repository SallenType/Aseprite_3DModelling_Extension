-- Scene murni; semua perubahan state melewati fungsi di modul ini.
return function(math3d)
  local M = {}
  local Scene = {}
  Scene.__index = Scene

  local function copyVector(vector)
    return { vector[1], vector[2], vector[3] }
  end

  local function copyMesh(mesh)
    return mesh.clone and mesh:clone() or mesh
  end

  function M.new(defaultColor)
    return setmetatable({ objects = {}, selectedId = nil, nextId = 1,
      defaultColor = defaultColor or { 150, 175, 205 } }, Scene)
  end

  function Scene:addObject(mesh, name)
    local id = self.nextId
    self.nextId = id + 1
    local object = {
      id = id, name = name or ("Object " .. id), mesh = mesh,
      position = { 0, 0, 0 }, rotation = { 0, 0, 0 }, scale = { 1, 1, 1 },
      color = copyVector(self.defaultColor), visible = true
    }
    self.objects[#self.objects + 1] = object
    self.selectedId = id
    return object
  end

  function Scene:getObject(id)
    for i = 1, #self.objects do
      if self.objects[i].id == id then return self.objects[i] end
    end
    return nil
  end

  function Scene:removeObject(id)
    for i = 1, #self.objects do
      if self.objects[i].id == id then
        table.remove(self.objects, i)
        if self.selectedId == id then self.selectedId = nil end
        return true
      end
    end
    return false
  end

  function Scene:duplicateObject(id)
    local source = self:getObject(id)
    if not source then return nil end
    local object = self:addObject(copyMesh(source.mesh), source.name .. " Copy")
    object.position = copyVector(source.position)
    object.rotation = copyVector(source.rotation)
    object.scale = copyVector(source.scale)
    object.position[1] = object.position[1] + 1
    object.color = copyVector(source.color)
    object.visible = source.visible
    return object
  end

  function Scene:select(id)
    if id == nil or self:getObject(id) then
      self.selectedId = id
      return true
    end
    return false
  end

  function Scene:getSelected()
    return self:getObject(self.selectedId)
  end

  function Scene:getWorldMatrix(object, out)
    return math3d.mat4_compose(object.position, object.rotation, object.scale, out)
  end

  function Scene:setTransform(id, key, values)
    local object = self:getObject(id)
    if not object or (key ~= "position" and key ~= "rotation" and key ~= "scale") then return false end
    object[key][1], object[key][2], object[key][3] = values[1], values[2], values[3]
    return true
  end

  function Scene:setName(id, name)
    local object = self:getObject(id)
    if not object then return false end
    object.name = name
    return true
  end

  function Scene:setColor(id, color)
    local object = self:getObject(id)
    if not object then return false end
    object.color = copyVector(color)
    return true
  end

  function Scene:setVisible(id, visible)
    local object = self:getObject(id)
    if not object then return false end
    object.visible = not not visible
    return true
  end

  function M.pickObject(scene, origin, direction)
    local closestObject, closestDistance
    for objectIndex = 1, #scene.objects do
      local object = scene.objects[objectIndex]
      if object.visible then
        local world = scene:getWorldMatrix(object)
        local triangles = object.mesh:getTriangles()
        for triangleIndex = 1, #triangles do
          local triangle = triangles[triangleIndex]
          local a = math3d.transformPoint(world, object.mesh.vertices[triangle[1]])
          local b = math3d.transformPoint(world, object.mesh.vertices[triangle[2]])
          local c = math3d.transformPoint(world, object.mesh.vertices[triangle[3]])
          local distance = math3d.rayTriangle(origin, direction, a, b, c)
          if distance and (not closestDistance or distance < closestDistance) then
            closestObject, closestDistance = object, distance
          end
        end
      end
    end
    return closestObject, closestDistance
  end

  return M
end
