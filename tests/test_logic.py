import lupa
from lupa import LuaRuntime
lua = LuaRuntime(unpack_returned_tuples=True)
import os
ADDON=os.environ.get("SC_ADDON_DIR", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "addon", "ShadowCoach")).rstrip("/")+"/"
lua.execute("""
ns = {}
function load(path)
  local f = assert(loadfile(path))
  return f('ShadowCoach', ns)
end
""")
for f in ["Spells","TTD","Rotation"]:
    lua.execute(f'load("{ADDON}{f}.lua")')

res = lua.execute("""
local R, T = ns.Rotation, ns.TTD
local function base(over)
  local s = { now=100, mode="single", inCombat=true, targetValid=true, hp=1, mana=0.8, inGroup=false,
    shadowform=true, opts=ns.Defaults, cdEnd={}, cd={}, dur={}, castTime={MB=1.5},
    known={SWP=true,DP=true,MB=true,SWD=true,MF=true,VE=true,SF=true,SMITE=true,SHOOT=true},
    target={guid="A",name="Wolf"}, others={}, veExp=0 }
  for k,v in pairs(over or {}) do s[k]=v end
  return s
end
local out = {}
local function rec(name, s, tp) local r = R.Recommend(s, tp or s.now); out[#out+1]=name..": "..tostring(r and r.key)..(r and r.unit and ("@"..r.unit.name) or "") end

-- 1 single target flow
rec("precast", base({inCombat=false}))
rec("no dots", base())
local s = base(); s.target.swpExp = 120
rec("swp up -> DP", s)
s.target.dpExp = 130
rec("dots up -> MB", s)
s.cdEnd.MB = 108
rec("MB on cd, healthy target -> NOT SWD (MF)", s)
s.cdEnd.SWD = 112
rec("all cd -> MF", s)
s.target.swpExp = 101.5
rec("swp 1.5s left -> NOT SWP (expired only)", s)
s.target.swpExp = 99.5
rec("swp expired 0.5s ago (grace) -> NOT SWP", s)
s.target.swpExp = 97
rec("swp expired 3s ago -> SWP", s)
-- short ttd
local s2 = base(); s2.target.ttd = 4
rec("ttd4 -> MB", s2)
s2.cdEnd.MB = 110
rec("ttd4 but healthy, MB cd -> NOT SWD", s2)
local k1 = base(); k1.target.swpExp=120; k1.target.dpExp=130; k1.cdEnd.MB=110
k1.target.hpFrac=0.15; k1.target.ttd=3
rec("15% hp dying -> SWD", k1)
local k2 = base(); k2.target.swpExp=120; k2.target.dpExp=130; k2.cdEnd.MB=110
k2.target.hpFrac=0.60
rec("60% hp -> NOT SWD", k2)
local k3 = base({swdDmg=1000}); k3.target.swpExp=120; k3.target.dpExp=130; k3.cdEnd.MB=110
k3.target.hpAbs=800; k3.target.hpFrac=0.9
rec("abs hp 800 vs dmg 1000 -> SWD", k3)
k3.target.hpAbs=2000
rec("abs hp 2000 vs dmg 1000 -> NOT SWD", k3)
-- regression 1.2.0: 15% health but a long time to die (or unknown) must still allow SWD
local k4 = base(); k4.target.swpExp=120; k4.target.dpExp=130; k4.cdEnd.MB=110
k4.target.hpFrac=0.15; k4.target.ttd=30
rec("15% hp, ttd 30 -> SWD (no ttd gate)", k4)
k4.target.ttd=nil
rec("15% hp, ttd unknown -> SWD", k4)
-- regression 1.2.0: safety margin: 950 hp vs 1000 dmg is inside the 10% margin -> NOT SWD
k3.target.hpAbs=950
rec("abs hp 950 vs dmg 1000 (10% margin) -> NOT SWD", k3)
k3.target.hpAbs=900
rec("abs hp 900 vs dmg 1000 -> SWD", k3)
-- regression 1.2.0: Pain with 7s left is never refreshed (threshold is 3s)
local k5 = base(); k5.target.swpExp=107; k5.target.dpExp=130
rec("SWP 7s left -> NOT SWP", k5)
-- low hp skips death
local s3 = base({hp=0.2}); s3.target.swpExp=120; s3.target.dpExp=130; s3.cdEnd.MB=110
rec("low hp skip SWD -> MF", s3)
-- low mana
rec("low mana", base({mana=0.05}))
-- shadowform missing
rec("shadowform off must NOT enter rotation", base({shadowform=false}))
-- buff reminder no target
rec("buff", base({targetValid=false, inCombat=false, buffMissing={{key="FORT",text="Fort missing on you"}}}))
-- ready lookahead: MB ready by tp
local s4 = base(); s4.target.swpExp=120; s4.target.dpExp=130; s4.cdEnd.MB=100.5
rec("MB ready within GCD", s4, 101.5)

-- 2 cleave
local c = base({mode="cleave"}); c.target.swpExp=120; c.target.dpExp=130; c.target.ttd=30
c.others = { {guid="B",name="Bat",ttd=20}, {guid="C",name="Cat",ttd=6} }
rec("cleave swp on other", c)
c.others[1].swpExp=120; c.others[2].swpExp=120
c.target.dpExp=nil
rec("cleave DP soonest dying", c)
c.others[2].dpExp = 130
rec("cleave DP next", c)
-- max dots
local c2 = base({mode="cleave"}); c2.target.swpExp=120; c2.target.dpExp=130
c2.opts = setmetatable({cleaveMaxDots=1}, {__index=ns.Defaults})
c2.others={{guid="B",name="Bat"}}
rec("cleave maxdots=1", c2)

-- 3 queue
local q = R.Queue(base(), 100, 4)
local qs = {}
for i,r in ipairs(q) do qs[#qs+1]=r.key end
out[#out+1] = "queue: "..table.concat(qs, ",")

-- 4 TTD
T.Reset()
for i=0,10 do T.Sample("X", 1 - 0.05*i*0.5, 100+i*0.5) end -- 5%/s ... 
local est = T.Estimate("X")
out[#out+1] = string.format("ttd est %.2f (frac %.2f)", est, 1-0.05*10*0.5)
T.Reset()
for i=0,8 do T.Sample("Y", 1.0, 100+i*0.5) end
out[#out+1] = "ttd flat: "..tostring(T.Estimate("Y"))
return table.concat(out, "\\n")
""")
print(res)
