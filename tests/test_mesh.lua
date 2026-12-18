-- Tes headless mesh; lokasi modul diturunkan dari lokasi file tes.
local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end
local Mesh = dofile(projectRoot .. "/extension/src/mesh.lua")
local primitives = dofile(projectRoot .. "/extension/src/primitives.lua")(Mesh)
local passed, failed = 0, 0

local function check(name, condition, expected, actual)
  if condition then
    passed = passed + 1
    print("PASS: " .. name)
  else
    failed = failed + 1
    print("FAIL: " .. name .. " (diharapkan " .. tostring(expected) .. ", didapat " .. tostring(actual) .. ")")
  end
end

local function eulerIsTwo(mesh)
  local edges = mesh:computeEdges()
  return #mesh.vertices - #edges + #mesh.faces == 2
end

local function normalsPointOutward(mesh)
  local normals, centers = mesh:computeFaceNormals()
  for faceIndex = 1, #mesh.faces do
    local normal, center = normals[faceIndex], centers[faceIndex]
    local dot = normal[1] * center[1] + normal[2] * center[2] + normal[3] * center[3]
    if dot <= 1e-8 then return false, faceIndex, dot end
  end
  return true
end

local cube = primitives.cube(2)
check("kubus punya 8 vertex, 6 face, 12 edge",
  #cube.vertices == 8 and #cube.faces == 6 and #cube:computeEdges() == 12,
  "8/6/12", #cube.vertices .. "/" .. #cube.faces .. "/" .. #cube:computeEdges())

local primitiveCases = {
  { "cube", cube, true, 8, 6, 12 },
  { "plane", primitives.plane(2), false, 4, 1, 4 },
  { "cylinder", primitives.cylinder(1, 2, 8), true, 16, 10, 24 },
  { "sphere", primitives.sphere(1, 8, 4), true, 26, 32, 56 },
  { "cone", primitives.cone(1, 2, 8), true, 9, 9, 16 }
}
for i = 1, #primitiveCases do
  local item = primitiveCases[i]
  local mesh = item[2]
  local edges = mesh:computeEdges()
  local edgeCount = #edges
  local validEdges = true
  local seenEdges = {}
  for edgeIndex = 1, edgeCount do
    local edge = edges[edgeIndex]
    local low, high = math.min(edge[1], edge[2]), math.max(edge[1], edge[2])
    local key = low .. ":" .. high
    if not mesh.vertices[edge[1]] or not mesh.vertices[edge[2]] or seenEdges[key] then validEdges = false end
    seenEdges[key] = true
  end
  check(item[1] .. " jumlah vertex/face/edge",
    #mesh.vertices == item[4] and #mesh.faces == item[5] and edgeCount == item[6] and validEdges,
    item[4] .. "/" .. item[5] .. "/" .. item[6],
    #mesh.vertices .. "/" .. #mesh.faces .. "/" .. edgeCount)
  if item[3] then
    check(item[1] .. " memenuhi karakteristik Euler", eulerIsTwo(mesh), 2,
      #mesh.vertices - #mesh:computeEdges() + #mesh.faces)
  end
  if item[1] == "plane" then
    local normals = mesh:computeFaceNormals()
    check("plane normal mengarah ke +Y", normals[1][2] > 0, "+Y", normals[1][2])
  else
    local valid, faceIndex, dot = normalsPointOutward(mesh)
    check(item[1] .. " normal face menghadap ke luar", valid, "dot positif",
      valid and "dot positif" or ("face " .. tostring(faceIndex) .. ": " .. tostring(dot)))
  end
end

local countCases = {
  { "kubus triangulasi fan", cube, 12 },
  { "plane triangulasi fan", primitives.plane(2), 2 },
  { "cylinder triangulasi fan", primitives.cylinder(1, 2, 8), 28 },
  -- Dua kutub menghasilkan 16 segitiga; 16 quad tengah menghasilkan 32 lagi.
  { "sphere triangulasi fan", primitives.sphere(1, 8, 4), 48 },
  { "cone triangulasi fan", primitives.cone(1, 2, 8), 14 }
}
for i = 1, #countCases do
  local item = countCases[i]
  local triangles, faceMap = item[2]:getTriangles()
  local mappingValid = #triangles == #faceMap
  for triangleIndex = 1, #faceMap do
    if not item[2].faces[faceMap[triangleIndex]] then mappingValid = false end
  end
  check(item[1], #triangles == item[3] and mappingValid,
    item[3] .. " triangles dengan face map", #triangles .. " triangles")
end

local ngon = Mesh.new()
ngon:addVertex(0, 0, 0)
ngon:addVertex(1, 0, 0)
ngon:addVertex(2, 1, 0)
ngon:addVertex(1, 2, 0)
ngon:addVertex(0, 1, 0)
ngon:addFace({ 1, 2, 3, 4, 5 })
local ngonTriangles, ngonMap = ngon:getTriangles()
check("n-gon menjadi N-2 segitiga dan memetakan face asal",
  #ngonTriangles == 3 and #ngonMap == 3 and ngonMap[1] == 1 and ngonMap[3] == 1,
  "3 triangles mapped to face 1", #ngonTriangles .. " triangles")

local clone = cube:clone()
clone.vertices[1][1] = 123
clone.faces[1][1] = 999
check("clone independen dari mesh asal",
  cube.vertices[1][1] ~= clone.vertices[1][1] and cube.faces[1][1] ~= clone.faces[1][1],
  "vertex dan face terpisah", tostring(cube.vertices[1][1]) .. "/" .. tostring(clone.vertices[1][1]))

local minimum, maximum = cube:getBounds()
check("getBounds mengembalikan batas kubus", minimum[1] == -1 and maximum[1] == 1 and minimum[2] == -1 and maximum[3] == 1,
  "(-1,-1,-1) ke (1,1,1)", table.concat(minimum, ",") .. " ke " .. table.concat(maximum, ","))

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
