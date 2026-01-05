--[[
    ╔═══════════════════════════════════════════════════════════════════════╗
    ║              NDS TROLL HUB v2 - Natural Disaster Survival             ║
    ║                      Compatível com Mobile                            ║
    ║                           Versão 2.0                                  ║
    ╚═══════════════════════════════════════════════════════════════════════╝
    
    CORREÇÕES v2:
    - Personagem não se move mais sozinho
    - God Mode 100% funcional
    - UI usando Rayfield Library (profissional)
    - Meteor Attack com objetos um por um
    - Seleção de players com dropdown
    - Sistema de otimização operacional
    
    NOVAS FUNÇÕES:
    - Telecinese (controlar objetos com toque)
    - Anti-Cheat (proteção contra outros scripts)
    - Funções para todos os players
    - Fling All, Launch All, Cage All
    
    100% FE (Filtering Enabled)
    Compatível com: Delta, Fluxus, Arceus X, Codex, etc.
--]]

-- ═══════════════════════════════════════════════════════════════════════
-- CONFIGURAÇÕES DE OTIMIZAÇÃO
-- ═══════════════════════════════════════════════════════════════════════
local CONFIG = {
    MAX_PARTS_PER_FRAME = 5,        -- Máximo de partes processadas por frame
    METEOR_DELAY = 0.15,            -- Delay entre meteoros (segundos)
    MAGNET_FORCE = 50000,           -- Força do ímã
    ORBIT_SPEED = 2,                -- Velocidade de órbita
    FLING_FORCE = 9999,             -- Força do fling
    LAUNCH_FORCE = 500,             -- Força do lançamento
    TELEKINESIS_DISTANCE = 15,      -- Distância da telecinese
    ANTI_CHEAT_INTERVAL = 0.1,      -- Intervalo do anti-cheat
    CLEANUP_INTERVAL = 30,          -- Intervalo de limpeza (segundos)
}

-- ═══════════════════════════════════════════════════════════════════════
-- SERVIÇOS
-- ═══════════════════════════════════════════════════════════════════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ═══════════════════════════════════════════════════════════════════════
-- VARIÁVEIS GLOBAIS
-- ═══════════════════════════════════════════════════════════════════════
local selectedPlayer = nil
local connections = {}
local createdObjects = {}
local activeLoops = {}
local telekinesisObject = nil
local originalProperties = {}

-- Estados das funções
local States = {
    magnetActive = false,
    orbitActive = false,
    meteorActive = false,
    flingActive = false,
    cageActive = false,
    spinActive = false,
    godModeActive = false,
    speedBoostActive = false,
    antiCheatActive = false,
    telekinesisActive = false,
    noClipActive = false,
}

-- ═══════════════════════════════════════════════════════════════════════
-- CARREGAR RAYFIELD UI LIBRARY
-- ═══════════════════════════════════════════════════════════════════════
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- ═══════════════════════════════════════════════════════════════════════
-- FUNÇÕES UTILITÁRIAS
-- ═══════════════════════════════════════════════════════════════════════
local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getHumanoidRootPart()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = getCharacter()
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function getPlayerList()
    local list = {}
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            table.insert(list, player.Name)
        end
    end
    return list
end

local function findPlayerByName(name)
    for _, player in pairs(Players:GetPlayers()) do
        if player.Name == name then
            return player
        end
    end
    return nil
end

local function getTargetHRP(player)
    if player and player.Character then
        return player.Character:FindFirstChild("HumanoidRootPart")
    end
    return nil
end

local function disconnectAll(key)
    if connections[key] then
        for _, conn in pairs(connections[key]) do
            if typeof(conn) == "RBXScriptConnection" then
                conn:Disconnect()
            end
        end
        connections[key] = nil
    end
end

local function stopLoop(key)
    if activeLoops[key] then
        activeLoops[key] = false
    end
end

local function cleanupObjects()
    for _, obj in pairs(createdObjects) do
        if obj and obj.Parent then
            obj:Destroy()
        end
    end
    createdObjects = {}
end

-- ═══════════════════════════════════════════════════════════════════════
-- FUNÇÕES DE OTIMIZAÇÃO
-- ═══════════════════════════════════════════════════════════════════════
local function getUnanchoredParts()
    local parts = {}
    local count = 0
    
    -- Procurar em locais específicos do NDS
    local searchLocations = {
        Workspace:FindFirstChild("Map"),
        Workspace:FindFirstChild("Debris"),
        Workspace:FindFirstChild("FallenParts"),
        Workspace:FindFirstChild("CurrentMap"),
    }
    
    -- Adicionar workspace se não encontrar locais específicos
    local hasSpecificLocations = false
    for _, loc in pairs(searchLocations) do
        if loc then hasSpecificLocations = true break end
    end
    
    if not hasSpecificLocations then
        table.insert(searchLocations, Workspace)
    end
    
    for _, location in pairs(searchLocations) do
        if location then
            for _, obj in pairs(location:GetDescendants()) do
                if obj:IsA("BasePart") and not obj.Anchored and obj.CanCollide then
                    -- Ignorar partes do personagem
                    local isCharacterPart = false
                    for _, player in pairs(Players:GetPlayers()) do
                        if player.Character and obj:IsDescendantOf(player.Character) then
                            isCharacterPart = true
                            break
                        end
                    end
                    
                    if not isCharacterPart then
                        count = count + 1
                        parts[count] = obj
                        
                        -- Limitar para otimização
                        if count >= 200 then
                            return parts
                        end
                    end
                end
            end
        end
    end
    
    return parts
end

-- ═══════════════════════════════════════════════════════════════════════
-- ANTI-CHEAT (PROTEÇÃO DO JOGADOR)
-- ═══════════════════════════════════════════════════════════════════════
local function enableAntiCheat()
    if States.antiCheatActive then return end
    States.antiCheatActive = true
    
    local char = getCharacter()
    local hrp = getHumanoidRootPart()
    local humanoid = getHumanoid()
    
    if not hrp or not humanoid then return end
    
    -- Salvar propriedades originais
    originalProperties.walkSpeed = humanoid.WalkSpeed
    originalProperties.jumpPower = humanoid.JumpPower
    originalProperties.position = hrp.Position
    
    connections["antiCheat"] = {}
    
    -- Proteção contra fling (detectar velocidade anormal)
    local lastPosition = hrp.Position
    local lastTime = tick()
    
    table.insert(connections["antiCheat"], RunService.Heartbeat:Connect(function()
        if not States.antiCheatActive then return end
        
        local char = getCharacter()
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        
        if hrp and humanoid then
            local currentTime = tick()
            local deltaTime = currentTime - lastTime
            
            if deltaTime > 0 then
                local velocity = (hrp.Position - lastPosition).Magnitude / deltaTime
                
                -- Se velocidade for muito alta (fling), resetar
                if velocity > 500 and not States.flingActive then
                    hrp.Velocity = Vector3.new(0, 0, 0)
                    hrp.RotVelocity = Vector3.new(0, 0, 0)
                    
                    -- Usar AssemblyLinearVelocity se disponível
                    pcall(function()
                        hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                        hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
                    end)
                end
                
                lastPosition = hrp.Position
                lastTime = currentTime
            end
            
            -- Proteção contra alteração de saúde
            if humanoid.Health < humanoid.MaxHealth * 0.1 and States.godModeActive then
                humanoid.Health = humanoid.MaxHealth
            end
        end
    end))
    
    -- Proteção contra partes sendo atraídas para você
    table.insert(connections["antiCheat"], RunService.Heartbeat:Connect(function()
        if not States.antiCheatActive then return end
        
        local char = getCharacter()
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        
        if hrp then
            -- Remover attachments e constraints suspeitos
            for _, child in pairs(hrp:GetChildren()) do
                if child:IsA("Attachment") and child.Name:find("Magnet") then
                    child:Destroy()
                elseif child:IsA("AlignPosition") or child:IsA("BodyPosition") or child:IsA("BodyVelocity") then
                    if child.Name:find("Troll") or child.Name:find("Magnet") or child.Name:find("Fling") then
                        child:Destroy()
                    end
                end
            end
        end
    end))
    
    Rayfield:Notify({
        Title = "Anti-Cheat",
        Content = "Proteção ativada! Você está protegido contra flings e magnets.",
        Duration = 3,
    })
end

local function disableAntiCheat()
    States.antiCheatActive = false
    disconnectAll("antiCheat")
    
    Rayfield:Notify({
        Title = "Anti-Cheat",
        Content = "Proteção desativada.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- GOD MODE (100% FUNCIONAL)
-- ═══════════════════════════════════════════════════════════════════════
local function enableGodMode()
    if States.godModeActive then return end
    States.godModeActive = true
    
    connections["godMode"] = {}
    
    local function applyGodMode()
        local char = getCharacter()
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        
        if humanoid then
            -- Método 1: Saúde infinita
            humanoid.MaxHealth = math.huge
            humanoid.Health = math.huge
            
            -- Método 2: Remover estados de dano
            pcall(function()
                humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
                humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
                humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            end)
        end
    end
    
    applyGodMode()
    
    -- Reaplicar continuamente
    table.insert(connections["godMode"], RunService.Heartbeat:Connect(function()
        if not States.godModeActive then return end
        
        local char = getCharacter()
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        
        if humanoid then
            if humanoid.Health < humanoid.MaxHealth then
                humanoid.Health = humanoid.MaxHealth
            end
        end
    end))
    
    -- Reaplicar ao respawnar
    table.insert(connections["godMode"], LocalPlayer.CharacterAdded:Connect(function()
        if States.godModeActive then
            task.wait(0.5)
            applyGodMode()
        end
    end))
    
    Rayfield:Notify({
        Title = "God Mode",
        Content = "Invencibilidade ativada!",
        Duration = 2,
    })
end

local function disableGodMode()
    States.godModeActive = false
    disconnectAll("godMode")
    
    local char = getCharacter()
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    
    if humanoid then
        humanoid.MaxHealth = 100
        humanoid.Health = 100
        
        pcall(function()
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
            humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
        end)
    end
    
    Rayfield:Notify({
        Title = "God Mode",
        Content = "Invencibilidade desativada.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- SPEED BOOST
-- ═══════════════════════════════════════════════════════════════════════
local originalWalkSpeed = 16

local function enableSpeedBoost()
    if States.speedBoostActive then return end
    States.speedBoostActive = true
    
    local humanoid = getHumanoid()
    if humanoid then
        originalWalkSpeed = humanoid.WalkSpeed
        humanoid.WalkSpeed = 50
    end
    
    connections["speedBoost"] = {}
    
    table.insert(connections["speedBoost"], LocalPlayer.CharacterAdded:Connect(function(char)
        if States.speedBoostActive then
            task.wait(0.5)
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = 50
            end
        end
    end))
    
    Rayfield:Notify({
        Title = "Speed Boost",
        Content = "Velocidade 3x ativada!",
        Duration = 2,
    })
end

local function disableSpeedBoost()
    States.speedBoostActive = false
    disconnectAll("speedBoost")
    
    local humanoid = getHumanoid()
    if humanoid then
        humanoid.WalkSpeed = originalWalkSpeed
    end
    
    Rayfield:Notify({
        Title = "Speed Boost",
        Content = "Velocidade normal.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- NOCLIP
-- ═══════════════════════════════════════════════════════════════════════
local function enableNoClip()
    if States.noClipActive then return end
    States.noClipActive = true
    
    connections["noClip"] = {}
    
    table.insert(connections["noClip"], RunService.Stepped:Connect(function()
        if not States.noClipActive then return end
        
        local char = getCharacter()
        if char then
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end
    end))
    
    Rayfield:Notify({
        Title = "NoClip",
        Content = "Atravessar paredes ativado!",
        Duration = 2,
    })
end

local function disableNoClip()
    States.noClipActive = false
    disconnectAll("noClip")
    
    local char = getCharacter()
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local head = char:FindFirstChild("Head")
        if hrp then hrp.CanCollide = true end
        if head then head.CanCollide = true end
    end
    
    Rayfield:Notify({
        Title = "NoClip",
        Content = "Atravessar paredes desativado.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- METEOR ATTACK (OBJETOS UM POR UM)
-- ═══════════════════════════════════════════════════════════════════════
local function startMeteorAttack()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    if States.meteorActive then return end
    States.meteorActive = true
    activeLoops["meteor"] = true
    
    Rayfield:Notify({
        Title = "Meteor Attack",
        Content = "Iniciando chuva de meteoros em " .. selectedPlayer.Name,
        Duration = 2,
    })
    
    task.spawn(function()
        while activeLoops["meteor"] and States.meteorActive do
            local targetHRP = getTargetHRP(selectedPlayer)
            local myHRP = getHumanoidRootPart()
            
            if not targetHRP or not myHRP then
                task.wait(0.5)
                continue
            end
            
            local parts = getUnanchoredParts()
            
            for i, part in ipairs(parts) do
                if not activeLoops["meteor"] or not States.meteorActive then break end
                
                -- Mover para posição acima do alvo
                local targetPos = targetHRP.Position + Vector3.new(0, 50, 0)
                
                -- Criar attachment temporário
                local attachment = Instance.new("Attachment")
                attachment.Name = "MeteorAttachment"
                attachment.Parent = part
                
                -- Mover parte para cima do alvo
                pcall(function()
                    part.CFrame = CFrame.new(targetPos)
                    part.Velocity = Vector3.new(0, -200, 0)
                    
                    -- Usar BodyVelocity para direção
                    local bv = Instance.new("BodyVelocity")
                    bv.Name = "MeteorVelocity"
                    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                    bv.Velocity = (targetHRP.Position - targetPos).Unit * 150
                    bv.Parent = part
                    
                    Debris:AddItem(bv, 2)
                end)
                
                Debris:AddItem(attachment, 2)
                
                -- Delay entre meteoros
                task.wait(CONFIG.METEOR_DELAY)
                
                -- Processar apenas alguns por ciclo
                if i % CONFIG.MAX_PARTS_PER_FRAME == 0 then
                    task.wait()
                end
            end
            
            task.wait(1) -- Esperar antes de repetir
        end
    end)
end

local function stopMeteorAttack()
    States.meteorActive = false
    activeLoops["meteor"] = false
    
    Rayfield:Notify({
        Title = "Meteor Attack",
        Content = "Ataque de meteoros parado.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- MAGNET (ÍMÃ DE OBJETOS) - CORRIGIDO
-- ═══════════════════════════════════════════════════════════════════════
local function startMagnet()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    if States.magnetActive then return end
    States.magnetActive = true
    activeLoops["magnet"] = true
    
    Rayfield:Notify({
        Title = "Magnet",
        Content = "Ímã ativado em " .. selectedPlayer.Name,
        Duration = 2,
    })
    
    task.spawn(function()
        while activeLoops["magnet"] and States.magnetActive do
            local targetHRP = getTargetHRP(selectedPlayer)
            
            if not targetHRP then
                task.wait(0.5)
                continue
            end
            
            local parts = getUnanchoredParts()
            local processedCount = 0
            
            for _, part in ipairs(parts) do
                if not activeLoops["magnet"] or not States.magnetActive then break end
                
                -- Calcular direção para o alvo
                local direction = (targetHRP.Position - part.Position).Unit
                
                -- Aplicar força usando BodyVelocity (mais suave)
                pcall(function()
                    -- Remover BodyVelocity antigo se existir
                    local oldBV = part:FindFirstChild("MagnetForce")
                    if oldBV then oldBV:Destroy() end
                    
                    local bv = Instance.new("BodyVelocity")
                    bv.Name = "MagnetForce"
                    bv.MaxForce = Vector3.new(CONFIG.MAGNET_FORCE, CONFIG.MAGNET_FORCE, CONFIG.MAGNET_FORCE)
                    bv.Velocity = direction * 100
                    bv.Parent = part
                    
                    Debris:AddItem(bv, 0.5)
                end)
                
                processedCount = processedCount + 1
                
                -- Limitar processamento por frame
                if processedCount % CONFIG.MAX_PARTS_PER_FRAME == 0 then
                    task.wait()
                end
            end
            
            task.wait(0.1)
        end
    end)
end

local function stopMagnet()
    States.magnetActive = false
    activeLoops["magnet"] = false
    
    Rayfield:Notify({
        Title = "Magnet",
        Content = "Ímã desativado.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- ORBIT PARTS
-- ═══════════════════════════════════════════════════════════════════════
local function startOrbit()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    if States.orbitActive then return end
    States.orbitActive = true
    activeLoops["orbit"] = true
    
    Rayfield:Notify({
        Title = "Orbit",
        Content = "Órbita ativada em " .. selectedPlayer.Name,
        Duration = 2,
    })
    
    task.spawn(function()
        local angle = 0
        local orbitRadius = 10
        
        while activeLoops["orbit"] and States.orbitActive do
            local targetHRP = getTargetHRP(selectedPlayer)
            
            if not targetHRP then
                task.wait(0.5)
                continue
            end
            
            local parts = getUnanchoredParts()
            local partCount = #parts
            
            for i, part in ipairs(parts) do
                if not activeLoops["orbit"] or not States.orbitActive then break end
                
                local partAngle = angle + (i / partCount) * math.pi * 2
                local targetPos = targetHRP.Position + Vector3.new(
                    math.cos(partAngle) * orbitRadius,
                    math.sin(partAngle * 0.5) * 3,
                    math.sin(partAngle) * orbitRadius
                )
                
                pcall(function()
                    local oldBV = part:FindFirstChild("OrbitForce")
                    if oldBV then oldBV:Destroy() end
                    
                    local direction = (targetPos - part.Position).Unit
                    local distance = (targetPos - part.Position).Magnitude
                    
                    local bv = Instance.new("BodyVelocity")
                    bv.Name = "OrbitForce"
                    bv.MaxForce = Vector3.new(50000, 50000, 50000)
                    bv.Velocity = direction * math.min(distance * 5, 100)
                    bv.Parent = part
                    
                    Debris:AddItem(bv, 0.2)
                end)
            end
            
            angle = angle + CONFIG.ORBIT_SPEED * 0.05
            task.wait(0.05)
        end
    end)
end

local function stopOrbit()
    States.orbitActive = false
    activeLoops["orbit"] = false
    
    Rayfield:Notify({
        Title = "Orbit",
        Content = "Órbita desativada.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- FLING PLAYER
-- ═══════════════════════════════════════════════════════════════════════
local function flingPlayer()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    local targetHRP = getTargetHRP(selectedPlayer)
    local myHRP = getHumanoidRootPart()
    
    if not targetHRP or not myHRP then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Player não encontrado ou sem personagem.",
            Duration = 2,
        })
        return
    end
    
    Rayfield:Notify({
        Title = "Fling",
        Content = "Fling em " .. selectedPlayer.Name,
        Duration = 2,
    })
    
    -- Salvar posição original
    local originalCFrame = myHRP.CFrame
    local originalVelocity = myHRP.Velocity
    
    -- Teleportar para o alvo e aplicar velocidade
    task.spawn(function()
        for i = 1, 30 do
            if not targetHRP or not targetHRP.Parent then break end
            
            pcall(function()
                myHRP.CFrame = targetHRP.CFrame
                myHRP.Velocity = Vector3.new(
                    math.random(-CONFIG.FLING_FORCE, CONFIG.FLING_FORCE),
                    math.random(-CONFIG.FLING_FORCE, CONFIG.FLING_FORCE),
                    math.random(-CONFIG.FLING_FORCE, CONFIG.FLING_FORCE)
                )
                myHRP.RotVelocity = Vector3.new(
                    math.random(-100, 100),
                    math.random(-100, 100),
                    math.random(-100, 100)
                )
            end)
            
            task.wait()
        end
        
        -- Voltar para posição original
        task.wait(0.5)
        pcall(function()
            myHRP.CFrame = originalCFrame
            myHRP.Velocity = Vector3.new(0, 0, 0)
            myHRP.RotVelocity = Vector3.new(0, 0, 0)
        end)
    end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- LAUNCH PLAYER
-- ═══════════════════════════════════════════════════════════════════════
local function launchPlayer()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    local targetHRP = getTargetHRP(selectedPlayer)
    local myHRP = getHumanoidRootPart()
    
    if not targetHRP or not myHRP then return end
    
    Rayfield:Notify({
        Title = "Launch",
        Content = "Lançando " .. selectedPlayer.Name,
        Duration = 2,
    })
    
    local originalCFrame = myHRP.CFrame
    
    task.spawn(function()
        for i = 1, 20 do
            if not targetHRP or not targetHRP.Parent then break end
            
            pcall(function()
                myHRP.CFrame = targetHRP.CFrame * CFrame.new(0, -2, 0)
                myHRP.Velocity = Vector3.new(0, CONFIG.LAUNCH_FORCE, 0)
            end)
            
            task.wait()
        end
        
        task.wait(0.5)
        pcall(function()
            myHRP.CFrame = originalCFrame
            myHRP.Velocity = Vector3.new(0, 0, 0)
        end)
    end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- CAGE PLAYER
-- ═══════════════════════════════════════════════════════════════════════
local function cagePlayer()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    if States.cageActive then return end
    States.cageActive = true
    activeLoops["cage"] = true
    
    Rayfield:Notify({
        Title = "Cage",
        Content = "Prendendo " .. selectedPlayer.Name,
        Duration = 2,
    })
    
    task.spawn(function()
        while activeLoops["cage"] and States.cageActive do
            local targetHRP = getTargetHRP(selectedPlayer)
            
            if not targetHRP then
                task.wait(0.5)
                continue
            end
            
            local parts = getUnanchoredParts()
            local cageRadius = 5
            local partCount = math.min(#parts, 30)
            
            for i = 1, partCount do
                if not activeLoops["cage"] or not States.cageActive then break end
                
                local part = parts[i]
                if not part then continue end
                
                -- Calcular posição na gaiola
                local phi = math.acos(1 - 2 * (i / partCount))
                local theta = math.pi * (1 + 5^0.5) * i
                
                local targetPos = targetHRP.Position + Vector3.new(
                    cageRadius * math.sin(phi) * math.cos(theta),
                    cageRadius * math.cos(phi),
                    cageRadius * math.sin(phi) * math.sin(theta)
                )
                
                pcall(function()
                    local oldBV = part:FindFirstChild("CageForce")
                    if oldBV then oldBV:Destroy() end
                    
                    local direction = (targetPos - part.Position).Unit
                    local distance = (targetPos - part.Position).Magnitude
                    
                    local bv = Instance.new("BodyVelocity")
                    bv.Name = "CageForce"
                    bv.MaxForce = Vector3.new(100000, 100000, 100000)
                    bv.Velocity = direction * math.min(distance * 10, 150)
                    bv.Parent = part
                    
                    Debris:AddItem(bv, 0.2)
                end)
            end
            
            task.wait(0.1)
        end
    end)
end

local function stopCage()
    States.cageActive = false
    activeLoops["cage"] = false
    
    Rayfield:Notify({
        Title = "Cage",
        Content = "Gaiola desativada.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- SPIN ATTACK
-- ═══════════════════════════════════════════════════════════════════════
local function startSpinAttack()
    if States.spinActive then return end
    States.spinActive = true
    activeLoops["spin"] = true
    
    Rayfield:Notify({
        Title = "Spin Attack",
        Content = "Ataque giratório ativado!",
        Duration = 2,
    })
    
    task.spawn(function()
        local angle = 0
        local spinRadius = 8
        
        while activeLoops["spin"] and States.spinActive do
            local myHRP = getHumanoidRootPart()
            
            if not myHRP then
                task.wait(0.5)
                continue
            end
            
            local parts = getUnanchoredParts()
            local partCount = math.min(#parts, 20)
            
            for i = 1, partCount do
                if not activeLoops["spin"] or not States.spinActive then break end
                
                local part = parts[i]
                if not part then continue end
                
                local partAngle = angle + (i / partCount) * math.pi * 2
                local targetPos = myHRP.Position + Vector3.new(
                    math.cos(partAngle) * spinRadius,
                    0,
                    math.sin(partAngle) * spinRadius
                )
                
                pcall(function()
                    local oldBV = part:FindFirstChild("SpinForce")
                    if oldBV then oldBV:Destroy() end
                    
                    local direction = (targetPos - part.Position).Unit
                    local distance = (targetPos - part.Position).Magnitude
                    
                    local bv = Instance.new("BodyVelocity")
                    bv.Name = "SpinForce"
                    bv.MaxForce = Vector3.new(80000, 80000, 80000)
                    bv.Velocity = direction * math.min(distance * 8, 120)
                    bv.Parent = part
                    
                    Debris:AddItem(bv, 0.15)
                end)
            end
            
            angle = angle + 0.3
            task.wait(0.05)
        end
    end)
end

local function stopSpinAttack()
    States.spinActive = false
    activeLoops["spin"] = false
    
    Rayfield:Notify({
        Title = "Spin Attack",
        Content = "Ataque giratório desativado.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- TELECINESE (CONTROLAR OBJETOS)
-- ═══════════════════════════════════════════════════════════════════════
local function enableTelekinesis()
    if States.telekinesisActive then return end
    States.telekinesisActive = true
    
    connections["telekinesis"] = {}
    
    Rayfield:Notify({
        Title = "Telecinese",
        Content = "Toque em um objeto para controlá-lo!",
        Duration = 3,
    })
    
    local heldPart = nil
    local holdDistance = CONFIG.TELEKINESIS_DISTANCE
    local bodyPosition = nil
    local bodyGyro = nil
    
    -- Função para pegar objeto
    local function grabObject(part)
        if heldPart then return end
        if part:IsA("BasePart") and not part.Anchored then
            -- Verificar se não é parte de personagem
            for _, player in pairs(Players:GetPlayers()) do
                if player.Character and part:IsDescendantOf(player.Character) then
                    return
                end
            end
            
            heldPart = part
            
            -- Criar BodyPosition para segurar
            bodyPosition = Instance.new("BodyPosition")
            bodyPosition.Name = "TelekinesisPosition"
            bodyPosition.MaxForce = Vector3.new(100000, 100000, 100000)
            bodyPosition.D = 500
            bodyPosition.P = 10000
            bodyPosition.Parent = part
            
            bodyGyro = Instance.new("BodyGyro")
            bodyGyro.Name = "TelekinesisGyro"
            bodyGyro.MaxTorque = Vector3.new(100000, 100000, 100000)
            bodyGyro.D = 500
            bodyGyro.P = 10000
            bodyGyro.Parent = part
            
            table.insert(createdObjects, bodyPosition)
            table.insert(createdObjects, bodyGyro)
        end
    end
    
    -- Função para soltar objeto
    local function releaseObject()
        if heldPart then
            if bodyPosition then bodyPosition:Destroy() end
            if bodyGyro then bodyGyro:Destroy() end
            heldPart = nil
            bodyPosition = nil
            bodyGyro = nil
        end
    end
    
    -- Atualizar posição do objeto
    table.insert(connections["telekinesis"], RunService.RenderStepped:Connect(function()
        if not States.telekinesisActive then return end
        
        if heldPart and bodyPosition then
            local targetPos = Camera.CFrame.Position + Camera.CFrame.LookVector * holdDistance
            bodyPosition.Position = targetPos
            
            if bodyGyro then
                bodyGyro.CFrame = Camera.CFrame
            end
        end
    end))
    
    -- Input para mobile (touch)
    table.insert(connections["telekinesis"], UserInputService.TouchStarted:Connect(function(touch, gameProcessed)
        if gameProcessed or not States.telekinesisActive then return end
        
        local ray = Camera:ViewportPointToRay(touch.Position.X, touch.Position.Y)
        local raycastParams = RaycastParams.new()
        raycastParams.FilterType = Enum.RaycastFilterType.Exclude
        raycastParams.FilterDescendantsInstances = {LocalPlayer.Character}
        
        local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, raycastParams)
        
        if result and result.Instance then
            grabObject(result.Instance)
        end
    end))
    
    table.insert(connections["telekinesis"], UserInputService.TouchEnded:Connect(function()
        if States.telekinesisActive then
            releaseObject()
        end
    end))
    
    -- Input para PC (mouse)
    table.insert(connections["telekinesis"], UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed or not States.telekinesisActive then return end
        
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            local mouse = LocalPlayer:GetMouse()
            if mouse.Target then
                grabObject(mouse.Target)
            end
        end
    end))
    
    table.insert(connections["telekinesis"], UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            releaseObject()
        end
    end))
    
    -- Scroll para ajustar distância
    table.insert(connections["telekinesis"], UserInputService.InputChanged:Connect(function(input)
        if not States.telekinesisActive then return end
        
        if input.UserInputType == Enum.UserInputType.MouseWheel then
            holdDistance = math.clamp(holdDistance + input.Position.Z * 2, 5, 50)
        end
    end))
end

local function disableTelekinesis()
    States.telekinesisActive = false
    disconnectAll("telekinesis")
    
    Rayfield:Notify({
        Title = "Telecinese",
        Content = "Telecinese desativada.",
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- FUNÇÕES PARA TODOS OS PLAYERS
-- ═══════════════════════════════════════════════════════════════════════
local function flingAllPlayers()
    local myHRP = getHumanoidRootPart()
    if not myHRP then return end
    
    local originalCFrame = myHRP.CFrame
    local count = 0
    
    Rayfield:Notify({
        Title = "Fling All",
        Content = "Fling em todos os players!",
        Duration = 2,
    })
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local targetHRP = getTargetHRP(player)
            if targetHRP then
                count = count + 1
                
                task.spawn(function()
                    for i = 1, 15 do
                        if not targetHRP or not targetHRP.Parent then break end
                        
                        pcall(function()
                            myHRP.CFrame = targetHRP.CFrame
                            myHRP.Velocity = Vector3.new(
                                math.random(-CONFIG.FLING_FORCE, CONFIG.FLING_FORCE),
                                math.random(-CONFIG.FLING_FORCE, CONFIG.FLING_FORCE),
                                math.random(-CONFIG.FLING_FORCE, CONFIG.FLING_FORCE)
                            )
                        end)
                        
                        task.wait()
                    end
                end)
                
                task.wait(0.3)
            end
        end
    end
    
    task.wait(1)
    pcall(function()
        myHRP.CFrame = originalCFrame
        myHRP.Velocity = Vector3.new(0, 0, 0)
    end)
    
    Rayfield:Notify({
        Title = "Fling All",
        Content = "Fling aplicado em " .. count .. " players!",
        Duration = 2,
    })
end

local function launchAllPlayers()
    local myHRP = getHumanoidRootPart()
    if not myHRP then return end
    
    local originalCFrame = myHRP.CFrame
    local count = 0
    
    Rayfield:Notify({
        Title = "Launch All",
        Content = "Lançando todos os players!",
        Duration = 2,
    })
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local targetHRP = getTargetHRP(player)
            if targetHRP then
                count = count + 1
                
                task.spawn(function()
                    for i = 1, 10 do
                        if not targetHRP or not targetHRP.Parent then break end
                        
                        pcall(function()
                            myHRP.CFrame = targetHRP.CFrame * CFrame.new(0, -2, 0)
                            myHRP.Velocity = Vector3.new(0, CONFIG.LAUNCH_FORCE, 0)
                        end)
                        
                        task.wait()
                    end
                end)
                
                task.wait(0.2)
            end
        end
    end
    
    task.wait(0.5)
    pcall(function()
        myHRP.CFrame = originalCFrame
        myHRP.Velocity = Vector3.new(0, 0, 0)
    end)
    
    Rayfield:Notify({
        Title = "Launch All",
        Content = "Lançados " .. count .. " players!",
        Duration = 2,
    })
end

local function magnetAllPlayers()
    if States.magnetActive then
        stopMagnet()
        return
    end
    
    States.magnetActive = true
    activeLoops["magnetAll"] = true
    
    Rayfield:Notify({
        Title = "Magnet All",
        Content = "Ímã ativado em TODOS os players!",
        Duration = 2,
    })
    
    task.spawn(function()
        while activeLoops["magnetAll"] and States.magnetActive do
            local parts = getUnanchoredParts()
            local processedCount = 0
            
            for _, part in ipairs(parts) do
                if not activeLoops["magnetAll"] or not States.magnetActive then break end
                
                -- Encontrar player mais próximo
                local closestPlayer = nil
                local closestDistance = math.huge
                
                for _, player in pairs(Players:GetPlayers()) do
                    if player ~= LocalPlayer then
                        local hrp = getTargetHRP(player)
                        if hrp then
                            local dist = (hrp.Position - part.Position).Magnitude
                            if dist < closestDistance then
                                closestDistance = dist
                                closestPlayer = player
                            end
                        end
                    end
                end
                
                if closestPlayer then
                    local targetHRP = getTargetHRP(closestPlayer)
                    if targetHRP then
                        local direction = (targetHRP.Position - part.Position).Unit
                        
                        pcall(function()
                            local oldBV = part:FindFirstChild("MagnetAllForce")
                            if oldBV then oldBV:Destroy() end
                            
                            local bv = Instance.new("BodyVelocity")
                            bv.Name = "MagnetAllForce"
                            bv.MaxForce = Vector3.new(CONFIG.MAGNET_FORCE, CONFIG.MAGNET_FORCE, CONFIG.MAGNET_FORCE)
                            bv.Velocity = direction * 100
                            bv.Parent = part
                            
                            Debris:AddItem(bv, 0.5)
                        end)
                    end
                end
                
                processedCount = processedCount + 1
                if processedCount % CONFIG.MAX_PARTS_PER_FRAME == 0 then
                    task.wait()
                end
            end
            
            task.wait(0.1)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- TELEPORT SWAP
-- ═══════════════════════════════════════════════════════════════════════
local function teleportSwap()
    if not selectedPlayer then
        Rayfield:Notify({
            Title = "Erro",
            Content = "Selecione um player primeiro!",
            Duration = 2,
        })
        return
    end
    
    local targetHRP = getTargetHRP(selectedPlayer)
    local myHRP = getHumanoidRootPart()
    
    if not targetHRP or not myHRP then return end
    
    local myPos = myHRP.CFrame
    local targetPos = targetHRP.CFrame
    
    pcall(function()
        myHRP.CFrame = targetPos
    end)
    
    Rayfield:Notify({
        Title = "Teleport",
        Content = "Teleportado para " .. selectedPlayer.Name,
        Duration = 2,
    })
end

-- ═══════════════════════════════════════════════════════════════════════
-- CRIAR INTERFACE COM RAYFIELD
-- ═══════════════════════════════════════════════════════════════════════
local Window = Rayfield:CreateWindow({
    Name = "NDS Troll Hub v2",
    Icon = "skull",
    LoadingTitle = "NDS Troll Hub",
    LoadingSubtitle = "Natural Disaster Survival",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = true,
    
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "NDSTrollHub",
        FileName = "Config"
    },
    
    KeySystem = false,
})

-- ═══════════════════════════════════════════════════════════════════════
-- TAB: SELEÇÃO DE PLAYER
-- ═══════════════════════════════════════════════════════════════════════
local PlayerTab = Window:CreateTab("Players", "users")

local PlayerSection = PlayerTab:CreateSection("Selecionar Alvo")

local PlayerDropdown = PlayerTab:CreateDropdown({
    Name = "Selecionar Player",
    Options = getPlayerList(),
    CurrentOption = {},
    MultipleOptions = false,
    Flag = "PlayerDropdown",
    Callback = function(Option)
        if Option[1] then
            selectedPlayer = findPlayerByName(Option[1])
            if selectedPlayer then
                Rayfield:Notify({
                    Title = "Player Selecionado",
                    Content = selectedPlayer.Name .. " foi selecionado como alvo!",
                    Duration = 2,
                })
            end
        end
    end,
})

-- Botão para atualizar lista de players
PlayerTab:CreateButton({
    Name = "Atualizar Lista de Players",
    Callback = function()
        PlayerDropdown:Refresh(getPlayerList(), true)
        Rayfield:Notify({
            Title = "Lista Atualizada",
            Content = "Lista de players atualizada!",
            Duration = 2,
        })
    end,
})

-- ═══════════════════════════════════════════════════════════════════════
-- TAB: TROLAGEM (PLAYER SELECIONADO)
-- ═══════════════════════════════════════════════════════════════════════
local TrollTab = Window:CreateTab("Trolagem", "zap")

local TrollSection = TrollTab:CreateSection("Funções de Trolagem")

TrollTab:CreateToggle({
    Name = "Meteor Attack",
    CurrentValue = false,
    Flag = "MeteorToggle",
    Callback = function(Value)
        if Value then
            startMeteorAttack()
        else
            stopMeteorAttack()
        end
    end,
})

TrollTab:CreateToggle({
    Name = "Magnet (Ímã)",
    CurrentValue = false,
    Flag = "MagnetToggle",
    Callback = function(Value)
        if Value then
            startMagnet()
        else
            stopMagnet()
        end
    end,
})

TrollTab:CreateToggle({
    Name = "Orbit Parts",
    CurrentValue = false,
    Flag = "OrbitToggle",
    Callback = function(Value)
        if Value then
            startOrbit()
        else
            stopOrbit()
        end
    end,
})

TrollTab:CreateToggle({
    Name = "Cage (Gaiola)",
    CurrentValue = false,
    Flag = "CageToggle",
    Callback = function(Value)
        if Value then
            cagePlayer()
        else
            stopCage()
        end
    end,
})

TrollTab:CreateButton({
    Name = "Fling Player",
    Callback = function()
        flingPlayer()
    end,
})

TrollTab:CreateButton({
    Name = "Launch Player",
    Callback = function()
        launchPlayer()
    end,
})

TrollTab:CreateButton({
    Name = "Teleport para Player",
    Callback = function()
        teleportSwap()
    end,
})

-- ═══════════════════════════════════════════════════════════════════════
-- TAB: TODOS OS PLAYERS
-- ═══════════════════════════════════════════════════════════════════════
local AllTab = Window:CreateTab("Todos", "users")

local AllSection = AllTab:CreateSection("Afetar Todos os Players")

AllTab:CreateButton({
    Name = "Fling All Players",
    Callback = function()
        flingAllPlayers()
    end,
})

AllTab:CreateButton({
    Name = "Launch All Players",
    Callback = function()
        launchAllPlayers()
    end,
})

AllTab:CreateToggle({
    Name = "Magnet All Players",
    CurrentValue = false,
    Flag = "MagnetAllToggle",
    Callback = function(Value)
        if Value then
            magnetAllPlayers()
        else
            States.magnetActive = false
            activeLoops["magnetAll"] = false
        end
    end,
})

-- ═══════════════════════════════════════════════════════════════════════
-- TAB: PLAYER LOCAL
-- ═══════════════════════════════════════════════════════════════════════
local LocalTab = Window:CreateTab("Você", "user")

local LocalSection = LocalTab:CreateSection("Funções Pessoais")

LocalTab:CreateToggle({
    Name = "God Mode",
    CurrentValue = false,
    Flag = "GodModeToggle",
    Callback = function(Value)
        if Value then
            enableGodMode()
        else
            disableGodMode()
        end
    end,
})

LocalTab:CreateToggle({
    Name = "Speed Boost (3x)",
    CurrentValue = false,
    Flag = "SpeedToggle",
    Callback = function(Value)
        if Value then
            enableSpeedBoost()
        else
            disableSpeedBoost()
        end
    end,
})

LocalTab:CreateToggle({
    Name = "NoClip",
    CurrentValue = false,
    Flag = "NoClipToggle",
    Callback = function(Value)
        if Value then
            enableNoClip()
        else
            disableNoClip()
        end
    end,
})

LocalTab:CreateToggle({
    Name = "Anti-Cheat (Proteção)",
    CurrentValue = false,
    Flag = "AntiCheatToggle",
    Callback = function(Value)
        if Value then
            enableAntiCheat()
        else
            disableAntiCheat()
        end
    end,
})

LocalTab:CreateToggle({
    Name = "Spin Attack",
    CurrentValue = false,
    Flag = "SpinToggle",
    Callback = function(Value)
        if Value then
            startSpinAttack()
        else
            stopSpinAttack()
        end
    end,
})

LocalTab:CreateToggle({
    Name = "Telecinese",
    CurrentValue = false,
    Flag = "TelekinesisToggle",
    Callback = function(Value)
        if Value then
            enableTelekinesis()
        else
            disableTelekinesis()
        end
    end,
})

-- ═══════════════════════════════════════════════════════════════════════
-- TAB: CONFIGURAÇÕES
-- ═══════════════════════════════════════════════════════════════════════
local SettingsTab = Window:CreateTab("Config", "settings")

local SettingsSection = SettingsTab:CreateSection("Otimização")

SettingsTab:CreateSlider({
    Name = "Partes por Frame",
    Range = {1, 20},
    Increment = 1,
    Suffix = " partes",
    CurrentValue = CONFIG.MAX_PARTS_PER_FRAME,
    Flag = "PartsPerFrame",
    Callback = function(Value)
        CONFIG.MAX_PARTS_PER_FRAME = Value
    end,
})

SettingsTab:CreateSlider({
    Name = "Delay Meteor",
    Range = {0.05, 0.5},
    Increment = 0.05,
    Suffix = "s",
    CurrentValue = CONFIG.METEOR_DELAY,
    Flag = "MeteorDelay",
    Callback = function(Value)
        CONFIG.METEOR_DELAY = Value
    end,
})

SettingsTab:CreateSlider({
    Name = "Força do Magnet",
    Range = {10000, 100000},
    Increment = 10000,
    Suffix = "",
    CurrentValue = CONFIG.MAGNET_FORCE,
    Flag = "MagnetForce",
    Callback = function(Value)
        CONFIG.MAGNET_FORCE = Value
    end,
})

SettingsTab:CreateSlider({
    Name = "Distância Telecinese",
    Range = {5, 50},
    Increment = 5,
    Suffix = " studs",
    CurrentValue = CONFIG.TELEKINESIS_DISTANCE,
    Flag = "TelekinesisDistance",
    Callback = function(Value)
        CONFIG.TELEKINESIS_DISTANCE = Value
    end,
})

local CleanupSection = SettingsTab:CreateSection("Limpeza")

SettingsTab:CreateButton({
    Name = "Limpar Objetos Criados",
    Callback = function()
        cleanupObjects()
        Rayfield:Notify({
            Title = "Limpeza",
            Content = "Objetos criados foram limpos!",
            Duration = 2,
        })
    end,
})

SettingsTab:CreateButton({
    Name = "Parar Todas as Funções",
    Callback = function()
        -- Parar todos os loops
        for key, _ in pairs(activeLoops) do
            activeLoops[key] = false
        end
        
        -- Resetar estados
        for key, _ in pairs(States) do
            States[key] = false
        end
        
        -- Desconectar tudo
        for key, _ in pairs(connections) do
            disconnectAll(key)
        end
        
        -- Limpar objetos
        cleanupObjects()
        
        Rayfield:Notify({
            Title = "Reset",
            Content = "Todas as funções foram paradas!",
            Duration = 2,
        })
    end,
})

-- ═══════════════════════════════════════════════════════════════════════
-- EVENTOS DE LIMPEZA
-- ═══════════════════════════════════════════════════════════════════════

-- Atualizar lista quando player entra/sai
Players.PlayerAdded:Connect(function()
    task.wait(1)
    PlayerDropdown:Refresh(getPlayerList(), true)
end)

Players.PlayerRemoving:Connect(function(player)
    if selectedPlayer == player then
        selectedPlayer = nil
        Rayfield:Notify({
            Title = "Aviso",
            Content = "Player selecionado saiu do jogo!",
            Duration = 3,
        })
    end
    task.wait(0.5)
    PlayerDropdown:Refresh(getPlayerList(), true)
end)

-- Limpeza automática periódica
task.spawn(function()
    while true do
        task.wait(CONFIG.CLEANUP_INTERVAL)
        
        -- Limpar objetos órfãos
        local cleaned = 0
        for i = #createdObjects, 1, -1 do
            local obj = createdObjects[i]
            if not obj or not obj.Parent then
                table.remove(createdObjects, i)
                cleaned = cleaned + 1
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════════════════════
-- NOTIFICAÇÃO INICIAL
-- ═══════════════════════════════════════════════════════════════════════
Rayfield:Notify({
    Title = "NDS Troll Hub v2",
    Content = "Script carregado com sucesso! Use 'K' para abrir/fechar.",
    Duration = 5,
})

-- Carregar configuração salva
Rayfield:LoadConfiguration()

print([[
╔═══════════════════════════════════════════════════════════════════════╗
║              NDS TROLL HUB v2 - Carregado com Sucesso!                ║
║                                                                       ║
║  Pressione 'K' para abrir/fechar o menu                               ║
║  No mobile, toque no texto 'Rayfield' para abrir                      ║
╚═══════════════════════════════════════════════════════════════════════╝
]])
