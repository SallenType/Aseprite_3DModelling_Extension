-- Susunan ringkas komponen Object mode; seluruh state scene tetap lewat modul objects.
return function(guiModule, primitives)
  local UI = {}
  UI.__index = UI

  local PRIMITIVES = { "cube", "plane", "cylinder", "sphere", "cone" }
  local VIEWS = { "Perspective", "Ortho", "Reset Camera", "Grid On", "Grid Off",
    "Scale Auto", "Scale 1", "Scale 2", "Scale 3", "Scale 4", "Debug Stats" }

  local function component(kind, id, text, x, y, w, h, extra)
    local item = guiModule.component(kind, id, extra or {})
    item.text, item.x, item.y, item.w, item.h = text, x, y, w, h
    return item
  end

  function UI.new(scene, tools, camera)
    return setmetatable({
      scene=scene, tools=tools, camera=camera, gui=guiModule.new(),
      displayMode="solid+wire", renderScale="Auto", showPanel=false,
      showToolbar=true, touchpad=false, touchAction="orbit", showGrid=true,
      debugStats=false, panelScroll=0
    }, UI)
  end

  function UI:layout(width, height)
    local g=self.gui
    g:beginFrame(width,height)
    local barHeight=self.showToolbar and 28 or 26
    if self.showToolbar then
      local x,y=5,3
      g:add(component("button","mode","Object",x,y,50,22,{active=true})); x=x+53
      g:add(component("dropdown","display","View Mode",x,y,78,22,
        {value=self.displayMode,options={"wireframe","solid","solid+wire"},compact=true})); x=x+81
      g:add(component("dropdown","add_primitive","Add",x,y,52,22,
        {value="Add",options=PRIMITIVES,compact=true})); x=x+55
      g:add(component("dropdown","view","View",x,y,47,22,
        {value="View",options=VIEWS,compact=true})); x=x+50
      g:add(component("button","panel_toggle","Panel",x,y,47,22)); x=x+50
      g:add(component("button","toolbar_toggle","Hide",x,y,42,22))
      g:add(component("toggle","touchpad","Touch",width-88,y,50,22,{value=self.touchpad}))
      g:add(component("button","maximize","[]",width-33,y,28,22))
    else
      g:add(component("button","toolbar_toggle","Show",5,2,42,22))
      g:add(component("toggle","touchpad","Touch",width-88,2,50,22,{value=self.touchpad}))
      g:add(component("button","maximize","[]",width-33,2,28,22))
    end
    g:add(component("label","camera_label",self.camera.projection=="perspective" and "User Persp" or "User Ortho",5,barHeight,90,14,{muted=true}))

    if self.showPanel then self:layoutPanel(width,height,barHeight+16) end
    if self.touchpad then
      local actions={"orbit","pan","zoom"}
      for i=1,#actions do
        g:add(component("button","touch:"..actions[i],actions[i],width-59,height/2-31+(i-1)*22,54,19,
          {active=self.touchAction==actions[i]}))
      end
    end
    g:add(component("statusbar","status",self.statusText or "Object",0,height-20,width,20))
    return barHeight
  end

  function UI:layoutPanel(width,height,barHeight)
    local g=self.gui
    local firstPanelComponent=#g.components+1
    local panelWidth=198
    local panelX=6
    local panelY=barHeight+5
    local panelBottom=height-25
    self.panelRectHeight=math.max(0,panelBottom-panelY)
    local top=panelY-self.panelScroll
    local contentStart=panelY
    local function addCard(key,title,cardHeight)
      local y=top
      g:add(component("panel","panel:"..key,"",panelX,y,panelWidth,cardHeight))
      g:add(component("section","section:"..key,title,panelX+6,y+3,panelWidth-12,17))
      top=y+21
    end
    addCard("objects","OBJECTS",22+#self.scene.objects*20+21)
    for i=1,#self.scene.objects do
      local object=self.scene.objects[i]
      g:add(component("button","object:"..object.id,object.name,panelX+7,top,panelWidth-14,19,
        {value=object.id,active=object.id==self.scene.selectedId}))
      top=top+20
    end
    g:add(component("button","delete","Delete",panelX+7,top,66,19))
    g:add(component("button","duplicate","Duplicate",panelX+77,top,75,19))
    top=top+25
    addCard("tool","TOOL",43)
    g:add(component("button","tool:move","M",panelX+7,top,34,19,{active=self.tools.mode=="move"}))
    g:add(component("button","tool:rotate","R",panelX+44,top,34,19,{active=self.tools.mode=="rotate"}))
    g:add(component("button","tool:scale","S",panelX+81,top,34,19,{active=self.tools.mode=="scale"}))
    top=top+23
    local object=self.scene:getSelected()
    if object then
      addCard("transform","TRANSFORM",22+3*20+21+20)
      local keys={"position","rotation","scale"}
      local axisNames={"X","Y","Z"}
      for keyIndex=1,#keys do
        local key=keys[keyIndex]
        g:add(component("label","label:"..key,key,panelX+7,top,45,19,{muted=true}))
        for axis=1,3 do
          g:add(component("stepper","value:"..key..":"..axis,axisNames[axis],
            panelX+52+(axis-1)*46,top,43,19,{value=object[key][axis],min=key=="scale" and .05 or -999,
              max=999,step=key=="rotation" and 15 or .25,precision=2}))
        end
        top=top+20
      end
      g:add(component("textinput","name_input",object.name,panelX+7,top,147,19,{value=object.name})); top=top+21
      local swatch=component("swatch","color_swatch","",panelX+7,top,18,18,{value=object.color})
      g:add(swatch)
      g:add(component("button","color","Foreground",panelX+29,top,125,19))
      top=top+23
    end
    self.panelContentHeight=top-(contentStart-self.panelScroll)
    local panelEnd=panelBottom
    for i=firstPanelComponent,#g.components do
      local item=g.components[i]
      if item.y<panelY or item.y+item.h>panelEnd then item.visible=false end
    end
  end

  function UI:draw(context) self.gui:draw(context,guiModule.theme) end
  function UI:hitTest(x,y) return self.gui:hitTest(x,y) end
  function UI:containsPoint(x,y) return self.gui:hitTest(x,y)~=nil end

  function UI:scrollBy(delta)
    if not self.showPanel then return end
    local panelHeight=self.panelRectHeight or 0
    local maximum=math.max(0,(self.panelContentHeight or 0)-panelHeight)
    self.panelScroll=math.max(0,math.min(maximum,self.panelScroll+(delta>0 and -24 or 24)))
  end

  local function addPrimitive(scene, name)
    local mesh
    if name=="cube" then mesh=primitives.cube(2)
    elseif name=="plane" then mesh=primitives.plane(4)
    elseif name=="cylinder" then mesh=primitives.cylinder(1,2,16)
    elseif name=="sphere" then mesh=primitives.sphere(1,16,8)
    else mesh=primitives.cone(1,2,16) end
    scene:addObject(mesh,name)
  end

  function UI:handleClick(item)
    if not item then return {type="empty"} end
    local id=item.id
    if id=="panel_toggle" then self.showPanel=not self.showPanel; return {type="redraw"}
    elseif id=="toolbar_toggle" then self.showToolbar=not self.showToolbar; return {type="redraw"}
    elseif id=="touchpad" then self.touchpad=item.value; return {type="redraw"}
    elseif id:sub(1,6)=="touch:" then self.touchAction=id:sub(7); return {type="redraw"}
    elseif id=="maximize" then return {type="button",action=id}
    elseif id=="display" then self.displayMode=item.value; return {type="changed"}
    elseif id=="add_primitive" then
      if item.value=="Add" then return {type="redraw"} end
      addPrimitive(self.scene,item.value)
      return {type="changed"}
    elseif id=="view" then
      local value=item.value
      if value=="Perspective" then self.camera:setProjection("perspective")
      elseif value=="Ortho" then self.camera:setProjection("ortho")
      elseif value=="Reset Camera" then self.camera:reset()
      elseif value=="Grid On" then self.showGrid=true
      elseif value=="Grid Off" then self.showGrid=false
      elseif value:sub(1,6)=="Scale " then self.renderScale=value:sub(7)
      elseif value=="Debug Stats" then self.debugStats=not self.debugStats end
      return {type="changed"}
    elseif id:sub(1,7)=="object:" then self.scene:select(item.value); return {type="changed"}
    elseif id=="delete" then local o=self.scene:getSelected(); if o then self.scene:removeObject(o.id) end; return {type="changed"}
    elseif id=="duplicate" then local o=self.scene:getSelected(); if o then self.scene:duplicateObject(o.id) end; return {type="changed"}
    elseif id:sub(1,5)=="tool:" then self.tools.mode=id:sub(6); self.tools.drag=nil; return {type="changed"}
    elseif id:sub(1,6)=="value:" then
      local key,axis=id:match("^value:([^:]+):(%d)$")
      self:setValue(key,tonumber(axis),item.value)
      return {type="changed"}
    elseif id=="color" then return {type="use_foreground_color"}
    end
    return {type="consumed"}
  end

  function UI:handleKey(action)
    if action=="toggle_panel" then self.showPanel=not self.showPanel; return {type="redraw"} end
    if action=="toggle_debug" then self.debugStats=not self.debugStats; return {type="redraw"} end
    if action=="tool:move" or action=="tool:rotate" or action=="tool:scale" then
      self.tools.mode=action:sub(6); return {type="changed"}
    end
  end

  function UI:setValue(key,axis,value)
    local object=self.scene:getSelected()
    if not object then return false end
    local values={object[key][1],object[key][2],object[key][3]}
    values[axis]=value
    return self.scene:setTransform(object.id,key,values)
  end

  function UI:setColor(color)
    local object=self.scene:getSelected()
    return object and self.scene:setColor(object.id,{color.red,color.green,color.blue}) or false
  end

  function UI:commitInput(result)
    if result.id=="name_input" then
      local object=self.scene:getSelected()
      return object and self.scene:setName(object.id,result.value) or false
    end
    local key,axis=result.id:match("^value:([^:]+):(%d)$")
    if key then return self:setValue(key,tonumber(axis),result.value) end
    return false
  end

  return UI
end
