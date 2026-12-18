-- Regresi headless untuk jalur render awal default yang sebelumnya dapat macet.
local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end

local math3d = dofile(projectRoot .. "/extension/src/math3d.lua")
local Camera = dofile(projectRoot .. "/extension/src/camera.lua")(math3d)
local Mesh = dofile(projectRoot .. "/extension/src/mesh.lua")
local primitives = dofile(projectRoot .. "/extension/src/primitives.lua")(Mesh)
local renderer = dofile(projectRoot .. "/extension/src/render.lua")(math3d)
local theme = dofile(projectRoot .. "/extension/src/gui.lua").theme
local state = renderer.new()
local camera = Camera.new()
local mesh = primitives.cube(2)
local renderMs, triangleCount = renderer.update(state, mesh, camera, 640, 480, 1, "solid+wire", theme)

local nonEmptyDepth = 0
for i = 1, #state.zbuffer do
  if state.zbuffer[i] < math.huge then nonEmptyDepth = nonEmptyDepth + 1 end
end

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

check("render awal cube selesai pada resolusi default", renderMs >= 0, "render selesai", renderMs)
check("renderer memproses triangulasi mesh", triangleCount == 12, 12, triangleCount)
check("wireframe memakai seluruh edge hasil mesh", #state.edges == 12, 12, #state.edges)
check("z-buffer menerima piksel permukaan", nonEmptyDepth > 0, "lebih dari 0", nonEmptyDepth)
check("image output dibuat sesuai ukuran viewport",
  state.image.width == 640 and state.image.height == 480, "640x480",
  tostring(state.image.width) .. "x" .. tostring(state.image.height))

local cameraVertices = {}
local viewMatrix = camera:getViewMatrix()
for i = 1, #mesh.vertices do cameraVertices[i] = math3d.transformPoint(viewMatrix, mesh.vertices[i]) end
local outlineEdges = renderer.silhouetteEdges(mesh, cameraVertices)
check("outline kubus memilih enam edge siluet", #outlineEdges == 6, 6, #outlineEdges)

local interactiveState = renderer.new()
renderer.update(interactiveState, mesh, camera, 1170, 620, "Auto", "solid", theme, true, false)
check("Auto menurunkan resolusi interaktif ke 150 ribu piksel", interactiveState.renderWidth * interactiveState.renderHeight <= 150000,
  "<=150000", interactiveState.renderWidth * interactiveState.renderHeight)
check("Auto aktif pada viewport 1170x620", interactiveState.effectiveScale >= 3, ">=3", interactiveState.effectiveScale)

local sceneModule = dofile(projectRoot .. "/extension/src/objects.lua")(math3d)
local scene = sceneModule.new(theme.model)
scene:addObject(primitives.cube(2), "First")
local second = scene:addObject(primitives.cube(2), "Second")
scene:setTransform(second.id, "position", { 3, 0, 0 })
local sceneState = renderer.new()
local sceneRenderMs, sceneTriangleCount = renderer.update(
  sceneState, scene, camera, 640, 480, 1, "solid+wire", theme)
check("renderer menggambar semua objek scene", sceneTriangleCount == 24 and #sceneState.edges == 24,
  "24 triangles dan 24 edges", sceneTriangleCount .. " triangles dan " .. #sceneState.edges .. " edges")
check("render multi-objek berakhir", sceneRenderMs >= 0, "render selesai", sceneRenderMs)

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
