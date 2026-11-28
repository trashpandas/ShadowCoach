-- ShadowCoach: time-to-die estimator.
-- Samples each mob's health fraction over a sliding window and fits a straight
-- line. The slope includes ALL damage on the mob (your DoT ticks, your direct
-- spells, and your group's), which is exactly what decides whether a DoT will
-- get its value. Pure maths: no game API calls in this file.
local ADDON, ns = ...
local T = {}
ns.TTD = T

local WINDOW = 10      -- seconds of history kept
local MIN_SPAN = 1.5   -- need at least this much history before estimating
local MIN_SAMPLES = 3
local MAX_SAMPLES = 60
local MIN_INTERVAL = 0.2
local data = {}

-- Forget all health samples for every unit.
function T.Reset()
  data = {}
end

-- Record a health sample; used to estimate time to die from how fast health falls. Needs readable
-- health.
function T.Sample(guid, frac, now)
  if not guid or not frac then return end
  local d = data[guid]
  if not d then
    d = { t = {}, f = {}, n = 0, seen = now }
    data[guid] = d
  end
  d.seen = now
  if d.n > 0 and (now - d.t[d.n]) < MIN_INTERVAL then return end
  -- health jumped up: heal / reset / new mob on a reused token -> start over
  if d.n > 0 and frac > d.f[d.n] + 0.05 then
    d.t, d.f, d.n = {}, {}, 0
  end
  d.n = d.n + 1
  d.t[d.n] = now
  d.f[d.n] = frac
  while d.n > MAX_SAMPLES or (d.n > 1 and (now - d.t[1]) > WINDOW) do
    table.remove(d.t, 1)
    table.remove(d.f, 1)
    d.n = d.n - 1
  end
end

-- Seconds until death, or nil when unknown / not losing health.
function T.Estimate(guid)
  local d = data[guid]
  if not d or d.n < MIN_SAMPLES then return nil end
  if d.f[d.n] <= 0 then return 0 end
  local span = d.t[d.n] - d.t[1]
  if span < MIN_SPAN then return nil end
  -- least squares slope of fraction vs time
  local n, st, sf, stt, stf = d.n, 0, 0, 0, 0
  local t0 = d.t[1]
  for i = 1, n do
    local x, y = d.t[i] - t0, d.f[i]
    st, sf, stt, stf = st + x, sf + y, stt + x * x, stf + x * y
  end
  local denom = n * stt - st * st
  if denom <= 0 then return nil end
  local slope = (n * stf - st * sf) / denom   -- fraction per second
  if slope >= -0.0005 then return nil end      -- effectively not dropping
  local ttd = d.f[d.n] / (-slope)
  if ttd < 0 then ttd = 0 end
  return ttd
end

-- Drop samples for units not seen in the last 30 seconds.
function T.Prune(now)
  for guid, d in pairs(data) do
    if now - d.seen > 30 then data[guid] = nil end
  end
end
