function init(plugin)
  plugin:newCommand{
    id = "Model3DOpen",
    title = "Model 3D...",
    group = "sprite_properties",
    onclick = function()
      dofile(app.fs.joinPath(plugin.path, "src", "viewer.lua"))
    end
  }
end

function exit(plugin)
end
