return function(Mesh)
local M = {}

function M.cube(size)
  local mesh = Mesh.new()
  local h = (size or 1) * 0.5
  local vertices = {
    { -h, -h, -h }, { h, -h, -h }, { h, h, -h }, { -h, h, -h },
    { -h, -h, h }, { h, -h, h }, { h, h, h }, { -h, h, h }
  }
  for i = 1, #vertices do mesh:addVertex(vertices[i][1], vertices[i][2], vertices[i][3]) end
  mesh:addFace({ 2, 3, 7, 6 })
  mesh:addFace({ 5, 8, 4, 1 })
  mesh:addFace({ 4, 8, 7, 3 })
  mesh:addFace({ 1, 2, 6, 5 })
  mesh:addFace({ 5, 6, 7, 8 })
  mesh:addFace({ 2, 1, 4, 3 })
  return mesh
end

function M.plane(size)
  local mesh = Mesh.new()
  local h = (size or 1) * 0.5
  mesh:addVertex(-h, 0, -h)
  mesh:addVertex(-h, 0, h)
  mesh:addVertex(h, 0, h)
  mesh:addVertex(h, 0, -h)
  mesh:addFace({ 1, 2, 3, 4 })
  return mesh
end

function M.cylinder(radius, height, segments)
  local mesh = Mesh.new()
  radius, height = radius or 1, height or 2
  segments = math.max(3, math.floor(segments or 16))
  local halfHeight = height * 0.5
  for i = 0, segments - 1 do
    local angle = 2 * math.pi * i / segments
    local x, z = radius * math.cos(angle), radius * math.sin(angle)
    mesh:addVertex(x, -halfHeight, z)
  end
  for i = 0, segments - 1 do
    local angle = 2 * math.pi * i / segments
    local x, z = radius * math.cos(angle), radius * math.sin(angle)
    mesh:addVertex(x, halfHeight, z)
  end
  for i = 1, segments do
    local nextIndex = i % segments + 1
    mesh:addFace({ i, segments + i, segments + nextIndex, nextIndex })
  end
  local bottom, top = {}, {}
  for i = 1, segments do bottom[#bottom + 1] = i end
  for i = segments, 1, -1 do top[#top + 1] = segments + i end
  mesh:addFace(bottom)
  mesh:addFace(top)
  return mesh
end

function M.sphere(radius, segments, rings)
  local mesh = Mesh.new()
  radius = radius or 1
  segments = math.max(3, math.floor(segments or 16))
  rings = math.max(2, math.floor(rings or 8))
  local top = mesh:addVertex(0, radius, 0)
  local rows = {}
  for ring = 1, rings - 1 do
    local phi = math.pi * ring / rings
    local row = {}
    rows[ring] = row
    for segment = 0, segments - 1 do
      local theta = 2 * math.pi * segment / segments
      row[#row + 1] = mesh:addVertex(
        radius * math.sin(phi) * math.cos(theta),
        radius * math.cos(phi),
        radius * math.sin(phi) * math.sin(theta))
    end
  end
  local bottom = mesh:addVertex(0, -radius, 0)

  for segment = 1, segments do
    local nextSegment = segment % segments + 1
    mesh:addFace({ top, rows[1][nextSegment], rows[1][segment] })
  end
  for ring = 1, rings - 2 do
    for segment = 1, segments do
      local nextSegment = segment % segments + 1
      mesh:addFace({
        rows[ring][segment], rows[ring][nextSegment],
        rows[ring + 1][nextSegment], rows[ring + 1][segment]
      })
    end
  end
  for segment = 1, segments do
    local nextSegment = segment % segments + 1
    mesh:addFace({ rows[rings - 1][segment], rows[rings - 1][nextSegment], bottom })
  end
  return mesh
end

function M.cone(radius, height, segments)
  local mesh = Mesh.new()
  radius, height = radius or 1, height or 2
  segments = math.max(3, math.floor(segments or 16))
  local halfHeight = height * 0.5
  for i = 0, segments - 1 do
    local angle = 2 * math.pi * i / segments
    mesh:addVertex(radius * math.cos(angle), -halfHeight, radius * math.sin(angle))
  end
  local apex = mesh:addVertex(0, halfHeight, 0)
  for i = 1, segments do
    local nextIndex = i % segments + 1
    mesh:addFace({ i, apex, nextIndex })
  end
  local bottom = {}
  for i = 1, segments do bottom[#bottom + 1] = i end
  mesh:addFace(bottom)
  return mesh
end

return M
end
