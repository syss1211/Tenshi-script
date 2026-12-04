-- Tenshi Fruits V3 (versioned: see VERSION below): standalone client tools and runtime diagnostics.
-- Gameplay automation is intentionally not claimed without verified integration.
local function boot()
    local VERSION="5.17-dev"
    local CHANGES="5.17  character Energy refill with toggle, respawn rebinding and cleanup\n5.16  verified ranged NPC hit registration; follow target from above\n5.15  WalkSpeed movement-controller fix, attack distance and hold skill\n5.14  sidebar and collapsible cards\n5.13  heal hovering above enemies\n5.12  respawn resets combat state, safer retreat spot\n5.11  heal nearby instead of walking back to the quest\n5.10  confirm dialog times out, plan adopts running task\n5.9  boss/mastery pause leveling then resume, skills only on ground\n5.8  no walking back to quest NPC mid-quest\n5.7  auto skills + weapon rotation\n5.6  chest watch (grabs chests during leveling)\n5.5  walks to enemy spawns when none is loaded\n5.4  best weapon switching, chest type filter\n5.3  fix: leveling stopped itself (invalid weapon crashed CombatController)\n5.2  confirmation dialog on conflicts\n5.1  plan enforces one task at a time (fixes standing still)\n5.0  Plan tab: progress + ordered master plan\n4.4  fruit priority over leveling, run order\n4.3  auto hit, fullbright/fog/FOV held on, icon drag fix\n4.2  auto save/load of preferences\n4.1  server hop + fruit hunt\n4.0  safe island travel (fly over, land on real ground)\n3.9  x hides to icon, unload in Settings, tab fixes\n3.8  floating launcher icon, mobile layout, anti-AFK\n3.7  travel speed control, fruit rarity\n3.6  fruit skill unlock levels\n3.5  saved mastery/boss targets\n3.4  auto collect fruit, tidier UI\n3.3  boss farming\n3.2  mastery\n3.1  fruits page"
    if not game:IsLoaded() then game.Loaded:Wait() end
    local Players=game:GetService("Players")
    local RunService=game:GetService("RunService")
    local UIS=game:GetService("UserInputService")
    local Lighting=game:GetService("Lighting")
    local TweenService=game:GetService("TweenService")
    local Http=game:GetService("HttpService")
    local lp=Players.LocalPlayer
    assert(lp,"Run in a Roblox client")
    local env=getgenv and getgenv() or _G
    if env.__TenshiFruitsV2 then pcall(env.__TenshiFruitsV2.destroy) end
    local state: {[string]: any}={dead=false,connections={},esp={},visual={},tween=nil,logs={},flags={Players=false,Enemies=false,Fruits=false,FruitNotify=true,MasteryGoal=false,AutoFruit=false,BossFarm=false,BossAllowHigher=false,NPCs=false,Chests=false,Boats=false,SeaBeasts=false,AutoChest=false,AutoQuest=false,AutoAura=false,AutoKen=false,AutoRace=false,AutoTransform=false,AutoStats=false,Fullbright=false,NoFog=false,FOV=false,AutoEquip=false,EnemyAssist=false},fov=80,toolIndex=1,speedMul=1,fruitMinRarity=0}
    env.__TenshiFruitsV2=state
    state.combat={safe=true,escape=.5,returnHealth=.9,height=503,delay=.05,timeout=20,distance=14,hold=0,above=true}
    local function connect(signal,fn)
        local c=signal:Connect(fn);table.insert(state.connections,c);return c
    end
    local function log(message)
        table.insert(state.logs,os.date("!%H:%M:%S").." | "..tostring(message))
        if #state.logs>12 then table.remove(state.logs,1) end
        if state.logLabel then pcall(function()state.logLabel.Text=table.concat(state.logs,"\n")end) end
        warn("[Tenshi V2] "..tostring(message))
    end
    local function instance(class,props,parent)
        local object=Instance.new(class)
        for k,v in props or {} do object[k]=v end
        object.Parent=parent;return object
    end
    local function corner(object,r) instance("UICorner",{CornerRadius=UDim.new(0,r or 7)},object) end
    local function border(object,color) instance("UIStroke",{Color=color or Color3.fromRGB(54,54,60),Thickness=1},object) end
    local C={bg=Color3.fromRGB(15,15,18),panel=Color3.fromRGB(25,25,29),row=Color3.fromRGB(31,31,36),text=Color3.fromRGB(232,232,237),muted=Color3.fromRGB(155,155,167),accent=Color3.fromRGB(180,151,238),gold=Color3.fromRGB(226,188,96)}
    local isTouch=UIS.TouchEnabled
    local launcher
    state.launchSize=isTouch and 56 or 46
    local gui=instance("ScreenGui",{Name="TenshiFruitsV2",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=90,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    state.gui=gui
    local candidates={}
    local playerGui=lp:WaitForChild("PlayerGui",10)
    if playerGui then table.insert(candidates,playerGui) end
    if type(gethui)=="function" then local ok,p=pcall(gethui);if ok and typeof(p)=="Instance" then table.insert(candidates,p) end end
    local ok,core=pcall(function() return game:GetService("CoreGui") end)
    if ok then table.insert(candidates,core) end
    local mounted=false
    for _,p in candidates do
        local success=pcall(function() gui.Parent=p end)
        if success and gui.Parent==p then mounted=true;break end
    end
    assert(mounted,"No available GUI container")
    local main=instance("Frame",{Size=UDim2.fromOffset(840,600),AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),BackgroundColor3=C.bg,BorderSizePixel=0},gui)
    corner(main,10);border(main)
    local scale=instance("UIScale",{Scale=1},main)
    local bar=instance("Frame",{Size=UDim2.new(1,0,0,48),BackgroundColor3=C.panel,BorderSizePixel=0},main);corner(bar,10)
    local function label(parent,text,height,color,size)
        return instance("TextLabel",{BackgroundTransparency=1,Text=text,TextColor3=color or C.text,Font=Enum.Font.Code,TextSize=size or 12,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,TextWrapped=true,AutomaticSize=Enum.AutomaticSize.Y,Size=UDim2.new(1,0,0,math.min(height or 28,28))},parent)
    end
    local title=label(bar,"<font color=\"rgb(226,188,96)\"><b>TENSHI FRUITS</b></font>\n<font color=\"rgb(155,155,167)\">v"..VERSION.." · client tools</font>",40,C.text,12);title.RichText=true;title.Position=UDim2.fromOffset(12,4);title.Size=UDim2.fromOffset(160,40)
    instance("Frame",{Position=UDim2.new(0,0,1,-2),Size=UDim2.new(1,0,0,2),BackgroundColor3=C.accent,BorderSizePixel=0},bar)
    local tabs=instance("ScrollingFrame",{BackgroundTransparency=1,BorderSizePixel=0,Position=UDim2.fromOffset(10,58),Size=UDim2.new(0,142,1,-96),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=2,ScrollingDirection=Enum.ScrollingDirection.Y},main)
    instance("UIListLayout",{FillDirection=Enum.FillDirection.Vertical,Padding=UDim.new(0,5)},tabs)
    local function button(parent,text,callback)
        local b=instance("TextButton",{Text=text,TextColor3=C.text,Font=Enum.Font.Code,TextSize=12,BackgroundColor3=C.row,BorderSizePixel=0,AutoButtonColor=true,Size=UDim2.new(1,0,0,isTouch and 40 or 31)},parent)
        corner(b,5);border(b)
        local base=C.row
        connect(b.MouseEnter,function() if not b:GetAttribute("on") then TweenService:Create(b,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(42,40,52)}):Play() end end)
        connect(b.MouseLeave,function() if not b:GetAttribute("on") then TweenService:Create(b,TweenInfo.new(.15),{BackgroundColor3=base}):Play() end end)
        connect(b.Activated,function() local success,err=pcall(callback);if not success then log(err) end end);return b
    end
    local status=label(main,"Ready · gameplay integration not verified",24,C.muted,11);status.Position=UDim2.new(0,14,1,-29);status.Size=UDim2.new(1,-28,0,24)
    local body=instance("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(166,59),Size=UDim2.new(1,-178,1,-96)},main)
    local pages={};local pageButtons={};local active;local pageList={}
    local function show(name)
        for n,p in pages do p.Visible=n==name;pageButtons[n]:SetAttribute("on",n==name);TweenService:Create(pageButtons[n],TweenInfo.new(.18,Enum.EasingStyle.Quad),{BackgroundColor3=n==name and C.accent or C.row,TextColor3=n==name and C.bg or C.text}):Play();if n==name then p.CanvasPosition=Vector2.zero end end
        active=name
    end
    local function page(name)
        local p=instance("ScrollingFrame",{BackgroundTransparency=1,BorderSizePixel=0,Size=UDim2.fromScale(1,1),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=C.muted,Visible=false},body)
        instance("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,10),SortOrder=Enum.SortOrder.LayoutOrder},p)
        pages[name]=p
        local layout=p:FindFirstChildOfClass("UIListLayout")
        local b=button(tabs,name,function() show(name) end);b.AutomaticSize=Enum.AutomaticSize.None;b.Size=UDim2.new(1,-4,0,34);instance("UIPadding",{PaddingLeft=UDim.new(0,14),PaddingRight=UDim.new(0,14)},b);pageButtons[name]=b
        local cols={}
        for i=1,2 do
            local col=instance("Frame",{Size=UDim2.new(.5,-9,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,LayoutOrder=i},p)
            instance("UIListLayout",{Padding=UDim.new(0,10),SortOrder=Enum.SortOrder.LayoutOrder},col);cols[i]=col
        end
        table.insert(pageList,{layout=layout,cols=cols})
        cols[3]=cols[2]
        return cols
    end
    local function card(col,name)
        local f=instance("Frame",{Size=UDim2.new(1,-1,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundColor3=C.panel,BorderSizePixel=0},col);corner(f);border(f)
        instance("UIPadding",{PaddingTop=UDim.new(0,8),PaddingBottom=UDim.new(0,10),PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)},f)
        instance("UIListLayout",{Padding=UDim.new(0,7),SortOrder=Enum.SortOrder.LayoutOrder},f)
        local content=instance("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,LayoutOrder=2},f)
        instance("UIListLayout",{Padding=UDim.new(0,7),SortOrder=Enum.SortOrder.LayoutOrder},content)
        local heading=button(f,name.."   -",function()content.Visible=not content.Visible end);heading.Font=Enum.Font.GothamBold;heading.TextXAlignment=Enum.TextXAlignment.Left;heading.LayoutOrder=1;heading.BackgroundTransparency=1
        connect(content:GetPropertyChangedSignal("Visible"),function()heading.Text=name..(content.Visible and "   -" or "   +") end)
        return content
    end
    local toggles={}
    local function toggle(parent,text,key,onChange)
        local b
        local function render() b.Text=text..(state.flags[key] and "   [ ON ]" or "   [ OFF ]");b.TextColor3=state.flags[key] and C.accent or C.muted end
        b=button(parent,"",function() state.flags[key]=not state.flags[key];if onChange then onChange(state.flags[key]) end;render() end)
        toggles[key]=render;render()
        state.toggleApply=state.toggleApply or {}
        state.toggleApply[key]=function(v) state.flags[key]=v;if onChange then onChange(v) end;render() end
        return b
    end
    local function root() local ch=lp.Character;return ch and ch:FindFirstChild("HumanoidRootPart") end
    local function isWorldFruit(v) return v.Parent==workspace and v:IsA("Tool") and v:FindFirstChild("Handle")~=nil and v:FindFirstChild("Fruit")~=nil end
    local fruitInfoModule
    local function fruitRarity(tool)
        if fruitInfoModule==nil then local ok,m=pcall(function() return require(game:GetService("ReplicatedStorage").FruitInfo) end);fruitInfoModule=ok and m or false end
        if not fruitInfoModule then return nil end
        local base=tool.Name:gsub(" Fruit$","")
        local data=fruitInfoModule.DATA[base.."-"..base] or fruitInfoModule.DATA[tool.Name] or fruitInfoModule.DATA[base]
        return data and data.Rarity
    end
    local function character() local ch=lp.Character;local h=ch and ch:FindFirstChildOfClass("Humanoid");return ch,h end
    -- On respawn, forget the old fight/recovery state so leveling picks up again from the new character.
    connect(lp.CharacterAdded,function()
        state.recovering=false;state.retreatCFrame=nil;state.assistTarget=nil;state.inAttackRange=false;state.noEnemySince=nil;state.spawnVisited=nil
        state.noDamageSeconds=0;state.observedHealth=nil;state.recoveryCFrame=nil;state.movementPurpose=nil
        if state.tween then pcall(function() state.tween:Cancel() end);state.tween=nil end
        if state.flags.AutoQuest then state.questTravelling=true;state.activeQuestPlan=nil;state.pendingQuestPlan=nil;state.questAttempts=0 end
        log("Respawned: combat state reset")
    end)
    local function tools()
        local result={};for _,container in {lp:FindFirstChild("Backpack"),lp.Character} do
            if container then for _,v in container:GetChildren() do if v:IsA("Tool") then table.insert(result,v) end end end
        end
        table.sort(result,function(a,b) return a.Name<b.Name end);return result
    end
    local function selectedTool()
        local list=tools()
        if state.toolName then for i,tool in list do if tool.Name==state.toolName then state.toolIndex=i;return tool end end;return nil end
        state.toolIndex=math.clamp(state.toolIndex,1,math.max(1,#list))
        local tool=list[state.toolIndex];if tool then state.toolName=tool.Name end;return tool
    end
    -- The game's CombatController errors on tools without weapon data (generic "Tool", fruits). Combat features use a real M1 weapon.
    local function combatTool()
        if state.toolOverride and state.toolOverride.Parent then return state.toolOverride end
        local t=selectedTool()
        local function ok(x) local w=x:GetAttribute("WeaponType");return w=="Melee" or w=="Sword" or w=="Gun" end
        if state.flags.BestWeapon then
            if not state.bestName or os.clock()-(state.bestAt or 0)>20 then
                state.bestAt=os.clock();local bt,bs
                for _,c in tools() do if ok(c) then local lv=c:FindFirstChild("Level");local s=lv and tonumber(lv.Value) or 0;if not bs or s>bs then bt,bs=c,s end end end
                if bt then state.bestName=bt.Name end
            end
            if state.bestName and state.bestName~=state.toolName then
                for _,c in tools() do if c.Name==state.bestName and ok(c) then log("Best weapon (highest mastery): "..c.Name);state.toolName=c.Name;t=c;break end end
            end
        end
        if t and ok(t) then return t end
        local best
        for _,rank in {"Melee","Sword","Gun"} do for _,c in tools() do if not best and c:GetAttribute("WeaponType")==rank then best=c end end end
        if best then
            if state.toolName~=best.Name then log("Selected tool '"..tostring(state.toolName).."' cannot attack; combat now uses '"..best.Name.."'");state.toolName=best.Name end
            return best
        end
        return t
    end
    -- Pause/resume leveling around a higher-priority task (boss, mastery) instead of refusing to start it.
    function state.pauseLevel()
        if state.pausedLevel then return end
        -- Turning leveling off makes Enemy assist's off-hook stop a running mastery/boss; hide those flags while pausing.
        local m,b=state.flags.MasteryGoal,state.flags.BossFarm;state.flags.MasteryGoal=false;state.flags.BossFarm=false
        if state.flags.AutoQuest then state.pausedLevel="AutoQuest";pcall(state.toggleApply.AutoQuest,false);log("Leveling paused")
        elseif state.flags.EnemyAssist then state.pausedLevel="EnemyAssist";pcall(state.toggleApply.EnemyAssist,false);log("Enemy assist paused") end
        state.flags.MasteryGoal=m;state.flags.BossFarm=b
    end
    function state.resumeLevel()
        local k=state.pausedLevel;state.pausedLevel=nil
        if k then task.defer(function() pcall(state.toggleApply[k],true);log("Leveling resumed") end) end
    end
    state.badTool={}
    function state.doAttack(tool,enemy)
        if tool:GetAttribute("WeaponType")=="Demon Fruit" then tool:Activate();return end
        if state.combatController and not state.badTool[tool.Name] then
            local ok,err=pcall(state.combatController.Attack,state.combatController,tool)
            if ok then
                local folder=workspace:FindFirstChild("Enemies")
                local er=enemy and enemy:FindFirstChild("HumanoidRootPart")
                local eh=enemy and enemy:FindFirstChildOfClass("Humanoid")
                local ch=lp.Character;local rp=ch and ch:FindFirstChild("HumanoidRootPart")
                local kind=tool:GetAttribute("WeaponType")
                if folder and enemy and enemy:IsDescendantOf(folder) and er and eh and eh.Health>0 and rp and (er.Position-rp.Position).Magnitude<=math.min(state.combat.distance+1,30) and (kind=="Melee" or kind=="Sword") then
                    local success,message=pcall(function()
                        if not state.rangedTransport then
                            local rs=game:GetService("ReplicatedStorage")
                            local global=require(rs.Global)
                            assert(type(global.SendHitsToServer)=="function","Hit transport unavailable")
                            state.rangedTransport={attack=require(rs.Modules.Net):RemoteEvent("RegisterAttack"),send=global.SendHitsToServer}
                        end
                        state.rangedTransport.attack:FireServer(state.combat.delay)
                        state.rangedTransport.send(enemy:FindFirstChild("Head") or er,{})
                    end)
                    if not success and os.clock()-(state.lastHitError or 0)>5 then state.lastHitError=os.clock();log("Ranged hit: "..tostring(message)) end
                end
                return
            end
            state.badTool[tool.Name]=true;log("CombatController rejected '"..tool.Name.."': "..tostring(err):sub(1,70)..". Using plain activation.")
        end
        tool:Activate()
    end
    local function equip()
        local tool=combatTool();local ch,h=character();if tool and ch and h and tool.Parent~=ch then h:EquipTool(tool) end
        return tool
    end
    local function stopMovement()
        state.travelId=(state.travelId or 0)+1
        if state.tween then state.tween:Cancel();state.tween=nil end
        state.moveTarget=nil;state.moveGoal=nil;state.movementPurpose=nil
    end
    local function safeFly(label,dest,lift,ignore)
        local rp=root();if not rp then log("Character unavailable");return end
        stopMovement();local id=state.travelId
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.IgnoreWater=true
        local filter={lp.Character};for _,i in ignore or {} do table.insert(filter,i) end;params.FilterDescendantsInstances=filter
        local function ground(x,z,fromY) local r=workspace:Raycast(Vector3.new(x,fromY,z),Vector3.new(0,-3000,0),params);return r and r.Position end
        local start=rp.Position
        local pre=ground(dest.X,dest.Z,dest.Y>100 and dest.Y+250 or 400)
        local cruise=math.max(start.Y,pre and pre.Y or dest.Y,60)+150
        local function leg(pos)
            if state.dead or state.travelId~=id then return false end
            local r=root();if not r then return false end
            local t=TweenService:Create(r,TweenInfo.new(math.clamp((r.Position-pos).Magnitude/(180*state.speedMul),.1,25),Enum.EasingStyle.Linear),{CFrame=CFrame.new(pos)})
            state.tween=t;t:Play();t.Completed:Wait()
            return not state.dead and state.travelId==id
        end
        log("Flying to "..label.." at safe altitude")
        if not leg(Vector3.new(start.X,cruise,start.Z)) then return end
        if not leg(Vector3.new(dest.X,cruise,dest.Z)) then return end
        local land=ground(dest.X,dest.Z,cruise)
        if not land or land.Y<2 then
            log(label..": no solid ground at the destination (open sea or not loaded); returning")
            if leg(Vector3.new(start.X,cruise,start.Z)) then leg(start) end
            return
        end
        if not leg(land+Vector3.new(0,lift or 5,0)) then return end
        local r=root();if r then r.AssemblyLinearVelocity=Vector3.zero end
        state.tween=nil;log("Arrived at "..label)
    end
    local function enemyNames()
        local folder=workspace:FindFirstChild("Enemies");local seen={};local names={}
        if folder then for _,enemy in folder:GetChildren() do if enemy:IsA("Model") and not seen[enemy.Name] then seen[enemy.Name]=true;table.insert(names,enemy.Name) end end end
        table.sort(names);return names
    end
    local function nearestEnemy(folder,position,name)
        local best,bestRoot,bestHumanoid,bestDistance=nil,nil,nil,800
        if folder then for _,enemy in folder:GetChildren() do
            if enemy:IsA("Model") and (name=="Any loaded enemy" or enemy.Name==name) then
                local humanoid=enemy:FindFirstChildOfClass("Humanoid")
                local enemyRoot=enemy:FindFirstChild("HumanoidRootPart")
                if humanoid and humanoid.Health>0 and enemyRoot and enemyRoot:IsA("BasePart") then
                    local distance=(position-enemyRoot.Position).Magnitude
                    if distance<bestDistance then best,bestRoot,bestHumanoid,bestDistance=enemy,enemyRoot,humanoid,distance end
                end
            end
        end end
        return best,bestRoot,bestHumanoid,bestDistance
    end
    state.session={damageObserved=0,defeatsObserved=0,chestsRemoved=0}
    state.targetName="Bandit"
    state.assistStatus="Stopped"
    function state.unanchor()
        if state.anchoredByUs then local r=root();if r then r.Anchored=false end;state.anchoredByUs=false end
    end
    local function disableAssist(reason)
        state.unanchor()
        state.questGeneration=(state.questGeneration or 0)+1;state.questRequestPending=false;state.flags.EnemyAssist=false;state.flags.AutoQuest=false;if toggles.AutoQuest then toggles.AutoQuest() end;stopMovement();state.assistStatus=reason
        if toggles.EnemyAssist then toggles.EnemyAssist() end
        if reason then log(reason) end
        if state.flags.MasteryGoal and state.stopMastery then task.defer(state.stopMastery,"Mastery stopped: "..tostring(reason)) end
        if state.flags.BossFarm and state.stopBoss and not (state.bossAssistChanging and state.bossAssistChanging()) then task.defer(state.stopBoss,"Boss farm stopped: "..tostring(reason)) end
    end
    local function updateAssist()
        if not state.flags.EnemyAssist then return end
        if state.flags.AutoQuest and (state.questTravelling or not state.activeQuestPlan) then return end
        local ch,h=character();local rp=root()
        if not ch or not h or h.Health<=0 or not rp then stopMovement();state.assistTarget=nil;state.inAttackRange=false;state.assistStatus="Waiting for respawn";return end
        local ratio=h.MaxHealth>0 and h.Health/h.MaxHealth or 1
        if state.flags.SafeMode and ratio<state.combat.escape and not state.recovering then
            state.recovering=true;state.recoveryStartedAt=os.clock();state.retreatCFrame=nil
            -- Heal close by: step ~70 studs away from the nearest enemy (onto real ground) instead of walking back to the quest/start point.
            local folder=workspace:FindFirstChild("Enemies");local nearRoot,nd
            if folder then for _,m in folder:GetChildren() do local r=m:FindFirstChild("HumanoidRootPart");if r then local d=(r.Position-rp.Position).Magnitude;if not nd or d<nd then nearRoot,nd=r,d end end end end
            -- Melee enemies chase on the ground, so heal hovering 55 studs up (frozen in place), then drop back to the fight.
            state.retreatCFrame=CFrame.new(rp.Position+Vector3.new(0,state.combat.height,0))
        end
        if state.recovering then
            state.assistTarget=nil;state.inAttackRange=false
            if not state.flags.SafeMode or ratio>=state.combat.returnHealth then state.unanchor();stopMovement();state.recovering=false;state.retreatCFrame=nil;state.assistStatus="Recovered; resuming"
            else
                local anchor=state.retreatCFrame or CFrame.new(rp.Position)
                if not anchor then disableAssist("Recovery position unavailable; stop and move to safety manually");return end
                if os.clock()-(state.recoveryStartedAt or os.clock())>20 and (rp.Position-anchor.Position).Magnitude>8 then disableAssist("Retreat not progressing; move to safety manually");return end
                if anchor and (rp.Position-anchor.Position).Magnitude>8 then
                    if state.movementPurpose~="recovery" or not state.tween or state.tween.PlaybackState==Enum.PlaybackState.Completed then
                        stopMovement();state.movementPurpose="recovery"
                        state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp((rp.Position-anchor.Position).Magnitude/(100*state.speedMul),.2,12),Enum.EasingStyle.Linear),{CFrame=anchor})
                        state.tween:Play()
                    end
                    state.assistStatus="Stepping back to heal; HP "..math.floor(ratio*100).."%"
                else
                    stopMovement()
                    if state.retreatCFrame and not rp.Anchored then rp.Anchored=true;state.anchoredByUs=true end
                    state.assistStatus="Healing out of reach; HP "..math.floor(ratio*100).."%"
                end
                return
            end
        end
        if not state.recoveryCFrame then state.recoveryCFrame=rp.CFrame end
        local tool=combatTool()
        if not tool then disableAssist("Stopped: select a usable tool first");return end
        local enemy,enemyRoot,enemyHumanoid,distance
        local current=state.assistTarget
        if current and current.Parent then
            local eh=current:FindFirstChildOfClass("Humanoid");local er=current:FindFirstChild("HumanoidRootPart")
            if eh and eh.Health>0 and er and (er.Position-rp.Position).Magnitude<800 and (state.targetName=="Any loaded enemy" or current.Name==state.targetName) then
                enemy,enemyRoot,enemyHumanoid,distance=current,er,eh,(er.Position-rp.Position).Magnitude
            end
        end
        if not enemy and current then
            local oldHumanoid=current:FindFirstChildOfClass("Humanoid")
            if oldHumanoid and oldHumanoid.Health<=0 and state.countedDefeat~=current then state.countedDefeat=current;state.session.defeatsObserved+=1 end
        end
        if not enemy then enemy,enemyRoot,enemyHumanoid,distance=nearestEnemy(workspace:FindFirstChild("Enemies"),rp.Position,state.targetName) end
        if not enemy then
            -- Enemies only exist near the player. If none is loaded for 6s, walk to the game's own spawn parts for that enemy (_WorldOrigin.EnemySpawns, named "<Name> [Lv. N]").
            state.assistTarget=nil
            local t0=os.clock();state.noEnemySince=state.noEnemySince or t0
            local spawnsRoot=workspace:FindFirstChild("_WorldOrigin");local spawns=spawnsRoot and spawnsRoot:FindFirstChild("EnemySpawns")
            local name=state.targetName
            if t0-state.noEnemySince>=6 and spawns and name~="Any loaded enemy" then
                local best,bd
                for _,p in spawns:GetChildren() do
                    if p:IsA("BasePart") and p.Name:sub(1,#name+2)==name.." [" and not (state.spawnVisited and state.spawnVisited[p]) then
                        local d=(p.Position-rp.Position).Magnitude;if not bd or d<bd then best,bd=p,d end
                    end
                end
                if not best then
                    state.spawnVisited=nil;stopMovement();state.assistStatus="No spawn found for "..name..(spawns:FindFirstChild(name) and "" or " (waiting)")
                elseif bd<25 then
                    state.spawnVisited=state.spawnVisited or {};state.spawnVisited[best]=true;state.noEnemySince=t0-4;stopMovement()
                    state.assistStatus="At "..name.." spawn; none here, trying the next"
                else
                    state.assistStatus="Moving to "..name.." spawn · "..math.floor(bd).." studs"
                    if state.movementPurpose~="spawn" or not state.tween or state.tween.PlaybackState==Enum.PlaybackState.Completed then
                        stopMovement();state.movementPurpose="spawn"
                        state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(bd/(120*state.speedMul),.2,40),Enum.EasingStyle.Linear),{CFrame=CFrame.new(best.Position+Vector3.new(0,6,0))})
                        state.tween:Play()
                    end
                end
            else
                stopMovement();state.assistStatus="Waiting for loaded "..name
            end
            return
        end
        state.noEnemySince=nil;state.spawnVisited=nil
        local now=os.clock()
        if state.assistTarget~=enemy then
            stopMovement();state.assistTarget=enemy;state.observedHealth=enemyHumanoid.Health;state.noDamageSeconds=0;state.lastDamageAt=now;state.lastProgressAt=now;state.previousDistance=distance
        end
        equip()
        if distance>state.combat.distance then
            state.inAttackRange=false
            state.assistStatus="Moving to "..enemy.Name.." · "..math.floor(distance).." studs"
            if distance<(state.previousDistance or distance)-2 then state.lastProgressAt=now;state.previousDistance=distance end
            if now-(state.lastProgressAt or now)>12 then disableAssist("Stopped: movement not progressing or rejected by server");return end
            if not state.tween or state.moveTarget~=enemyRoot or not state.moveGoal or (enemyRoot.Position-state.moveGoal).Magnitude>8 then
                stopMovement();state.moveTarget=enemyRoot;state.moveGoal=enemyRoot.Position
                local goal=state.combat.above and CFrame.new(enemyRoot.Position+Vector3.new(0,math.max(3,state.combat.distance-1),0)) or enemyRoot.CFrame*CFrame.new(0,0,math.max(2,state.combat.distance-1))
                state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(distance/(120*state.speedMul),.15,8),Enum.EasingStyle.Linear),{CFrame=goal})
                state.tween:Play()
            end
        else
            stopMovement();state.previousDistance=distance;state.lastProgressAt=now
            if state.combat.above then
                rp.AssemblyLinearVelocity=Vector3.zero
                rp.CFrame=CFrame.lookAt(enemyRoot.Position+Vector3.new(0,math.max(3,state.combat.distance-1),0),enemyRoot.Position)
            end
            state.inAttackRange=true
            state.assistStatus="Tool activation: "..enemy.Name.." · HP "..math.ceil(enemyHumanoid.Health)
            if enemyHumanoid.Health<(state.observedHealth or enemyHumanoid.Health) then
                state.session.damageObserved+=(state.observedHealth-enemyHumanoid.Health);state.noDamageSeconds=0;state.lastDamageAt=now
            else state.noDamageSeconds=(state.noDamageSeconds or 0)+(state.controllerDelta or .5) end
            state.observedHealth=enemyHumanoid.Health
            if (state.noDamageSeconds or 0)>state.combat.timeout then
                disableAssist("Stopped: no enemy damage observed. Tool activation is not enough for this combat system.")
                local anchor=state.recoveryCFrame
                if anchor and (rp.Position-anchor.Position).Magnitude>8 then
                    state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp((rp.Position-anchor.Position).Magnitude/(100*state.speedMul),.2,12),Enum.EasingStyle.Linear),{CFrame=anchor})
                    state.tween:Play();log("Requested return to recovery position after failed combat")
                end
                return
            end
            if now-(state.lastAttackAt or 0)>=state.combat.delay then
                state.lastAttackAt=now
                local target=Vector3.new(enemyRoot.Position.X,rp.Position.Y,enemyRoot.Position.Z)
                if (target-rp.Position).Magnitude>.1 then rp.CFrame=CFrame.lookAt(rp.Position,target) end
                if tool.Parent==ch then
                    if not state.combatControllerChecked then
                        state.combatControllerChecked=true
                        local controllers=game:GetService("ReplicatedStorage"):FindFirstChild("Controllers")
                        local module=controllers and controllers:FindFirstChild("CombatController")
                        if module then local ok,result=pcall(require,module);if ok and type(result)=="table" and type(result.Attack)=="function" then state.combatController=result end end
                    end
                    state.doAttack(tool,enemy)
                end
            end
        end
    end
    local function questPanel()
        local pg=lp:FindFirstChild("PlayerGui");if not pg then return nil end
        local hud=pg:FindFirstChild("HUDRoot");local rootUI=hud and hud:FindFirstChild("Root");local ui=rootUI and rootUI:FindFirstChild("HUD")
        local safe=ui and ui:FindFirstChild("CoreSafeArea");local current=safe and safe:FindFirstChild("QuestWindow")
        if current then return current end
        local legacy=pg:FindFirstChild("Main");return legacy and legacy:FindFirstChild("Quest")
    end
    local function questCaption(panel)
        local values={}
        if panel then for _,item in panel:GetDescendants() do if item:IsA("TextLabel") then table.insert(values,item.Text) end end end
        return table.concat(values," "):lower()
    end
    local function availableQuestPlans()
        if not state.questDefinitions then
            local rs=game:GetService("ReplicatedStorage")
            local loader: any=require
            state.questDefinitions=loader(rs:FindFirstChild("Quests"));state.guide=loader(rs:FindFirstChild("GuideModule"))
        end
        local data=lp:FindFirstChild("Data");local lv=data and data:FindFirstChild("Level");local level=lv and tonumber(lv.Value) or 0
        local plans={}
        for _,npc in state.guide.Data.NPCList do
            local stages=state.questDefinitions[npc.InternalQuestName]
            local wrongStarter=(npc.InternalQuestName=="MarineQuest" and lp.Team and lp.Team.Name~="Marines") or (npc.InternalQuestName=="BanditQuest1" and lp.Team and lp.Team.Name=="Marines")
            if stages and not wrongStarter and typeof(npc.Position)=="Vector3" then for index,quest in stages do
                if type(quest)=="table" and type(quest.LevelReq)=="number" and quest.LevelReq<=level and type(quest.Task)=="table" then
                    for target,count in quest.Task do
                        if type(target)=="string" and type(count)=="number" and count>1 then
                            table.insert(plans,{key=npc.InternalQuestName,index=index,target=target,level=quest.LevelReq,npc=npc.NPCName,position=npc.Position})
                        end
                    end
                end
            end end
        end
        table.sort(plans,function(a,b)return a.level>b.level end);return plans
    end
    local function updateQuest()
        if not state.flags.AutoQuest then return end
        local rp=root();local ch,h=character();if not rp or not h or h.Health<=0 then state.questStatus="Waiting for character";state.questTravelling=true;return end
        if state.recovering then state.questStatus="Combat recovery";return end
        local panel=questPanel();local activeQuest=panel and panel.Visible
        if activeQuest then
            if not state.activeQuestPlan then
                local caption=questCaption(panel)
                for _,plan in availableQuestPlans() do if caption:find(plan.target:lower(),1,true) then state.activeQuestPlan=plan;break end end
                if not state.activeQuestPlan then disableAssist("Existing quest is not a supported leveling quest; finish it manually");return end
            end
            local plan=state.activeQuestPlan;state.targetName=plan.target;state.questTravelling=false
            if state.recoveryPlanKey~=plan.key then state.recoveryPlanKey=plan.key;state.recoveryCFrame=state.savedRecoveryCFrame or CFrame.new(plan.position+Vector3.new(0,0,4)) end
            local enemy=nearestEnemy(workspace:FindFirstChild("Enemies"),rp.Position,plan.target)
            local seekingSpawn=state.noEnemySince and os.clock()-state.noEnemySince>=6
            -- If the game has spawn parts for this target, stay in the hunting area instead of walking back to the quest NPC (that caused the back-and-forth).
            state.spawnCache=state.spawnCache or {}
            local hasSpawn=state.spawnCache[plan.target]
            if hasSpawn==nil then
                hasSpawn=false
                local wr=workspace:FindFirstChild("_WorldOrigin");local sp=wr and wr:FindFirstChild("EnemySpawns")
                if sp then for _,p in sp:GetChildren() do if p.Name:sub(1,#plan.target+2)==plan.target.." [" then hasSpawn=true;break end end end
                state.spawnCache[plan.target]=hasSpawn
            end
            if not enemy and not seekingSpawn and not hasSpawn and (rp.Position-plan.position).Magnitude>40 then
                state.questTravelling=true;state.questStatus="Returning to quest area: "..plan.npc
                if state.movementPurpose~="quest-area" or not state.tween or state.tween.PlaybackState==Enum.PlaybackState.Completed then
                    stopMovement();state.movementPurpose="quest-area"
                    local distance=(rp.Position-plan.position).Magnitude
                    state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(distance/(100*state.speedMul),.2,45),Enum.EasingStyle.Linear),{CFrame=CFrame.new(plan.position+Vector3.new(0,0,4))})
                    state.tween:Play()
                end
                return
            elseif state.movementPurpose=="quest-area" and not seekingSpawn then stopMovement() end
            state.questStatus="Quest: "..plan.target.." · level "..plan.level
            return
        end
        state.activeQuestPlan=nil;state.questTravelling=true
        local plan=state.pendingQuestPlan
        if not plan then plan=availableQuestPlans()[1];state.pendingQuestPlan=plan;state.questTravelStartedAt=os.clock() end
        if not plan then disableAssist("No eligible leveling quest found in the replicated guide");return end
        local distance=(rp.Position-plan.position).Magnitude
        if distance>8 then
            state.questStatus="Getting quest: "..plan.npc.." · "..math.floor(distance).." studs"
            if os.clock()-(state.questTravelStartedAt or os.clock())>45 then disableAssist("Quest travel timed out");return end
            if state.movementPurpose~="quest" or not state.tween or state.tween.PlaybackState==Enum.PlaybackState.Completed then
                stopMovement();state.movementPurpose="quest"
                state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(distance/(120*state.speedMul),.2,35),Enum.EasingStyle.Linear),{CFrame=CFrame.new(plan.position+Vector3.new(0,0,4))})
                state.tween:Play()
            end
            return
        end
        stopMovement();state.questStatus="Requesting "..plan.key.." / "..plan.index
        if state.questRequestPending then
            if os.clock()-(state.lastQuestRequest or os.clock())>12 then disableAssist("Quest request timed out; automation stopped") end
            return
        end
        if os.clock()-(state.lastQuestRequest or 0)<5 then return end
        state.questAttempts=(state.questAttempts or 0)+1
        if state.questAttempts>3 then disableAssist("Quest was not accepted after three attempts");return end
        state.questRequestPending=true;state.lastQuestRequest=os.clock();local generation=state.questGeneration or 0
        task.spawn(function()
            local ok,result=pcall(function()
                local remotes: any=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
                assert(remotes and remotes:FindFirstChild("CommF_"),"Quest remote unavailable")
                return remotes.CommF_:InvokeServer("StartQuest",plan.key,plan.index)
            end)
            if state.dead or generation~=(state.questGeneration or 0) then return end
            state.questRequestPending=false
            if ok and result==0 then state.activeQuestPlan=plan;state.pendingQuestPlan=nil;state.questAttempts=0;log("Accepted quest: "..plan.target)
            elseif not ok then log("Quest request failed: "..tostring(result)) end
        end)
    end
    local raceTools={"Last Resort","Agility","Water Body","Heavenly Blood","Heightened Senses","Energy Core","Primordial Reign"}
    local function hasInventoryItem(name)
        local bp=lp:FindFirstChild("Backpack");local ch=lp.Character
        return (bp and bp:FindFirstChild(name)) or (ch and ch:FindFirstChild(name))
    end
    local function abilityOwned(key)
        local ch=lp.Character;if not ch then return false end
        if key=="AutoAura" then return ch:HasTag("Buso") end
        if key=="AutoKen" then return ch:HasTag("Ken") end
        if key=="AutoRace" then for _,name in raceTools do if hasInventoryItem(name) then return true end end;return false end
        if key=="AutoTransform" then return hasInventoryItem("Awakening")~=nil end
        return false
    end
    local function setAbility(key,on)
        if on and not abilityOwned(key) then
            state.flags[key]=false;if toggles[key] then toggles[key]() end
            log(key..": locked on this account. Learn/unlock the ability normally first.");return false
        end
        state.flags[key]=on;return on
    end
    state.abilityRequests={};state.abilityPending={}
    local function requestAbility(key,cooldown,fn)
        if state.abilityPending[key] or os.clock()-(state.abilityRequests[key] or 0)<cooldown then return end
        state.abilityRequests[key]=os.clock();state.abilityPending[key]=true
        task.spawn(function()
            local ok,err=pcall(fn);state.abilityPending[key]=nil
            if not ok and not state.dead then state.flags[key]=false;if toggles[key] then toggles[key]() end;log(key.." failed: "..tostring(err)) end
        end)
    end
    local function updateAbilities()
        local ch,h=character();if not ch or not h or h.Health<=0 then return end
        local rs=game:GetService("ReplicatedStorage");local remotes: any=rs:FindFirstChild("Remotes")
        if not remotes then return end
        if state.flags.AutoAura and abilityOwned("AutoAura") and not ch:FindFirstChild("HasBuso") then
            requestAbility("AutoAura",5,function()remotes.CommF_:InvokeServer("Buso")end)
        end
        if state.flags.AutoKen and abilityOwned("AutoKen") and not ch:FindFirstChild("KenDisabled") then
            local loader: any=require;local globalModule=rs:FindFirstChild("Global")
            if globalModule then
                local om=loader(globalModule).OM
                if om and not om.active and (lp:GetAttribute("KenDodgesLeft") or 1)>0 then
                    requestAbility("AutoKen",10,function()om:setActive(true);remotes.CommE:FireServer("Ken",true)end)
                end
            end
        end
        if state.flags.AutoRace and abilityOwned("AutoRace") and state.flags.EnemyAssist and not state.recovering then
            requestAbility("AutoRace",20,function()remotes.CommE:FireServer("ActivateAbility")end)
        end
        if state.flags.AutoTransform and abilityOwned("AutoTransform") then
            local energy=ch:FindFirstChild("RaceEnergy");local transformed=ch:FindFirstChild("RaceTransformed")
            if energy and energy.Value>=1 and transformed and not transformed.Value then
                requestAbility("AutoTransform",10,function()
                    local events=rs:FindFirstChild("Events");local event=events and events:FindFirstChild("ActivateRaceV4")
                    assert(event and event:IsA("BindableEvent"),"Transformation event unavailable");event:Fire()
                end)
            end
        end
    end
    state.statKey="Melee"
    local function investPoint(key)
        local data=lp:FindFirstChild("Data");local points=data and data:FindFirstChild("Points");local stats=data and data:FindFirstChild("Stats")
        local selected=stats and stats:FindFirstChild(key);local level=selected and selected:FindFirstChild("Level")
        assert(points and points.Value>=1,"No unspent stat points")
        assert(level,"Unknown stat selection")
        local before={points=points.Value,level=level.Value}
        local remotes: any=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        assert(remotes and remotes:FindFirstChild("CommF_"),"Stat remote unavailable")
        local response=remotes.CommF_:InvokeServer("AddPoint",key,1)
        return {key=key,before=before,after={points=points.Value,level=level.Value},response=response}
    end
    local function updateStats()
        if not state.flags.AutoStats or state.statPending or os.clock()-(state.lastStatRequest or 0)<1 then return end
        local data=lp:FindFirstChild("Data");local points=data and data:FindFirstChild("Points")
        if not points or points.Value<1 then return end
        state.lastStatRequest=os.clock();state.statPending=true
        task.spawn(function()
            local ok,result=pcall(investPoint,state.statKey);state.statPending=false
            if not ok then state.flags.AutoStats=false;if toggles.AutoStats then toggles.AutoStats() end;log(result)
            elseif result.after.points>=result.before.points then
                state.statFailures=(state.statFailures or 0)+1
                if state.statFailures>=3 then state.flags.AutoStats=false;if toggles.AutoStats then toggles.AutoStats() end;log("Stat investment not confirmed; stopped") end
            else state.statFailures=0 end
        end)
    end
    local general=page("General")
    local playerCard=card(general[1],"Player")
    local playerInfo=label(playerCard,"Loading...",76,C.muted)
    local weapon=card(general[1],"Tools")
    local weaponText=label(weapon,"Selected: None",42,C.muted)
    button(weapon,"Select next tool",function() local list=tools();if #list==0 then log("No tools in Backpack or Character");return end;state.toolIndex=state.toolIndex%#list+1;state.toolName=list[state.toolIndex].Name;weaponText.Text="Selected: "..list[state.toolIndex].Name end)
    button(weapon,"Equip selected",function() local t=equip();log(t and ("Equipped: "..t.Name) or "No tool available") end)
    button(weapon,"Activate equipped tool",function() local ch=lp.Character;local t=ch and ch:FindFirstChildOfClass("Tool");if t then t:Activate();log("Tool activation requested; damage is controlled by the game server") else log("Equip a tool first") end end)
    local info=card(general[2],"Build status")
    label(info,"Client tools plus experimental nearest-enemy assist using loaded Workspace.Enemies models.",88,C.muted)
    label(info,"Enemy assist requests movement and normal Tool activation. First Sea leveling uses the game quest guide. Higher-sea events are not verified.",105,Color3.fromRGB(226,188,115))
    local function snapshot()
        local result={placeId=game.PlaceId,gameId=game.GameId,jobId=game.JobId,roots={},containers={},playerData={}}
        for _,container in {workspace,game:GetService("ReplicatedStorage")} do
            local entries={};for _,child in container:GetChildren() do table.insert(entries,{name=child.Name,class=child.ClassName}) end
            result.roots[container.Name]=entries
        end
        for _,name in {"Enemies","Map","NPCs","Boats","ChestModels","SeaBeasts","SeaEvents"} do
            local f=workspace:FindFirstChild(name);local items={}
            if f then local children=f:GetChildren();for i=1,math.min(#children,40) do table.insert(items,{name=children[i].Name,class=children[i].ClassName}) end end
            result.containers[name]=items
        end
        local remotes=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        if remotes then local list={};for _,v in remotes:GetChildren() do table.insert(list,{name=v.Name,class=v.ClassName}) end;result.containers.Remotes=list end
        local data=lp:FindFirstChild("Data")
        if data then for _,v in data:GetChildren() do if v:IsA("ValueBase") then result.playerData[v.Name]=tostring(v.Value) end end end
        result.tools={}
        for _,tool in tools() do table.insert(result.tools,{name=tool.Name,tooltip=tool.ToolTip}) end
        result.questUI={}
        local quest=questPanel()
        if quest then
            result.questVisible=quest.Visible
            for _,item in quest:GetDescendants() do
                if item:IsA("TextLabel") or item:IsA("TextButton") then
                    if #result.questUI<30 then table.insert(result.questUI,{name=item.Name,text=item.Text}) end
                end
            end
        end
        return Http:JSONEncode(result)
    end
    local diagnostics=card(general[3],"Diagnostics")
    button(diagnostics,"Copy quest definitions",function()
        local module=game:GetService("ReplicatedStorage"):FindFirstChild("Quests")
        assert(module and module:IsA("ModuleScript"),"Quests module not replicated")
        local ok,value=pcall(require,module);assert(ok,"Quest module could not be read: "..tostring(value))
        local seen={};local budget=1200
        local function simplify(v,depth)
            if budget<=0 then return "[entry limit]" end;budget-=1
            local kind=typeof(v)
            if kind=="string" then return v:sub(1,300) end
            if kind=="number" then return v==v and math.abs(v)<math.huge and v or tostring(v) end
            if kind=="boolean" then return v end
            if kind=="Vector3" then return {x=v.X,y=v.Y,z=v.Z} end
            if kind=="CFrame" then return {x=v.Position.X,y=v.Position.Y,z=v.Position.Z} end
            if type(v)~="table" then return "["..kind.."]" end
            if depth>6 or seen[v] then return "[nested table]" end
            seen[v]=true;local out={};local count=0
            for key,item in v do
                if type(key)=="string" or type(key)=="number" then
                    count+=1;if count>120 or budget<=0 then out._truncated=true;break end
                    out[tostring(key)]=simplify(item,depth+1)
                end
            end
            seen[v]=nil;return out
        end
        local text=Http:JSONEncode({placeId=game.PlaceId,quests=simplify(value,0)})
        if type(setclipboard)=="function" then setclipboard(text);log("Copied bounded quest definitions; no remotes invoked")
        elseif type(writefile)=="function" then writefile("TenshiFruits-quests.json",text);log("Saved TenshiFruits-quests.json")
        else error("No clipboard or file API available") end
    end)
    button(diagnostics,"Copy game report",function() local report=snapshot();if type(setclipboard)=="function" then setclipboard(report);log("Copied game report") elseif type(writefile)=="function" then writefile("TenshiFruits-runtime.json",report);log("Saved TenshiFruits-runtime.json") else log("Clipboard and file APIs unavailable; no report exported") end end)
    state.logLabel=label(diagnostics,"No errors",270,C.muted,10);state.logLabel.TextYAlignment=Enum.TextYAlignment.Top
    local automatic=page("Automatic")
    local at=card(automatic[1],"Tool management");toggle(at,"Auto equip selected","AutoEquip")
    toggle(at,"Auto best weapon (highest mastery)","BestWeapon",function() state.bestName=nil end)
    local leveling=card(automatic[1],"First Sea leveling")
    toggle(leveling,"Auto level quests","AutoQuest",function(on)
        if on then
            assert((game.PlaceId==2753915549 or game.PlaceId==85211729168715),"First Sea only for this tested build")
            state.questGeneration=(state.questGeneration or 0)+1;state.questRequestPending=false;state.questStatus="Starting";state.activeQuestPlan=nil;state.pendingQuestPlan=nil;state.questAttempts=0;state.questTravelling=true
            state.flags.AutoChest=false;if toggles.AutoChest then toggles.AutoChest() end
            stopMovement();state.assistTarget=nil;state.recovering=false;local rp=root();state.recoveryCFrame=state.savedRecoveryCFrame or (rp and rp.CFrame)
            state.flags.EnemyAssist=true;if toggles.EnemyAssist then toggles.EnemyAssist() end
        else disableAssist("Auto leveling stopped");state.questTravelling=false end
    end)
    local questInfo=label(leveling,"Stopped",75,C.muted,11)
    label(leveling,"Uses the game's own quest definitions and NPC positions. Existing unrelated quests are preserved. No purchases are made.",100,C.muted,11)
    local assist=card(automatic[2],"Nearest enemy assist")
    local selectedLabel=label(assist,"Target: Bandit",30,C.muted)
    button(assist,"Target nearest (any)",function() state.targetName="Any loaded enemy";state.assistTarget=nil;stopMovement();selectedLabel.Text="Target: nearest loaded enemy" end)
    button(assist,"Select next enemy",function()
        local names=enemyNames();if #names==0 then log("No loaded enemies found");return end
        local index=table.find(names,state.targetName) or 0;state.targetName=names[index%#names+1]
        state.assistTarget=nil;stopMovement();selectedLabel.Text="Target: "..state.targetName
    end)
    local function configureAssist(on)
        stopMovement();state.assistTarget=nil;state.inAttackRange=false;state.recovering=false
        if on then
            if state.flags.AutoChest then state.flags.AutoChest=false;if toggles.AutoChest then toggles.AutoChest() end end
            local rp=root();state.recoveryCFrame=state.savedRecoveryCFrame or (rp and rp.CFrame)
            if (game.PlaceId~=2753915549 and game.PlaceId~=85211729168715) then disableAssist("This test supports the reported First Sea place only");return end
            state.assistStatus="Starting";log("Enemy assist enabled. It does not accept quests or bypass server movement/combat checks.")
        else state.assistStatus="Stopped";if state.flags.MasteryGoal and state.stopMastery then task.defer(state.stopMastery,"Mastery stopped: enemy assist turned off") end;if state.flags.BossFarm and state.stopBoss and not (state.bossAssistChanging and state.bossAssistChanging()) then task.defer(state.stopBoss,"Boss farm stopped: enemy assist turned off") end end
    end
    toggle(assist,"Enemy assist (test)","EnemyAssist",configureAssist)
    button(assist,"Set recovery position here",function()
        local rp=root();assert(rp,"Character unavailable")
        state.savedRecoveryCFrame=rp.CFrame;state.recoveryCFrame=rp.CFrame
        log("Recovery position saved. Choose an open location away from enemies.")
    end)
    local assistInfo=label(assist,"Stopped",75,C.muted,11)
    label(assist,"Select a melee/sword tool. Locks one target and faces it. Retreats to starting position below 40% HP; resumes at 85%. Start from a clear, safe area.",106,C.muted,11)
    local features=card(automatic[2],"Advanced progression")
    toggle(features,"Auto Aura","AutoAura",function(on)setAbility("AutoAura",on)end)
    toggle(features,"Auto Ken","AutoKen",function(on)setAbility("AutoKen",on)end)
    toggle(features,"Auto activate race","AutoRace",function(on)setAbility("AutoRace",on)end)
    toggle(features,"Auto transform race","AutoTransform",function(on)setAbility("AutoTransform",on)end)
    do
    local hitCard=card(automatic[2],"Auto hit (stand and fight)")
    toggle(hitCard,"Auto hit nearby enemies","AutoHit")
    local hitRangeButton
    hitRangeButton=button(hitCard,"Range: 15 studs",function() local steps={10,15,25,40};local i=table.find(steps,state.hitRange) or 1;state.hitRange=steps[i%#steps+1];hitRangeButton.Text="Range: "..state.hitRange.." studs" end)
    state.hitLabel=label(hitCard,"Off",30,C.muted,11)
    label(hitCard,"Equips your selected tool, faces the nearest loaded enemy in range and attacks with the game's own CombatController. It never moves you.",70,C.muted,11)
    end
    local abilityInfo=label(features,"Checking learned abilities",92,C.muted,11)
    label(features,"Uses learned abilities only. No unlocking, purchasing or cooldown bypass. Race activation runs during combat.",100,C.muted,11)
    local statCard=card(automatic[3],"Stat allocation")
    local statLabel=label(statCard,"Selected: Melee",32,C.muted)
    button(statCard,"Select next stat",function()
        assert(not state.flags.AutoStats,"Stop Auto stats before changing selection")
        local keys={"Melee","Defense","Sword","Gun","Demon Fruit"};local index=table.find(keys,state.statKey) or 1
        state.statKey=keys[index%#keys+1];statLabel.Text="Selected: "..state.statKey
    end)
    toggle(statCard,"Auto stats","AutoStats",function(on)if on then log("Auto stats enabled: unspent points will be invested in "..state.statKey) end end)
    label(statCard,"Uses unspent stat points, one at a time. Off by default. These are normal permanent character stat investments.",108,C.muted,11)
    local worlds=card(automatic[3],"Worlds & races")
    label(worlds,"Auto Second / Third Sea, Race V2 / V3 / V4 and Gear: not connected. These require quest progress and tested game-specific actions.",120,C.muted,11)
    local bosses=card(automatic[3],"Bosses & events")
    label(bosses,"Cake Prince, Dragon Hunter, Factory, pirate raids, Rip Indra and Leviathan: not connected. Loaded enemies can be selected in Enemy assist.",130,C.muted,11)
    local sea=card(automatic[3],"Sea & materials")
    label(sea,"Sea Beast, Terror Shark, boats, swords and material quests: not connected. No purchases or remote calls are made by these status cards.",120,C.muted,11)
    local pending=card(automatic[2],"Game integration")
    label(pending,"Your report confirms Enemies, NPCs and map locations. CombatController and StartQuest are connected from the current game scripts. Higher-sea raid progression remains unverified.",100,C.muted)
    button(pending,"Inspect game data",function() log("Use Copy game report. It lists instance names only; it does not invoke game remotes.");show("General") end)
    local chestCard=card(automatic[1],"Chest route (test)")
    local function configureChest(on)
        stopMovement();state.chestTarget=nil;state.chestArrivedAt=nil
        if on then
            if state.flags.EnemyAssist then disableAssist("Enemy assist stopped for chest route") end
            log("Chest route test started. Collection is verified only by object removal; purchases are never made.")
        end
    end
    toggle(chestCard,"Auto chest route","AutoChest",configureChest)
    -- Chest model names come from the game's own ClientChest/ChestTypes scripts.
    state.chestAllow={SilverChest=false,GoldChest=true,DiamondChest=true,FragChest=true,MirageChest=true}
    do
        local pretty={SilverChest="Silver",GoldChest="Gold",DiamondChest="Diamond",FragChest="Fragment",MirageChest="Mirage"}
        for _,name in {"SilverChest","GoldChest","DiamondChest","FragChest","MirageChest"} do
            local b;b=button(chestCard,"",function() state.chestAllow[name]=not state.chestAllow[name];state.chestTarget=nil;stopMovement() end)
            b.Size=UDim2.new(1,0,0,isTouch and 36 or 28)
            task.spawn(function() while not state.dead do b.Text=pretty[name].." chest: "..(state.chestAllow[name] and "GO" or "SKIP");b.TextColor3=state.chestAllow[name] and C.accent or C.muted;task.wait(.4) end end)
        end
    end
    do
        -- Chest watch: runs beside leveling. When an allowed chest is within 1500 studs it pauses leveling, grabs it, then resumes.
        local watchInfo=label(chestCard,"Chest watch: off",44,C.muted,11)
        state.chestSkip={}
        local function nearestAllowed(rp)
            local folder=workspace:FindFirstChild("ChestModels");if not folder then return end
            local best,bd=nil,1500
            for _,chest in folder:GetChildren() do
                if state.chestAllow[chest.Name]~=false and not (state.chestSkip[chest] and os.clock()-state.chestSkip[chest]<120) then
                    local part=chest:IsA("BasePart") and chest or (chest:FindFirstChild("RootPart") or chest:FindFirstChildWhichIsA("BasePart",true))
                    if part then local d=(rp.Position-part.Position).Magnitude;if d<bd then best,bd=chest,d end end
                end
            end
            return best,bd
        end
        local watching=false
        toggle(chestCard,"Chest watch (grab allowed, then resume)","ChestWatch",function(on)
            if not on then watchInfo.Text="Chest watch: off";return end
            if watching then return end;watching=true
            task.spawn(function()
                while state.flags.ChestWatch and not state.dead do
                    local rp=root()
                    local chest,dist
                    if rp and not state.flags.AutoChest and not state.flags.BossFarm and not state.flags.MasteryGoal then chest,dist=nearestAllowed(rp) end
                    if chest then
                        local resume=(state.flags.AutoQuest and "AutoQuest") or (state.flags.EnemyAssist and "EnemyAssist") or nil
                        if resume then pcall(state.toggleApply[resume],false) end
                        state.chestBusy=true;watchInfo.Text="Grabbing "..chest.Name.." · "..math.floor(dist).." studs"
                        log("Chest watch: leveling paused for "..chest.Name)
                        pcall(state.toggleApply.AutoChest,true)
                        local t0=os.clock()
                        while state.flags.ChestWatch and state.flags.AutoChest and chest:IsDescendantOf(workspace) and os.clock()-t0<60 and not state.dead do task.wait(.5) end
                        local looted=not chest:IsDescendantOf(workspace)
                        pcall(state.toggleApply.AutoChest,false);state.chestBusy=false
                        if not looted then state.chestSkip[chest]=os.clock() end
                        watchInfo.Text=looted and ("Looted "..chest.Name..". Resuming.") or ("Could not reach "..chest.Name..". Skipped for 2 min.")
                        if resume then pcall(state.toggleApply[resume],true) end
                    else watchInfo.Text="Chest watch: on, no allowed chest nearby" end
                    task.wait(2)
                end
                watching=false;state.chestBusy=false
            end)
        end)
    end
    local chestInfo=label(chestCard,"Stopped",70,C.muted,11)
    local function stopChest(reason)
        state.flags.AutoChest=false;state.chestTarget=nil;stopMovement();chestInfo.Text=reason
        if toggles.AutoChest then toggles.AutoChest() end
        if reason then log(reason) end
    end
    local function updateChest()
        if not state.flags.AutoChest then return end
        local rp=root();local ch,h=character()
        if not rp or not h or h.Health<=0 then stopMovement();chestInfo.Text="Waiting for character";return end
        if h.MaxHealth>0 and h.Health/h.MaxHealth<.4 then stopChest("Chest route stopped: low health");return end
        local folder=workspace:FindFirstChild("ChestModels")
        if not folder then stopChest("ChestModels not loaded");return end
        if state.chestTarget and not state.chestTarget:IsDescendantOf(folder) then
            state.session.chestsRemoved+=1;state.chestTarget=nil;state.chestArrivedAt=nil;stopMovement()
        end
        local part=state.chestTarget;local distance=part and (rp.Position-part.Position).Magnitude or 2500
        if not part then
            for _,chest in folder:GetChildren() do
                local candidate=chest:IsA("BasePart") and chest or (chest:FindFirstChild("RootPart") or chest:FindFirstChildWhichIsA("BasePart",true))
                if candidate and state.chestAllow[chest.Name]~=false then local d=(rp.Position-candidate.Position).Magnitude;if d<distance then part=candidate;distance=d end end
            end
            state.chestTarget=part;state.chestStartedAt=os.clock()
        end
        if not part then chestInfo.Text="Waiting for a chest you allowed (see GO/SKIP) within 2500 studs";return end
        if distance>4 then
            if os.clock()-(state.chestStartedAt or os.clock())>30 then stopChest("Chest route stopped: movement timeout");return end
            if state.moveTarget~=part or not state.tween then
                stopMovement();state.moveTarget=part
                state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(distance/(100*state.speedMul),.2,25),Enum.EasingStyle.Linear),{CFrame=part.CFrame*CFrame.new(0,2,0)})
                state.tween:Play()
            end
            chestInfo.Text="Moving to "..part.Name.." · "..math.floor(distance).." studs"
        else
            stopMovement();state.chestArrivedAt=state.chestArrivedAt or os.clock()
            chestInfo.Text="At chest; waiting for game collection"
            if os.clock()-state.chestArrivedAt>8 then stopChest("Chest not collected. Game-specific interaction is required.") end
        end
    end
    local controls=card(automatic[3],"Controller")
    label(controls,"Run order when several are on:\n1 Fruit on map (pauses leveling, collects, resumes)\n2 Boss farm / Mastery (own routes)\n3 Level quests + Enemy assist\n4 Chest route (stops when a fight starts)\nAuto hit yields to Enemy assist.",120,C.muted,11)
    
    local function stopAll()
        state.questGeneration=(state.questGeneration or 0)+1;state.questRequestPending=false;stopMovement();state.assistStatus="Stopped";state.questStatus="Stopped";state.questTravelling=false;chestInfo.Text="Stopped";state.assistTarget=nil;state.recovering=false;for key in state.flags do state.flags[key]=false end
        for _,render in toggles do render() end
        for _,guiObject in state.esp do guiObject:Destroy() end;table.clear(state.esp)
        if state.visual.fovCamera and state.visual.fovCamera.Parent then state.visual.fovCamera.FieldOfView=state.visual.fov end
        for k,v in state.visual do if k~="fov" and k~="fovCamera" then pcall(function() Lighting[k]=v end) end end
        table.clear(state.visual);log("Stopped and restored client changes")
    end
    button(controls,"Stop all / Restore",stopAll)
    local function returnToRecovery()
        stopAll();local rp=root();assert(rp,"Character unavailable")
        local anchor=state.savedRecoveryCFrame or state.recoveryCFrame
        assert(anchor,"Set a recovery position or start a quest first")
        state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp((rp.Position-anchor.Position).Magnitude/(100*state.speedMul),.2,35),Enum.EasingStyle.Linear),{CFrame=anchor})
        state.tween:Play();log("Returning to recovery position")
        return true
    end
    button(controls,"Return to recovery",returnToRecovery)
    local miscellaneous=page("Misc")
    local esp=card(miscellaneous[1],"ESP")
    toggle(esp,"Players","Players");toggle(esp,"Loaded enemies","Enemies");toggle(esp,"Loaded NPCs","NPCs");toggle(esp,"Loaded chests","Chests");toggle(esp,"Loaded boats","Boats");toggle(esp,"Loaded sea beasts","SeaBeasts");toggle(esp,"Fruit-named tools","Fruits")
    label(esp,"Only replicated objects can be shown. Fruit labels are name-based candidates, not verified fruit spawns.",82,C.muted,11)
    local visuals=card(miscellaneous[2],"Ambience")
    local lightProperties={"Brightness","ClockTime","Ambient","OutdoorAmbient","GlobalShadows"}
    toggle(visuals,"Fullbright","Fullbright",function(on)
        if on then for _,k in lightProperties do state.visual[k]=Lighting[k] end;Lighting.Brightness=2;Lighting.ClockTime=14;Lighting.Ambient=Color3.fromRGB(180,180,180);Lighting.OutdoorAmbient=Color3.fromRGB(180,180,180);Lighting.GlobalShadows=false
        else for _,k in lightProperties do if state.visual[k]~=nil then Lighting[k]=state.visual[k];state.visual[k]=nil end end end
    end)
    toggle(visuals,"No distance fog","NoFog",function(on)
        if on then state.visual.FogStart=Lighting.FogStart;state.visual.FogEnd=Lighting.FogEnd;Lighting.FogStart=1e6;Lighting.FogEnd=1e6+1
        else for _,k in {"FogStart","FogEnd"} do if state.visual[k]~=nil then Lighting[k]=state.visual[k];state.visual[k]=nil end end end
    end)
    local camera=card(miscellaneous[3],"Field of View")
    toggle(camera,"Custom FOV","FOV",function(on)
        local cam=workspace.CurrentCamera;if not cam then return end
        if on then state.visual.fov=cam.FieldOfView;state.visual.fovCamera=cam;cam.FieldOfView=state.fov
        elseif state.visual.fovCamera then state.visual.fovCamera.FieldOfView=state.visual.fov;state.visual.fovCamera=nil;state.visual.fov=nil end
    end)
    local fovText=label(camera,"80 degrees",28,C.muted)
    button(camera,"Increase +5",function() state.fov=math.min(110,state.fov+5);fovText.Text=state.fov.." degrees";if state.flags.FOV and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView=state.fov end end)
    button(camera,"Decrease -5",function() state.fov=math.max(40,state.fov-5);fovText.Text=state.fov.." degrees";if state.flags.FOV and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView=state.fov end end)
    -- Mastery: verified source = Tool's "Level" IntValue + "WeaponType" attribute. Reuses Enemy assist; no second combat loop.
    local masteryPage=page("Mastery")
    local mList=card(masteryPage[1],"Weapon mastery")
    local mListText=label(mList,"Loading...",110,C.muted,11)
    local mGoal=card(masteryPage[2],"Objective")
    state.masteryTarget=100
    local mSel=label(mGoal,"Weapon: none",28,C.muted)
    local mTarget=label(mGoal,"Target mastery: 100",28,C.muted)
    local mStatus=label(mGoal,"Stopped",44,C.muted,11)
    local function masteryTools()
        local list={}
        for _,t in tools() do local lv=t:FindFirstChild("Level");if lv and lv:IsA("IntValue") then table.insert(list,t) end end
        return list
    end
    local function refreshMastery()
        local lines={}
        for _,t in masteryTools() do
            table.insert(lines,t.Name.." ["..tostring(t:GetAttribute("WeaponType") or "?").."]  Lv "..t.Level.Value)
            if t:GetAttribute("WeaponType")=="Demon Fruit" then
                local ok,fs=pcall(function() return require(game:GetService("ReplicatedStorage").FruitSkills)[t.Name] end)
                local group=ok and type(fs)=="table" and fs[1]
                if type(group)=="table" then for _,sk in group do
                    if type(sk)=="table" and type(sk[2])=="number" then
                        table.insert(lines,"   "..tostring(sk[1]).." "..tostring(sk[3]).." (Lv "..sk[2]..") "..(t.Level.Value>=sk[2] and "unlocked" or "locked"))
                    end
                end end
            end
        end
        mListText.Text=#lines==0 and "No weapon with mastery found" or table.concat(lines,"\n")
        mSel.Text="Weapon: "..(state.masteryTool or "none")
        mTarget.Text="Target mastery: "..state.masteryTarget
    end
    state.refreshMastery=refreshMastery
    button(mGoal,"Select next weapon",function()
        if state.flags.MasteryGoal then log("Stop the mastery objective before changing weapon");return end
        local list=masteryTools();if #list==0 then log("No weapon with mastery found");return end
        local i=0;for k,t in list do if t.Name==state.masteryTool then i=k end end
        state.masteryTool=list[i%#list+1].Name;refreshMastery()
    end)
    button(mGoal,"Target +25",function() state.masteryTarget=math.min(600,state.masteryTarget+25);refreshMastery() end)
    button(mGoal,"Target -25",function() state.masteryTarget=math.max(1,state.masteryTarget-25);refreshMastery() end)
    local masteryConn
    local function stopMastery(reason)
        if masteryConn then masteryConn:Disconnect();masteryConn=nil end
        if state.flags.MasteryGoal then state.flags.MasteryGoal=false;if toggles.MasteryGoal then toggles.MasteryGoal() end end
        if state.flags.EnemyAssist then disableAssist(reason) end
        mStatus.Text=reason;log(reason)
        state.resumeLevel()
    end
    state.stopMastery=stopMastery
    toggle(mGoal,"Mastery objective","MasteryGoal",function(on)
        if not on then stopMastery("Mastery objective stopped");return end
        local function refuse(msg) state.flags.MasteryGoal=false;task.defer(function() if toggles.MasteryGoal then toggles.MasteryGoal() end end);mStatus.Text=msg;log(msg) end
        local tool;for _,t in masteryTools() do if t.Name==state.masteryTool then tool=t end end
        if not tool then refuse("Select a weapon first");return end
        if tool.Level.Value>=state.masteryTarget then refuse(tool.Name.." is already at mastery "..tool.Level.Value);return end
        state.pauseLevel()
        state.toolName=tool.Name
        if not state.flags.EnemyAssist then state.flags.EnemyAssist=true;configureAssist(true);if toggles.EnemyAssist then toggles.EnemyAssist() end end
        if not state.flags.EnemyAssist then refuse("Enemy assist could not start");return end
        local lv=tool.Level
        masteryConn=lv.Changed:Connect(function(v)
            if not state.flags.MasteryGoal then if masteryConn then masteryConn:Disconnect();masteryConn=nil end;return end
            refreshMastery()
            mStatus.Text=tool.Name..": "..v.." / "..state.masteryTarget
            if v>=state.masteryTarget then stopMastery("Completed: "..tool.Name.." reached mastery "..v) end
        end)
        table.insert(state.connections,masteryConn)
        mStatus.Text="Running: "..tool.Name.." "..lv.Value.." / "..state.masteryTarget
        log("Mastery objective started: "..tool.Name.." to "..state.masteryTarget)
    end)
    local mInfo=card(masteryPage[3],"Notes")
    label(mInfo,"Uses the Nearest enemy assist with the selected weapon, so target choice comes from the Automatic page. Stops when the weapon's real Level reaches the target. Fruit skills are listed with the mastery level that unlocks them, but they are not fired automatically: the game ignores synthetic key input for them.",130,C.muted,11)
    refreshMastery()
    -- Boss farming: verified source = Workspace._WorldOrigin.EnemySpawns parts named "<Name> [Lv. N] [Boss]".
    -- Travel is done here while the boss is far; combat is delegated to Enemy assist once it is loaded nearby.
    local bossPage=page("Boss")
    local bList=card(bossPage[1],"Bosses (spawn data)")
    local bListText=label(bList,"Loading...",120,C.muted,11)
    local bGoal=card(bossPage[2],"Objective")
    local bSel=label(bGoal,"Boss: none",28,C.muted)
    local bKills=label(bGoal,"Kills target: 1",24,C.muted)
    local bStatus=label(bGoal,"Stopped",60,C.muted,11)
    local bSafety=card(bossPage[3],"Safety")
    state.bossIndex=1;state.bossKillsTarget=1;state.bossKills=0
    local function bossList()
        local list={};local folder=workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("EnemySpawns")
        if not folder then return list end
        for _,c in folder:GetChildren() do
            if c:IsA("BasePart") and c.Name:find("%[Boss%]") then
                local name,lvl=c.Name:match("^(.-)%s*%[Lv%.%s*(%d+)%]")
                if name and lvl then table.insert(list,{spawn=c,name=name,level=tonumber(lvl)}) end
            end
        end
        table.sort(list,function(a,b) if a.level~=b.level then return a.level<b.level end;return a.name<b.name end);return list
    end
    local function findBoss(b)
        local folder=workspace:FindFirstChild("Enemies");if not folder then return nil end
        local short=b.name:gsub("^The ","")
        for _,m in folder:GetChildren() do
            if m:IsA("Model") and (m.Name==b.name or m.Name==short or m.Name==b.spawn.Name or m:GetAttribute("DisplayName")==b.spawn.Name) then
                local h=m:FindFirstChildOfClass("Humanoid");local r=m:FindFirstChild("HumanoidRootPart")
                if h and h.Health>0 and r then return m,h,r end
            end
        end
    end
    local function currentBoss() local list=bossList();return list[math.clamp(state.bossIndex,1,math.max(1,#list))],list end
    local function myLevel() local d=lp:FindFirstChild("Data");local l=d and d:FindFirstChild("Level");return l and l.Value or 0 end
    local function refreshBoss()
        local b,list=currentBoss();local rp=root();local lines={}
        for i,e in list do
            local d=rp and math.floor((rp.Position-e.spawn.Position).Magnitude) or -1
            table.insert(lines,(i==state.bossIndex and "> " or "  ")..e.name.." Lv "..e.level.." · "..d.." studs"..(findBoss(e) and " · LOADED" or ""))
        end
        bListText.Text=#lines==0 and "No boss spawn data found" or table.concat(lines,"\n")
        bSel.Text="Boss: "..(b and (b.name.." (Lv "..b.level..")") or "none")
        bKills.Text="Kills target: "..state.bossKillsTarget.."  ·  done: "..state.bossKills
    end
    state.refreshBoss=refreshBoss
    button(bGoal,"Select next boss",function()
        if state.flags.BossFarm then log("Stop boss farming before changing boss");return end
        local _,list=currentBoss();if #list==0 then log("No boss spawn data found");return end
        state.bossIndex=state.bossIndex%#list+1;refreshBoss()
    end)
    button(bGoal,"Kills +1",function() state.bossKillsTarget=math.min(20,state.bossKillsTarget+1);refreshBoss() end)
    button(bGoal,"Kills -1",function() state.bossKillsTarget=math.max(1,state.bossKillsTarget-1);refreshBoss() end)
    button(bList,"Refresh",refreshBoss)
    local bossGeneration=0
    local bossAssistChange=false
    local function setAssist(on)
        if state.flags.EnemyAssist==on then return end
        bossAssistChange=true
        state.flags.EnemyAssist=on;configureAssist(on)
        if toggles.EnemyAssist then toggles.EnemyAssist() end
        bossAssistChange=false
    end
    state.bossAssistChanging=function() return bossAssistChange end
    local function stopBoss(reason)
        bossGeneration+=1
        if state.flags.BossFarm then state.flags.BossFarm=false;if toggles.BossFarm then toggles.BossFarm() end end
        if state.flags.EnemyAssist then setAssist(false) end
        stopMovement();bStatus.Text=reason;log(reason);refreshBoss()
        state.resumeLevel()
    end
    state.stopBoss=stopBoss
    toggle(bSafety,"Allow bosses above my level","BossAllowHigher")
    label(bSafety,"Off by default: refuses a boss whose level is above yours. Retreats at 40% HP and resumes at 85% (Enemy assist). Death or a stuck fight stops the run.",90,C.muted,11)
    toggle(bGoal,"Boss farm","BossFarm",function(on)
        if not on then stopBoss("Boss farm stopped");return end
        local function refuse(msg) state.flags.BossFarm=false;task.defer(function() if toggles.BossFarm then toggles.BossFarm() end end);bStatus.Text=msg;log(msg) end
        local busy=state.flags.AutoChest and "Chest route" or state.flags.MasteryGoal and "Mastery objective" or state.flags.AutoFruit and "Auto collect fruit"
        if busy then refuse("Stop "..busy.." first (only one task may control movement/combat)");return end
        if (game.PlaceId~=2753915549 and game.PlaceId~=85211729168715) then refuse("Boss farm supports the reported First Sea place only");return end
        local b=currentBoss();if not b then refuse("No boss selected");return end
        if b.level>myLevel() and not state.flags.BossAllowHigher then refuse(b.name.." is Lv "..b.level.." and you are Lv "..myLevel()..". Enable 'Allow bosses above my level' to override.");return end
        if not selectedTool() then refuse("Select a usable tool first (General page)");return end
        state.pauseLevel()
        state.bossKills=0;bossGeneration+=1;local gen=bossGeneration
        log("Boss farm started: "..b.name.." x"..state.bossKillsTarget)
        task.spawn(function()
            local waitStart=os.clock();local lastBoss;local travelStart=os.clock()
            while state.flags.BossFarm and not state.dead and gen==bossGeneration do
                local rp=root();local ch,h=character()
                if not rp or not h or h.Health<=0 then
                    if state.flags.EnemyAssist then setAssist(false) end
                    stopBoss("Stopped: character died. Restart manually when ready.");return
                end
                local model,bh,br=findBoss(b)
                if model then
                    lastBoss=model;waitStart=os.clock()
                    local d=(rp.Position-br.Position).Magnitude
                    if d<600 then
                        if state.targetName~=model.Name then state.targetName=model.Name;state.assistTarget=nil end
                        if not state.flags.EnemyAssist then setAssist(true) end
                        bStatus.Text="Fighting "..model.Name.." · HP "..math.ceil(bh.Health).." / "..math.ceil(bh.MaxHealth)
                        if not state.flags.EnemyAssist then stopBoss("Stopped: Enemy assist could not start");return end
                    else
                        if state.flags.EnemyAssist then setAssist(false) end
                        bStatus.Text="Travelling to "..model.Name.." · "..math.floor(d).." studs"
                        if state.movementPurpose~="boss" or not state.tween or state.tween.PlaybackState==Enum.PlaybackState.Completed then
                            stopMovement();state.movementPurpose="boss"
                            state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(d/(150*state.speedMul),.2,30),Enum.EasingStyle.Linear),{CFrame=CFrame.new(br.Position+Vector3.new(0,25,40))})
                            state.tween:Play()
                        end
                    end
                else
                    if lastBoss and lastBoss.Parent==nil or (lastBoss and not lastBoss:FindFirstChildOfClass("Humanoid")) or (lastBoss and lastBoss:FindFirstChildOfClass("Humanoid") and lastBoss:FindFirstChildOfClass("Humanoid").Health<=0) then
                        state.bossKills+=1;log("Boss defeated: "..b.name.." ("..state.bossKills.."/"..state.bossKillsTarget..")");lastBoss=nil;refreshBoss()
                        if state.bossKills>=state.bossKillsTarget then stopBoss("Completed: "..b.name.." x"..state.bossKills);return end
                        if state.flags.EnemyAssist then setAssist(false) end
                        waitStart=os.clock()
                    end
                    if state.flags.EnemyAssist then setAssist(false) end
                    local d=(rp.Position-b.spawn.Position).Magnitude
                    if d>300 then
                        bStatus.Text="Travelling to spawn · "..math.floor(d).." studs"
                        if os.clock()-travelStart>90 then stopBoss("Stopped: could not reach the spawn area in time");return end
                        if state.movementPurpose~="boss" or not state.tween or state.tween.PlaybackState==Enum.PlaybackState.Completed then
                            stopMovement();state.movementPurpose="boss"
                            state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(d/(150*state.speedMul),.2,30),Enum.EasingStyle.Linear),{CFrame=CFrame.new(b.spawn.Position+Vector3.new(0,60,120))})
                            state.tween:Play()
                        end
                    else
                        stopMovement();travelStart=os.clock()
                        local waited=math.floor(os.clock()-waitStart)
                        local limit=state.bossWaitLimit or 300
                        bStatus.Text="At spawn; "..b.name.." not spawned. Waiting "..waited.."s / "..limit.."s"
                        if waited>=limit then stopBoss("Stopped: boss did not spawn within "..limit.."s");return end
                    end
                end
                task.wait(.5)
            end
        end)
    end)
    refreshBoss()
    -- Fruits: verified world spawn = Tool parented directly to Workspace with a Handle part and a "Fruit" model.
    local fruitsPage=page("Fruits")
    local fruitList=card(fruitsPage[1],"Fruits on map")
    local fruitInfo=label(fruitList,"Scanning...",90,C.muted)
    local fruitAlerts=card(fruitsPage[2],"Alerts")
    toggle(fruitAlerts,"Spawn notifications","FruitNotify")
    toggle(fruitAlerts,"Fruit ESP","Fruits")
    local rarityNames={"Common","Uncommon","Rare","Legendary","Mythical"}
    local minRarityButton
    minRarityButton=button(fruitAlerts,"Notify from: Common",function() state.fruitMinRarity=(state.fruitMinRarity+1)%5;minRarityButton.Text="Notify from: "..rarityNames[state.fruitMinRarity+1] end)
    label(fruitAlerts,"Detection: Workspace Tool + Handle + Fruit model. Event-driven (ChildAdded/ChildRemoved), no scanning loop.",70,C.muted,11)
    local fruitMove=card(fruitsPage[3],"Movement")
    label(fruitMove,"Moves next to the nearest fruit. Auto collect is off by default and waits while another task controls movement. Nothing is bought, eaten, stored or dropped.",70,C.muted,11)
    local inventoryText
    local function notify(title,text)
        pcall(function() game:GetService("StarterGui"):SetCore("SendNotification",{Title=title,Text=text,Duration=6}) end)
    end
    local function worldFruits()
        local list={};local rp=root()
        for _,v in workspace:GetChildren() do
            if isWorldFruit(v) then
                local h=v.Handle;table.insert(list,{tool=v,name=v.Name,dist=rp and math.floor((rp.Position-h.Position).Magnitude) or -1})
            end
        end
        table.sort(list,function(a,b) return a.dist<b.dist end);return list
    end
    local function refreshFruits()
        local list=worldFruits();local lines={}
        for i,e in list do if i>8 then break end;local rr=fruitRarity(e.tool);table.insert(lines,e.name.." · "..(rr and rr.Name or "?").." · "..e.dist.." studs") end
        fruitInfo.Text=#list==0 and "No fruit loaded on the map" or (#list.." fruit(s):\n"..table.concat(lines,"\n"))
        local owned={}
        for _,t in tools() do if t:FindFirstChild("EatRemote") then table.insert(owned,t.Name) end end
        if inventoryText then inventoryText.Text=#owned==0 and "No fruit in inventory" or ("Inventory: "..table.concat(owned,", ")) end
    end
    state.refreshFruits=refreshFruits
    do
    -- Server hop / fruit hunt: public server list from the Roblox games API, teleport via TeleportService, resume via queue_on_teleport + a small state file.
    local hopCard=card(fruitsPage[3],"Server hop")
    local hopInfo=label(hopCard,"Hunt: off",44,C.muted,11)
    local huntPath="TenshiFruits-hunt.json"
    local function huntRead()
        if type(isfile)=="function" and type(readfile)=="function" and isfile(huntPath) then
            local ok,d=pcall(function() return Http:JSONDecode(readfile(huntPath)) end);if ok and type(d)=="table" then return d end
        end
    end
    local function huntWrite(d) if type(writefile)=="function" then pcall(writefile,huntPath,Http:JSONEncode(d)) end end
    local function huntClear() huntWrite({t=0,hunting=false}) end
    state.huntClear=huntClear
    local function pickServer(visited)
        local body=game:HttpGet("https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100")
        local seen={};for _,id in visited do seen[id]=true end
        local choices={}
        for _,s in Http:JSONDecode(body).data do
            if s.id~=game.JobId and not seen[s.id] and s.playing>=1 and s.playing<s.maxPlayers-1 then table.insert(choices,s.id) end
        end
        return #choices>0 and choices[math.random(#choices)] or nil
    end
    local function hop()
        local saved=huntRead() or {};local visited=saved.visited or {}
        local id=pickServer(visited);assert(id,"No fresh public server found")
        table.insert(visited,game.JobId);while #visited>60 do table.remove(visited,1) end
        huntWrite({t=os.time(),hunting=state.flags.FruitHunt==true,visited=visited})
        if type(queue_on_teleport)=="function" then queue_on_teleport('loadstring(game:HttpGet("https://raw.githubusercontent.com/syss1211/Tenshi-script/main/TenshiFruitsV3.lua"))()') end
        game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId,id,lp)
    end
    state.hop=hop
    local huntRun=0
    local function huntStep(initialWait)
        huntRun+=1;local mine=huntRun
        task.spawn(function()
            task.wait(initialWait)
            local fails=0
            while state.flags.FruitHunt and not state.dead and huntRun==mine do
                local list=worldFruits()
                if #list>0 then
                    local names={};for _,e in list do table.insert(names,e.name) end
                    state.flags.FruitHunt=false;if toggles.FruitHunt then toggles.FruitHunt() end
                    huntClear();hopInfo.Text="Found: "..table.concat(names,", ")
                    notify("Tenshi Fruits","Fruit found: "..table.concat(names,", "));log("Hunt stopped: found "..table.concat(names,", "));return
                end
                hopInfo.Text="No fruit here. Hopping to another server...";task.wait(2)
                if not (state.flags.FruitHunt and huntRun==mine) then return end
                local ok,err=pcall(hop)
                if not ok then fails+=1;log("Hop failed: "..tostring(err));hopInfo.Text="Hop failed ("..fails.."/3)";if fails>=3 then state.flags.FruitHunt=false;if toggles.FruitHunt then toggles.FruitHunt() end;huntClear();return end end
                task.wait(25)
            end
        end)
    end
    toggle(hopCard,"Fruit hunt (auto hop)","FruitHunt",function(on)
        if on then hopInfo.Text="Hunting: hops until a fruit is on the map";huntStep(1) else huntRun+=1;huntClear();hopInfo.Text="Hunt: off" end
    end)
    button(hopCard,"Hop to a new server",function() hopInfo.Text="Hopping...";hop() end)
    label(hopCard,"Hunt resumes after each hop and stops on the first fruit. Needs queue_on_teleport; Stop = switch it off.",60,C.muted,11)
    function state.huntResume()
        local d=huntRead()
        if d and d.hunting and os.time()-(d.t or 0)<180 then
            state.flags.FruitHunt=true;if toggles.FruitHunt then toggles.FruitHunt() end
            hopInfo.Text="Hunt resumed after hop";huntStep(9)
        end
    end
    end
    button(fruitMove,"Move to nearest fruit",function()
        local rp=root();local list=worldFruits();local e=list[1]
        if not rp then log("Character unavailable");return end
        if not e then log("No fruit loaded on the map");return end
        if state.flags.AutoChest then stopChest("Chest route stopped for fruit travel") end
        if state.flags.EnemyAssist then disableAssist("Enemy assist stopped for fruit travel") end
        stopMovement();state.movementPurpose="fruit"
        local target=e.tool.Handle.Position
        state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(e.dist/(150*state.speedMul),.2,30),Enum.EasingStyle.Linear),{CFrame=CFrame.new(target+Vector3.new(0,3,0))})
        state.tween:Play();log("Moving to "..e.name.." ("..e.dist.." studs)")
    end)
    button(fruitMove,"Refresh list",refreshFruits)
    -- Auto collect: one fruit at a time, only when no other task controls movement. Off by default.
    local collectInfo=label(fruitMove,"Auto collect: off",44,C.muted,11)
    state.fruitSkip={}
    local function busyReason()
        if state.flags.EnemyAssist then return "Enemy assist is running" end
        if state.flags.AutoChest then return "Chest route is running" end
        if state.flags.AutoQuest then return "Auto level quests is running" end
        if state.flags.MasteryGoal then return "Mastery objective is running" end
        if state.flags.BossFarm then return "Boss farm is running" end
    end
    local function ownedFruitCount() local n=0;for _,t in tools() do if t:FindFirstChild("EatRemote") then n+=1 end end;return n end
    local function collectOne(e)
        local tool=e.tool;local rp=root();if not rp then return false,"Character unavailable" end
        stopMovement();state.movementPurpose="fruitCollect"
        local deadline=os.clock()+math.clamp(e.dist/150,1,30)+10
        state.tween=TweenService:Create(rp,TweenInfo.new(math.clamp(e.dist/(150*state.speedMul),.2,30),Enum.EasingStyle.Linear),{CFrame=CFrame.new(tool.Handle.Position+Vector3.new(0,2,0))})
        state.tween:Play()
        while os.clock()<deadline and state.flags.AutoFruit and not state.dead do
            if tool.Parent~=workspace then stopMovement();if tool.Parent==lp.Backpack or tool.Parent==lp.Character then return true end;return false,"Taken by someone else or despawned" end
            rp=root();if not rp then stopMovement();return false,"Character died" end
            local h=tool:FindFirstChild("Handle")
            if h and (rp.Position-h.Position).Magnitude<12 and type(firetouchinterest)=="function" then
                pcall(firetouchinterest,rp,h,0);task.wait();pcall(firetouchinterest,rp,h,1)
            end
            task.wait(.25)
        end
        stopMovement()
        if tool.Parent==lp.Backpack or tool.Parent==lp.Character then return true end
        return false,tool.Parent==workspace and "Timed out" or "Taken by someone else or despawned"
    end
    toggle(fruitMove,"Auto collect fruit","AutoFruit",function(on)
        if not on then stopMovement();collectInfo.Text="Auto collect: off";return end
        table.clear(state.fruitSkip)
        task.spawn(function()
            while state.flags.AutoFruit and not state.dead do
                local busy=busyReason();local cap=lp:FindFirstChild("Data") and lp.Data:FindFirstChild("FruitCap");local resume
                -- Priority: a fruit on the map beats plain leveling. Pause leveling, collect, then resume it.
                if busy and (state.flags.AutoQuest or state.flags.EnemyAssist) and not (state.flags.AutoChest or state.flags.MasteryGoal or state.flags.BossFarm) and not (cap and ownedFruitCount()>=cap.Value) then
                    local spotted;for _,e in worldFruits() do if not state.fruitSkip[e.tool] then spotted=e;break end end
                    if spotted then
                        resume=state.flags.AutoQuest and "AutoQuest" or "EnemyAssist"
                        pcall(state.toggleApply[resume],false);busy=nil;collectInfo.Text="Fruit spotted: pausing leveling";log("Fruit spotted ("..spotted.name.."): leveling paused to collect it")
                    end
                end
                if busy then collectInfo.Text="Waiting: "..busy
                elseif cap and ownedFruitCount()>=cap.Value then collectInfo.Text="Waiting: fruit inventory full ("..cap.Value..")"
                else
                    local target;for _,e in worldFruits() do if not state.fruitSkip[e.tool] then target=e;break end end
                    if not target then collectInfo.Text="Waiting: no fruit on map"
                    else
                        collectInfo.Text="Collecting "..target.name.." · "..target.dist.." studs"
                        local ok,why=collectOne(target)
                        if ok then log("Collected: "..target.name);notify("Fruit collected",target.name);refreshFruits()
                        elseif state.flags.AutoFruit then state.fruitSkip[target.tool]=true;log("Skipped "..target.name..": "..tostring(why)) end
                    end
                end
                if resume then pcall(state.toggleApply[resume],true);log("Leveling resumed") end
                task.wait(1)
            end
        end)
    end)
    inventoryText=label(fruitList,"",40,C.muted,11)
    connect(workspace.ChildAdded,function(v)
        task.defer(function()
            if state.dead then return end
            if v:IsA("Tool") then v:WaitForChild("Handle",3) end
            if isWorldFruit(v) then
                refreshFruits()
                local rr=fruitRarity(v)
                if state.flags.FruitNotify and ((rr and rr.Value or 0)>=state.fruitMinRarity) then
                    local rp=root();local dist=rp and math.floor((rp.Position-v.Handle.Position).Magnitude) or 0
                    notify("Fruit spawned",v.Name.." · "..(rr and rr.Name or "?").." · "..dist.." studs");log("Fruit spawned: "..v.Name.." ("..(rr and rr.Name or "?")..")")
                end
            end
        end)
    end)
    connect(workspace.ChildRemoved,function(v) if v:IsA("Tool") then task.defer(refreshFruits) end end)
    refreshFruits()
    local travel=page("Teleport")
    local speedCard=card(travel[3],"Travel speed")
    local speedLabel=label(speedCard,"Speed: 1.0x (normal)",24,C.muted)
    local speedSteps={1,1.5,2,3};local speedIndex=1
    local function applySpeed(i) speedIndex=math.clamp(i,1,#speedSteps);state.speedMul=speedSteps[speedIndex];speedLabel.Text=("Speed: %.1fx"):format(state.speedMul)..(state.speedMul>1 and " (faster)" or " (normal)") end
    state.setSpeed=function(mul) for i,m in speedSteps do if m==mul then applySpeed(i);return end end;applySpeed(1) end
    button(speedCard,"Faster",function() applySpeed(speedIndex+1) end)
    button(speedCard,"Slower",function() applySpeed(speedIndex-1) end)
    button(speedCard,"Reset to 1.0x",function() applySpeed(1) end)
    label(speedCard,"Scales every movement the script makes: islands, NPCs, boss spawns, fruits, enemy approach. The server may reject very fast movement; if a task reports movement not progressing, lower it.",120,C.muted,11)
    local islands=card(travel[1],"Loaded map locations")
    local travelStatus=card(travel[2],"Travel status")
    label(travelStatus,"Local movement requests only. The game server may reject movement. No server bypass is included.",94,C.muted)
    local cancel=card(travel[3],"Controller");button(cancel,"Cancel movement",function() stopChest("Stopped");disableAssist("Stopped");stopMovement() end)
    local seas=card(travel[3],"Unlocked sea travel")
    local function requestSea(destination)
        local data=lp:FindFirstChild("Data");local level=data and data:FindFirstChild("Level")
        local remotes: any=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        assert(remotes and remotes:FindFirstChild("CommF_"),"Travel remote unavailable")
        if destination=="First Sea" then
            if (game.PlaceId==2753915549 or game.PlaceId==85211729168715) then log("Already in First Sea");return false end
            stopAll();return remotes.CommF_:InvokeServer("TravelMain")
        end
        assert(level and level.Value>=700,"Reach at least level 700 and unlock sea travel normally first")
        local progress,argument,command
        if destination=="Second Sea" then progress,argument,command="DressrosaQuestProgress","Dressrosa","TravelDressrosa"
        elseif destination=="Third Sea" then progress,argument,command="ZQuestProgress","Zou","TravelZou"
        else error("Unknown sea") end
        assert(remotes.CommF_:InvokeServer(progress,argument)==0,"This sea's travel quest is not unlocked")
        stopAll();return remotes.CommF_:InvokeServer(command)
    end
    button(seas,"First Sea",function()requestSea("First Sea")end)
    button(seas,"Second Sea (unlocked)",function()requestSea("Second Sea")end)
    button(seas,"Third Sea (unlocked)",function()requestSea("Third Sea")end)
    label(seas,"Uses the game's travel checks. Does not complete sea-unlock quests. Successful travel needs separate testing on an eligible account.",110,C.muted,11)
    local map=workspace:FindFirstChild("Map");local locationCount=0
    if map then
        local locations=map:GetChildren();table.sort(locations,function(a,b) return a.Name<b.Name end)
        for _,location in locations do
            if location:IsA("Model") or location:IsA("BasePart") then
                locationCount+=1;if locationCount>35 then break end
                button(islands,location.Name,function()
                    local rp=root();if not rp or not location.Parent then log("Character/location unavailable");return end
                    local pivot=location:IsA("Model") and location:GetPivot() or location.CFrame
                    if state.flags.AutoChest then stopChest("Chest route stopped for manual travel") end
                    if state.flags.EnemyAssist then disableAssist("Enemy assist stopped for manual travel") end
                    safeFly(location.Name,pivot.Position,6)
                end)
            end
        end
    end
    if locationCount==0 then label(islands,"No supported Map models found. Use the game report instead of guessed coordinates.",90,C.muted) end
    local npcTravel=card(travel[2],"Loaded NPCs")
    button(npcTravel,"Refresh NPC destinations",function()
        for _,child in npcTravel:GetChildren() do if child:IsA("TextButton") and child.Name=="NPCDestination" then child:Destroy() end end
        local folder=workspace:FindFirstChild("NPCs");local count=0
        if folder then for _,npc in folder:GetChildren() do
            if npc:IsA("Model") and count<35 then
                count+=1
                local destination=button(npcTravel,npc.Name,function()
                    local rp=root();if not rp or not npc.Parent then log("NPC or character unavailable");return end
                    if state.flags.AutoChest then stopChest("Chest route stopped for NPC travel") end
                    if state.flags.EnemyAssist then disableAssist("Enemy assist stopped for NPC travel") end
                    safeFly(npc.Name,npc:GetPivot().Position+Vector3.new(0,0,5),5,{npc});log("Arrived near NPC: "..npc.Name..". Interact using the game's own prompt.")
                end);destination.Name="NPCDestination"
            end
        end end
        log("Listed "..count.." loaded NPC destinations")
    end)
    do
    -- Plan: user-ordered task list + master runner. Runs the first enabled task that is available, using the existing toggles.
    local planPage=page("Plan")
    local progress=card(planPage[1],"Progress")
    local progInfo=label(progress,"Loading...",200,C.muted,11)
    local planCard=card(planPage[2],"Run order (top runs first)")
    local conductor={order={"Fruits","Boss","Mastery","Level","Chest"},enabled={Fruits=true,Level=true,Boss=false,Mastery=false,Chest=false},done={},current=nil}
    state.plan=conductor
    local function fruitsAvailable()
        local cap=lp:FindFirstChild("Data") and lp.Data:FindFirstChild("FruitCap")
        if cap and ownedFruitCount()>=cap.Value then return false end
        for _,e in worldFruits() do if not state.fruitSkip[e.tool] then return true end end
        return false
    end
    local defs={
        Fruits={flag="AutoFruit",title="Collect fruits",avail=fruitsAvailable,cooldown=30},
        Level={flag="AutoQuest",title="Level up (quests)",avail=function() return (game.PlaceId==2753915549 or game.PlaceId==85211729168715) end,cooldown=60},
        Boss={flag="BossFarm",title="Boss farm",avail=function() return true end,cooldown=600},
        Mastery={flag="MasteryGoal",title="Weapon mastery",avail=function() return true end,cooldown=600},
        Chest={flag="AutoChest",title="Chest route",avail=function() return true end,cooldown=300},
    }
    local rowsHolder=instance("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1},planCard)
    instance("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},rowsHolder)
    local function rebuild()
        for _,c in rowsHolder:GetChildren() do if c:IsA("Frame") then c:Destroy() end end
        for i,k in conductor.order do
            local row=instance("Frame",{Size=UDim2.new(1,0,0,isTouch and 40 or 32),BackgroundTransparency=1,LayoutOrder=i},rowsHolder)
            local on=conductor.enabled[k]
            local nb=button(row,i..". "..defs[k].title..(on and "  [ ON ]" or "  [ OFF ]"),function() conductor.enabled[k]=not conductor.enabled[k];rebuild() end)
            nb.Size=UDim2.new(1,-72,1,0);nb.TextColor3=on and C.accent or C.muted
            local function move(d) local j=i+d;if j<1 or j>#conductor.order then return end;conductor.order[i],conductor.order[j]=conductor.order[j],conductor.order[i];rebuild() end
            local up=button(row,"^",function() move(-1) end);up.Size=UDim2.new(0,34,1,0);up.Position=UDim2.new(1,-70,0,0)
            local dn=button(row,"v",function() move(1) end);dn.Size=UDim2.new(0,34,1,0);dn.Position=UDim2.new(1,-34,0,0)
        end
    end
    function state.planApply(data)
        if type(data)~="table" or type(data.order)~="table" then return end
        local seen,order={},{}
        for _,k in data.order do if defs[k] and not seen[k] then seen[k]=true;table.insert(order,k) end end
        for k in defs do if not seen[k] then table.insert(order,k) end end
        conductor.order=order
        if type(data.enabled)=="table" then for k in defs do if type(data.enabled[k])=="boolean" then conductor.enabled[k]=data.enabled[k] end end end
        rebuild()
    end
    -- Confirmation dialog (queued, one at a time). Used whenever the plan finds a conflicting feature switched on.
    local askQueue,asking={},false
    local function askConfirm(text,onYes,onNo)
        table.insert(askQueue,{text,onYes,onNo})
        pcall(function() game:GetService("StarterGui"):SetCore("SendNotification",{Title="Tenshi Fruits",Text="Confirmation needed",Duration=5}) end)
        if asking then return end
        asking=true
        task.spawn(function()
            while #askQueue>0 and not state.dead do
                local q=table.remove(askQueue,1);local answer
                local overlay=instance("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=.5,BorderSizePixel=0,ZIndex=100,Active=true},gui)
                local box=instance("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(360,170),BackgroundColor3=C.panel,BorderSizePixel=0,ZIndex=101},overlay);corner(box,10);border(box,C.accent)
                local msg=label(box,q[1],100,C.text,13);msg.Position=UDim2.fromOffset(14,12);msg.Size=UDim2.new(1,-28,0,90);msg.AutomaticSize=Enum.AutomaticSize.None;msg.TextYAlignment=Enum.TextYAlignment.Top
                msg.ZIndex=102
                local yes=button(box,"Yes, turn it off",function() answer=true end);yes.Size=UDim2.new(.5,-20,0,40);yes.Position=UDim2.new(0,14,1,-52);yes.TextColor3=C.accent;yes.ZIndex=102
                local no=button(box,"No, keep it",function() answer=false end);no.Size=UDim2.new(.5,-20,0,40);no.Position=UDim2.new(.5,6,1,-52);no.ZIndex=102
                local deadline=os.clock()+25
                while answer==nil and not state.dead and os.clock()<deadline do task.wait(.1) end
                overlay:Destroy()
                if answer~=nil then pcall(answer and q[2] or q[3]) end
            end
            asking=false
        end)
    end
    local asked={}
    -- Only the running task may own movement/combat. A conflicting feature is never switched off silently: the user confirms.
    local function enforce()
        local keep=conductor.current and defs[conductor.current].flag
        for _,d in defs do
            if d.flag~=keep and state.flags[d.flag] and not (d.flag=="AutoChest" and state.chestBusy) then
                if not asked[d.flag] then
                    asked[d.flag]=true
                    local running=conductor.current and defs[conductor.current].title or "the plan"
                    askConfirm("'"..d.title.."' is on, but the plan is running '"..running.."'. Both together make the character stand still or fight over control.\n\nTurn '"..d.title.."' off?",
                        function() pcall(state.toggleApply[d.flag],false) end,
                        function() conductor.current=nil;state.flags.Conductor=false;if toggles.Conductor then toggles.Conductor() end;log("Plan turned off; '"..d.title.."' stays on") end)
                end
            else asked[d.flag]=nil end
        end
        if conductor.current=="Level" and state.flags.AutoQuest and not state.flags.EnemyAssist then
            pcall(state.toggleApply.AutoQuest,false);pcall(state.toggleApply.AutoQuest,true);log("Plan: leveling had lost its enemy assist; restarted it")
        end
    end
    local function tick()
        local cur=conductor.current
        if cur and not state.flags[defs[cur].flag] then conductor.done[cur]=os.clock();cur=nil;conductor.current=nil end
        local chosen
        for _,k in conductor.order do
            if conductor.enabled[k] then
                local d=defs[k];local cd=conductor.done[k]
                if not (cd and os.clock()-cd<d.cooldown) and d.avail() then chosen=k;break end
            end
        end
        -- Adopt a task the user already switched on instead of asking about it.
        if not cur and chosen and state.flags[defs[chosen].flag] then conductor.current=chosen;enforce();return end
        if cur==chosen then enforce();return end
        if cur then pcall(state.toggleApply[defs[cur].flag],false);conductor.current=nil end
        enforce()
        if chosen then
            pcall(state.toggleApply[defs[chosen].flag],true)
            if state.flags[defs[chosen].flag] then conductor.current=chosen;enforce();log("Plan: now running "..defs[chosen].title) else conductor.done[chosen]=os.clock();log("Plan: "..defs[chosen].title.." could not start; retrying later") end
        end
    end
    local running=false
    toggle(planCard,"Master plan (run in this order)","Conductor",function(on)
        state.bossWaitLimit=on and 90 or nil
        if on then
            table.clear(conductor.done)
            if running then return end;running=true
            task.spawn(function()
                while state.flags.Conductor and not state.dead do pcall(tick);task.wait(3) end
                running=false
                if conductor.current then pcall(state.toggleApply[defs[conductor.current].flag],false);conductor.current=nil end
            end)
        end
    end)
    button(planCard,"Reset to recommended order",function() conductor.order={"Fruits","Boss","Mastery","Level","Chest"};conductor.enabled={Fruits=true,Level=true,Boss=false,Mastery=false,Chest=false};rebuild() end)
    label(planCard,"A task above Level runs first whenever it is available (fruit on the map; boss/mastery until done). Tasks below Level never run because Level is always available.",100,C.muted,11)
    rebuild()
    local start={};local t0=os.clock()
    task.spawn(function()
        while not state.dead do
            local data=lp:FindFirstChild("Data");local lines={}
            if data then for _,key in {"Level","Exp","Beli"} do local v=data:FindFirstChild(key);local n=v and tonumber(v.Value)
                if n then start[key]=start[key] or n;table.insert(lines,key..": "..n.." (+"..(n-start[key])..")") end end end
            table.insert(lines,"Time: "..math.floor((os.clock()-t0)/60).." min")
            table.insert(lines,"Fruits: "..#worldFruits().." on map · "..ownedFruitCount().." owned")
            table.insert(lines,"Quest: "..tostring(state.questStatus or "stopped"))
            if state.flags.BossFarm or state.bossKills>0 then table.insert(lines,"Boss kills: "..state.bossKills.."/"..state.bossKillsTarget) end
            table.insert(lines,"Mastery goal: "..state.masteryTarget)
            table.insert(lines,"")
            table.insert(lines,state.flags.Conductor and ("Plan running: "..(conductor.current and defs[conductor.current].title or "waiting")) or "Plan: off")
            progInfo.Text=table.concat(lines,"\n")
            task.wait(1.5)
        end
    end)
    end
    
    do -- scope new controls to stay within client register limits
    local function numberSetting(parent,title,initial,low,high,apply)
        local box=instance("TextBox",{Text=title..": "..initial,ClearTextOnFocus=false,Font=Enum.Font.Code,TextSize=12,TextColor3=C.text,BackgroundColor3=C.row,BorderSizePixel=0,Size=UDim2.new(1,0,0,32)},parent);corner(box,5)
        connect(box.Focused,function()box.Text=tostring(initial) end)
        connect(box.FocusLost,function()
            local value=tonumber(box.Text)
            if value and value==value and math.abs(value)<math.huge then initial=math.clamp(value,low,high);apply(initial) end
            box.Text=title..": "..initial
        end)
    end
    local combatPage=page("Combat")
    local safety=card(combatPage[1],"Safe Mode")
    state.flags.SafeMode=true
    toggle(safety,"Safe Mode","SafeMode",function(v)state.combat.safe=v end)
    numberSetting(safety,"Escape Health %",50,1,95,function(v)state.combat.escape=math.min(v/100,state.combat.returnHealth-.01) end)
    numberSetting(safety,"Return Health %",90,2,100,function(v)state.combat.returnHealth=math.max(v/100,state.combat.escape+.01) end)
    numberSetting(safety,"Escape Height (studs)",503,10,600,function(v)state.combat.height=v end)
    label(safety,"Used by Enemy Assist. Server movement limits still apply.",40,C.muted)
    local attacks=card(combatPage[2],"Auto Attack")
    toggle(attacks,"Auto Attack (nearby enemies)","AutoHit")
    button(attacks,"Follow target from above (Enemy Assist)",function()state.combat.above=not state.combat.above;log("Above-target positioning: "..tostring(state.combat.above)) end)
    numberSetting(attacks,"Attack Delay (seconds)",.05,.05,2,function(v)state.combat.delay=v end)
    numberSetting(attacks,"Hold Skill (seconds)",0,0,5,function(v)state.combat.hold=v end)
    numberSetting(attacks,"Attack Distance (studs)",14,3,40,function(v)state.combat.distance=v;state.hitRange=v;state.moveGoal=nil end)
    numberSetting(attacks,"Attack Timeout (seconds)",20,5,120,function(v)state.combat.timeout=v end)
    label(attacks,"Melee hit registration tested at 14 studs; Sword not separately tested. Auto Attack stays in place; Enemy Assist approaches and follows above. Damage rate remains server-controlled.",65,C.muted)
    local playerPage=page("Player")
    local movement=card(playerPage[1],"Movement")
    function state.syncStamina()
        local ch=lp.Character
        local energy=ch and ch:FindFirstChild("Energy")
        local record=state.staminaRecord
        if record and (not state.flags.InfiniteStamina or state.dead or record.energy~=energy) then
            record.connection:Disconnect();state.staminaRecord=nil
        end
        if not state.flags.InfiniteStamina or state.dead or not energy then return end
        if not (energy:IsA("IntConstrainedValue") or energy:IsA("DoubleConstrainedValue")) then return end
        if not state.staminaRecord then
            local function refill()
                if state.dead or not state.flags.InfiniteStamina or not energy.Parent then return end
                if energy.Value<energy.MaxValue then energy.Value=energy.MaxValue end
            end
            state.staminaRecord={energy=energy,connection=energy.Changed:Connect(refill)}
            refill()
        end
    end
    toggle(movement,"Infinite Stamina","InfiniteStamina",function()state.syncStamina() end)
    label(movement,"Keeps character Energy full, matching the observed reference. Server-side skill checks remain independent.",50,C.muted)
    table.insert(state.connections,{Disconnect=function()if state.staminaRecord then state.staminaRecord.connection:Disconnect();state.staminaRecord=nil end end})
    local originals=setmetatable({},{__mode="k"})
    local speedAttributes=setmetatable({},{__mode="k"})
    local function restoreSpeedAttributes()
        for ch,record in speedAttributes do pcall(function()ch:SetAttribute("IgnoreWalkSpeed",record.value) end);speedAttributes[ch]=nil end
    end
    local playerValues={WalkSpeed=32,JumpPower=89}
    local watchedHumanoid
    local speedChanged
    local function remember(object,key)
        local values=originals[object];if not values then values={};originals[object]=values end
        if values[key]==nil then values[key]=object[key] end
    end
    local function restore(key)
        for object,values in originals do if values[key]~=nil then pcall(function()object[key]=values[key] end);values[key]=nil end end
    end
    for _,key in {"WalkSpeed","JumpPower"} do
        toggle(movement,"Custom "..key,key,function(on)if not on then restore(key);if key=="WalkSpeed" then restoreSpeedAttributes() end;if key=="JumpPower" then restore("UseJumpPower") end end end)
        numberSetting(movement,key,playerValues[key],0,key=="WalkSpeed" and 150 or 200,function(v)playerValues[key]=v end)
    end
    toggle(movement,"Noclip","Noclip",function(on)if not on then restore("CanCollide") end end)
    connect(RunService.Stepped,function()
        state.syncStamina()
        local ch=lp.Character;local h=ch and ch:FindFirstChildOfClass("Humanoid")
        if not state.flags.WalkSpeed then restoreSpeedAttributes() end
        if h then
            if watchedHumanoid~=h then
                if speedChanged then speedChanged:Disconnect() end
                watchedHumanoid=h
                speedChanged=h:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
                    if not state.dead and state.flags.WalkSpeed and h.WalkSpeed~=playerValues.WalkSpeed then h.WalkSpeed=playerValues.WalkSpeed end
                end)
            end
            if state.flags.WalkSpeed then
                if not speedAttributes[ch] then speedAttributes[ch]={value=ch:GetAttribute("IgnoreWalkSpeed")} end
                ch:SetAttribute("IgnoreWalkSpeed",true)
            end
            for _,key in {"WalkSpeed","JumpPower","CanCollide"} do local flag=key=="CanCollide" and "Noclip" or key;if not state.flags[flag] then restore(key);if key=="JumpPower" then restore("UseJumpPower") end end end
            for key,value in playerValues do if state.flags[key] then remember(h,key);h[key]=value;if key=="JumpPower" then remember(h,"UseJumpPower");h.UseJumpPower=true end end end
            if state.flags.Noclip then for _,part in ch:GetDescendants() do if part:IsA("BasePart") then remember(part,"CanCollide");part.CanCollide=false end end end
        end
    end)
    table.insert(state.connections,{Disconnect=function()if speedChanged then speedChanged:Disconnect() end;restoreSpeedAttributes();for _,key in {"WalkSpeed","JumpPower","UseJumpPower","CanCollide"} do restore(key) end end})
    local race=card(playerPage[2],"Race abilities")
    button(race,"Open existing Race controls",function()show("Automatic") end)
    label(race,"Auto V3 / V4 controls remain in Automatic. Unlock requirements apply.",50,C.muted)
    end

    do
        local upgradePage=page("Upgrade")
        local section=card(upgradePage[1],"Upgrade Item")
        local mode="Sword"
        local info=label(section,"Status: Idle — upgrades consume materials",50,C.muted)
        local selectMode
        selectMode=button(section,"Upgrade Mode: Sword",function() mode=mode=="Sword" and "Gun" or "Sword";selectMode.Text="Upgrade Mode: "..mode end)
        toggle(section,"Auto Upgrade Item","AutoUpgrade")
        task.spawn(function()
            while not state.dead do
                task.wait(5)
                if state.flags.AutoUpgrade then
                    local ok,err=pcall(function()
                        local chosen
                        for _,tool in tools() do if tool.ToolTip==mode then chosen=tool;break end end
                        if not chosen then info.Text="Equip or own a "..mode.." first";return end
                        local rs=game:GetService("ReplicatedStorage")
                        local flags=require(rs.Modules.Flags)
                        local net=flags.ENCHANT_USES_NEW_SERVICE and require(rs.Modules.Net):RemoteFunction("EnchantInvoke") or rs.Remotes.CommF_
                        local recipe
                        if flags.ENCHANT_USES_NEW_SERVICE then recipe=net:InvokeServer("CheckUpgrades",chosen) else recipe=net:InvokeServer("UpgradeItem","Check",chosen) end
                        if not state.flags.AutoUpgrade or state.dead then return end
                        if type(recipe)~="table" or not recipe.Could then info.Text="Requirements unavailable / materials missing";return end
                        local result
                        if flags.ENCHANT_USES_NEW_SERVICE then result=net:InvokeServer("Upgrade",chosen) else result=net:InvokeServer("UpgradeItem","Upgrade",chosen) end
                        info.Text=result and "Upgrade requested; check item stats" or "Upgrade rejected by server"
                    end)
                    if not ok then info.Text="Upgrade error: "..tostring(err);state.flags.AutoUpgrade=false;if toggles.AutoUpgrade then toggles.AutoUpgrade() end end
                end
            end
        end)
    end
    local settings=page("Settings")
    local config=card(settings[1],"Configuration")
    local configPath="TenshiFruitsV2-settings.json"
    local safeKeys={"Players","Enemies","NPCs","Chests","Boats","SeaBeasts","Fruits","Fullbright","NoFog","FOV","FruitNotify","AutoEquip","BestWeapon"}
    function state.collectPrefs()
        local flags={};for _,k in safeKeys do flags[k]=state.flags[k]==true end
        local cam=workspace.CurrentCamera;local v=cam and cam.ViewportSize or Vector2.new(800,600);local pos=launcher.Position
        local p=Vector2.new(pos.X.Scale*v.X+pos.X.Offset,pos.Y.Scale*v.Y+pos.Y.Offset)
        return Http:JSONEncode({version=2,fov=state.fov,toolName=state.toolName,targetName=state.targetName,statKey=state.statKey,masteryTarget=state.masteryTarget,bossKillsTarget=state.bossKillsTarget,speedMul=state.speedMul,flags=flags,chestAllow=state.chestAllow,plan=state.plan and {order=state.plan.order,enabled=state.plan.enabled} or nil,rarity=state.fruitMinRarity,launcher={x=math.floor(p.X),y=math.floor(p.Y),size=state.launchSize}})
    end
    button(config,"Save settings now",function()
        assert(type(writefile)=="function","File saving unavailable in this runtime")
        local text=state.collectPrefs();writefile(configPath,text);state.lastSaved=text;log("Saved preferences (also saved automatically); automation is never auto-enabled")
    end)
    label(config,"Preferences save automatically and load on start. Automation toggles (farming, hop) always start off.",60,C.muted,11)
    local function loadPrefs(silent)
        assert(type(readfile)=="function","File reading unavailable in this runtime")
        stopAll()
        local data=Http:JSONDecode(readfile(configPath));assert(type(data)=="table" and (data.version==1 or data.version==2),"Unsupported settings file")
        assert(type(data.fov)=="number" and data.fov==data.fov,"Invalid FOV")
        state.fov=math.clamp(data.fov,40,110);fovText.Text=state.fov.." degrees"
        if state.flags.FOV and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView=state.fov end
        if type(data.toolName)=="string" then for _,tool in tools() do if tool.Name==data.toolName then state.toolName=tool.Name;break end end end
        if type(data.targetName)=="string" and (data.targetName=="Any loaded enemy" or table.find(enemyNames(),data.targetName)) then state.targetName=data.targetName;selectedLabel.Text="Target: "..state.targetName end
        if type(data.statKey)=="string" and table.find({"Melee","Defense","Sword","Gun","Demon Fruit"},data.statKey) then state.statKey=data.statKey;statLabel.Text="Selected: "..state.statKey end
        if type(data.masteryTarget)=="number" and data.masteryTarget==data.masteryTarget then state.masteryTarget=math.clamp(math.floor(data.masteryTarget),1,600);if state.refreshMastery then state.refreshMastery() end end
        if type(data.bossKillsTarget)=="number" and data.bossKillsTarget==data.bossKillsTarget then state.bossKillsTarget=math.clamp(math.floor(data.bossKillsTarget),1,20);if state.refreshBoss then state.refreshBoss() end end
        if type(data.speedMul)=="number" and state.setSpeed then state.setSpeed(data.speedMul) end
        if type(data.flags)=="table" and state.toggleApply then for _,k in safeKeys do
            local v=data.flags[k];local apply=state.toggleApply[k]
            if type(v)=="boolean" and apply and (state.flags[k]==true)~=v then pcall(apply,v) end
        end end
        if state.planApply then pcall(state.planApply,data.plan) end
        if type(data.chestAllow)=="table" then for k in state.chestAllow do if type(data.chestAllow[k])=="boolean" then state.chestAllow[k]=data.chestAllow[k] end end end
        if type(data.rarity)=="number" and data.rarity==data.rarity then state.fruitMinRarity=math.clamp(math.floor(data.rarity),0,4);if minRarityButton then minRarityButton.Text="Notify from: "..rarityNames[state.fruitMinRarity+1] end end
        local l=data.launcher
        if type(l)=="table" and type(l.x)=="number" and type(l.y)=="number" then
            if type(l.size)=="number" and l.size>=30 and l.size<=80 then state.launchSize=l.size;launcher.Size=UDim2.fromOffset(l.size,l.size) end
            local cam=workspace.CurrentCamera;local v=cam and cam.ViewportSize or Vector2.new(800,600);local s=state.launchSize
            launcher.Position=UDim2.fromOffset(math.clamp(l.x,4,math.max(4,v.X-s-4)),math.clamp(l.y,4,math.max(4,v.Y-s-4)))
        end
        state.lastSaved=readfile(configPath)
        if not silent then log("Loaded preferences; automation is stopped") end
    end
    button(config,"Load settings",function() loadPrefs(false) end)
    function state.autoLoad()
        if type(isfile)=="function" and isfile(configPath) then local ok,err=pcall(loadPrefs,true);if ok then log("Preferences loaded automatically") else log("Auto-load skipped: "..tostring(err)) end end
        state.autoSaveReady=true
    end
    local versionCard=card(settings[2],"Version "..VERSION)
    label(versionCard,CHANGES,130,C.muted,11)
    local interface=card(settings[2],"Interface")
    label(interface,"Tap the T icon (drag it anywhere) or RightShift to show/hide.\nDrag the title bar to move.\nClose restores client changes.",90,C.muted)
    local sizeNames={"Small","Medium","Large"};local sizeValues={38,state.launchSize,68}
    button(interface,"Icon size",function() state.launchStep=(state.launchStep or 2)%3+1;state.launchSize=sizeValues[state.launchStep];launcher.Size=UDim2.fromOffset(state.launchSize,state.launchSize);log("Icon size: "..sizeNames[state.launchStep]) end)
    button(interface,"Unload Tenshi completely",function() state.destroy() end).TextColor3=Color3.fromRGB(235,120,120)
    button(interface,"Reset icon position",function() launcher.Position=UDim2.new(1,-state.launchSize-16,.35,0);log("Icon position reset") end)
    local afkButton;afkButton=toggle(interface,"Anti-AFK","AntiAFK",function(on) state.setAntiAfk(on);log(on and "Anti-AFK on: idle kick prevented while this is on" or "Anti-AFK off") end)
    local sessionCard=card(settings[2],"Session results")
    local sessionInfo=label(sessionCard,"Waiting for data",150,C.muted,11)
    label(sessionCard,"Observed damage/defeats can include other players. Chest removal alone does not prove a reward.",95,C.muted,11)
    local sessionStart={}
    button(sessionCard,"Reset session counters",function() state.session={damageObserved=0,defeatsObserved=0,chestsRemoved=0};table.clear(sessionStart);log("Session counters reset") end)
    local server=card(settings[3],"Server")
    local serverInfo=label(server,"",100,C.muted)
    button(server,"Copy server ID",function() assert(type(setclipboard)=="function","Clipboard unavailable");setclipboard(game.JobId);log("Copied server ID") end)
    local function espUpdate()
        local wanted={};local counts=0;local rp=root()
        local function add(part,text,color)
            if not part or not part:IsA("BasePart") or counts>=80 then return end
            if rp and (part.Position-rp.Position).Magnitude>2500 then return end
            counts+=1;wanted[part]=true
            local bill=state.esp[part]
            if not bill then
                bill=instance("BillboardGui",{Name="TenshiESP",Size=UDim2.fromOffset(180,28),AlwaysOnTop=true,Adornee=part,StudsOffset=Vector3.new(0,3,0)},gui)
                local l=label(bill,"",28,color,12);l.Name="Caption";l.TextXAlignment=Enum.TextXAlignment.Center;l.TextStrokeTransparency=.3;state.esp[part]=bill
            end
            local caption=bill:FindFirstChild("Caption")
            if caption then caption.Text=text..(rp and (" · "..math.floor((part.Position-rp.Position).Magnitude).." studs") or "");caption.TextColor3=color end
        end
        if state.flags.Players then for _,p in Players:GetPlayers() do if p~=lp and p.Character then add(p.Character:FindFirstChild("HumanoidRootPart"),p.DisplayName,Color3.fromRGB(170,190,255)) end end end
        if state.flags.Enemies then local enemies=workspace:FindFirstChild("Enemies");if enemies then for _,e in enemies:GetChildren() do local h=e:FindFirstChildOfClass("Humanoid");if h and h.Health>0 then add(e:FindFirstChild("HumanoidRootPart"),e.Name,Color3.fromRGB(255,185,120)) end end end end
        if state.flags.NPCs then local folder=workspace:FindFirstChild("NPCs");if folder then for _,npc in folder:GetChildren() do add(npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChild("Head"),npc.Name,Color3.fromRGB(180,240,210)) end end end
        if state.flags.Chests then
            local folder=workspace:FindFirstChild("ChestModels")
            if folder then for _,chest in folder:GetChildren() do
                local part=chest:IsA("BasePart") and chest or (chest:FindFirstChild("RootPart") or chest:FindFirstChildWhichIsA("BasePart",true))
                add(part,chest.Name,Color3.fromRGB(255,215,100))
            end end
        end
        for _,group in {{key="Boats",name="Boats",color=Color3.fromRGB(150,205,255)},{key="SeaBeasts",name="SeaBeasts",color=Color3.fromRGB(255,135,150)}} do
            if state.flags[group.key] then local folder=workspace:FindFirstChild(group.name);if folder then for _,object in folder:GetChildren() do
                add(object:IsA("BasePart") and object or object:FindFirstChildWhichIsA("BasePart",true),object.Name,group.color)
            end end end
        end
        if state.flags.Fruits then for _,v in workspace:GetChildren() do if isWorldFruit(v) then add(v:FindFirstChild("Handle"),v.Name..(fruitRarity(v) and (" · "..fruitRarity(v).Name) or ""),Color3.fromRGB(190,245,140)) end end end
        for part,bill in state.esp do if not wanted[part] or not part.Parent then bill:Destroy();state.esp[part]=nil end end
    end
    -- The game rewrites Lighting/FOV periodically, so visual toggles are re-asserted every frame (cheap property compares).
    do
    local fullbrightColor=Color3.fromRGB(180,180,180)
    connect(RunService.Heartbeat,function()
        if state.dead then return end
        local f=state.flags
        if f.Fullbright then
            if Lighting.Brightness~=2 then Lighting.Brightness=2 end
            if Lighting.ClockTime~=14 then Lighting.ClockTime=14 end
            if Lighting.Ambient~=fullbrightColor then Lighting.Ambient=fullbrightColor end
            if Lighting.OutdoorAmbient~=fullbrightColor then Lighting.OutdoorAmbient=fullbrightColor end
            if Lighting.GlobalShadows then Lighting.GlobalShadows=false end
        end
        if f.NoFog and Lighting.FogEnd<1e6 then Lighting.FogStart=1e6;Lighting.FogEnd=1e6+1 end
        if f.FOV then local cam=workspace.CurrentCamera;if cam and cam.FieldOfView~=state.fov then cam.FieldOfView=state.fov end end
    end)
    state.hitRange=state.combat.distance
    function state.updateAutoHit()
        if not state.flags.AutoHit or state.flags.EnemyAssist then return end
        local rp=root();local ch=lp.Character;local folder=workspace:FindFirstChild("Enemies");if not rp or not ch or not folder then return end
        local best,bestDist
        for _,m in folder:GetChildren() do
            local h=m:FindFirstChildOfClass("Humanoid");local r=m:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health>0 then local d=(r.Position-rp.Position).Magnitude;if d<=state.hitRange+.1 and (not bestDist or d<bestDist) then best,bestDist=r,d end end
        end
        state.hitStatus=best and ("Attack requested: "..best.Parent.Name.." · "..math.floor(bestDist).." studs") or ("No enemy within "..state.hitRange.." studs")
        if not best then return end
        local tool=equip();if not tool or tool.Parent~=ch then return end
        local target=Vector3.new(best.Position.X,rp.Position.Y,best.Position.Z)
        if (target-rp.Position).Magnitude>.1 then rp.CFrame=CFrame.lookAt(rp.Position,target) end
        if not state.combatControllerChecked then
            state.combatControllerChecked=true
            local controllers=game:GetService("ReplicatedStorage"):FindFirstChild("Controllers")
            local module=controllers and controllers:FindFirstChild("CombatController")
            if module then local ok,result=pcall(require,module);if ok and type(result)=="table" and type(result.Attack)=="function" then state.combatController=result end end
        end
        state.doAttack(tool,best.Parent)
    end
    end
    do
    -- Auto skills: real key events through VirtualInputManager (verified to fire the game's own InvokeServer("Z"/"X", ...)).
    -- Weapon rotation: each weapon/fruit has its own skills and cooldowns, so it equips each one whose keys are ready.
    local skillsCard=card(automatic[3],"Skills (Z X C V) + rotation")
    toggle(skillsCard,"Auto skills in combat","AutoSkills",function(on) if on then state.startSkills() end end)
    toggle(skillsCard,"Rotate weapons for skills","SkillRotate")
    state.skillKeys={Z=true,X=true,C=true,V=true}
    for _,k in {"Z","X","C","V"} do
        local b;b=button(skillsCard,"",function() state.skillKeys[k]=not state.skillKeys[k] end)
        b.Size=UDim2.new(1,0,0,isTouch and 36 or 28)
        task.spawn(function() while not state.dead do b.Text="Key "..k..": "..(state.skillKeys[k] and "USE" or "OFF");b.TextColor3=state.skillKeys[k] and C.accent or C.muted;task.wait(.5) end end)
    end
    local skillInfo=label(skillsCard,"Off",44,C.muted,11)
    label(skillsCard,"Only fires while an enemy is within 22 studs and you are on the ground (not flying or travelling). Locked or cooling-down keys are detected by energy use and retried later.",70,C.muted,11)
    local lock={};local running=false
    local function enemyNear(rp,range)
        local folder=workspace:FindFirstChild("Enemies");if not folder then return false end
        for _,m in folder:GetChildren() do
            local h=m:FindFirstChildOfClass("Humanoid");local r=m:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health>0 and (r.Position-rp.Position).Magnitude<=range then return true end
        end
        return false
    end
    function state.startSkills()
        if running then return end;running=true
        task.spawn(function()
            local vim=game:GetService("VirtualInputManager")
            local function press(k)
                state.heldSkill=k
                vim:SendKeyEvent(true,Enum.KeyCode[k],false,game)
                local untilTime=os.clock()+state.combat.hold
                repeat task.wait() until os.clock()>=untilTime or state.dead or not state.flags.AutoSkills
                vim:SendKeyEvent(false,Enum.KeyCode[k],false,game);state.heldSkill=nil
            end
            table.insert(state.connections,{Disconnect=function()if state.heldSkill then pcall(function()vim:SendKeyEvent(false,Enum.KeyCode[state.heldSkill],false,game) end);state.heldSkill=nil end end})
            while state.flags.AutoSkills and not state.dead do
                local acted=false
                local rp=root();local ch,h=character();local energy=ch and ch:FindFirstChild("Energy")
                local flying=h and (h.FloorMaterial==Enum.Material.Air or (state.tween and state.tween.PlaybackState==Enum.PlaybackState.Playing))
                if rp and ch and h and h.Health>0 and energy and not flying and enemyNear(rp,22) then
                    state.energyMax=math.max(state.energyMax or 0,energy.Value)
                    local list={}
                    if state.flags.SkillRotate then
                        for _,t in tools() do local w=t:GetAttribute("WeaponType");if w=="Melee" or w=="Sword" or w=="Gun" or w=="Demon Fruit" then table.insert(list,t) end end
                    else local t=combatTool();if t then list[1]=t end end
                    for _,t in list do
                        if not state.flags.AutoSkills or h.Health<=0 then break end
                        local ready={}
                        for _,k in {"Z","X","C","V"} do if state.skillKeys[k] and (lock[t.Name..k] or 0)<=os.clock() then table.insert(ready,k) end end
                        if #ready>0 and energy.Value>=.2*(state.energyMax or 1) then
                            state.toolOverride=t
                            if t.Parent~=ch then h:EquipTool(t) end
                            task.wait(.3)
                            for _,k in ready do
                                if energy.Value<.15*(state.energyMax or 1) then break end
                                local before=energy.Value;press(k);task.wait(.25)
                                local used=energy.Value<before-1
                                lock[t.Name..k]=os.clock()+(used and 5 or 14)
                                skillInfo.Text=(used and "Used " or "No effect: ")..t.Name.." "..k
                                acted=true;task.wait(.15)
                            end
                        end
                    end
                    state.toolOverride=nil
                else skillInfo.Text=state.flags.AutoSkills and "Waiting: enemy within 22 studs and you on the ground" or "Off" end
                task.wait(acted and .3 or 1)
            end
            state.toolOverride=nil;running=false;skillInfo.Text="Off"
        end)
    end
    end
    local elapsed=0
    state.attackElapsed=0
    connect(RunService.Heartbeat,function(dt)
        if state.dead then return end
        state.attackElapsed+=dt
        if state.attackElapsed>=state.combat.delay then
            state.controllerDelta=state.attackElapsed;state.attackElapsed=0
            local ok,err=pcall(function()updateAssist();state.updateAutoHit() end)
            if not ok then log(err) end
        end
        elapsed+=dt;if elapsed<.2 then return end;elapsed=0
        if state.anchoredByUs and not state.recovering then state.unanchor() end
        local success,err=pcall(function()
            local cam=workspace.CurrentCamera
            if cam then
                local viewport=cam.ViewportSize
                local width=math.max(300,math.min(840,viewport.X-16));local height=math.max(240,math.min(600,viewport.Y-16))
                if state.winW~=width or state.winH~=height then state.winW=width;state.winH=height;main.Size=UDim2.fromOffset(width,height) end
                local compact=width<700
                if state.compact~=compact then
                    state.compact=compact
                    for _,entry in pageList do
                        entry.layout.FillDirection=compact and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
                        for _,col in entry.cols do col.Size=compact and UDim2.new(1,-8,0,0) or UDim2.new(.5,-9,0,0) end
                    end
                end
                local halfWidth=width/2;local halfHeight=height/2
                local x=main.Position.X.Scale*viewport.X+main.Position.X.Offset
                local y=main.Position.Y.Scale*viewport.Y+main.Position.Y.Offset
                local boundX=math.max(halfWidth+12,viewport.X-halfWidth-12)
                local boundY=math.max(halfHeight+12,viewport.Y-halfHeight-12)
                local clampedX=math.clamp(x,halfWidth+12,boundX)
                local clampedY=math.clamp(y,halfHeight+12,boundY)
                if math.abs(x-clampedX)>.5 or math.abs(y-clampedY)>.5 then main.Position=UDim2.fromOffset(clampedX,clampedY) end
            end
            local data=lp:FindFirstChild("Data");local level=data and data:FindFirstChild("Level")
            playerInfo.Text="Player: "..lp.Name.."\nLevel: "..(level and tostring(level.Value) or "not exposed").."\nCharacter: "..(root() and "Ready" or "Loading")
            serverInfo.Text=((game.PlaceId==2753915549 or game.PlaceId==85211729168715) and "Map: First Sea\n" or "").."Place: "..game.PlaceId.."\nPlayers: "..#Players:GetPlayers().."\nJob: "..game.JobId
            local t=selectedTool();weaponText.Text="Selected: "..(t and t.Name or "None")
            if state.flags.AutoEquip then equip() end
            updateQuest();questInfo.Text=state.questStatus or "Stopped";assistInfo.Text=state.assistStatus;if state.hitLabel then state.hitLabel.Text=state.flags.AutoHit and (state.hitStatus or "Waiting") or "Off" end;updateChest();updateAbilities();updateStats()
            if lp.Character then
                abilityInfo.Text="Aura: "..(abilityOwned("AutoAura") and "learned" or "locked").." | Ken: "..(abilityOwned("AutoKen") and "learned" or "locked").."\nRace ability: "..(abilityOwned("AutoRace") and "unlocked" or "locked").."\nTransformation: "..(abilityOwned("AutoTransform") and "unlocked" or "locked")
            end
            local lines={"Damage observed: "..math.floor(state.session.damageObserved),"Defeats observed: "..state.session.defeatsObserved,"Chests disappeared: "..state.session.chestsRemoved}
            if data then for _,key in {"Level","Exp","Beli"} do local value=data:FindFirstChild(key);local number=value and tonumber(value.Value)
                if number then sessionStart[key]=sessionStart[key] or number;table.insert(lines,key..": "..number.." (change "..(number-sessionStart[key])..")") end
            end end
            sessionInfo.Text=table.concat(lines,"\n")
            if state.autoSaveReady and type(writefile)=="function" and os.clock()-(state.lastSaveCheck or 0)>=2 then
                state.lastSaveCheck=os.clock()
                local text=state.collectPrefs();if text~=state.lastSaved then state.lastSaved=text;pcall(writefile,configPath,text) end
            end
            if os.clock()-(state.lastEspUpdate or 0)>=.5 then state.lastEspUpdate=os.clock();espUpdate() end;status.Text="Client tools · "..#Players:GetPlayers().." players · "..active..(isTouch and " · tap T to hide" or " · RightShift or T to hide")
        end)
        if not success then
            stopMovement();state.flags.EnemyAssist=false;state.flags.AutoQuest=false;state.flags.AutoChest=false
            for _,key in {"EnemyAssist","AutoQuest","AutoChest"} do if toggles[key] then pcall(toggles[key]) end end
            if state.lastError~=tostring(err) then state.lastError=tostring(err);log(err) end;pcall(function()status.Text="Error — open General / Diagnostics"end) end
    end)
    local dragging=false;local dragStart;local startPosition
    connect(bar.InputBegan,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=true;dragStart=input.Position;startPosition=main.Position end end)
    connect(UIS.InputEnded,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=false end end)
    connect(UIS.InputChanged,function(input) if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then local d=input.Position-dragStart;main.Position=UDim2.new(startPosition.X.Scale,startPosition.X.Offset+d.X,startPosition.Y.Scale,startPosition.Y.Offset+d.Y) end end)
    local function setOpen(open)
        main.Visible=open
        if launcher then launcher.TextColor3=open and C.gold or C.muted;launcher.UIStroke.Color=open and C.accent or Color3.fromRGB(70,70,78) end
    end
    state.toggleUI=function() setOpen(not main.Visible) end
    connect(UIS.InputBegan,function(input,processed) if not processed and input.KeyCode==Enum.KeyCode.RightShift then state.toggleUI() end end)
    launcher=instance("TextButton",{Text="T",Font=Enum.Font.GothamBold,TextSize=22,TextColor3=C.gold,BackgroundColor3=C.panel,BackgroundTransparency=.05,AutoButtonColor=false,BorderSizePixel=0,ZIndex=50,Size=UDim2.fromOffset(state.launchSize,state.launchSize),Position=UDim2.new(1,-state.launchSize-16,.35,0)},gui)
    corner(launcher,100);instance("UIStroke",{Color=C.accent,Thickness=2},launcher)
    local lDrag,lStart,lOrigin,lMoved
    connect(launcher.InputBegan,function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then lDrag=input;lStart=input.Position;local cam=workspace.CurrentCamera;local v=cam and cam.ViewportSize or Vector2.new(800,600);local pos=launcher.Position;lOrigin=Vector2.new(pos.X.Scale*v.X+pos.X.Offset,pos.Y.Scale*v.Y+pos.Y.Offset);lMoved=false end
    end)
    connect(UIS.InputChanged,function(input)
        if not lDrag or not (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then return end
        local d=input.Position-lStart
        if d.Magnitude>8 then lMoved=true end
        if lMoved then
            local cam=workspace.CurrentCamera;local v=cam and cam.ViewportSize or Vector2.new(800,600);local s=state.launchSize
            launcher.Position=UDim2.fromOffset(math.clamp(lOrigin.X+d.X,4,math.max(4,v.X-s-4)),math.clamp(lOrigin.Y+d.Y,4,math.max(4,v.Y-s-4)))
        end
    end)
    connect(UIS.InputEnded,function(input)
        if lDrag and (input==lDrag or input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch) then lDrag=nil;if not lMoved then state.toggleUI() end end
    end)
    setOpen(true)
    local afkConn
    function state.setAntiAfk(on)
        if afkConn then afkConn:Disconnect();afkConn=nil end
        state.flags.AntiAFK=on
        if on then afkConn=lp.Idled:Connect(function()
            local ok,vu=pcall(function() return game:GetService("VirtualUser") end)
            if ok then pcall(function() vu:CaptureController();vu:ClickButton2(Vector2.new()) end) end
        end) end
    end
    table.insert(state.connections,{Disconnect=function() if afkConn then afkConn:Disconnect() end end})
    function state.destroy()
        if state.dead then return end;state.dead=true
        pcall(state.unanchor)
        for _,c in state.connections do c:Disconnect() end;table.clear(state.connections)
        if state.flags.FruitHunt and state.huntClear then state.huntClear() end
        stopAll();gui:Destroy()
        if env.__TenshiFruitsV2==state then env.__TenshiFruitsV2=nil end
    end
    local close=button(bar,"×",function() setOpen(false) end);close.Size=UDim2.fromOffset(32,32);close.Position=UDim2.new(1,-40,0,8)
    local hide=button(bar,"–",function() setOpen(false) end);hide.Size=UDim2.fromOffset(32,32);hide.Position=UDim2.new(1,-76,0,8)
    connect(gui.Destroying,function() if not state.dead then state.destroy() end end)
    state.api={
        stop=stopAll,
        returnToRecovery=returnToRecovery,
        startEnemy=function(name)
            assert(not state.dead,"UI was closed")
            assert(type(name)=="string" and (name=="Any loaded enemy" or table.find(enemyNames(),name)),"Target is not currently loaded")
            assert(root(),"Character unavailable")
            assert(selectedTool(),"No usable tool")
            state.targetName=name;selectedLabel.Text="Target: "..name
            state.flags.EnemyAssist=true;configureAssist(true)
            if toggles.EnemyAssist then toggles.EnemyAssist() end
            return state.flags.EnemyAssist
        end,
        status=function()
            local ch,h=character();local rp=root();local data=lp:FindFirstChild("Data");local values={}
            if data then for _,key in {"Level","Exp","Beli"} do local v=data:FindFirstChild(key);values[key]=v and tonumber(v.Value) end end
            return {version=VERSION,enabled=state.flags.EnemyAssist,target=state.targetName,status=state.assistStatus,
                health=h and h.Health,maxHealth=h and h.MaxHealth,position=rp and {x=rp.Position.X,y=rp.Position.Y,z=rp.Position.Z},
                session=table.clone(state.session),playerData=values,quest={enabled=state.flags.AutoQuest,status=state.questStatus,active=state.activeQuestPlan and state.activeQuestPlan.key,pending=state.pendingQuestPlan and state.pendingQuestPlan.key},chest={enabled=state.flags.AutoChest,status=chestInfo.Text}}
        end,
        startLeveling=function()
            assert((game.PlaceId==2753915549 or game.PlaceId==85211729168715),"Tested First Sea place required");assert(root() and selectedTool(),"Character/tool unavailable")
            state.questGeneration=(state.questGeneration or 0)+1;state.questRequestPending=false;state.flags.AutoQuest=true;state.activeQuestPlan=nil;state.pendingQuestPlan=nil;state.questAttempts=0;state.questTravelling=true
            state.flags.AutoChest=false;if toggles.AutoChest then toggles.AutoChest() end
            state.flags.EnemyAssist=true;state.assistTarget=nil;state.recovering=false;state.recoveryCFrame=state.savedRecoveryCFrame or root().CFrame
            if toggles.AutoQuest then toggles.AutoQuest() end;if toggles.EnemyAssist then toggles.EnemyAssist() end
            return true
        end,
        setAbility=function(key,on)
            assert(key=="AutoAura" or key=="AutoKen" or key=="AutoRace" or key=="AutoTransform","Unknown ability")
            local enabled=setAbility(key,on);if toggles[key] then toggles[key]() end;return enabled
        end,
        startChest=function()
            assert(root(),"Character unavailable");state.flags.AutoChest=true;configureChest(true)
            if toggles.AutoChest then toggles.AutoChest() end;return true
        end,
        investPoint=investPoint,
        requestSea=requestSea,
        report=snapshot,
    }
    show("General");if state.autoLoad then pcall(state.autoLoad) end;if state.huntResume then pcall(state.huntResume) end;log("Tenshi V"..VERSION.." ready. CombatController and First Sea leveling are connected; higher-sea events require an eligible account.")
end
local ok,err=xpcall(boot,function(message) return debug.traceback(tostring(message),2) end)
if not ok then
    local env=getgenv and getgenv() or _G
    local old=env.__TenshiFruitsV2
    if old and old.destroy then pcall(old.destroy) elseif old and old.gui then pcall(function() old.gui:Destroy() end) end
    warn("[Tenshi V2] Startup error:\n"..tostring(err))
end


