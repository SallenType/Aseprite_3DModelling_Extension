-- Face memakai winding CCW jika dilihat dari luar, sehingga normal mengarah ke luar.
-- uvs disiapkan kosong; tahap 8 akan mengisi koordinat UV per vertex/face corner.
local Mesh = {}
Mesh.__index = Mesh

function Mesh.new()
  return setmetatable({ vertices = {}, faces = {}, uvs = {} }, Mesh)
end

function Mesh:addVertex(x, y, z)
  self.vertices[#self.vertices + 1] = { x, y, z }
  return #self.vertices
end

function Mesh:addFace(indices)
  local face = {}
  for i = 1, #indices do face[i] = indices[i] end
  self.faces[#self.faces + 1] = face
  return #self.faces
end

function Mesh:clone()
  local copy = Mesh.new()
  for i = 1, #self.vertices do
    local vertex = self.vertices[i]
    copy.vertices[i] = { vertex[1], vertex[2], vertex[3] }
  end
  for i = 1, #self.faces do
    local face = self.faces[i]
    local indices = {}
    for j = 1, #face do indices[j] = face[j] end
    copy.faces[i] = indices
  end
  for key, value in pairs(self.uvs) do
    if type(value) == "table" then
      local uvCopy = {}
      for i = 1, #value do
        if type(value[i]) == "table" then
          uvCopy[i] = { value[i][1], value[i][2] }
        else
          uvCopy[i] = value[i]
        end
      end
      copy.uvs[key] = uvCopy
    else
      copy.uvs[key] = value
    end
  end
  return copy
end

function Mesh:getTriangles()
  local triangles, faceMap = {}, {}
  for faceIndex = 1, #self.faces do
    local face = self.faces[faceIndex]
    for i = 2, #face - 1 do
      triangles[#triangles + 1] = { face[1], face[i], face[i + 1] }
      faceMap[#faceMap + 1] = faceIndex
    end
  end
  return triangles, faceMap
end

function Mesh:computeFaceNormals()
  local normals, centers = {}, {}
  for faceIndex = 1, #self.faces do
    local face = self.faces[faceIndex]
    local nx, ny, nz = 0, 0, 0
    local cx, cy, cz = 0, 0, 0
    for i = 1, #face do
      local a = self.vertices[face[i]]
      local b = self.vertices[face[i % #face + 1]]
      nx = nx + (a[2] - b[2]) * (a[3] + b[3])
      ny = ny + (a[3] - b[3]) * (a[1] + b[1])
      nz = nz + (a[1] - b[1]) * (a[2] + b[2])
      cx, cy, cz = cx + a[1], cy + a[2], cz + a[3]
    end
    local length = math.sqrt(nx * nx + ny * ny + nz * nz)
    if length > 1e-12 then
      normals[faceIndex] = { nx / length, ny / length, nz / length }
    else
      normals[faceIndex] = { 0, 0, 0 }
    end
    local count = #face
    if count > 0 then centers[faceIndex] = { cx / count, cy / count, cz / count } end
  end
  return normals, centers
end

function Mesh:computeEdges()
  local edges, seen = {}, {}
  for faceIndex = 1, #self.faces do
    local face = self.faces[faceIndex]
    for i = 1, #face do
      local a, b = face[i], face[i % #face + 1]
      local low, high = a < b and a or b, a < b and b or a
      local key = low .. ":" .. high
      if not seen[key] then
        seen[key] = true
        edges[#edges + 1] = { low, high }
      end
    end
  end
  return edges
end

function Mesh:getBounds()
  if #self.vertices == 0 then return nil, nil end
  local first = self.vertices[1]
  local minimum, maximum = { first[1], first[2], first[3] }, { first[1], first[2], first[3] }
  for i = 2, #self.vertices do
    local vertex = self.vertices[i]
    for axis = 1, 3 do
      if vertex[axis] < minimum[axis] then minimum[axis] = vertex[axis] end
      if vertex[axis] > maximum[axis] then maximum[axis] = vertex[axis] end
    end
  end
  return minimum, maximum
end

return Mesh
