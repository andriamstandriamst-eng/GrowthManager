`local GrowthModule = {}
GrowthModule.__index = GrowthModule

local WeldScript = game.ServerStorage:WaitForChild("qPerfectionWeld")

local ts = game:GetService("TweenService")
local tf = TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false)

local ScaleRarity = require(game.ServerScriptService.ScaleRarity)
local Plants = require(game.ReplicatedStorage.Plants)
local DinoManager = require(game.ServerScriptService.DinoManager)

function GrowthModule.ApplyOfflineGrowth(plant, offlineTime)
	local growTime = plant:GetAttribute("GrowTime") or 60 -- seconds per stage
	local currentStage = plant:GetAttribute("Stage") or 1
	local maxStage = plant:GetAttribute("MaxStage") or 5

	-- Calculate how many stages to advance
	local stagesToAdd = math.floor(offlineTime / growTime)
	local newStage = math.clamp(currentStage + stagesToAdd, 1, maxStage)

	plant:SetAttribute("Stage", newStage)

	-- Force visuals to match
	local model = plant:FindFirstChild(plant.Name)
	if model then
		-- Hide all first
		for _, stage in ipairs(model:GetChildren()) do
			for _, part in ipairs(stage:GetChildren()) do
				if part:IsA("BasePart") then
					part.Transparency = 1
					part.CanCollide = false
				end
			end
		end

		-- Reveal all stages up to newStage
		for i = 1, newStage do
			local stage = model:FindFirstChild("STAGE_"..i)
			if stage then
				for _, part in ipairs(stage:GetChildren()) do
					if part:IsA("BasePart") then
						part.Transparency = 0
						part.Anchored = true
						part.CanCollide = true
						-- snap to final position
						part.Position = part:GetAttribute("FinalPosition") or part.Position
						part.Size = Vector3.new(
							part.Size.X,
							part:GetAttribute("FinalYSize") or part.Size.Y,
							part.Size.Z
						)
					end
				end
			end
		end
	end
end

local function FindPlot(id)
	for i, v in pairs(workspace.Gardens:GetChildren()) do
		if v:GetAttribute("USERID") == id then
			return v
		end
	end
end

local function HIDE_PARTS(MODEL_TABLE)
	for i, object in pairs(MODEL_TABLE) do
		if object:IsA("Part") then
			object.Transparency = 1
			object.CanCollide = false
		end
	end
end

local function CHECK_GROWN(PartTable)
	for i, Item in pairs(PartTable) do
		if Item.IS_GROWN == false then return false end
	end

	return true
end

local function GiveCrop(plr, tool:Tool)
	local model = tool[tool.Name]
	if not model:FindFirstChild("Handle") and model:HasTag("Regrowable") then
		model.PrimaryPart.Name = "Handle"
		model.PrimaryPart.Anchored = false
	elseif model.Name == "Carrot" then
		model:FindFirstChild("Handle").Anchored = false
	else
		model.PrimaryPart.Name = "Handle"
		model.PrimaryPart.Anchored = false
	end

	tool.Parent = plr:WaitForChild("Backpack")
	tool.Name = tool.Name.." ("..tool:GetAttribute("Mutation")..")"

	local a = WeldScript:Clone()
	a.Parent = tool

	for i, part in pairs(model:GetDescendants()) do
		if part:IsA("Part") then
			part.Anchored = false
			part.Parent = tool
			part.CanCollide = false
			part.Transparency = 0
		end
	end

	for i, v in pairs(model:GetDescendants()) do
		if v:IsA("Folder") or v:IsA("StringValue") then
			v:Destroy()
		end
	end

	model:Destroy()

	tool.Activated:Connect(function()
		local char = tool.Parent
		local player = game.Players:GetPlayerFromCharacter(char)
		if not player then return end

		-- Find closest Dino part
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then return end

		local nearestDino
		local closestDist = 20
		for _, dino in ipairs(workspace:GetDescendants()) do
			if dino.Name == "ClickPart" then
				local dist = (dino.Position - root.Position).Magnitude
				if dist < closestDist then
					nearestDino = dino
					closestDist = dist
				end
			end
		end

		if nearestDino then
			local DinoStage = nearestDino.Parent
			local DinoLevel = DinoStage:FindFirstChild("DinoLevel")
			local DinoXp = DinoStage:FindFirstChild("DinoXp")
			if DinoLevel and DinoXp then
				DinoManager.AddXp(player, DinoLevel, DinoXp, DinoStage.Parent) -- feed Dino
			end
		end
	end)
end

local function AddPrompt(Mainplant, distance, regrowable)
	local newprompt = Instance.new("ProximityPrompt")
	newprompt.ActionText = "Pick Up"
	newprompt.MaxActivationDistance = distance
	newprompt.RequiresLineOfSight = false

	if regrowable then
		newprompt.Parent = regrowable[Mainplant.Name].PrimaryPart
	else
		newprompt.Parent = Mainplant[Mainplant.Name].PrimaryPart
	end

	for _, part in pairs(regrowable[Mainplant.Name]:GetChildren()) do
		if part:IsA("BasePart") then
			part.Transparency = 0
		end
	end

	newprompt.Triggered:Connect(function(plr)

		local itemowner = Mainplant.Parent:GetAttribute("USERID")

		if itemowner == plr.UserId then
			newprompt:Destroy()
			if regrowable then
				GiveCrop(plr, regrowable)
				Mainplant:SetAttribute("IsFull", false)
			else
				GiveCrop(plr, Mainplant)
			end
		end

	end)

end

-- Instantly grow all parts of a stage
local function GROW_PART_INSTANT(PART_TABLE)
	for _, PART in pairs(PART_TABLE) do
		if PART:IsA("BasePart") then
			local FINAL_Y_SIZE = PART:GetAttribute("FinalYSize") or PART.Size.Y
			local FINAL_POSITION = PART:GetAttribute("FinalPosition") or PART.Position

			PART.Size = Vector3.new(PART.Size.X, FINAL_Y_SIZE, PART.Size.Z)
			PART.Position = FINAL_POSITION
			PART.Transparency = 0
			PART.Anchored = true
			PART.CanCollide = true
		end
	end
end

local function GROW_PART(PART_TABLE, GIVEN_TIME)
	local PROPERTIES = {}

	for i, PART in pairs(PART_TABLE) do
		if PART:IsA("BasePart") then
			local FINAL_Y_SIZE = PART.Size.Y
			local FINAL_POSITION = PART.Position
			PART:SetAttribute("FinalYSize", FINAL_Y_SIZE)
			PART:SetAttribute("FinalPosition", FINAL_POSITION)

			local GROWTH_INCREMENT = FINAL_Y_SIZE / 5
			PART.Transparency = 0
			PART.Position -= Vector3.new(0,(FINAL_Y_SIZE - GROWTH_INCREMENT)/2,0)
			PART.Size = Vector3.new(PART.Size.X, GROWTH_INCREMENT, PART.Size.Z)
			PART.Anchored = true

			table.insert(PROPERTIES, {
				Object = PART,
				Y_SIZE = FINAL_Y_SIZE,
				POS = FINAL_POSITION,
				INCREMENT = GROWTH_INCREMENT,
				IS_GROWN = false,
			})
		end
	end

	-- Normal growth loop
	repeat
		task.wait(GIVEN_TIME)
		for i, Item in pairs(PROPERTIES) do
			if Item.IS_GROWN then continue end
			local Part = Item.Object
			Part.Size += Vector3.new(0, Item.INCREMENT, 0)
			Part.Position += Vector3.new(0, Item.INCREMENT/2, 0)
			Part.Anchored = true
			Part.Transparency = 0

			if Part.Size.Y >= Item.Y_SIZE then
				Item.IS_GROWN = true
				Part.CanCollide = true
				Part.Position = Item.POS
			end
		end
	until CHECK_GROWN(PROPERTIES) == true
end


local function RETURN_PART_NUM(model)

	local num = 0

	for i, item in pairs(model:GetDescendants()) do
		if item:IsA("Part") then
			num += 1
		end
	end

	return num
end

local function TurnGold(tool)
	local Model = tool:FindFirstChildOfClass("Model")
	for i, part in pairs(Model:GetDescendants()) do
		if part:IsA("Part") then
			part.Color = Color3.fromRGB(255, 207, 64)
		end
	end
	tool:SetAttribute("SellingPrice", tool:GetAttribute("SellingPrice") * 3)
end

local function TurnRainbow(tool)
	local Model = tool:FindFirstChildOfClass("Model")
	local HueValue = Instance.new("NumberValue")
	local numtween = ts:Create(HueValue, tf, {Value = 1})
	numtween:Play()

	for i, part in pairs(Model:GetDescendants()) do
		if part:IsA("Part") then
			part.Color = Color3.fromHSV(0,1,1)

			HueValue:GetPropertyChangedSignal("Value"):Connect(function()
				part.Color = Color3.fromHSV(HueValue.Value,1,1)
			end)
		end
	end
	tool:SetAttribute("SellingPrice", tool:GetAttribute("SellingPrice") * 10)
end

local function GetPlantNum(SpawnPosFolder)
	local counter = 0
	for i, v in pairs(SpawnPosFolder) do
		counter += #v:GetChildren()
	end

	return counter

end

-- helper: place model so its lowest BasePart's bottom sits at the given position
function GrowthModule.PlantAt(model, modelPosition)
	-- modelPosition can be a Vector3 or a CFrame
	local targetPos
	if typeof(modelPosition) == "CFrame" then
		targetPos = modelPosition.Position
	elseif typeof(modelPosition) == "Vector3" then
		targetPos = modelPosition
	else
		warn("PlantAt: modelPosition must be Vector3 or CFrame")
		return
	end

	-- ensure model has a PrimaryPart (choose lowest part if not)
	local primary = model.PrimaryPart
	if not primary then
		local lowestPart
		local lowestY = math.huge
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				local partBottomY = part.Position.Y - (part.Size.Y / 2)
				if partBottomY < lowestY then
					lowestY = partBottomY
					lowestPart = part
				end
			end
		end
		if not lowestPart then
			warn("PlantAt: model has no BaseParts")
			return
		end
		model.PrimaryPart = lowestPart
		primary = lowestPart
	end

	-- compute bottom offset of primary (world)
	local bottomWorldPos = (primary.CFrame * CFrame.new(0, -primary.Size.Y/2, 0)).p
	local bottomOffset = bottomWorldPos - primary.Position  -- Vector3

	-- compute new primary position so bottom will be at targetPos
	local newPrimaryPos = Vector3.new(targetPos.X, targetPos.Y, targetPos.Z) - bottomOffset

	-- preserve rotation of primary
	local rotationOnly = primary.CFrame - primary.Position
	local newPrimaryCFrame = CFrame.new(newPrimaryPos) * rotationOnly

	model:SetPrimaryPartCFrame(newPrimaryCFrame)
end


function GrowthModule.PlantCrop(CROP_TOOL, PLR, MODEL_POSITION, PROPERTIES)
	-- get inner model
	local MODEL = CROP_TOOL[CROP_TOOL.Name] or CROP_TOOL:FindFirstChildWhichIsA("Model")
	if not MODEL then
		warn("PlantCrop: couldn't find inner model for tool", CROP_TOOL.Name)
		return
	end

	-- gather plant info
	local baseName = string.match(CROP_TOOL.Name, "^(.-) %(")
	local GROWTH_TIME = Plants.PlantInfo[CROP_TOOL.Name].GrowthTime
	local DEFAULT_VALUE = Plants.PlantInfo[CROP_TOOL.Name].SellPrice

	-- determine scale / mutation (use saved if provided)
	local finalProperties
	if PROPERTIES and (PROPERTIES.Scale or PROPERTIES.Modifier) then
		finalProperties = {
			Scale = PROPERTIES.Scale or 1,
			Modifier = PROPERTIES.Modifier or "Normal"
		}
		CROP_TOOL:SetAttribute("Scale", finalProperties.Scale)
		CROP_TOOL:SetAttribute("Mutation", finalProperties.Modifier)
		CROP_TOOL:SetAttribute("Rarity", Plants.PlantInfo[CROP_TOOL.Name].Rarity)
	else
		finalProperties = ScaleRarity.PickRandom(CROP_TOOL.Name)
	end

	if CROP_TOOL.Name == "Avocado" or CROP_TOOL.Name == "Galaxy" then
		CROP_TOOL:AddTag("Robux")
	end

	local SCALE = finalProperties.Scale
	local MODIFIER = finalProperties.Modifier

	local PART_NUM = RETURN_PART_NUM(MODEL)
	local GROWTH_STAGES = MODEL:GetChildren()
	local TRANSITION_GROWTH_TIME = GROWTH_TIME * 5

	-- Parent the tool into the player's garden (FindPlot returns the garden model)
	local plot = FindPlot(PLR.UserId)
	if plot then
		CROP_TOOL.Parent = plot
	else
		warn("PlantCrop: no plot found for player", PLR.UserId)
		-- fallback parent so script doesn't break (optional)
		CROP_TOOL.Parent = workspace
	end

	-- hide visuals while we scale/grow
	HIDE_PARTS(CROP_TOOL:GetDescendants())

	-- apply scale
	CROP_TOOL:ScaleTo(SCALE)

	-- attributes
	CROP_TOOL:SetAttribute("SellingPrice", DEFAULT_VALUE * SCALE)
	CROP_TOOL:SetAttribute("Scale", SCALE)
	CROP_TOOL:SetAttribute("Mutation", MODIFIER)
	CROP_TOOL:SetAttribute("Rarity", Plants.PlantInfo[CROP_TOOL.Name].Rarity)

	-- apply mutation visuals for non-regrowables
	if not game:GetService("CollectionService"):HasTag(CROP_TOOL, "Regrowable") then
		if MODIFIER == "Gold" then
			TurnGold(CROP_TOOL)
		elseif MODIFIER == "Rainbow" then
			TurnRainbow(CROP_TOOL)
		end
	end

	-- ensure MODEL has a PrimaryPart (choose lowest BasePart if none)
	if not MODEL.PrimaryPart then
		local lowestPart
		local lowestY = math.huge
		for _, part in ipairs(MODEL:GetDescendants()) do
			if part:IsA("BasePart") then
				local partBottomY = part.Position.Y - (part.Size.Y / 2)
				if partBottomY < lowestY then
					lowestY = partBottomY
					lowestPart = part
				end
			end
		end
		if lowestPart then
			MODEL.PrimaryPart = lowestPart
		end
	end

	-- normalize MODEL_POSITION to a CFrame
	local targetCFrame
	if typeof(MODEL_POSITION) == "CFrame" then
		targetCFrame = MODEL_POSITION
	elseif typeof(MODEL_POSITION) == "Vector3" then
		targetCFrame = CFrame.new(MODEL_POSITION)
	else
		local bboxCF, bboxSize = MODEL:GetBoundingBox()
		targetCFrame = bboxCF
	end

	local isRegrowable = game:GetService("CollectionService"):HasTag(CROP_TOOL, "Regrowable")

	-- ---- Placement logic (KEY PART)
	-- If the plant was loaded from a save (PROPERTIES.FromSave == true),
	-- we TRUST the provided world CFrame and DO NOT call PlantAt (which repositions by bottom offset).
	-- For fresh plants we keep the old behavior (PivotTo + PlantAt to align bottom).
	if isRegrowable then
		if PROPERTIES and PROPERTIES.FromSave then
			-- From save: use exact world CFrame (no PlantAt)
			CROP_TOOL:PivotTo(targetCFrame)
		else
			-- Fresh regrowable placement: center using bounding box then PlantAt
			local cf, size = MODEL:GetBoundingBox()
			local newCF = CFrame.new(targetCFrame.Position) * CFrame.new(0, size.Y / 2, 0)
			CROP_TOOL:PivotTo(newCF)
			GrowthModule.PlantAt(CROP_TOOL, targetCFrame)
		end
	else
		-- Non-regrowable
		CROP_TOOL:PivotTo(targetCFrame)
		if not (PROPERTIES and PROPERTIES.FromSave) then
			GrowthModule.PlantAt(CROP_TOOL, targetCFrame)
		end
	end

	-- Growth loop (keeps your existing behavior but respects FromSave placement)
	task.spawn(function()
		if isRegrowable then
			TRANSITION_GROWTH_TIME, GROWTH_TIME = 0, 0
		end

		for i = 1, #GROWTH_STAGES do
			local stage = MODEL:FindFirstChild("STAGE_"..i)
			if stage then
				task.wait(TRANSITION_GROWTH_TIME)
				local PARTS_IN_STAGE = stage:GetChildren()
				GROW_PART(PARTS_IN_STAGE, GROWTH_TIME)
			end
		end

		-- After growth: re-apply final position — but again, don't run PlantAt for saved plants
		if isRegrowable then
			if PROPERTIES and PROPERTIES.FromSave then
				CROP_TOOL:PivotTo(targetCFrame)
				CROP_TOOL:SetAttribute("IsFull", false)
			else
				GrowthModule.PlantAt(CROP_TOOL, targetCFrame)
			end
		else
			CROP_TOOL:PivotTo(targetCFrame)
			if not (PROPERTIES and PROPERTIES.FromSave) then
				GrowthModule.PlantAt(CROP_TOOL, targetCFrame)
			end
		end

		-- Add prompt / regrow handling
		if isRegrowable then
			-- Start regrow loop
			GROWTH_TIME = Plants.PlantInfo[CROP_TOOL.Name].GrowthTime
			TRANSITION_GROWTH_TIME = GROWTH_TIME * 5

			-- Instant fruit spawn if loaded from save
			if PROPERTIES and PROPERTIES.FromSave then
				local SpawnPositions = CROP_TOOL[CROP_TOOL.Name].SpawnPositions:GetChildren()
				for _, RanPos in ipairs(SpawnPositions) do
					task.wait()
					if not RanPos:FindFirstChildOfClass("Tool") then
						local Crop = game.ServerStorage.Regrowables:FindFirstChild(CROP_TOOL.Name):Clone()
						Crop.Parent = RanPos

						for _, part in pairs(Crop:GetDescendants()) do
							if part:IsA("BasePart") and part.Name ~= "FruitGrowingPoint" then
								part.Anchored, part.Transparency = true, 0
							end
						end

						Crop:PivotTo(RanPos.CFrame)

						local properties = ScaleRarity.PickRandom(Crop.Name)
						Crop:SetAttribute("SellingPrice", CROP_TOOL:GetAttribute("DEFAULT_VALUE") * properties.Scale)

						if properties.Modifier == "Gold" then
							TurnGold(Crop)
						elseif properties.Modifier == "Rainbow" then
							TurnRainbow(Crop)
						end

						Crop:ScaleTo(properties.Scale)
						HIDE_PARTS(Crop:GetDescendants())

						for _, stage in ipairs(Crop[CROP_TOOL.Name]:GetChildren()) do
							GROW_PART_INSTANT(stage:GetChildren())
						end

						Crop:SetAttribute("Scale", properties.Scale)
						Crop:SetAttribute("Mutation", properties.Modifier)
						Crop:SetAttribute("Rarity", Plants.PlantInfo[Crop.Name].Rarity)

						AddPrompt(CROP_TOOL, 10, Crop)
					end
				end
			end

			while CROP_TOOL.Parent do
				task.wait(1)
				if CROP_TOOL:GetAttribute("IsFull") == true then continue end

				local SpawnPositions = CROP_TOOL[CROP_TOOL.Name].SpawnPositions:GetChildren()
				local RanPos

				local CurrentPos = 0

				repeat
					RanPos = SpawnPositions[math.random(1, #SpawnPositions)]
					CurrentPos += 1
				until not RanPos:FindFirstChildOfClass("Tool") or CurrentPos > #SpawnPositions

				CurrentPos = 0

				local Crop = game.ServerStorage.Regrowables:FindFirstChild(CROP_TOOL.Name):Clone()
				Crop.Parent = RanPos

				for _, part in pairs(Crop:GetDescendants()) do
					if part:IsA("BasePart") and part.Name ~= "FruitGrowingPoint" then
						part.Anchored, part.Transparency = true, 0
					end
				end

				Crop:PivotTo(RanPos.CFrame)

				-- Randomize regrowables normally
				local properties = ScaleRarity.PickRandom(Crop.Name)
				Crop:SetAttribute("SellingPrice", CROP_TOOL:GetAttribute("DEFAULT_VALUE") * properties.Scale)

				if properties.Modifier == "Gold" then
					TurnGold(Crop)
				elseif properties.Modifier == "Rainbow" then
					TurnRainbow(Crop)
				end

				Crop:ScaleTo(properties.Scale)
				HIDE_PARTS(Crop:GetDescendants())

				for _, stage in ipairs(Crop[CROP_TOOL.Name]:GetChildren()) do
					local PARTS_IN_STAGE = stage:GetChildren()
					GROW_PART(PARTS_IN_STAGE, GROWTH_TIME)
				end

				-- Set attributes
				Crop:SetAttribute("Scale", properties.Scale)
				Crop:SetAttribute("Mutation", properties.Modifier)
				Crop:SetAttribute("Rarity", Plants.PlantInfo[Crop.Name].Rarity)

				AddPrompt(CROP_TOOL, 10, Crop)

				local totalCrops = GetPlantNum(CROP_TOOL[CROP_TOOL.Name].SpawnPositions:GetChildren())
				if totalCrops >= 3 then
					CROP_TOOL:SetAttribute("IsFull", true)
					for _, part in pairs(CROP_TOOL[CROP_TOOL.Name].SpawnPositions:GetDescendants()) do
						if part:IsA("BasePart") and part.Name ~= "FruitGrowingPoint" then
							part.Anchored, part.Transparency = true, 0
						end
					end
				end
			end
		else
			-- safety: if no primary part found, give a small fallback distance
			local promptDistance = 10
			AddPrompt(CROP_TOOL, promptDistance)
		end
	end)
end

return GrowthModule
`