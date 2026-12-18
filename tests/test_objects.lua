local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end
local math3d = dofile(projectRoot .. "/extension/src/math3d.lua")
local Mesh = dofile(projectRoot .. "/extension/src/mesh.lua")
local primitives = dofile(projectRoot .. "/extension/src/primitives.lua")(Mesh)
local objects = dofile(projectRoot .. "/extension/src/objects.lua")(math3d)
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

local scene = objects.new()
local first = scene:addObject(primitives.cube(2), "Front")
local matrixScene = objects.new()
local transformed = matrixScene:addObject(primitives.cube(1), "Transform")
matrixScene:setTransform(transformed.id, "position", { 2, 3, 4 })
matrixScene:setTransform(transformed.id, "rotation", { 0, 90, 0 })
matrixScene:setTransform(transformed.id, "scale", { 2, 3, 4 })
local point = math3d.transformPoint(matrixScene:getWorldMatrix(transformed), { 1, 0, 0 })
check("world matrix menerapkan skala, rotasi, lalu posisi",
  math3d.approxEqual(point[1], 2) and math3d.approxEqual(point[2], 3) and math3d.approxEqual(point[3], 2),
  "(2,3,2)", table.concat(point, ","))

local back = scene:addObject(primitives.cube(2), "Back")
scene:setTransform(first.id, "position", { 0, 0, 1 })
scene:setTransform(back.id, "position", { 0, 0, -1 })
local hit, distance = objects.pickObject(scene, { 0, 0, 5 }, { 0, 0, -1 })
check("ray memilih objek terdekat saat objek bertumpuk", hit == first and distance == 3, first.id,
  hit and hit.id .. " pada " .. tostring(distance))
local miss = objects.pickObject(scene, { 10, 0, 5 }, { 0, 0, -1 })
check("ray meleset di luar mesh", miss == nil, "nil", miss)
scene:setVisible(first.id, false)
local nextHit = objects.pickObject(scene, { 0, 0, 5 }, { 0, 0, -1 })
check("ray mengabaikan objek tersembunyi", nextHit == back, back.id, nextHit and nextHit.id)
scene:setVisible(first.id, true)

local duplicate = scene:duplicateObject(first.id)
check("duplikat memperoleh id baru dan menjadi terseleksi",
  duplicate.id ~= first.id and duplicate.id ~= back.id and scene:getSelected() == duplicate,
  "id unik dan terseleksi", duplicate.id)
duplicate.mesh.vertices[1][1] = 999
duplicate.position[2] = 999
duplicate.color[1] = 0
check("duplikat independen pada mesh dan transformasi",
  first.mesh.vertices[1][1] ~= duplicate.mesh.vertices[1][1] and first.position[2] ~= duplicate.position[2]
    and first.color[1] ~= duplicate.color[1],
  "nilai terpisah", duplicate.mesh.vertices[1][1])

check("select menolak id yang tidak ada", not scene:select(-1), false, scene.selectedId)
scene:select(first.id)
check("select/getSelected konsisten", scene:getSelected() == first, first.id, scene.selectedId)
scene:removeObject(first.id)
check("hapus objek terpilih membersihkan seleksi", scene:getSelected() == nil, "nil", scene.selectedId)
check("hapus menghapus id dari scene", scene:getObject(first.id) == nil, "nil", scene:getObject(first.id))
check("id berikutnya tetap unik setelah hapus", scene:addObject(primitives.cube(1)).id ~= duplicate.id, "id baru", duplicate.id)

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
