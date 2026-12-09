--!strict
-- Geometri murni peta "Lembah Sekte": posisi pulau, jembatan, hutan liar, jalur berkelok, gunung, lubang Realm,
-- daftar operasi Terrain, dan penempatan dekorasi deterministik. Tanpa tipe Roblox (diuji di Lune);
-- `server/World` mengubah hasilnya menjadi Vector3/CFrame/Terrain.

local SeededRandom = require(script.Parent.Util.SeededRandom)
local NestData = require(script.Parent.Data.Nest)
local WorldLayout = require(script.Parent.Data.WorldLayout)

local WorldMath = {}

export type Vec2 = WorldLayout.Vec2
export type Layout = typeof(WorldLayout)

export type Segment = { from: Vec2, to: Vec2, center: Vec2, length: number, angleDeg: number }
export type Hill = { x: number, z: number, radius: number, height: number }
export type Ramp = { x: number, z: number, angleDeg: number }

-- Satu operasi pengisian Terrain. y = pusat vertikal; kind "wedge" memakai rotDeg di sumbu Y.
export type TerrainOp = {
	kind: "block" | "cylinder" | "ball" | "wedge",
	material: string,
	x: number,
	y: number,
	z: number,
	sx: number?,
	sy: number?,
	sz: number?,
	rotDeg: number?,
	height: number?,
	radius: number?,
}

export type Deco = { kind: string, x: number, z: number, rotDeg: number, scale: number }
export type ShrinePlace = {
	id: number,
	name: string,
	minTier: number,
	x: number,
	y: number,
	z: number,
}
export type PlotGrid = {
	cols: number,
	rows: number,
	cell: number,
	slots: { { x: number, z: number } }, -- pusat tiap slot; (0,0) = pusat sel pertama, +x kanan, +z belakang
	bedWidth: number,
	bedDepth: number,
	bedCenterX: number, -- pusat bedeng relatif pusat sel pertama (tetap sama untuk slot yang sudah ada)
	bedCenterZ: number,
}

local function dist(a: Vec2, b: Vec2): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Titik pada lingkaran berpusat (0,0): konvensi (sin a, cos a) x r.
function WorldMath.ringPoint(radius: number, angleDeg: number): Vec2
	local a = math.rad(angleDeg)
	return { x = math.sin(a) * radius, z = math.cos(a) * radius }
end

function WorldMath.distance(a: Vec2, b: Vec2): number
	return dist(a, b)
end

------------------------------------------------------------------ pulau gabungan dan halaman pemain

-- Halaman ke-`index` (1..count) pada kisi: baris demi baris dari utara, kolom dari barat.
function WorldMath.islandCenter(L: Layout, index: number): Vec2
	local cols = #L.islands.columnsX
	local col = (index - 1) % cols + 1
	local row = (index - 1) // cols + 1
	return { x = L.islands.columnsX[col], z = L.islands.rowsZ[row] }
end

-- Arah hadap halaman (= -Z lokal Part Base, sisi spawn): menuju jalan tengah di streetZ.
function WorldMath.islandForward(L: Layout, index: number): Vec2
	local c = WorldMath.islandCenter(L, index)
	return { x = 0, z = if L.islands.streetZ >= c.z then 1 else -1 }
end

-- Koordinat lokal halaman: `out` = +Z lokal Part Base (menjauhi jalan), `side` = +X lokal.
local function islandLocal(L: Layout, index: number, p: Vec2): (number, number)
	local c = WorldMath.islandCenter(L, index)
	local f = WorldMath.islandForward(L, index)
	local ox, oz = -f.x, -f.z
	local dx, dz = p.x - c.x, p.z - c.z
	local out = dx * ox + dz * oz
	local side = dx * oz - dz * ox
	return side, out
end

function WorldMath.pointInIsland(L: Layout, index: number, p: Vec2, margin: number): boolean
	local side, out = islandLocal(L, index, p)
	local half = L.islands.size / 2 + margin
	return math.abs(side) <= half and math.abs(out) <= half
end

function WorldMath.pointInAnyIsland(L: Layout, p: Vec2, margin: number): boolean
	for index = 1, L.islands.count do
		if WorldMath.pointInIsland(L, index, p, margin) then
			return true
		end
	end
	return false
end

-- Keempat sudut bingkai halaman (ukuran size + 2 untuk Rim).
function WorldMath.islandCorners(L: Layout, index: number): { Vec2 }
	local c = WorldMath.islandCenter(L, index)
	local half = L.islands.size / 2 + 1
	local corners = {}
	for _, s in { -1, 1 } do
		for _, o in { -1, 1 } do
			table.insert(corners, { x = c.x + s * half, z = c.z + o * half })
		end
	end
	return corners
end

function WorldMath.pointOnCommons(L: Layout, p: Vec2, margin: number): boolean
	local c = L.islands.commons
	return p.x >= c.minX - margin
		and p.x <= c.maxX + margin
		and p.z >= c.minZ - margin
		and p.z <= c.maxZ + margin
end

function WorldMath.pointInLake(L: Layout, p: Vec2, margin: number): boolean
	local k = L.lake
	return p.x >= k.minX - margin
		and p.x <= k.maxX + margin
		and p.z >= k.minZ - margin
		and p.z <= k.maxZ + margin
end

------------------------------------------------------------------ Tangga Agung

export type Barrier = { x: number, z: number, sx: number, sz: number }

-- Penghalang keliling danau (tampak atas): empat sisi, sisi utara terbelah di tapak Tangga Agung (celah itu
-- ditutup dinding penahan + penghalang tanggul milik tangga).
function WorldMath.lakeBarriers(L: Layout): { Barrier }
	local k = L.lake
	local t = k.barrierThickness
	local gap = L.grandStair.width / 2 + L.grandStair.wallThickness
	local depth = k.maxZ - k.minZ
	local midZ = (k.minZ + k.maxZ) / 2
	return {
		{ x = (k.minX - gap) / 2, z = k.minZ, sx = -gap - k.minX, sz = t },
		{ x = (k.maxX + gap) / 2, z = k.minZ, sx = k.maxX - gap, sz = t },
		{ x = (k.minX + k.maxX) / 2, z = k.maxZ, sx = k.maxX - k.minX, sz = t },
		{ x = k.minX, z = midZ, sx = t, sz = depth + t },
		{ x = k.maxX, z = midZ, sx = t, sz = depth + t },
	}
end

export type StairStep = { z: number, y: number, run: number } -- z = pusat anak tangga, y = puncaknya
export type StairLanding = { z0: number, z1: number, y: number }

-- Anak tangga dari hub (atas) ke pulau (bawah); bordes tengah menyela tiap `stepsPerFlight` anak tangga.
function WorldMath.stairSteps(L: Layout): { StairStep }
	local s = L.grandStair
	local out = {}
	local z, y = s.startZ, L.surfaceY
	for flight = 1, s.flights do
		for _ = 1, s.stepsPerFlight do
			y -= s.stepRise
			table.insert(out, { z = z + s.stepRun / 2, y = y, run = s.stepRun })
			z += s.stepRun
		end
		if flight < s.flights then
			z += s.landingDepth
		end
	end
	return out
end

-- Bordes: [1] = bordes atas di tepi hub, sisanya bordes tengah (di antara dua rangkaian anak tangga).
function WorldMath.stairLandings(L: Layout): { StairLanding }
	local s = L.grandStair
	local out = { { z0 = s.topLandingZ, z1 = s.startZ, y = L.surfaceY } }
	local flightRun = s.stepsPerFlight * s.stepRun
	for flight = 1, s.flights - 1 do
		local z0 = s.startZ + flight * flightRun + (flight - 1) * s.landingDepth
		table.insert(out, {
			z0 = z0,
			z1 = z0 + s.landingDepth,
			y = L.surfaceY - flight * s.stepsPerFlight * s.stepRise,
		})
	end
	return out
end

-- Ujung bawah tangga (Z) dan tinggi dek yang dicapainya.
function WorldMath.stairEnd(L: Layout): { z: number, y: number }
	local s = L.grandStair
	return {
		z = s.startZ + s.flights * s.stepsPerFlight * s.stepRun + (s.flights - 1) * s.landingDepth,
		y = L.surfaceY - s.flights * s.stepsPerFlight * s.stepRise,
	}
end

-- Tapak tangga termasuk dinding samping.
function WorldMath.pointOnStair(L: Layout, p: Vec2, margin: number): boolean
	local s = L.grandStair
	local half = s.width / 2 + s.wallThickness + margin
	return math.abs(p.x) <= half
		and p.z >= s.topLandingZ - margin
		and p.z <= WorldMath.stairEnd(L).z + margin
end

-- Jarak titik ke ruas garis.
local function distToSegment(p: Vec2, a: Vec2, b: Vec2): number
	local abx, abz = b.x - a.x, b.z - a.z
	local len2 = abx * abx + abz * abz
	if len2 == 0 then
		return dist(p, a)
	end
	local t = ((p.x - a.x) * abx + (p.z - a.z) * abz) / len2
	t = math.clamp(t, 0, 1)
	return dist(p, { x = a.x + abx * t, z = a.z + abz * t })
end

function WorldMath.distanceToSegment(p: Vec2, a: Vec2, b: Vec2): number
	return distToSegment(p, a, b)
end

-- Jembatan utara (poros 180) untuk jalan peziarah: dari tepi hub sampai sedikit di luar tepi sungai.
function WorldMath.pilgrimBridge(
	L: Layout
): { from: Vec2, to: Vec2, width: number, angleDeg: number }
	local road = L.pilgrimRoad
	return {
		from = WorldMath.ringPoint(L.hub.radius, road.angleDeg),
		to = WorldMath.ringPoint(L.moat.outerRadius + road.bridgeOvershoot, road.angleDeg),
		width = road.bridgeWidth,
		angleDeg = road.angleDeg,
	}
end

-- Titik sambungan permukaan dek jembatan lengkung, dari tepi hub ke ujung luar (bridgeSegments + 1 titik).
-- Profil parabola: kedua ujung di surfaceY, puncak surfaceY + bridgeRise di tengah bentang.
function WorldMath.bridgeArc(L: Layout): { { x: number, y: number, z: number } }
	local span = WorldMath.pilgrimBridge(L)
	local road = L.pilgrimRoad
	local out = {}
	for i = 0, road.bridgeSegments do
		local t = i / road.bridgeSegments
		table.insert(out, {
			x = lerp(span.from.x, span.to.x, t),
			y = L.surfaceY + road.bridgeRise * 4 * t * (1 - t),
			z = lerp(span.from.z, span.to.z, t),
		})
	end
	return out
end

-- Penyeberangan sungai cincin: jembatan utara dan Tangga Agung (tidak ada yang lain).
function WorldMath.pointOnBridge(L: Layout, p: Vec2, margin: number): boolean
	if WorldMath.pointOnStair(L, p, margin) then
		return true
	end
	local north = WorldMath.pilgrimBridge(L)
	return distToSegment(p, north.from, north.to) <= north.width / 2 + margin
end

------------------------------------------------------------------ sungai cincin

function WorldMath.pointInMoat(L: Layout, p: Vec2, margin: number): boolean
	local r = dist(p, { x = 0, z = 0 })
	return r >= L.moat.innerRadius - margin and r <= L.moat.outerRadius + margin
end

-- Ramp keluar air sungai cincin pada sudut `moat.rampAnglesDeg`, naik ke arah hub.
function WorldMath.moatRamps(L: Layout): { Ramp }
	local ramps = {}
	for _, angle in L.moat.rampAnglesDeg do
		local p = WorldMath.ringPoint(L.moat.rampMidRadius, angle)
		table.insert(ramps, { x = p.x, z = p.z, angleDeg = angle })
	end
	return ramps
end

------------------------------------------------------------------ hutan liar dan jalur

function WorldMath.groveCenter(_L: Layout, grove: WorldLayout.Grove): Vec2
	return { x = grove.x, z = grove.z }
end

function WorldMath.pointInGrove(
	L: Layout,
	grove: WorldLayout.Grove,
	p: Vec2,
	margin: number
): boolean
	local c = WorldMath.groveCenter(L, grove)
	local half = L.groves.padSize / 2 + margin
	return math.abs(p.x - c.x) <= half and math.abs(p.z - c.z) <= half
end

-- Titik akhir jalur: tepi alas hutan liar yang menghadap titik awal.
local function pathEnd(L: Layout, grove: WorldLayout.Grove, start: Vec2): Vec2
	local g = WorldMath.groveCenter(L, grove)
	local d = dist(g, start)
	local half = L.groves.padSize / 2
	return { x = g.x + (start.x - g.x) / d * half, z = g.z + (start.z - g.z) / d * half }
end

-- Titik awal jalur: awal jejak (sarang pertama) atau tepi alas sarang sebelumnya yang menghadap sarang ini.
local function pathStart(L: Layout, grove: WorldLayout.Grove): Vec2
	local index = table.find(L.groves.list, grove)
	assert(index, "grove bukan anggota L.groves.list")
	if index == 1 then
		return L.groves.trailStart
	end
	return pathEnd(L, L.groves.list[index - 1], WorldMath.groveCenter(L, grove))
end

-- Jalur berkelok: awal -> belokan 1 (+offset) -> belokan 2 (-offset) -> akhir.
function WorldMath.nestPath(L: Layout, grove: WorldLayout.Grove): { Vec2 }
	local s = pathStart(L, grove)
	local e = pathEnd(L, grove, s)
	local dx, dz = e.x - s.x, e.z - s.z
	local len = math.sqrt(dx * dx + dz * dz)
	local nx, nz = -dz / len, dx / len -- tegak lurus
	local off = L.paths.bendOffset * grove.bendSign
	local w1 = { x = s.x + dx / 3 + nx * off, z = s.z + dz / 3 + nz * off }
	local w2 = { x = s.x + dx * 2 / 3 - nx * off, z = s.z + dz * 2 / 3 - nz * off }
	return { s, w1, w2, e }
end

function WorldMath.polylineLength(points: { Vec2 }): number
	local total = 0
	for i = 2, #points do
		total += dist(points[i - 1], points[i])
	end
	return total
end

local function segmentsOf(points: { Vec2 }): { Segment }
	local segments = {}
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local dx, dz = b.x - a.x, b.z - a.z
		table.insert(segments, {
			from = a,
			to = b,
			center = { x = (a.x + b.x) / 2, z = (a.z + b.z) / 2 },
			length = math.sqrt(dx * dx + dz * dz),
			angleDeg = math.deg(math.atan2(dx, dz)),
		})
	end
	return segments
end

function WorldMath.pathSegments(L: Layout, grove: WorldLayout.Grove): { Segment }
	return segmentsOf(WorldMath.nestPath(L, grove))
end

-- Bukit batu di sisi luar tiap belokan (dinding alami agar pengejaran mengikuti jalur).
function WorldMath.hillsAlongPath(L: Layout, grove: WorldLayout.Grove): { Hill }
	local points = WorldMath.nestPath(L, grove)
	local s, e = points[1], points[#points]
	local dx, dz = e.x - s.x, e.z - s.z
	local len = math.sqrt(dx * dx + dz * dz)
	local nx, nz = -dz / len, dx / len
	local hills = {}
	local push = L.paths.width / 2 + L.paths.hill.gap + L.paths.hill.radius
	for i = 2, #points - 1 do
		local w = points[i]
		local sign = if (w.x - s.x - dx * (i - 1) / 3) * nx + (w.z - s.z - dz * (i - 1) / 3) * nz
				>= 0
			then 1
			else -1
		table.insert(hills, {
			x = w.x + nx * sign * push,
			z = w.z + nz * sign * push,
			radius = L.paths.hill.radius,
			height = L.paths.hill.height,
		})
	end
	return hills
end

-- Titik lentera di tepi jalur (pecahan panjang 1/(n+1) .. n/(n+1)).
function WorldMath.pathLanterns(L: Layout, grove: WorldLayout.Grove): { Vec2 }
	local points = WorldMath.nestPath(L, grove)
	local total = WorldMath.polylineLength(points)
	local out = {}
	for k = 1, L.paths.lanterns do
		local target = total * k / (L.paths.lanterns + 1)
		local walked = 0
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local segLen = dist(a, b)
			if walked + segLen >= target then
				local t = (target - walked) / segLen
				local dx, dz = (b.x - a.x) / segLen, (b.z - a.z) / segLen
				local side = L.paths.width / 2 + 1.5
				table.insert(
					out,
					{ x = a.x + dx * segLen * t - dz * side, z = a.z + dz * segLen * t + dx * side }
				)
				break
			end
			walked += segLen
		end
	end
	return out
end

-- Rumah penjaga: 8 stud dari gundukan, 55 derajat di samping arah datangnya jalur. Sudut itu menjaga jarak
-- ujung jalur ke rumah ~10,7 stud, sama seperti tata letak cincin lama (jalur dari pulau, rumah menghadap hub).
local HOME_OFFSET = 8
local HOME_SIDE_DEG = 55
function WorldMath.nestHome(L: Layout, grove: WorldLayout.Grove): Vec2
	local c = WorldMath.groveCenter(L, grove)
	local e = pathEnd(L, grove, pathStart(L, grove))
	local d = dist(c, e)
	local ux, uz = (e.x - c.x) / d, (e.z - c.z) / d
	local a = math.rad(HOME_SIDE_DEG) * grove.bendSign
	local rx, rz = ux * math.cos(a) - uz * math.sin(a), ux * math.sin(a) + uz * math.cos(a)
	return { x = c.x + rx * HOME_OFFSET, z = c.z + rz * HOME_OFFSET }
end

-- Kelegaan sebuah titik di alas sarang: jarak ke tepi jalur masuk, jalur keluar (ke sarang berikutnya), dan ke
-- lingkaran patroli penjaga (0,6 x PatrolRadius mengitari rumah, lihat server/Nest.luau).
function WorldMath.nestPropClearance(L: Layout, grove: WorldLayout.Grove, p: Vec2): number
	local index = table.find(L.groves.list, grove)
	assert(index, "grove bukan anggota L.groves.list")
	local patrol = NestData.Guardian.PatrolRadius * 0.6
	local best = math.abs(dist(p, WorldMath.nestHome(L, grove)) - patrol)
	for _, g in { grove, L.groves.list[index + 1] } do
		for _, seg in WorldMath.pathSegments(L, g) do
			best = math.min(best, distToSegment(p, seg.from, seg.to) - L.paths.width / 2)
		end
	end
	return best
end

-- Lampu dan totem sarang: 3 dari 8 titik tepi alas (4 sudut + 4 tengah sisi, offset 10). Totem di titik
-- terlega, lampu di dua berikutnya.
local NEST_PROP_OFFSET = 10
function WorldMath.nestProps(L: Layout, grove: WorldLayout.Grove): { totem: Vec2, lamps: { Vec2 } }
	local c = WorldMath.groveCenter(L, grove)
	local corners = {}
	local spots =
		{ { 1, 1 }, { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	for _, sign in spots do
		local p = { x = c.x + sign[1] * NEST_PROP_OFFSET, z = c.z + sign[2] * NEST_PROP_OFFSET }
		table.insert(corners, { p = p, clearance = WorldMath.nestPropClearance(L, grove, p) })
	end
	table.sort(corners, function(a, b)
		return a.clearance > b.clearance
	end)
	return { totem = corners[1].p, lamps = { corners[2].p, corners[3].p } }
end

function WorldMath.pointOnAnyPath(L: Layout, p: Vec2, margin: number): boolean
	for _, grove in L.groves.list do
		for _, seg in WorldMath.pathSegments(L, grove) do
			if distToSegment(p, seg.from, seg.to) <= L.paths.width / 2 + margin then
				return true
			end
		end
		for _, hill in WorldMath.hillsAlongPath(L, grove) do
			if dist(p, { x = hill.x, z = hill.z }) <= hill.radius + margin then
				return true
			end
		end
	end
	return false
end

------------------------------------------------------------------ gunung dan lubang

-- Tinggi kerucut gunung di titik p (0 di luar alas).
function WorldMath.mountainHeightAt(L: Layout, p: Vec2): number
	local r = dist(p, L.mountain.center)
	if r >= L.mountain.baseRadius then
		return 0
	end
	return L.mountain.height * (1 - r / L.mountain.baseRadius)
end

function WorldMath.puncakCenter(L: Layout): { x: number, y: number, z: number }
	return { x = L.mountain.center.x, y = L.surfaceY + L.mountain.height, z = L.mountain.center.z }
end

-- Batu jejak spiral di permukaan gunung (dekorasi Terrain, 0 instance).
function WorldMath.mountainTrail(L: Layout): { { x: number, y: number, z: number } }
	local out = {}
	local m = L.mountain
	for i = 0, m.trail.stones - 1 do
		local t = i / (m.trail.stones - 1)
		local r = lerp(m.baseRadius - 2, m.puncak.radius + 2, t)
		local a = math.rad(m.trail.startAngleDeg + t * m.trail.turns * 360) -- mulai dari sisi yang menghadap hub
		local p = { x = m.center.x + math.sin(a) * r, z = m.center.z + math.cos(a) * r }
		table.insert(
			out,
			{ x = p.x, y = L.terrainTopY + WorldMath.mountainHeightAt(L, p), z = p.z }
		)
	end
	return out
end

function WorldMath.pointInHollow(L: Layout, p: Vec2, margin: number): boolean
	return dist(p, L.hollow.center) <= L.hollow.wallOuterRadius + margin
end

function WorldMath.pointInMountain(L: Layout, p: Vec2, margin: number): boolean
	return dist(p, L.mountain.center) <= L.mountain.baseRadius + margin
end

-- Segmen penghalang tak terlihat di tepi dalam lubang (poligon pendekatan lingkaran).
function WorldMath.barrierSegments(
	L: Layout
): { { x: number, z: number, angleDeg: number, length: number } }
	local n = L.hollow.barrierSegments
	local r = L.hollow.innerRadius
	local step = 360 / n
	local length = 2 * r * math.sin(math.rad(step / 2)) + 0.5
	local out = {}
	for i = 0, n - 1 do
		local a = i * step + step / 2
		local p = WorldMath.ringPoint(r, a)
		table.insert(out, {
			x = L.hollow.center.x + p.x,
			z = L.hollow.center.z + p.z,
			angleDeg = a,
			length = length,
		})
	end
	return out
end

------------------------------------------------------------------ hub (ruang event)

-- Posisi bangunan hub dari sudut + radius (konvensi ringPoint). Hadap: +Z lokal menuju pusat hub.
function WorldMath.hubBuildingPoint(b: { angleDeg: number, radius: number }): Vec2
	return WorldMath.ringPoint(b.radius, b.angleDeg)
end

function WorldMath.eventLotPoints(L: Layout): { Vec2 }
	local out = {}
	for _, angle in L.hub.eventLots.anglesDeg do
		table.insert(out, WorldMath.ringPoint(L.hub.eventLots.radius, angle))
	end
	return out
end

------------------------------------------------------------------ jalan peziarah dan kuil

function WorldMath.roadSegments(L: Layout): { Segment }
	return segmentsOf(L.pilgrimRoad.points)
end

function WorldMath.pointOnRoad(L: Layout, p: Vec2, margin: number): boolean
	for _, seg in WorldMath.roadSegments(L) do
		if distToSegment(p, seg.from, seg.to) <= L.pilgrimRoad.width / 2 + margin then
			return true
		end
	end
	return false
end

-- Permukaan lereng gunung (undakan Terrain) di titik p: puncak irisan tertinggi yang masih mencakup p.
function WorldMath.mountainSurfaceY(L: Layout, p: Vec2): number
	local m = L.mountain
	local top = L.terrainTopY
	local r = dist(p, m.center)
	local slabH = m.height / m.slabs
	local y = top
	for i = 1, m.slabs do
		if lerp(m.baseRadius, m.puncak.radius, (i - 0.5) / m.slabs) >= r then
			y = top + i * slabH + 0.25 -- irisan setinggi slabH + 0,5 berpusat di tengah: puncak = +0,25
		end
	end
	return y
end

-- Posisi 4 kuil. Kuil bertrailFraction berdiri di undakan gunung pada titik jejak itu.
function WorldMath.shrines(L: Layout): { ShrinePlace }
	local out: { ShrinePlace } = {}
	local m = L.mountain
	for _, shrine in L.pilgrimRoad.shrines do
		local x, z, y
		if shrine.trailFraction then
			local t = shrine.trailFraction
			local r = lerp(m.baseRadius - 2, m.puncak.radius + 2, t)
			local a = math.rad(m.trail.startAngleDeg + t * m.trail.turns * 360)
			x, z = m.center.x + math.sin(a) * r, m.center.z + math.cos(a) * r
			y = WorldMath.mountainSurfaceY(L, { x = x, z = z })
		else
			x, z, y = shrine.x :: number, shrine.z :: number, L.terrainTopY
		end
		table.insert(out, {
			id = shrine.id,
			name = shrine.name,
			minTier = shrine.minTier,
			x = x,
			y = y,
			z = z,
		})
	end
	return out
end

-- "Makin tinggi level, makin jauh dari hub": jarak datar dari pusat hub + tinggi di atas tanah.
function WorldMath.shrineDistance(L: Layout, shrine: ShrinePlace): number
	return dist({ x = shrine.x, z = shrine.z }, { x = 0, z = 0 }) + (shrine.y - L.terrainTopY)
end

function WorldMath.pointInShrine(L: Layout, p: Vec2, margin: number): boolean
	for _, shrine in WorldMath.shrines(L) do
		if dist(p, { x = shrine.x, z = shrine.z }) <= L.pilgrimRoad.shrinePadRadius + margin then
			return true
		end
	end
	return false
end

-- Lentera di sisi jalan tiap `lanternSpacing` stud, bergantian kiri/kanan.
function WorldMath.roadLanterns(L: Layout): { Vec2 }
	local road = L.pilgrimRoad
	local out = {}
	local carry = road.lanternSpacing / 2
	local flip = 1
	for _, seg in WorldMath.roadSegments(L) do
		local dx, dz = (seg.to.x - seg.from.x) / seg.length, (seg.to.z - seg.from.z) / seg.length
		local at = carry
		while at < seg.length do
			local side = (road.width / 2 + 1.5) * flip
			table.insert(
				out,
				{ x = seg.from.x + dx * at - dz * side, z = seg.from.z + dz * at + dx * side }
			)
			flip = -flip
			at += road.lanternSpacing
		end
		carry = at - seg.length
	end
	return out
end

------------------------------------------------------------------ petak (bedeng tunggal)

local PLOT_CELL = 7
local PLOT_BED_MARGIN = 1.5
-- Urutan sel (kolom, baris): dua baris/kolom pertama membentuk 2x2, lalu tiap tahap menambah satu kolom atau
-- satu baris, sehingga slot yang sudah ada TIDAK berpindah saat kapasitas naik (tanaman tetap di tempatnya).
local PLOT_ORDER = {
	{ 1, 1 },
	{ 2, 1 },
	{ 1, 2 },
	{ 2, 2 },
	{ 3, 1 },
	{ 3, 2 },
	{ 1, 3 },
	{ 2, 3 },
	{ 3, 3 },
	{ 4, 1 },
	{ 4, 2 },
	{ 4, 3 },
	{ 1, 4 },
	{ 2, 4 },
	{ 3, 4 },
	{ 4, 4 },
}
local PLOT_STAGES = {
	{ cols = 2, rows = 2, cap = 4 },
	{ cols = 3, rows = 2, cap = 6 },
	{ cols = 3, rows = 3, cap = 9 },
	{ cols = 4, rows = 3, cap = 12 },
	{ cols = 4, rows = 4, cap = 16 },
}
WorldMath.MaxPlots = #PLOT_ORDER
WorldMath.PlotCell = PLOT_CELL

-- Pusat sel pertama pada koordinat lokal pulau (x kanan, z menjauh dari hub): bedeng 4x4 terpusat di (0, plotBedCenterZ).
function WorldMath.plotAnchor(L: Layout): Vec2
	local big = WorldMath.plotGrid(WorldMath.MaxPlots)
	return { x = -big.bedCenterX, z = L.islands.plotBedCenterZ - big.bedCenterZ }
end

-- Bedeng dan slot untuk `capacity` tanaman (dijepit 1..16). Slot berurutan menurut PLOT_ORDER.
function WorldMath.plotGrid(capacity: number): PlotGrid
	local n = math.clamp(math.floor(capacity), 1, #PLOT_ORDER)
	local stage = PLOT_STAGES[#PLOT_STAGES]
	for _, candidate in PLOT_STAGES do
		if n <= candidate.cap then
			stage = candidate
			break
		end
	end
	local slots = {}
	for i = 1, n do
		local cell = PLOT_ORDER[i]
		table.insert(slots, { x = (cell[1] - 1) * PLOT_CELL, z = (cell[2] - 1) * PLOT_CELL })
	end
	return {
		cols = stage.cols,
		rows = stage.rows,
		cell = PLOT_CELL,
		slots = slots,
		bedWidth = stage.cols * PLOT_CELL + 2 * PLOT_BED_MARGIN,
		bedDepth = stage.rows * PLOT_CELL + 2 * PLOT_BED_MARGIN,
		bedCenterX = (stage.cols - 1) * PLOT_CELL / 2,
		bedCenterZ = (stage.rows - 1) * PLOT_CELL / 2,
	}
end

------------------------------------------------------------------ area terpakai

function WorldMath.insideGround(L: Layout, p: Vec2, margin: number): boolean
	local h = L.ground.halfSize - margin
	return math.abs(p.x) <= h and math.abs(p.z) <= h
end

-- Apakah titik dekat sesuatu yang bukan tempat dekorasi (hub, sungai, danau pulau, tangga, jembatan, hutan, jalur, lubang, gunung)?
function WorldMath.isReserved(L: Layout, p: Vec2, margin: number): boolean
	if dist(p, { x = 0, z = 0 }) <= L.hub.radius + margin then
		return true
	end
	if WorldMath.pointInMoat(L, p, margin) then
		return true
	end
	-- Danau mencakup dek pulau gabungan dan semua halaman.
	if WorldMath.pointInLake(L, p, margin) or WorldMath.pointOnBridge(L, p, margin) then
		return true
	end
	for _, grove in L.groves.list do
		if WorldMath.pointInGrove(L, grove, p, margin) then
			return true
		end
	end
	if WorldMath.pointOnAnyPath(L, p, margin) then
		return true
	end
	if WorldMath.pointOnRoad(L, p, margin) or WorldMath.pointInShrine(L, p, margin) then
		return true
	end
	if WorldMath.pointInHollow(L, p, margin) or WorldMath.pointInMountain(L, p, margin) then
		return true
	end
	return false
end

------------------------------------------------------------------ operasi Terrain

function WorldMath.terrainOps(L: Layout): { TerrainOp }
	local ops: { TerrainOp } = {}
	local top = L.terrainTopY
	local function push(op: TerrainOp)
		table.insert(ops, op)
	end

	-- 1. Hamparan tanah.
	local g = L.ground
	push({
		kind = "block",
		material = g.material,
		x = 0,
		y = top - g.depth / 2,
		z = 0,
		sx = g.halfSize * 2,
		sy = g.depth,
		sz = g.halfSize * 2,
	})

	-- 2. Sungai cincin: gali udara, dasar pasir, air, isi kembali pilar hub, ramp.
	local m = L.moat
	local carveH = top - m.floorY
	push({
		kind = "cylinder",
		material = "Air",
		x = 0,
		y = m.floorY + carveH / 2,
		z = 0,
		height = carveH,
		radius = m.outerRadius,
	})
	push({
		kind = "cylinder",
		material = m.floorMaterial,
		x = 0,
		y = m.floorY + 0.5,
		z = 0,
		height = 1,
		radius = m.outerRadius,
	})
	local waterH = m.waterTopY - (m.floorY + 1)
	push({
		kind = "cylinder",
		material = "Water",
		x = 0,
		y = m.floorY + 1 + waterH / 2,
		z = 0,
		height = waterH,
		radius = m.outerRadius,
	})
	push({
		kind = "cylinder",
		material = g.material,
		x = 0,
		y = m.floorY + carveH / 2,
		z = 0,
		height = carveH,
		radius = m.innerRadius,
	})
	local rampRise = top - m.rampBottomY
	for _, ramp in WorldMath.moatRamps(L) do
		push({
			kind = "wedge",
			material = g.material,
			x = ramp.x,
			y = m.rampBottomY + rampRise / 2,
			z = ramp.z,
			sx = m.rampWidth,
			sy = rampRise,
			sz = m.rampRun,
			rotDeg = ramp.angleDeg + 180, -- sisi tinggi (+Z lokal) menghadap hub
		})
	end

	-- 2b. Danau pulau gabungan: gali (sampai di atas permukaan agar tak tersisa tutup), dasar pasir, air.
	local k = L.lake
	local lakeX, lakeZ = (k.minX + k.maxX) / 2, (k.minZ + k.maxZ) / 2
	local lakeSx, lakeSz = k.maxX - k.minX, k.maxZ - k.minZ
	local lakeTop = top + 6
	push({
		kind = "block",
		material = "Air",
		x = lakeX,
		y = (k.floorY + lakeTop) / 2,
		z = lakeZ,
		sx = lakeSx,
		sy = lakeTop - k.floorY,
		sz = lakeSz,
	})
	push({
		kind = "block",
		material = k.floorMaterial,
		x = lakeX,
		y = k.floorY + 0.5,
		z = lakeZ,
		sx = lakeSx,
		sy = 1,
		sz = lakeSz,
	})
	push({
		kind = "block",
		material = "Water",
		x = lakeX,
		y = (k.floorY + 1 + k.waterTopY) / 2,
		z = lakeZ,
		sx = lakeSx,
		sy = k.waterTopY - (k.floorY + 1),
		sz = lakeSz,
	})

	-- 2c. Galian Tangga Agung: lorong udara dari tepi hub sampai danau (memotong pilar hub, sungai, tanggul).
	-- Badan tangga (Part pejal, server/World) mengisi lorong ini.
	local st = L.grandStair
	local cutZ0, cutZ1 = L.hub.radius, k.minZ + 2
	push({
		kind = "block",
		material = "Air",
		x = 0,
		y = (st.baseY + lakeTop) / 2,
		z = (cutZ0 + cutZ1) / 2,
		sx = st.width + 2 * st.wallThickness,
		sy = lakeTop - st.baseY,
		sz = cutZ1 - cutZ0,
	})

	-- Bordes atas bertumpu di lantai hub: kosongkan Terrain di atasnya saja (lantai hub dan pilarnya tetap), supaya
	-- bordes dan kaki paifang tidak tertimbun dan tanah hub melandai ke bordes.
	push({
		kind = "block",
		material = "Air",
		x = 0,
		y = (L.surfaceY + lakeTop) / 2,
		z = (st.topLandingZ + cutZ0) / 2,
		sx = st.width + 2 * st.wallThickness,
		sy = lakeTop - L.surfaceY,
		sz = cutZ0 - st.topLandingZ,
	})

	-- 3. Jalur hutan liar dan bukit.
	for _, grove in L.groves.list do
		for _, seg in WorldMath.pathSegments(L, grove) do
			push({
				kind = "block",
				material = L.paths.material,
				x = seg.center.x,
				y = top - L.paths.thickness / 2 + 0.05,
				z = seg.center.z,
				sx = L.paths.width,
				sy = L.paths.thickness,
				sz = seg.length + L.paths.width,
				rotDeg = seg.angleDeg,
			})
		end
		for _, hill in WorldMath.hillsAlongPath(L, grove) do
			push({
				kind = "ball",
				material = L.paths.hill.material,
				x = hill.x,
				y = top - (hill.radius - hill.height),
				z = hill.z,
				radius = hill.radius,
			})
		end
	end

	-- 3b. Jalan peziarah (balok batu per ruas); alas kuil dipasang paling akhir (setelah gunung menimpa lereng).
	local road = L.pilgrimRoad
	for _, seg in WorldMath.roadSegments(L) do
		push({
			kind = "block",
			material = road.material,
			x = seg.center.x,
			y = top - road.thickness / 2 + 0.05,
			z = seg.center.z,
			sx = road.width,
			sy = road.thickness,
			sz = seg.length + road.width,
			rotDeg = seg.angleDeg,
		})
	end

	-- 4. Gunung: kerucut bertumpuk + platform Puncak + jejak batu.
	local mt = L.mountain
	local slabH = mt.height / mt.slabs
	for i = 1, mt.slabs do
		local yBottom = top + (i - 1) * slabH
		local radius = lerp(mt.baseRadius, mt.puncak.radius, (i - 0.5) / mt.slabs)
		push({
			kind = "cylinder",
			material = if yBottom + slabH / 2 >= top + mt.snowFrom
				then mt.snowMaterial
				else mt.material,
			x = mt.center.x,
			y = yBottom + slabH / 2,
			z = mt.center.z,
			height = slabH + 0.5,
			radius = radius,
		})
	end
	push({
		kind = "cylinder",
		material = mt.snowMaterial,
		x = mt.center.x,
		y = top + mt.height - mt.puncak.platformThickness / 2,
		z = mt.center.z,
		height = mt.puncak.platformThickness,
		radius = mt.puncak.radius,
	})
	for _, stone in WorldMath.mountainTrail(L) do
		push({
			kind = "ball",
			material = mt.trail.material,
			x = stone.x,
			y = stone.y,
			z = stone.z,
			radius = mt.trail.stoneRadius,
		})
	end

	-- 5. Lubang Realm: cincin dinding batu, gali bagian dalam, lantai salju.
	local h = L.hollow
	push({
		kind = "cylinder",
		material = h.wallMaterial,
		x = h.center.x,
		y = top + h.wallHeight / 2,
		z = h.center.z,
		height = h.wallHeight,
		radius = h.wallOuterRadius,
	})
	push({
		kind = "cylinder",
		material = "Air",
		x = h.center.x,
		y = top + h.wallHeight / 2 + 1,
		z = h.center.z,
		height = h.wallHeight + 2,
		radius = h.innerRadius,
	})
	push({
		kind = "cylinder",
		material = h.floorMaterial,
		x = h.center.x,
		y = top - h.floorDepth / 2,
		z = h.center.z,
		height = h.floorDepth,
		radius = h.innerRadius,
	})

	-- 6. Alas kuil (setelah gunung agar kuil di lereng tidak tertimpa irisan batu): udara dikosongkan di atas alas
	-- (dinding irisan berikutnya tidak menimbun kuil), lalu alas batu.
	for _, shrine in WorldMath.shrines(L) do
		push({
			kind = "cylinder",
			material = "Air",
			x = shrine.x,
			y = shrine.y + 0.05 + 5,
			z = shrine.z,
			height = 10,
			radius = road.shrinePadRadius,
		})
		push({
			kind = "cylinder",
			material = road.material,
			x = shrine.x,
			y = shrine.y - 2.5 + 0.05,
			z = shrine.z,
			height = 5,
			radius = road.shrinePadRadius,
		})
	end

	return ops
end

------------------------------------------------------------------ dekorasi

-- Dekorasi tersebar (pohon, batu, bunga) dengan penempatan deterministik dari seed.
function WorldMath.decorations(L: Layout): { Deco }
	local rng = SeededRandom.new(L.decor.seed)
	local out: { Deco } = {}
	-- Jarak antar-dekorasi sejenis dijaga lintas zona (zona sekitar sarang bisa bersinggungan dengan sabuk pohon).
	local placedByKind: { [string]: { Vec2 } } = {}
	local origin = { x = 0, z = 0 }
	local jobs: { { zone: WorldLayout.DecorZone, center: Vec2 } } = {}
	for _, zone in L.decor.zones do
		if zone.aroundGroves then
			for _, grove in L.groves.list do
				table.insert(jobs, { zone = zone, center = WorldMath.groveCenter(L, grove) })
			end
		else
			table.insert(jobs, { zone = zone, center = origin })
		end
	end
	for _, job in jobs do
		local zone, center = job.zone, job.center
		placedByKind[zone.kind] = placedByKind[zone.kind] or {}
		local placed = placedByKind[zone.kind]
		local count = 0
		local attempts = 0
		while count < zone.count and attempts < zone.count * 60 do
			attempts += 1
			local r = lerp(zone.rMin, zone.rMax, rng())
			local a = rng() * 360
			local ring = WorldMath.ringPoint(r, a)
			local p = { x = center.x + ring.x, z = center.z + ring.z }
			if
				WorldMath.isReserved(L, p, L.decor.reserveMargin)
				or not WorldMath.insideGround(L, p, 10)
			then
				continue
			end
			local ok = true
			for _, q in placed do
				if dist(p, q) < zone.minSpacing then
					ok = false
					break
				end
			end
			if not ok then
				continue
			end
			table.insert(placed, p)
			count += 1
			table.insert(out, {
				kind = zone.kind,
				x = p.x,
				z = p.z,
				rotDeg = rng() * 360,
				scale = 0.8 + rng() * 0.5,
			})
		end
	end
	return out
end

-- Dekorasi tetap: gerbang agung (pailou; kind "torii") di ujung hub jembatan utara, lentera jalur sarang dan jalan peziarah. (Hiasan Tangga Agung
-- dibangun bersama tangganya di server/World.)
function WorldMath.fixedDecorations(L: Layout): { Deco }
	local out: { Deco } = {}
	local toriiOffset = 2.5
	local gp = WorldMath.ringPoint(L.hub.radius - toriiOffset, L.pilgrimRoad.angleDeg)
	table.insert(out, {
		kind = "torii",
		x = gp.x,
		z = gp.z,
		rotDeg = L.pilgrimRoad.angleDeg,
		scale = L.torii.grandScale,
	})
	for _, grove in L.groves.list do
		for _, p in WorldMath.pathLanterns(L, grove) do
			table.insert(out, { kind = "lantern", x = p.x, z = p.z, rotDeg = 0, scale = 1 })
		end
	end
	for _, p in WorldMath.roadLanterns(L) do
		table.insert(out, { kind = "lantern", x = p.x, z = p.z, rotDeg = 0, scale = 1 })
	end
	return out
end

-- Perkiraan jumlah Instance dekorasi (untuk menjaga anggaran).
function WorldMath.instanceEstimate(L: Layout, decos: { Deco }, fixed: { Deco }): number
	local total = 0
	for _, list in { decos, fixed } do
		for _, d in list do
			total += L.decor.partsPerKind[d.kind] or 1
		end
	end
	total += L.decor.pavilions * L.decor.partsPerKind.pavilion
	return total
end

return WorldMath
