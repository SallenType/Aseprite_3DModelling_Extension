-- debug.getinfo adalah bagian pustaka Debug Lua yang didokumentasikan Aseprite.
local testSource = debug.getinfo(1, "S").source:sub(2)
local projectRoot = testSource:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
if projectRoot == "" then projectRoot = "." end
local math3d = dofile(projectRoot .. "/extension/src/math3d.lua")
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

local function close(a, b, eps)
  return math3d.approxEqual(a, b, eps or 1e-8)
end

local function matrixClose(a, b)
  for i = 1, 16 do
    if not close(a[i], b[i]) then return false end
  end
  return true
end

local identity = math3d.mat4_identity()
local point = math3d.transformPoint(identity, { 2, -3, 4 })
check("identity tidak mengubah titik", close(point[1], 2) and close(point[2], -3) and close(point[3], 4), "(2,-3,4)", table.concat(point, ","))

local cross = math3d.cross({ 1, 0, 0 }, { 0, 1, 0 })
check("cross product basis X x Y = Z", cross[1] == 0 and cross[2] == 0 and cross[3] == 1, "(0,0,1)", table.concat(cross, ","))

local normalized = math3d.normalize({ 3, 4, 0 })
check("normalize menghasilkan panjang 1", close(math3d.length(normalized), 1), 1, math3d.length(normalized))

local translation = math3d.mat4_translation(5, 6, 7)
local scaling = math3d.mat4_scale(2, 3, 4)
local combined = math3d.mat4_multiply(translation, scaling)
local transformed = math3d.transformPoint(combined, { 1, 1, 1 })
check("perkalian matriks translasi lalu skala", transformed[1] == 7 and transformed[2] == 9 and transformed[3] == 11, "(7,9,11)", table.concat(transformed, ","))

local matrices = {
  identity,
  combined,
  math3d.mat4_compose({ 3, -2, 5 }, { 23, 41, -17 }, { 2, 0.5, 3 }),
  math3d.mat4_compose({ -8, 1, 0.25 }, { -90, 12, 180 }, { 1.5, 2, 0.75 })
}
local inversesValid = true
for i = 1, #matrices do
  local inverse = math3d.mat4_inverse(matrices[i])
  if not inverse or not matrixClose(math3d.mat4_multiply(inverse, matrices[i]), identity) then inversesValid = false end
end
check("inverse matriks kombinasi menghasilkan identity", inversesValid, "identity", inversesValid and "identity" or "matriks berbeda")
check("inverse matriks singular menghasilkan nil", math3d.mat4_inverse(math3d.mat4_scale(1, 0, 1)) == nil, "nil", "bukan nil")

local rotated = math3d.transformDirection(math3d.mat4_rotationY(90), { 1, 0, 0 })
check("rotationY 90 derajat", close(rotated[1], 0) and close(rotated[2], 0) and close(rotated[3], -1), "(0,0,-1)", table.concat(rotated, ","))

local view = math3d.mat4_lookAt({ 0, 0, 5 }, { 0, 0, 0 }, { 0, 1, 0 })
local targetInView = math3d.transformPoint(view, { 0, 0, 0 })
check("lookAt menempatkan target di depan kamera", close(targetInView[1], 0) and close(targetInView[2], 0) and targetInView[3] < 0, "z negatif", table.concat(targetInView, ","))

local projection = math3d.mat4_perspective(60, 4 / 3, 0.1, 100)
local viewProjection = math3d.mat4_multiply(projection, view)
local sx, sy = math3d.projectToScreen(viewProjection, { 0, 0, 0 }, 480, 360)
check("target di pusat diproyeksikan ke tengah layar", close(sx, 240) and close(sy, 180), "(240,180)", tostring(sx) .. "," .. tostring(sy))

local rayOrigin, rayDirection = math3d.rayFromScreen(240, 180, 480, 360, view, projection)
local rayAim = rayOrigin and math3d.rayPlane(rayOrigin, rayDirection, { 0, 0, 0 }, { 0, 0, 1 })
check("ray tengah layar mengarah ke target", rayAim ~= nil and rayAim > 0, "t positif", rayAim)

local hit = math3d.rayTriangle({ 0.25, 0.25, 1 }, { 0, 0, -1 }, { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 })
local miss = math3d.rayTriangle({ 2, 2, 1 }, { 0, 0, -1 }, { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 })
check("rayTriangle mengenai segitiga", close(hit or -1, 1), 1, hit)
check("rayTriangle meleset dari segitiga", miss == nil, "nil", miss)

local parallel = math3d.rayPlane({ 0, 1, 0 }, { 1, 0, 0 }, { 0, 0, 0 }, { 0, 1, 0 })
check("rayPlane sejajar mengembalikan nil", parallel == nil, "nil", parallel)

print("Ringkasan: " .. passed .. " lulus, " .. failed .. " gagal")
