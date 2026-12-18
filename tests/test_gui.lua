local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end
local math3d = dofile(projectRoot .. "/extension/src/math3d.lua")
local Mesh = dofile(projectRoot .. "/extension/src/mesh.lua")
local primitives = dofile(projectRoot .. "/extension/src/primitives.lua")(Mesh)
local objects = dofile(projectRoot .. "/extension/src/objects.lua")(math3d)
local tools = dofile(projectRoot .. "/extension/src/tools.lua")(math3d)
local gui = dofile(projectRoot .. "/extension/src/gui.lua")
local UI = dofile(projectRoot .. "/extension/src/ui.lua")(gui, primitives)
local scene, camera = objects.new(gui.theme.model), dofile(projectRoot .. "/extension/src/camera.lua")(math3d).new()
local ui = UI.new(scene, tools.new(), camera)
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

ui:layout(1000, 650)
local addControl = ui:hitTest(230, 40)
check("hit-test UI menemukan tombol tambah", addControl and addControl.id == "add", "add", addControl and addControl.id)
local emptyPanel = ui:hitTest(240, 600)
check("klik ruang panel kosong tetap tertangkap UI", emptyPanel and emptyPanel.id == "panel", "panel", emptyPanel and emptyPanel.id)
ui:handleClick(addControl)
ui:layout(1000, 650)
check("UI menambah objek melalui controller", #scene.objects == 1 and scene:getSelected() ~= nil,
  "1 objek terseleksi", #scene.objects .. " objek")

-- Baris pertama mulai pada y=86; klik titik tengah baris, bukan ruang panel di atasnya.
local itemControl = ui:hitTest(30, 95)
check("hit-test menemukan baris objek", itemControl and itemControl.id == "object:1", "object:1", itemControl and itemControl.id)
ui:handleClick(itemControl)
check("klik baris objek memilih id itu", scene:getSelected() == scene.objects[1], 1, scene.selectedId)
ui:layout(1000, 650)
local fieldFound = false
for i = 1, #ui.gui.controls do
  if ui.gui.controls[i].id == "value:position:1" then fieldFound = true end
end
check("panel menyediakan input angka transform", fieldFound, true, fieldFound)
ui:setValue("position", 1, 2.5)
check("edit input UI memakai setter scene", scene:getSelected().position[1] == 2.5, 2.5, scene:getSelected().position[1])

ui.gui:scrollBy(-1, 12)
check("daftar objek dapat digulir", ui.gui.scroll > 0, "scroll positif", ui.gui.scroll)
check("tabel pintasan pusat tersedia", gui.keymap.Delete == "delete" and gui.keymap.KeyG == "move",
  "Delete dan G", tostring(gui.keymap.Delete) .. "/" .. tostring(gui.keymap.KeyG))

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
