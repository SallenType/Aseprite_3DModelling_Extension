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

  local function addSegment(state, group, x1, y1, z1, x2, y2, z2)
    local index = state.gridUsed[group] + 1
    state.gridUsed[group] = index
    local line = state.grid[group][index]
    if not line then line = {}; state.grid[group][index] = line end
    line[1], line[2], line[3], line[4], line[5], line[6] = x1, y1, z1, x2, y2, z2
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
    local sx1, sy1, sz1 = math3d.projectToScreen(projection, a, width, height)
    local sx2, sy2, sz2 = math3d.projectToScreen(projection, b, width, height)
    if sx1 and sx2 then addSegment(state, group, sx1, sy1, sz1, sx2, sy2, sz2) end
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

  local function markPixel(state, index)
    if not state.touchedMark[index] then
      state.touchedMark[index] = true
      local count = state.touchedCount + 1
      state.touchedCount = count
      state.touched[count] = index
    end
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
            markPixel(state, index)
            state.zbuffer[index] = depth
            state.pixels[index] = color
          end
        end
      end
    end
  end

  local function rasterLine(state, a, b, color, depthTest, depthBias)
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
        local visible = not depthTest or (depthBias and depth + depthBias < state.zbuffer[index])
          or (depthTest and not depthBias and depth <= state.zbuffer[index] + 1e-4)
        if visible then
          markPixel(state, index)
          state.pixels[index] = color
        end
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
      state.pixels, state.zbuffer, state.touched, state.touchedMark = {}, {}, {}, {}
      state.touchedCount = 0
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
      local debugStats=state.debugStats
      local cullStart=debugStats and os.clock()
      local abx, aby, abz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
      local acx, acy, acz = c[1] - a[1], c[2] - a[2], c[3] - a[3]
      local nx, ny, nz = aby * acz - abz * acy, abz * acx - abx * acz, abx * acy - aby * acx
      local normalLength = math.sqrt(nx * nx + ny * ny + nz * nz)
      if normalLength > 1e-12 then
        nx, ny, nz = nx / normalLength, ny / normalLength, nz / normalLength
        local centerX, centerY, centerZ = (a[1] + b[1] + c[1]) / 3, (a[2] + b[2] + c[2]) / 3, (a[3] + b[3] + c[3]) / 3
        local frontFacing=nx * centerX + ny * centerY + nz * centerZ < 0
        if debugStats then state.profile.cullingMs=state.profile.cullingMs+(os.clock()-cullStart)*1000 end
        if frontFacing then
          local clipStart=debugStats and os.clock()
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
            if debugStats then state.profile.clippingMs=state.profile.clippingMs+(os.clock()-clipStart)*1000 end
            local rasterStart=debugStats and os.clock()
            for pointIndex = 2, count - 1 do
              rasterTriangle(state, screen[1], screen[pointIndex], screen[pointIndex + 1], faceColor)
            end
            if debugStats then state.profile.rasterMs=state.profile.rasterMs+(os.clock()-rasterStart)*1000 end
          elseif debugStats then
            state.profile.clippingMs=state.profile.clippingMs+(os.clock()-clipStart)*1000
          end
        end
      elseif debugStats then
        state.profile.cullingMs=state.profile.cullingMs+(os.clock()-cullStart)*1000
      end
    end
    return triangleCount
  end

  -- Edge siluet: batas mesh dan pasangan face dengan orientasi kamera berbeda.
  local function silhouetteEdges(mesh, cameraVertices)
    local edgeMap, ordered, result = {}, {}, {}
    for faceIndex=1,#mesh.faces do
      local face=mesh.faces[faceIndex]
      local a=cameraVertices[face[1]]
      local normalX,normalY,normalZ=0,0,0
      for i=2,#face-1 do
        local b,c=cameraVertices[face[i]],cameraVertices[face[i+1]]
        local abx,aby,abz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local acx,acy,acz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        normalX,normalY,normalZ=aby*acz-abz*acy,abz*acx-abx*acz,abx*acy-aby*acx
        if normalX*normalX+normalY*normalY+normalZ*normalZ>1e-16 then break end
      end
      local centerX,centerY,centerZ=0,0,0
      for i=1,#face do
        local vertex=cameraVertices[face[i]]
        centerX,centerY,centerZ=centerX+vertex[1],centerY+vertex[2],centerZ+vertex[3]
      end
      local facing=normalX*centerX+normalY*centerY+normalZ*centerZ<0
      for i=1,#face do
        local va,vb=face[i],face[i%#face+1]
        local low,high=va<vb and va or vb,va<vb and vb or va
        local key=low..":"..high
        local edge=edgeMap[key]
        if edge then
          edge.count=edge.count+1
          if edge.facing~=facing then edge.silhouette=true end
        else
          edge={a=low,b=high,facing=facing,count=1}
          edgeMap[key]=edge
          ordered[#ordered+1]=edge
        end
      end
    end
    for i=1,#ordered do
      local edge=ordered[i]
      if edge.count==1 or edge.silhouette then result[#result+1]={edge.a,edge.b} end
    end
    return result
  end

  function M.silhouetteEdges(mesh,cameraVertices)
    return silhouetteEdges(mesh,cameraVertices)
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
    local width = state.renderWidth
    for i = 1, state.touchedCount do
      local index = state.touched[i]
      local value = state.pixels[index]
      if value ~= 0 then
        local offset = index - 1
        image:putPixel(offset % width, math.floor(offset / width), value)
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

  function M.update(state, scene, camera, width, height, renderScale, displayMode, theme, interactive, showGrid, debugStats)
    local startTime = os.clock()
    local profile = state.profile or {}
    state.profile = profile
    local requestedScale=renderScale
    local manualScale=renderScale=="Auto" and 1 or math.max(1,math.min(4,math.floor(tonumber(renderScale) or 1)))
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
    local maxPixels = interactive and 150000 or 600000
    local automaticScale = math.max(1, math.ceil(math.sqrt(width * height / maxPixels)))
    local effectiveScale=math.max(manualScale,automaticScale)
    state.requestedScale,state.effectiveScale=requestedScale,effectiveScale
    resizeBuffers(state, width, height, effectiveScale)
    state.camera, state.renderScale, state.displayMode = camera, effectiveScale, displayMode
    state.theme = theme
    state.debugStats=debugStats
    profile.cullingMs,profile.clippingMs,profile.rasterMs=0,0,0
    profile.transformMs,profile.outlineMs,profile.sortMs=0,0,0
    state.view = camera:getViewMatrix(state.viewMatrix)
    state.viewMatrix = state.view
    local projection = camera:getProjectionMatrix(state.renderWidth / state.renderHeight, state.projectionMatrix)
    state.projectionMatrix = projection
    local gridProjection = camera:getProjectionMatrix(state.renderWidth / state.renderHeight, state.gridProjectionMatrix)
    state.gridProjectionMatrix = gridProjection
    math3d.transformDirection(state.view, LIGHT_WORLD, state.lightCamera)
    math3d.normalize(state.lightCamera, state.lightCamera)

    local clearStart = os.clock()
    for i = 1, state.touchedCount do
      local index = state.touched[i]
      state.pixels[index], state.zbuffer[index], state.touchedMark[index] = 0, math.huge, nil
      state.touched[i] = nil
    end
    state.touchedCount = 0
    for i = 1, #state.grid do state.gridUsed[i] = 0 end
    profile.clearMs = (os.clock() - clearStart) * 1000
    local gridProjectStart = os.clock()
    -- Grid utuh dengan jarak satu unit; baris kelima diberi bobot lebih terang.
    if showGrid ~= false then
      for i = -10, 10 do
        local group = i % 5 == 0 and MAJOR or MINOR
        addGridSegment(state, camera, gridProjection, state.renderWidth, state.renderHeight, i, 0, -10, i, 0, 10, group)
        addGridSegment(state, camera, gridProjection, state.renderWidth, state.renderHeight, -10, 0, i, 10, 0, i, group)
      end
      addGridSegment(state, camera, gridProjection, state.renderWidth, state.renderHeight, -10, 0, 0, 10, 0, 0, X_AXIS)
      addGridSegment(state, camera, gridProjection, state.renderWidth, state.renderHeight, 0, -10, 0, 0, 10, 0, Y_AXIS)
      addGridSegment(state, camera, gridProjection, state.renderWidth, state.renderHeight, 0, 0, -10, 0, 0, 10, Z_AXIS)
    end
    profile.gridProjectMs = (os.clock() - gridProjectStart) * 1000

    -- Painter's order: garis grid lebih dulu, lalu permukaan objek menimpanya.
    local gridRasterStart=os.clock()
    local gridColors = { theme.grid, theme.gridMajor, theme.x, theme.y, theme.z }
    for group = 1, #state.grid do
      local packed = gridColors[group]
      local color = app.pixelColor.rgba(packed[1], packed[2], packed[3], 255)
      for i = 1, state.gridUsed[group] do
        local line = state.grid[group][i]
        state.lineA[1], state.lineA[2], state.lineA[3] = line[1], line[2], line[3]
        state.lineB[1], state.lineB[2], state.lineB[3] = line[4], line[5], line[6]
        rasterLine(state, state.lineA, state.lineB, color, false)
      end
    end
    profile.gridRasterMs=(os.clock()-gridRasterStart)*1000
    profile.gridMs=profile.gridProjectMs+profile.gridRasterMs

    local triangleCount = 0
    local selectedMesh,selectedVertices
    for edgeIndex = #state.edges, 1, -1 do state.edges[edgeIndex] = nil end
    state.cameraVertices = nil
    for objectIndex = 1, #objects do
      local object = objects[objectIndex]
      if object.visible then
        local mesh = object.mesh
        local transformStart=os.clock()
        local objectCache = prepareMesh(state, mesh, object.id)
        local world = math3d.mat4_compose(object.position, object.rotation, object.scale)
        local viewWorld = math3d.mat4_multiply(state.view, world)
        local cameraVertices = objectCache.cameraVertices
        for vertexIndex = 1, #mesh.vertices do
          math3d.transformPoint(viewWorld, mesh.vertices[vertexIndex], cameraVertices[vertexIndex])
        end
        profile.transformMs=profile.transformMs+(os.clock()-transformStart)*1000
        if object.id==scene.selectedId then selectedMesh,selectedVertices=mesh,cameraVertices end
        if objectIndex == 1 then state.cameraVertices = cameraVertices end
        local geometry = objectCache.geometry
        triangleCount = triangleCount + #geometry.triangles
        for i = 1, #geometry.edges do state.edges[#state.edges + 1] = geometry.edges[i] end
        local baseColor = object.color or theme.model
        if displayMode ~= "wireframe" then
          rasterFaces(state, mesh, cameraVertices, geometry.triangles, projection, app.pixelColor, baseColor)
        end
        if displayMode ~= "solid" then
          local wireStart=debugStats and os.clock()
          rasterWire(state, cameraVertices, geometry.edges, projection, app.pixelColor,
            displayMode == "solid+wire", theme.wire)
          if debugStats then profile.rasterMs=profile.rasterMs+(os.clock()-wireStart)*1000 end
        end
      end
    end
    if selectedMesh and selectedVertices then
      local outlineStart=os.clock()
      local edges=silhouetteEdges(selectedMesh,selectedVertices)
      rasterWire(state,selectedVertices,edges,projection,app.pixelColor,true,theme.selectionOutline)
      profile.outlineMs=(os.clock()-outlineStart)*1000
    end
    local imageStart = os.clock()
    writePixelsToImage(state, app.pixelColor, theme)
    profile.imageMs = (os.clock() - imageStart) * 1000
    state.triangleCount = triangleCount
    state.renderMs = (os.clock() - startTime) * 1000
    profile.sortMs=0
    if debugStats then
      local measured=profile.clearMs+profile.gridMs+profile.transformMs+profile.cullingMs+
        profile.clippingMs+profile.rasterMs+profile.sortMs+profile.outlineMs+profile.imageMs
      profile.otherMs=math.max(0,state.renderMs-measured)
    end
    state.dirty = false
    return state.renderMs, triangleCount
  end

  function M.draw(state, context, gizmo)
    local theme = state.theme
    local imageStart = os.clock()
    context:drawImage(state.image, 0, 0, state.renderWidth, state.renderHeight,
      0, 0, state.imageWidth, state.imageHeight)
    state.profile.imageDrawMs = (os.clock() - imageStart) * 1000
    state.profile.blitMs=state.profile.imageDrawMs
    state.profile.gridDrawMs = 0
    if gizmo and state.drawGizmo then state.drawGizmo(context, gizmo, theme) end
  end

  return M
end
