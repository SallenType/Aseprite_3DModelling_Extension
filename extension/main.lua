local session = {}

function init(plugin)
  plugin:newCommand{
    id = "Model3DOpen",
    title = "Model 3D...",
    group = "sprite_properties",
    onclick = function()
      local openViewer = dofile(app.fs.joinPath(plugin.path, "src", "viewer.lua"))
      openViewer(session)
    end
  }
end

function exit(plugin)
end
