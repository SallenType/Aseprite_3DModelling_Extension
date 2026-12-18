-- Dialog non-modal dengan kanvas utama; repaint dibatasi satu kali per tick timer.
return function(session)
  session=session or {}
  local sourceDirectory=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
  local function loadModule(name) return dofile(app.fs.joinPath(sourceDirectory,name..".lua")) end
  local math3d=loadModule("math3d")
  local Camera=loadModule("camera")(math3d)
  local render=loadModule("render")(math3d)
  local Mesh=loadModule("mesh")
  local primitives=loadModule("primitives")(Mesh)
  local objects=loadModule("objects")(math3d)
  local tools=loadModule("tools")(math3d)
  local gui=loadModule("gui")
  local UI=loadModule("ui")(gui,primitives)

  local camera=Camera.new()
  local scene=objects.new(gui.theme.model)
  scene:addObject(primitives.cube(2),"cube")
  local toolState=tools.new()
  local ui=UI.new(scene,toolState,camera)
  local renderState=render.new()
  local width,height=800,500
  local dirty,interactive,pendingPaint=true,false,false
  local pointerMode,lastX,lastY,pressX,pressY,pressShift,movedCamera,pickOnRelease,pointerButton
  local toolbarHeight=28
  local dialog,repaintTimer,settleTimer

  local function boundsForWindow()
    local ww,wh=app.window.width,app.window.height
    local bw,bh=math.max(480,math.floor(ww*.85)),math.max(320,math.floor(wh*.85))
    bw,bh=math.min(bw,ww),math.min(bh,wh)
    return Rectangle(math.floor((ww-bw)/2),math.floor((wh-bh)/2),bw,bh)
  end
  local function clampBounds(bounds)
    local ww,wh=app.window.width,app.window.height
    local w=math.max(480,math.min(bounds.width,math.floor(ww*.85),ww))
    local h=math.max(320,math.min(bounds.height,math.floor(wh*.85),wh))
    return Rectangle(math.max(0,math.min(bounds.x,ww-w)),math.max(0,math.min(bounds.y,wh-h)),w,h)
  end
  local function requestRepaint(fullRender)
    if fullRender then dirty=true; renderState.dirty=true end
    pendingPaint=true
    if repaintTimer and not repaintTimer.isRunning then repaintTimer:start() end
  end
  local function noteInteraction()
    interactive=true
    if settleTimer then settleTimer:stop(); settleTimer:start() end
  end
  local function updateHover(x,y)
    local previous=ui.gui.hoverId
    ui.gui:mouseMove(x,y)
    if previous~=ui.gui.hoverId then requestRepaint(false) end
  end
  local function pickAt(x,y)
    local view=camera:getViewMatrix()
    local projection=camera:getProjectionMatrix(width/height)
    local origin,direction=math3d.rayFromScreen(x,y,width,height,view,projection)
    local object=origin and objects.pickObject(scene,origin,direction)
    scene:select(object and object.id or nil)
    requestRepaint(true)
  end
  local function dispatch(item)
    if not item then return end
    local action=ui:handleClick(item)
    if action.type=="use_foreground_color" then ui:setColor(app.fgColor); requestRepaint(true)
    elseif action.type=="button" and action.action=="maximize" then
      local current=dialog.bounds
      if session.maximized then dialog.bounds=clampBounds(session.restoreBounds or boundsForWindow()); session.maximized=false
      else session.restoreBounds=current; dialog.bounds=boundsForWindow(); session.maximized=true end
      requestRepaint(false)
    elseif action.type=="changed" then requestRepaint(true)
    elseif action.type=="redraw" then requestRepaint(false) end
  end

  local function onKeyDown(event)
    if event.ctrlKey or event.metaKey or event.altKey then return end
    local input=ui.gui:keyDown(event)
    if input.consumed then
      if input.commit then ui:commitInput(input); requestRepaint(true) else requestRepaint(false) end
      event:stopPropagation()
      return
    end
    local action=gui.keymap[event.code]
    if action=="reset_camera" then camera:reset(); requestRepaint(true)
    elseif action=="toggle_grid" then ui.showGrid=not ui.showGrid; requestRepaint(true)
    elseif action=="toggle_debug" then ui.debugStats=not ui.debugStats; requestRepaint(true)
    elseif action=="delete_selection" then
      local object=scene:getSelected()
      if object then scene:removeObject(object.id); requestRepaint(true) end
    elseif action=="clear_selection" then scene:select(nil); requestRepaint(true)
    elseif action=="toggle_toolbar" then ui.showToolbar=not ui.showToolbar; requestRepaint(false)
    else
      local result=ui:handleKey(action)
      if result then
        if result.type=="changed" then requestRepaint(true) else requestRepaint(false) end
      else return end
    end
    event:stopPropagation()
  end

  repaintTimer=Timer{interval=1/60,ontick=function()
    repaintTimer:stop()
    if pendingPaint and dialog then
      pendingPaint=false
      dialog:repaint()
    end
  end}
  settleTimer=Timer{interval=.15,ontick=function()
    settleTimer:stop()
    if interactive then
      interactive=false
      requestRepaint(true)
    end
  end}

  local saved=session.bounds
  dialog=Dialog{title="Model 3D",onclose=function()
    repaintTimer:stop(); settleTimer:stop()
    local bounds=dialog.bounds
    session.bounds={x=bounds.x,y=bounds.y,width=bounds.width,height=bounds.height}
  end}
  dialog:canvas{
    id="main_canvas",width=800,height=500,autoscaling=false,hexpand=true,vexpand=true,
    onpaint=function(event)
      local context=event.context
      width,height=math.max(1,context.width),math.max(1,context.height)
      local background=gui.theme.background
      context.color=Color{r=background[1],g=background[2],b=background[3],a=255}
      context:fillRect(Rectangle(0,0,width,height))
      toolbarHeight=ui:layout(width,height)
      local debugStats=ui.debugStats
      if dirty or renderState.imageWidth~=width or renderState.imageHeight~=height then
        render.update(renderState,scene,camera,width,height,ui.renderScale,ui.displayMode,
          gui.theme,interactive,ui.showGrid,debugStats)
        dirty=false
      end
      render.draw(renderState,context)
      local selected=scene:getSelected()
      local gizmo=selected and tools.buildGizmo(toolState,selected,camera,width,height)
      local profile=renderState.profile or {}
      local frameMs=(renderState.renderMs or 0)+(profile.blitMs or 0)+(profile.uiMs or 0)
      local status
      if debugStats then
        status=string.format("Object | %d tri | %.2fms/frame 3D%.1f | T%.1f C%.1f Clip%.1f R%.1f Sort%.1f Out%.1f Grid%.1f Img%.1f Blit%.1f UI%.1f Other%.1f S%s/%d",
          renderState.triangleCount or 0,frameMs,renderState.renderMs or 0,profile.transformMs or 0,
          profile.cullingMs or 0,profile.clippingMs or 0,profile.rasterMs or 0,profile.sortMs or 0,
          profile.outlineMs or 0,profile.gridMs or 0,profile.imageMs or 0,profile.blitMs or 0,
          profile.uiMs or 0,profile.otherMs or 0,tostring(renderState.requestedScale or ui.renderScale),
          renderState.effectiveScale or 1)
      else
        status=string.format("Object | %d tri | %.1f ms/frame | Tab Panel  F3 Stats",
          renderState.triangleCount or 0,frameMs)
      end
      ui.statusText=status
      local uiStart=os.clock()
      ui:layout(width,height)
      ui:draw(context)
      gui.drawGizmo(context,gizmo,gui.theme)
      profile.uiMs=(os.clock()-uiStart)*1000
    end,
    onmousedown=function(event)
      if event.button~=MouseButton.LEFT and event.button~=MouseButton.MIDDLE then return end
      if event.button==MouseButton.LEFT then
        local down=ui.gui:mouseDown(event.x,event.y)
        if down.consumed then pointerMode="ui"; return end
      end
      if event.y<toolbarHeight or event.y>=height-20 then pointerMode="ui"; return end
      local selected=scene:getSelected()
      local gizmo=selected and tools.buildGizmo(toolState,selected,camera,width,height)
      if event.button==MouseButton.LEFT and selected and tools.beginDrag(toolState,selected,gizmo,event.x,event.y,9) then
        pointerMode="gizmo"; noteInteraction(); return
      end
      pointerMode="camera_pending"; pointerButton=event.button
      lastX,lastY=event.x,event.y; pressX,pressY=event.x,event.y
      pressShift=event.shiftKey; pickOnRelease=event.button==MouseButton.LEFT
      movedCamera=event.button==MouseButton.MIDDLE
      noteInteraction()
    end,
    onmousemove=function(event)
      if pointerMode=="ui" then updateHover(event.x,event.y)
      elseif pointerMode=="gizmo" then
        local selected=scene:getSelected()
        if selected then tools.drag(toolState,scene,selected,event.x,event.y,event.ctrlKey) end
        noteInteraction(); requestRepaint(true)
      elseif pointerMode=="camera_pending" then
        local dx,dy=event.x-lastX,event.y-lastY
        lastX,lastY=event.x,event.y
        if movedCamera or (event.x-pressX)^2+(event.y-pressY)^2>=9 then
          movedCamera=true
          local mode=(ui.touchpad and pointerButton==MouseButton.LEFT) and ui.touchAction
            or ((event.shiftKey or pressShift) and "pan" or "orbit")
          if mode=="pan" then camera:pan(dx,dy,height)
          elseif mode=="zoom" then camera:zoom(dy)
          else camera:orbit(-dx,dy) end
          noteInteraction(); requestRepaint(true)
        end
      else updateHover(event.x,event.y) end
    end,
    onmouseup=function(event)
      local ended3D=pointerMode=="camera_pending" or pointerMode=="gizmo"
      if pointerMode=="ui" then
        local result=ui.gui:mouseUp(event.x,event.y)
        if result.changed then dispatch(ui.gui:find(result.id)) end
        requestRepaint(false)
      elseif pointerMode=="gizmo" then
        tools.endDrag(toolState); requestRepaint(true)
      elseif pointerMode=="camera_pending" and pickOnRelease and not movedCamera then pickAt(event.x,event.y) end
      pointerMode=nil; pointerButton=nil; pickOnRelease,movedCamera=false,false
      if ended3D then noteInteraction() end
    end,
    onwheel=function(event)
      if ui:containsPoint(event.x,event.y) then
        ui:scrollBy(event.deltaY); requestRepaint(false)
      else
        camera:zoom(event.deltaY); noteInteraction(); requestRepaint(true)
      end
    end,
    onkeydown=onKeyDown
  }
  local bounds=saved and clampBounds(Rectangle(saved.x,saved.y,saved.width,saved.height)) or boundsForWindow()
  dialog:show{wait=false,bounds=bounds}
  print("[model3d] viewer dibuka")
end
