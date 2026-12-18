-- Konvensi: tangan kanan, Y ke atas; vektor {x,y,z}; matriks row-major, vektor kolom.
-- Sudut API dalam derajat. Euler XYZ berarti R = Rz * Ry * Rx (X lalu Y lalu Z).
-- Fungsi numerik menerima `out` opsional agar loop pemanggil bisa memakai ulang tabel.
local M = {}

local pi = math.pi
local epsilon = 1e-12

local function output3(out, x, y, z)
  out = out or {}
  out[1], out[2], out[3] = x, y, z
  return out
end

local function output16(out)
  out = out or {}
  return out
end

function M.vec3(x, y, z, out)
  return output3(out, x or 0, y or 0, z or 0)
end

function M.add(a, b, out)
  return output3(out, a[1] + b[1], a[2] + b[2], a[3] + b[3])
end

function M.sub(a, b, out)
  return output3(out, a[1] - b[1], a[2] - b[2], a[3] - b[3])
end

function M.scale(v, scalar, out)
  return output3(out, v[1] * scalar, v[2] * scalar, v[3] * scalar)
end

function M.dot(a, b)
  return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

function M.cross(a, b, out)
  return output3(out,
    a[2] * b[3] - a[3] * b[2],
    a[3] * b[1] - a[1] * b[3],
    a[1] * b[2] - a[2] * b[1])
end

function M.length(v)
  return math.sqrt(M.dot(v, v))
end

function M.normalize(v, out)
  local length = M.length(v)
  if length <= epsilon then
    return output3(out, 0, 0, 0)
  end
  local inverseLength = 1 / length
  return output3(out, v[1] * inverseLength, v[2] * inverseLength, v[3] * inverseLength)
end

function M.lerp(a, b, t, out)
  return output3(out,
    a[1] + (b[1] - a[1]) * t,
    a[2] + (b[2] - a[2]) * t,
    a[3] + (b[3] - a[3]) * t)
end

function M.distance(a, b)
  local x, y, z = a[1] - b[1], a[2] - b[2], a[3] - b[3]
  return math.sqrt(x * x + y * y + z * z)
end

function M.radians(degrees)
  return degrees * pi / 180
end

function M.degrees(radians)
  return radians * 180 / pi
end

function M.clamp(value, minimum, maximum)
  if value < minimum then return minimum end
  if value > maximum then return maximum end
  return value
end

function M.approxEqual(a, b, eps)
  return math.abs(a - b) <= (eps or 1e-9)
end

function M.mat4_identity(out)
  out = output16(out)
  for i = 1, 16 do out[i] = 0 end
  out[1], out[6], out[11], out[16] = 1, 1, 1, 1
  return out
end

function M.mat4_multiply(a, b, out)
  out = output16(out)
  local a1, a2, a3, a4 = a[1], a[2], a[3], a[4]
  local a5, a6, a7, a8 = a[5], a[6], a[7], a[8]
  local a9, a10, a11, a12 = a[9], a[10], a[11], a[12]
  local a13, a14, a15, a16 = a[13], a[14], a[15], a[16]
  local b1, b2, b3, b4 = b[1], b[2], b[3], b[4]
  local b5, b6, b7, b8 = b[5], b[6], b[7], b[8]
  local b9, b10, b11, b12 = b[9], b[10], b[11], b[12]
  local b13, b14, b15, b16 = b[13], b[14], b[15], b[16]
  local v1 = a1*b1 + a2*b5 + a3*b9 + a4*b13
  local v2 = a1*b2 + a2*b6 + a3*b10 + a4*b14
  local v3 = a1*b3 + a2*b7 + a3*b11 + a4*b15
  local v4 = a1*b4 + a2*b8 + a3*b12 + a4*b16
  local v5 = a5*b1 + a6*b5 + a7*b9 + a8*b13
  local v6 = a5*b2 + a6*b6 + a7*b10 + a8*b14
  local v7 = a5*b3 + a6*b7 + a7*b11 + a8*b15
  local v8 = a5*b4 + a6*b8 + a7*b12 + a8*b16
  local v9 = a9*b1 + a10*b5 + a11*b9 + a12*b13
  local v10 = a9*b2 + a10*b6 + a11*b10 + a12*b14
  local v11 = a9*b3 + a10*b7 + a11*b11 + a12*b15
  local v12 = a9*b4 + a10*b8 + a11*b12 + a12*b16
  local v13 = a13*b1 + a14*b5 + a15*b9 + a16*b13
  local v14 = a13*b2 + a14*b6 + a15*b10 + a16*b14
  local v15 = a13*b3 + a14*b7 + a15*b11 + a16*b15
  local v16 = a13*b4 + a14*b8 + a15*b12 + a16*b16
  out[1], out[2], out[3], out[4] = v1, v2, v3, v4
  out[5], out[6], out[7], out[8] = v5, v6, v7, v8
  out[9], out[10], out[11], out[12] = v9, v10, v11, v12
  out[13], out[14], out[15], out[16] = v13, v14, v15, v16
  return out
end

function M.mat4_translation(x, y, z, out)
  out = M.mat4_identity(out)
  out[4], out[8], out[12] = x, y, z
  return out
end

function M.mat4_scale(x, y, z, out)
  out = M.mat4_identity(out)
  out[1], out[6], out[11] = x, y, z
  return out
end

function M.mat4_rotationX(angle, out)
  local c, s = math.cos(M.radians(angle)), math.sin(M.radians(angle))
  out = M.mat4_identity(out)
  out[6], out[7], out[10], out[11] = c, -s, s, c
  return out
end

function M.mat4_rotationY(angle, out)
  local c, s = math.cos(M.radians(angle)), math.sin(M.radians(angle))
  out = M.mat4_identity(out)
  out[1], out[3], out[9], out[11] = c, s, -s, c
  return out
end

function M.mat4_rotationZ(angle, out)
  local c, s = math.cos(M.radians(angle)), math.sin(M.radians(angle))
  out = M.mat4_identity(out)
  out[1], out[2], out[5], out[6] = c, -s, s, c
  return out
end

function M.mat4_fromEuler(rx, ry, rz, out)
  local rxm, rym, rzm = M.mat4_rotationX(rx), M.mat4_rotationY(ry), M.mat4_rotationZ(rz)
  local temp = M.mat4_multiply(rym, rxm)
  return M.mat4_multiply(rzm, temp, out)
end

function M.mat4_compose(position, eulerDeg, scale, out)
  local rotation = M.mat4_fromEuler(eulerDeg[1], eulerDeg[2], eulerDeg[3])
  local scaling = M.mat4_scale(scale[1], scale[2], scale[3])
  local translation = M.mat4_translation(position[1], position[2], position[3])
  local rotatedScaled = M.mat4_multiply(rotation, scaling)
  return M.mat4_multiply(translation, rotatedScaled, out)
end

function M.mat4_transpose(matrix, out)
  out = output16(out)
  local a1, a2, a3, a4 = matrix[1], matrix[2], matrix[3], matrix[4]
  local a5, a6, a7, a8 = matrix[5], matrix[6], matrix[7], matrix[8]
  local a9, a10, a11, a12 = matrix[9], matrix[10], matrix[11], matrix[12]
  local a13, a14, a15, a16 = matrix[13], matrix[14], matrix[15], matrix[16]
  out[1], out[2], out[3], out[4] = a1, a5, a9, a13
  out[5], out[6], out[7], out[8] = a2, a6, a10, a14
  out[9], out[10], out[11], out[12] = a3, a7, a11, a15
  out[13], out[14], out[15], out[16] = a4, a8, a12, a16
  return out
end

function M.mat4_inverse(matrix, out)
  local rows = {}
  for row = 1, 4 do
    rows[row] = {}
    for column = 1, 4 do rows[row][column] = matrix[(row - 1) * 4 + column] end
    for column = 1, 4 do rows[row][column + 4] = row == column and 1 or 0 end
  end
  for column = 1, 4 do
    local pivot = column
    for row = column + 1, 4 do
      if math.abs(rows[row][column]) > math.abs(rows[pivot][column]) then pivot = row end
    end
    if math.abs(rows[pivot][column]) <= epsilon then return nil end
    rows[column], rows[pivot] = rows[pivot], rows[column]
    local divisor = rows[column][column]
    for j = 1, 8 do rows[column][j] = rows[column][j] / divisor end
    for row = 1, 4 do
      if row ~= column then
        local factor = rows[row][column]
        for j = 1, 8 do rows[row][j] = rows[row][j] - factor * rows[column][j] end
      end
    end
  end
  out = output16(out)
  for row = 1, 4 do
    for column = 1, 4 do out[(row - 1) * 4 + column] = rows[row][column + 4] end
  end
  return out
end

function M.mat4_perspective(fovYDeg, aspect, near, far, out)
  local f = 1 / math.tan(M.radians(fovYDeg) * 0.5)
  out = output16(out)
  for i = 1, 16 do out[i] = 0 end
  out[1], out[6] = f / aspect, f
  out[11] = (far + near) / (near - far)
  out[12] = (2 * far * near) / (near - far)
  out[15] = -1
  return out
end

function M.mat4_ortho(left, right, bottom, top, near, far, out)
  out = M.mat4_identity(out)
  out[1] = 2 / (right - left)
  out[4] = -(right + left) / (right - left)
  out[6] = 2 / (top - bottom)
  out[8] = -(top + bottom) / (top - bottom)
  out[11] = -2 / (far - near)
  out[12] = -(far + near) / (far - near)
  return out
end

function M.mat4_lookAt(eye, target, up, out)
  local forward = M.normalize(M.sub(target, eye))
  local side = M.normalize(M.cross(forward, up))
  local actualUp = M.cross(side, forward)
  out = output16(out)
  out[1], out[2], out[3], out[4] = side[1], side[2], side[3], -M.dot(side, eye)
  out[5], out[6], out[7], out[8] = actualUp[1], actualUp[2], actualUp[3], -M.dot(actualUp, eye)
  out[9], out[10], out[11], out[12] = -forward[1], -forward[2], -forward[3], M.dot(forward, eye)
  out[13], out[14], out[15], out[16] = 0, 0, 0, 1
  return out
end

local function multiply4(matrix, x, y, z, w)
  return matrix[1] * x + matrix[2] * y + matrix[3] * z + matrix[4] * w,
    matrix[5] * x + matrix[6] * y + matrix[7] * z + matrix[8] * w,
    matrix[9] * x + matrix[10] * y + matrix[11] * z + matrix[12] * w,
    matrix[13] * x + matrix[14] * y + matrix[15] * z + matrix[16] * w
end

function M.transformPoint(matrix, vector, out)
  local x, y, z, w = multiply4(matrix, vector[1], vector[2], vector[3], 1)
  if math.abs(w) > epsilon and w ~= 1 then x, y, z = x / w, y / w, z / w end
  return output3(out, x, y, z)
end

function M.transformDirection(matrix, vector, out)
  local x, y, z = multiply4(matrix, vector[1], vector[2], vector[3], 0)
  return output3(out, x, y, z)
end

function M.projectToScreen(viewProj, vector, width, height, out)
  local cx, cy, cz, cw = multiply4(viewProj, vector[1], vector[2], vector[3], 1)
  if math.abs(cw) <= epsilon then return nil, nil, nil, cw, false end
  local nx, ny, nz = cx / cw, cy / cw, cz / cw
  local x, y = (nx + 1) * width * 0.5, (1 - ny) * height * 0.5
  local depth = (nz + 1) * 0.5
  local visible = cw > 0 and nx >= -1 and nx <= 1 and ny >= -1 and ny <= 1 and nz >= -1 and nz <= 1
  if out then out[1], out[2], out[3], out[4], out[5] = x, y, depth, cw, visible end
  return x, y, depth, cw, visible
end

function M.rayFromScreen(sx, sy, width, height, viewMatrix, projMatrix)
  local viewProjection = M.mat4_multiply(projMatrix, viewMatrix)
  local inverse = M.mat4_inverse(viewProjection)
  if not inverse then return nil, nil end
  local nx, ny = 2 * sx / width - 1, 1 - 2 * sy / height
  local nearX, nearY, nearZ, nearW = multiply4(inverse, nx, ny, -1, 1)
  local farX, farY, farZ, farW = multiply4(inverse, nx, ny, 1, 1)
  if math.abs(nearW) <= epsilon or math.abs(farW) <= epsilon then return nil, nil end
  local origin = { nearX / nearW, nearY / nearW, nearZ / nearW }
  local farPoint = { farX / farW, farY / farW, farZ / farW }
  return origin, M.normalize(M.sub(farPoint, origin))
end

function M.rayTriangle(origin, direction, a, b, c)
  local edge1, edge2 = M.sub(b, a), M.sub(c, a)
  local p = M.cross(direction, edge2)
  local determinant = M.dot(edge1, p)
  if math.abs(determinant) <= epsilon then return nil end
  local inverseDeterminant = 1 / determinant
  local tvec = M.sub(origin, a)
  local u = M.dot(tvec, p) * inverseDeterminant
  if u < 0 or u > 1 then return nil end
  local q = M.cross(tvec, edge1)
  local v = M.dot(direction, q) * inverseDeterminant
  if v < 0 or u + v > 1 then return nil end
  local t = M.dot(edge2, q) * inverseDeterminant
  if t < 0 then return nil end
  return t
end

function M.rayPlane(origin, direction, planePoint, planeNormal)
  local denominator = M.dot(direction, planeNormal)
  if math.abs(denominator) <= epsilon then return nil end
  local t = M.dot(M.sub(planePoint, origin), planeNormal) / denominator
  if t < 0 then return nil end
  return t
end

return M
