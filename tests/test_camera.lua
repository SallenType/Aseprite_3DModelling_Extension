-- Tes kamera murni; path dihitung dari lokasi file tes.
local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end
local math3d = dofile(projectRoot .. "/extension/src/math3d.lua")
local Camera = dofile(projectRoot .. "/extension/src/camera.lua")(math3d)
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

local camera = Camera.new()
local eye = camera:getEye()
check("kamera mulai melihat titik asal", camera.target[1] == 0 and camera.target[2] == 0 and camera.target[3] == 0 and math3d.distance(eye, camera.target) > 0, "target asal dan jarak positif", camera.distance)

camera:orbit(12, 1000)
check("orbit mengubah yaw dan membatasi pitch", camera.yaw ~= 35 and camera.pitch == 89, "pitch 89", camera.pitch)

local targetBeforePan = { camera.target[1], camera.target[2], camera.target[3] }
camera:pan(20, -10, 480)
check("pan menggeser target", math3d.distance(targetBeforePan, camera.target) > 0, "target berubah", table.concat(camera.target, ","))

camera:zoom(-100000)
check("zoom memiliki batas jarak minimum", camera.distance == 1.25, 1.25, camera.distance)
camera:zoom(100000)
check("zoom memiliki batas jarak maksimum", camera.distance == 80, 80, camera.distance)

camera:setProjection("ortho")
local ortho = camera:getProjectionMatrix(4 / 3)
camera:setProjection("perspective")
local perspective = camera:getProjectionMatrix(4 / 3)
check("kamera menyediakan kedua proyeksi", ortho[16] == 1 and perspective[15] == -1, "ortho dan perspective", tostring(ortho[16]) .. "," .. tostring(perspective[15]))

camera:reset()
check("reset mengembalikan state awal", camera.yaw == 35 and camera.pitch == 25 and camera.distance == 8 and camera.projection == "perspective", "35/25/8/perspective", camera.yaw .. "/" .. camera.pitch .. "/" .. camera.distance .. "/" .. camera.projection)

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
