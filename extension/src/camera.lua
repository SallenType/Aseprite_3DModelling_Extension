-- Kamera orbit tangan kanan; yaw mengitari Y, pitch positif melihat dari atas.
return function(math3d)
  local Camera = {}
  Camera.__index = Camera

  local function clamp(value, minimum, maximum)
    return math3d.clamp(value, minimum, maximum)
  end

  function Camera.new()
    local self = setmetatable({}, Camera)
  self.target = { 0, 0, 0 }
  self.distance = 8
  self.yaw = 35
  self.pitch = 25
  self.fov = 55
  self.near = 0.1
  self.far = 100
  self.projection = "perspective"
    return self
  end

  function Camera:orbit(dx, dy)
  self.yaw = (self.yaw + dx * 0.45) % 360
  self.pitch = clamp(self.pitch + dy * 0.4, -89, 89)
  end

  function Camera:pan(dx, dy, viewportHeight)
  local height = viewportHeight or 480
  local unitsPerPixel = 2 * self.distance * math.tan(math3d.radians(self.fov * 0.5)) / height
  if self.projection == "ortho" then
    unitsPerPixel = 2 * self.distance * math.tan(math3d.radians(self.fov * 0.5)) / height
  end
  local yaw = math3d.radians(self.yaw)
  local pitch = math3d.radians(self.pitch)
  local right = { math.cos(yaw), 0, -math.sin(yaw) }
  local up = {
    -math.sin(yaw) * math.sin(pitch),
    math.cos(pitch),
    -math.cos(yaw) * math.sin(pitch)
  }
  for i = 1, 3 do
    self.target[i] = self.target[i] - right[i] * dx * unitsPerPixel + up[i] * dy * unitsPerPixel
  end
  end

  function Camera:zoom(delta)
  self.distance = clamp(self.distance * math.exp(delta * 0.001), 1.25, 80)
  end

  function Camera:reset()
  self.target[1], self.target[2], self.target[3] = 0, 0, 0
  self.distance, self.yaw, self.pitch = 8, 35, 25
  self.fov, self.near, self.far = 55, 0.1, 100
  self.projection = "perspective"
  end

  function Camera:getEye(out)
  out = out or {}
  local yaw, pitch = math3d.radians(self.yaw), math3d.radians(self.pitch)
  local horizontal = self.distance * math.cos(pitch)
  out[1] = self.target[1] + horizontal * math.sin(yaw)
  out[2] = self.target[2] + self.distance * math.sin(pitch)
  out[3] = self.target[3] + horizontal * math.cos(yaw)
  return out
  end

  function Camera:getViewMatrix(out)
  return math3d.mat4_lookAt(self:getEye(), self.target, { 0, 1, 0 }, out)
  end

  function Camera:getProjectionMatrix(aspect, out)
  if self.projection == "ortho" then
    local halfHeight = self.distance * math.tan(math3d.radians(self.fov * 0.5))
    return math3d.mat4_ortho(-halfHeight * aspect, halfHeight * aspect,
      -halfHeight, halfHeight, self.near, self.far, out)
  end
  return math3d.mat4_perspective(self.fov, aspect, self.near, self.far, out)
  end

  function Camera:setProjection(mode)
  if mode == "perspective" or mode == "ortho" then self.projection = mode end
  end

  return Camera
end
