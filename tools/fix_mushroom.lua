--[[
	Mushroom_LowPoly_300 수정 스크립트
	- 버섯 기둥(대)이 투명하게 보이는 문제 해제
	- 버섯 갓의 아랫면을 평평하게 만듦 (EditableMesh 사용)

	사용법: Roblox Studio > View > Command Bar 에 전체를 붙여넣고 Enter.
	실행 전 버섯을 복제(Ctrl+D)해 백업해 두세요.
]]

local AssetService = game:GetService("AssetService")
local NAME = "Mushroom_LowPoly_300"
local DOWN_THRESHOLD = -0.5 -- 면 법선 Y가 이 값보다 작으면 아래를 향한 면으로 봄
local BASE_IGNORE = 0.05    -- 메시 높이의 하단 5%(기둥 밑면)는 건드리지 않음

-- 대상 찾기
local target
for _, root in ipairs({ workspace, game:GetService("ReplicatedStorage"), game:GetService("ServerStorage") }) do
	target = (root.Name == NAME and root) or root:FindFirstChild(NAME, true)
	if target then break end
end
assert(target, NAME .. " 를 찾지 못했습니다")

local parts = {}
if target:IsA("BasePart") then table.insert(parts, target) end
for _, d in ipairs(target:GetDescendants()) do
	if d:IsA("BasePart") then table.insert(parts, d) end
end

-- 1) 투명 해제
for _, p in ipairs(parts) do
	p.Transparency = 0
	if p:IsA("MeshPart") then
		-- 노멀이 뒤집힌 면이 뒤에서 안 보여 투명해 보이는 경우 대비
		pcall(function() p.DoubleSided = true end)
	end
	for _, c in ipairs(p:GetDescendants()) do
		if c:IsA("SurfaceAppearance") then
			-- 텍스처 알파 채널 때문에 비치는 경우 대비
			pcall(function() c.AlphaMode = Enum.AlphaMode.Overlay end)
		elseif c:IsA("Decal") then -- Texture 포함
			c.Transparency = 0
		end
	end
	print("[투명 해제]", p:GetFullName(), p.ClassName)
end

-- 2) 갓 아랫면 평평하게
local function flattenUnderside(mp)
	local ok, em = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromUri(mp.MeshId))
	end)
	if not ok then
		warn("[평탄화 실패] EditableMesh 생성 불가:", mp:GetFullName(), em)
		return
	end

	local minY, maxY = math.huge, -math.huge
	for _, v in ipairs(em:GetVertices()) do
		local y = em:GetPosition(v).Y
		minY, maxY = math.min(minY, y), math.max(maxY, y)
	end
	local baseLimit = minY + (maxY - minY) * BASE_IGNORE

	local marked, faces, planeY = {}, {}, math.huge
	for _, f in ipairs(em:GetFaces()) do
		local vs = em:GetFaceVertices(f)
		local a, b, c = em:GetPosition(vs[1]), em:GetPosition(vs[2]), em:GetPosition(vs[3])
		local n = (b - a):Cross(c - a)
		if n.Magnitude > 1e-9 and n.Unit.Y < DOWN_THRESHOLD
			and math.max(a.Y, b.Y, c.Y) > baseLimit then
			table.insert(faces, f)
			for _, v in ipairs(vs) do
				marked[v] = true
				planeY = math.min(planeY, em:GetPosition(v).Y)
			end
		end
	end

	if #faces == 0 then
		print("[평탄화 생략] 아래를 향한 면 없음:", mp:GetFullName())
		return
	end

	-- 아랫면 정점을 갓 가장자리 높이(가장 낮은 지점)로 맞춤
	for v in pairs(marked) do
		local p = em:GetPosition(v)
		em:SetPosition(v, Vector3.new(p.X, planeY, p.Z))
	end
	-- 평평해진 면의 법선을 아래 방향으로 통일 (로우폴리 플랫 셰이딩)
	local down = em:AddNormal(Vector3.new(0, -1, 0))
	for _, f in ipairs(faces) do
		local cnt = #em:GetFaceVertices(f)
		local ns = table.create(cnt, down)
		pcall(function() em:SetFaceNormals(f, ns) end)
	end

	local newPart = AssetService:CreateMeshPartAsync(Content.fromObject(em))
	mp:ApplyMesh(newPart)
	newPart:Destroy()
	print(("[평탄화 완료] %s : 면 %d개, Y=%.3f"):format(mp:GetFullName(), #faces, planeY))
end

for _, p in ipairs(parts) do
	if p:IsA("MeshPart") then flattenUnderside(p) end
end
print("완료")
