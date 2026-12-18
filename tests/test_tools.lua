local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end
local math3d = dofile(projectRoot .. "/extension/src/math3d.lua")
local Mesh = dofile(projectRoot .. "/extension/src/mesh.lua")
local primitives = dofile(projectRoot .. "/extension/src/primitives.lua")(Mesh)
local objects = dofile(projectRoot .. "/extension/src/objects.lua")(math3d)
local tools = dofile(projectRoot .. "/extension/src/tools.lua")(math3d)
local scene = objects.new()
local object = scene:addObject(primitives.cube(1))
local state = tools.new()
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

local gizmo = { mode = "move", axes = { { name = "x", x1 = 0, y1 = 0, x2 = 100, y2 = 0 } } }
check("hit-test memilih handle dalam toleransi", tools.hitTest(gizmo, 50, 5, 8) == "x", "x", tools.hitTest(gizmo, 50, 5, 8))
check("hit-test menolak titik di luar toleransi", tools.hitTest(gizmo, 50, 20, 8) == nil, "nil", tools.hitTest(gizmo, 50, 20, 8))
tools.beginDrag(state, object, gizmo, 50, 0)
tools.drag(state, scene, object, 60, 0, true)
check("snap move Ctrl membulatkan ke seperempat unit", object.position[1] == 0.25, 0.25, object.position[1])
tools.endDrag(state)

tools.setMode(state, "rotate")
local Camera = dofile(projectRoot .. "/extension/src/camera.lua")(math3d)
local builtGizmo = tools.buildGizmo(state, object, Camera.new(), 640, 480)
local hasRotateRings = builtGizmo ~= nil and #builtGizmo.axes == 3
for i = 1, #(builtGizmo and builtGizmo.axes or {}) do
  local axis = builtGizmo.axes[i]
  if axis and (not axis.points or #axis.points ~= 33) then hasRotateRings = false end
end
check("gizmo rotate membangun titik cincin untuk hit-test", hasRotateRings, true, hasRotateRings)
local rotateGizmo = {
  mode = "rotate",
  axes = { { name = "z", x1 = 0, y1 = 0, x2 = 100, y2 = 0, points = { { 0, 0 }, { 100, 0 } } } }
}
tools.beginDrag(state, object, rotateGizmo, 0, 0)
tools.drag(state, scene, object, 10, 0, true)
check("snap rotate Ctrl membulatkan ke 15 derajat", object.rotation[3] == 15, 15, object.rotation[3])
tools.endDrag(state)

tools.setMode(state, "scale")
local scaleGizmo = { mode = "scale", axes = { { name = "y", x1 = 0, y1 = 0, x2 = 100, y2 = 0 } } }
tools.beginDrag(state, object, scaleGizmo, 0, 0)
tools.drag(state, scene, object, 16, 0, true)
check("snap scale Ctrl membulatkan ke seperempat", object.scale[2] == 1.25, 1.25, object.scale[2])
check("mode alat dibatasi pada Move Rotate Scale", not tools.setMode(state, "edit"), false, state.mode)

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
