-- Rasterizer CPU; camera dan geometri dikirim dari viewer, tanpa state global baru.
return function(math3d)
  local M = {}
  local MINOR, MAJOR, X_AXIS, Y_AXIS, Z_AXIS = 1, 2, 3, 4, 5
  local LIGHT_WORLD = { -0.45, 0.8, 0.55 }

  local function makePoints(count)
    local points = {}
    for i = 1, count do points[i] = { 0, 0, 0 } end
    return points
  end

  local function addSegment(state, group, x1, y1, x2, y2)
    local index = state.gridUsed[group] + 1
    state.gridUsed[group] = index
    local line = state.grid[group][index]
    if not line then line = {}; state.grid[group][index] = line end
    line[1], line[2], line[3], line[4] = x1, y1, x2, y2
  end

  local function clipParameter(p, q, t0, t1)
    if math.abs(p) < 1e-12 then return q >= 0, t0, t1 end
    local t = q / p
    if p < 0 then
      if t > t1 then return false, t0, t1 end
      if t > t0 then t0 = t end
    else
      if t < t0 then return false, t0, t1 end
      if t < t1 then t1 = t end
    end
    return true, t0, t1
  end

  local function clipLineNearFar(a, b, near, far)
    local z1, z2 = a[3], b[3]
    local dz, t0, t1 = z2 - z1, 0, 1
    local valid
    valid, t0, t1 = clipParameter(dz, -z1 - near, t0, t1)
    if not valid then return false end
    valid, t0, t1 = clipParameter(-dz, far + z1, t0, t1)
    if not valid then return false end
    local ax, ay, az = a[1] + (b[1] - a[1]) * t0, a[2] + (b[2] - a[2]) * t0, z1 + dz * t0
    local bx, by, bz = a[1] + (b[1] - a[1]) * t1, a[2] + (b[2] - a[2]) * t1, z1 + dz * t1
    a[1], a[2], a[3], b[1], b[2], b[3] = ax, ay, az, bx, by, bz
    return true
  end

  local function addGridSegment(state, camera, projection, width, height, x1, y1, z1, x2, y2, z2, group)
    local a, b = state.gridScratchA, state.gridScratchB
    local worldA, worldB = state.gridWorldA, state.gridWorldB
    worldA[1], worldA[2], worldA[3] = x1, y1, z1
    worldB[1], worldB[2], worldB[3] = x2, y2, z2
    math3d.transformPoint(state.view, worldA, a)
    math3d.transformPoint(state.view, worldB, b)
    if not clipLineNearFar(a, b, camera.near, camera.far) then return end
    local sx1, sy1 = math3d.projectToScreen(projection, a, width, height)
    local sx2, sy2 = math3d.projectToScreen(projection, b, width, height)
    if sx1 and sx2 then addSegment(state, group, sx1, sy1, sx2, sy2) end
  end

  local function clipPolygon(input, count, output, plane, keepLess)
    local outputCount = 0
    if count == 0 then return 0 end
    local previous = input[count]
    local previousInside = keepLess and previous[3] <= plane or (not keepLess and previous[3] >= plane)
    for i = 1, count do
      local current = input[i]
      local currentInside = keepLess and current[3] <= plane or (not keepLess and current[3] >= plane)
      if currentInside ~= previousInside then
        local t = (plane - previous[3]) / (current[3] - previous[3])
        outputCount = outputCount + 1
        local intersection = output[outputCount]
        if not intersection then intersection = { 0, 0, 0 }; output[outputCount] = intersection end
        intersection[1] = previous[1] + (current[1] - previous[1]) * t
        intersection[2] = previous[2] + (current[2] - previous[2]) * t
        intersection[3] = plane
      end
      if currentInside then
        outputCount = outputCount + 1
        local point = output[outputCount]
        if not point then point = { 0, 0, 0 }; output[outputCount] = point end
        point[1], point[2], point[3] = current[1], current[2], current[3]
      end
      previous, previousInside = current, currentInside
    end
    return outputCount
  end

  local function edgeFunction(ax, ay, bx, by, px, py)
    return (bx - ax) * (py - ay) - (by - ay) * (px - ax)
  end

  local function rasterTriangle(state, a, b, c, color)
    local width, height = state.renderWidth, state.renderHeight
    local area = edgeFunction(a[1], a[2], b[1], b[2], c[1], c[2])
    if math.abs(area) < 1e-12 then return end
    local minX = math.max(0, math.floor(math.min(a[1], b[1], c[1])))
    local maxX = math.min(width - 1, math.ceil(math.max(a[1], b[1], c[1])) - 1)
    local minY = math.max(0, math.floor(math.min(a[2], b[2], c[2])))
    local maxY = math.min(height - 1, math.ceil(math.max(a[2], b[2], c[2])) - 1)
    if minX > maxX or minY > maxY then return end
    local inverseArea = 1 / area
    for y = minY, maxY do
      local py = y + 0.5
      local rowStart = y * width
      for x = minX, maxX do
        local px = x + 0.5
        local wa = edgeFunction(b[1], b[2], c[1], c[2], px, py) * inverseArea
        local wb = edgeFunction(c[1], c[2], a[1], a[2], px, py) * inverseArea
        local wc = 1 - wa - wb
        if wa >= -1e-9 and wb >= -1e-9 and wc >= -1e-9 then
          local depth = wa * a[3] + wb * b[3] + wc * c[3]
          local index = rowStart + x + 1
          if depth >= 0 and depth <= 1 and depth < state.zbuffer[index] then
            state.zbuffer[index] = depth
            state.pixels[index] = color
          end
        end
      end
    end
  end

  local function rasterLine(state, a, b, color, depthTest)
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local x, y = math.floor(a[1]), math.floor(a[2])
    local xEnd, yEnd = math.floor(b[1]), math.floor(b[2])
    -- Bresenham harus memakai delta piksel integer, bukan delta layar pecahan.
    local deltaX, deltaY = math.abs(xEnd - x), math.abs(yEnd - y)
    local steps = math.max(deltaX, deltaY)
    if steps == 0 then return end
    local sx = dx < 0 and -1 or 1
    local sy = dy < 0 and -1 or 1
    local error = deltaX - deltaY
    for iteration = 0, steps do
      if x >= 0 and x < state.renderWidth and y >= 0 and y < state.renderHeight then
        local t = iteration / steps
        local depth = a[3] + (b[3] - a[3]) * t
        local index = y * state.renderWidth + x + 1
        if not depthTest or depth <= state.zbuffer[index] + 1e-4 then state.pixels[index] = color end
      end
      if x == xEnd and y == yEnd then break end
      local twiceError = 2 * error
      if twiceError > -deltaY then error, x = error - deltaY, x + sx end
      if twiceError < deltaX then error, y = error + deltaX, y + sy end
    end
  end

  local function resizeBuffers(state, width, height, renderScale)
    local renderWidth = math.max(1, math.ceil(width / renderScale))
    local renderHeight = math.max(1, math.ceil(height / renderScale))
    if state.renderWidth ~= renderWidth or state.renderHeight ~= renderHeight then
      state.renderWidth, state.renderHeight = renderWidth, renderHeight
      local size = renderWidth * renderHeight
      state.pixels, state.zbuffer = {}, {}
      for i = 1, size do state.pixels[i], state.zbuffer[i] = 0, math.huge end
      state.image = Image(renderWidth, renderHeight, ColorMode.RGB)
    end
    state.imageWidth, state.imageHeight = width, height
  end

  local function prepareMesh(state, mesh, objectId)
    local cache = state.meshCaches[mesh]
    if not cache then
      cache = { triangles = mesh:getTriangles(), edges = mesh:computeEdges() }
      state.meshCaches[mesh] = cache
    end
    local objectCache = state.objectCaches[objectId]
    if not objectCache or objectCache.mesh ~= mesh then
      objectCache = { mesh = mesh, cameraVertices = makePoints(#mesh.vertices) }
      state.objectCaches[objectId] = objectCache
    end
    objectCache.geometry = cache
    return objectCache
  end

  local function packLitColor(pixelColor, nx, ny, nz, light, baseColor)
    local diffuse = math.max(0, nx * light[1] + ny * light[2] + nz * light[3])
    local intensity = 0.24 + 0.76 * diffuse
    return pixelColor.rgba(
      math.floor(baseColor[1] * intensity + 0.5),
      math.floor(baseColor[2] * intensity + 0.5),
      math.floor(baseColor[3] * intensity + 0.5), 255)
  end

  local function rasterFaces(state, mesh, cameraVertices, triangles, projection, pixelColor, baseColor)
    local clipA, clipB = state.clipA, state.clipB
    local screen = state.screenScratch
    local light = state.lightCamera
    local triangleCount = #triangles
    for triangleIndex = 1, triangleCount do
      local triangle = triangles[triangleIndex]
      local a, b, c = cameraVertices[triangle[1]], cameraVertices[triangle[2]], cameraVertices[triangle[3]]
      local abx, aby, abz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
      local acx, acy, acz = c[1] - a[1], c[2] - a[2], c[3] - a[3]
      local nx, ny, nz = aby * acz - abz * acy, abz * acx - abx * acz, abx * acy - aby * acx
      local normalLength = math.sqrt(nx * nx + ny * ny + nz * nz)
      if normalLength > 1e-12 then
        nx, ny, nz = nx / normalLength, ny / normalLength, nz / normalLength
        local centerX, centerY, centerZ = (a[1] + b[1] + c[1]) / 3, (a[2] + b[2] + c[2]) / 3, (a[3] + b[3] + c[3]) / 3
        if nx * centerX + ny * centerY + nz * centerZ < 0 then
          clipA[1], clipA[2], clipA[3] = a, b, c
          -- Satu plane near mengubah segitiga menjadi paling banyak empat titik.
          local count = clipPolygon(clipA, 3, clipB, -state.camera.near, true)
          if count >= 3 then
            for pointIndex = 1, count do
              local point = clipB[pointIndex]
              local x, y, depth = math3d.projectToScreen(projection, point, state.renderWidth, state.renderHeight)
              screen[pointIndex][1], screen[pointIndex][2], screen[pointIndex][3] = x, y, depth
            end
            local faceColor = packLitColor(pixelColor, nx, ny, nz, light, baseColor)
            for pointIndex = 2, count - 1 do
              rasterTriangle(state, screen[1], screen[pointIndex], screen[pointIndex + 1], faceColor)
            end
          end
        end
      end
    end
    return triangleCount
  end

  local function rasterWire(state, cameraVertices, edges, projection, pixelColor, depthTest, wireColor)
    local color = pixelColor.rgba(wireColor[1], wireColor[2], wireColor[3], 255)
    local a, b = state.edgeScratchA, state.edgeScratchB
    for i = 1, #edges do
      local edge = edges[i]
      local va, vb = cameraVertices[edge[1]], cameraVertices[edge[2]]
      a[1], a[2], a[3] = va[1], va[2], va[3]
      b[1], b[2], b[3] = vb[1], vb[2], vb[3]
      if clipLineNearFar(a, b, state.camera.near, state.camera.far) then
        local ax, ay, ad = math3d.projectToScreen(projection, a, state.renderWidth, state.renderHeight)
        local bx, by, bd = math3d.projectToScreen(projection, b, state.renderWidth, state.renderHeight)
        if ax and bx then
          state.lineA[1], state.lineA[2], state.lineA[3] = ax, ay, ad
          state.lineB[1], state.lineB[2], state.lineB[3] = bx, by, bd
          rasterLine(state, state.lineA, state.lineB, color, depthTest)
        end
      end
    end
  end

  local function writePixelsToImage(state, pixelColor, theme)
    local image = state.image
    image:clear(nil, pixelColor.rgba(
      theme.background[1], theme.background[2], theme.background[3], 255))
    for y = 0, state.renderHeight - 1 do
      for x = 0, state.renderWidth - 1 do
        local color = state.pixels[y * state.renderWidth + x + 1]
        if color ~= 0 then image:putPixel(x, y, color) end
      end
    end
  end

  function M.new()
    return {
      dirty = true, grid = { {}, {}, {}, {}, {} }, gridUsed = { 0, 0, 0, 0, 0 },
      gridWorldA = { 0, 0, 0 }, gridWorldB = { 0, 0, 0 },
      gridScratchA = { 0, 0, 0 }, gridScratchB = { 0, 0, 0 },
      clipA = makePoints(8), clipB = makePoints(8), screenScratch = makePoints(8),
      edgeScratchA = { 0, 0, 0 }, edgeScratchB = { 0, 0, 0 },
      lineA = { 0, 0, 0 }, lineB = { 0, 0, 0 }, lightCamera = { 0, 0, 0 },
      meshCaches = {}, objectCaches = {}, edges = {}, legacyObject = {}
    }
  end

  function M.update(state, scene, camera, width, height, renderScale, displayMode, theme)
    local startTime = os.clock()
    local profile = state.profile or {}
    state.profile = profile
    renderScale = math.max(1, math.min(4, math.floor(renderScale or 1)))
    local objects
    if scene.vertices then
      local legacy = state.legacyObject
      legacy.id, legacy.name, legacy.mesh = 1, "Object", scene
      legacy.position, legacy.rotation = legacy.position or { 0, 0, 0 }, legacy.rotation or { 0, 0, 0 }
      legacy.scale, legacy.visible, legacy.color = legacy.scale or { 1, 1, 1 }, true, nil
      objects = { legacy }
    else
      objects = scene.objects
    end
    resizeBuffers(state, width, height, renderScale)
    state.camera, state.renderScale, state.displayMode = camera, renderScale, displayMode
    state.theme = theme
    state.view = camera:getViewMatrix(state.viewMatrix)
    state.viewMatrix = state.view
    local projection = camera:getProjectionMatrix(state.renderWidth / state.renderHeight, state.projectionMatrix)
    state.projectionMatrix = projection
    local gridProjection = camera:getProjectionMatrix(width / height, state.gridProjectionMatrix)
    state.gridProjectionMatrix = gridProjection
    math3d.transformDirection(state.view, LIGHT_WORLD, state.lightCamera)
    math3d.normalize(state.lightCamera, state.lightCamera)

    local clearStart = os.clock()
    for i = 1, #state.pixels do state.pixels[i], state.zbuffer[i] = 0, math.huge end
    for i = 1, #state.grid do state.gridUsed[i] = 0 end
    profile.clearMs = (os.clock() - clearStart) * 1000
    local rasterStart = os.clock()
    -- Grid utuh dengan jarak satu unit; baris kelima diberi bobot lebih terang.
    for i = -10, 10 do
      local group = i % 5 == 0 and MAJOR or MINOR
      addGridSegment(state, camera, gridProjection, width, height, i, 0, -10, i, 0, 10, group)
      addGridSegment(state, camera, gridProjection, width, height, -10, 0, i, 10, 0, i, group)
    end
    addGridSegment(state, camera, gridProjection, width, height, -10, 0, 0, 10, 0, 0, X_AXIS)
    addGridSegment(state, camera, gridProjection, width, height, 0, -10, 0, 0, 10, 0, Y_AXIS)
    addGridSegment(state, camera, gridProjection, width, height, 0, 0, -10, 0, 0, 10, Z_AXIS)

    local triangleCount = 0
    for edgeIndex = #state.edges, 1, -1 do state.edges[edgeIndex] = nil end
    state.cameraVertices = nil
    for objectIndex = 1, #objects do
      local object = objects[objectIndex]
      if object.visible then
        local mesh = object.mesh
        local objectCache = prepareMesh(state, mesh, object.id)
        local world = math3d.mat4_compose(object.position, object.rotation, object.scale)
        local viewWorld = math3d.mat4_multiply(state.view, world)
        local cameraVertices = objectCache.cameraVertices
        for vertexIndex = 1, #mesh.vertices do
          math3d.transformPoint(viewWorld, mesh.vertices[vertexIndex], cameraVertices[vertexIndex])
        end
        if objectIndex == 1 then state.cameraVertices = cameraVertices end
        local geometry = objectCache.geometry
        triangleCount = triangleCount + #geometry.triangles
        for i = 1, #geometry.edges do state.edges[#state.edges + 1] = geometry.edges[i] end
        local baseColor = object.color or (object.id == scene.selectedId and theme.selectedModel or theme.model)
        if object.id == scene.selectedId then baseColor = theme.selectedModel end
        if displayMode ~= "wireframe" then
          rasterFaces(state, mesh, cameraVertices, geometry.triangles, projection, app.pixelColor, baseColor)
        end
        if displayMode ~= "solid" then
          local wireColor = object.id == scene.selectedId and theme.selectedModel or theme.wire
          rasterWire(state, cameraVertices, geometry.edges, projection, app.pixelColor,
            displayMode == "solid+wire", wireColor)
        end
      end
    end
    profile.rasterMs = (os.clock() - rasterStart) * 1000
    local imageStart = os.clock()
    writePixelsToImage(state, app.pixelColor, theme)
    profile.imageMs = (os.clock() - imageStart) * 1000
    state.triangleCount = triangleCount
    state.renderMs = (os.clock() - startTime) * 1000
    state.dirty = false
    return state.renderMs, triangleCount
  end

  function M.draw(state, context, gizmo)
    local imageStart = os.clock()
    context:drawImage(state.image, 0, 0, state.renderWidth, state.renderHeight,
      0, 0, state.imageWidth, state.imageHeight)
    state.profile.imageDrawMs = (os.clock() - imageStart) * 1000
    local gridStart = os.clock()
    local theme = state.theme
    local colors = { theme.grid, theme.gridMajor, theme.x, theme.y, theme.z }
    for group = 1, #state.grid do
      local lines = state.grid[group]
      if state.gridUsed[group] > 0 then
        local color = colors[group]
        context.color = Color{ r = color[1], g = color[2], b = color[3], a = 255 }
        context.strokeWidth = group >= X_AXIS and 2 or 1
        context:beginPath()
        for i = 1, state.gridUsed[group] do
          local line = lines[i]
          context:moveTo(line[1], line[2])
          context:lineTo(line[3], line[4])
        end
        context:stroke()
      end
    end
    state.profile.gridDrawMs = (os.clock() - gridStart) * 1000
    if gizmo and state.drawGizmo then state.drawGizmo(context, gizmo, theme) end
  end

  return M
end
