require 'cairo'
require 'cairo_xlib'
local PI = math.pi
local H = { cpu = {}, ram = {}, gpu = {}, dn = {}, up = {} }
local tick, cache = 0, {}
local function push(t, v) t[#t+1] = v; if #t > 60 then table.remove(t, 1) end end
local function sh(c) local p = io.popen(c); if not p then return "" end local s = p:read("*a") or ""; p:close(); return s end
local function rd(p) local f = io.open(p); if not f then return nil end local s = f:read("*a"); f:close(); return s end
local function rr(cr, x, y, w, h, r)
  cairo_new_sub_path(cr)
  cairo_arc(cr, x+w-r, y+r, r, -PI/2, 0); cairo_arc(cr, x+w-r, y+h-r, r, 0, PI/2)
  cairo_arc(cr, x+r, y+h-r, r, PI/2, PI); cairo_arc(cr, x+r, y+r, r, PI, 3*PI/2)
  cairo_close_path(cr)
end
local function card(cr, x, y, w, h)
  -- Simple borderless layout (no glass window boxes)
end
local function text(cr, s, x, y, size, r, g, b, a, bold, align, font)
  cairo_select_font_face(cr, font or "Inter", CAIRO_FONT_SLANT_NORMAL, bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
  cairo_set_font_size(cr, size)
  local e = cairo_text_extents_t:create(); tolua.takeownership(e)
  cairo_text_extents(cr, s, e)
  local w = e.x_advance
  if align == "r" then x = x - w elseif align == "c" then x = x - w/2 end
  cairo_set_source_rgba(cr, r, g, b, a); cairo_move_to(cr, x, y); cairo_show_text(cr, s)
  return w
end
local function spark(cr, t, x, y, w, h, mx)
  if #t < 2 then return end
  cairo_set_line_width(cr, 2); cairo_set_source_rgba(cr, 1, 0.118, 0.176, 1)
  for i, v in ipairs(t) do
    local px, py = x + (i-1)*w/59, y + h - math.min(v/mx, 1)*h
    if i == 1 then cairo_move_to(cr, px, py) else cairo_line_to(cr, px, py) end
  end
  cairo_stroke(cr)
end
local function with_cr(fn)
  if conky_window == nil then return end
  local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable, conky_window.visual, conky_window.width, conky_window.height)
  local cr = cairo_create(cs); fn(cr); cairo_destroy(cr); cairo_surface_destroy(cs)
end
local function bat()
  if not cache.bat then cache.bat = sh("ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1"):gsub("%s+", "") end
  if cache.bat == "" then return nil end
  local c = tonumber((rd(cache.bat.."/capacity") or ""):match("%d+"))
  local s = (rd(cache.bat.."/status") or "Unknown"):gsub("%s+", "")
  return c, s
end
local function iface()
  if not cache.if_ then
    if rd("/sys/class/net/wlp2s0/operstate") then cache.if_ = "wlp2s0"
    else cache.if_ = sh("ip route show default 2>/dev/null | awk '{print $5; exit}'"):gsub("%s+", "")
      if cache.if_ == "" then cache.if_ = sh("ls /sys/class/net | grep -v lo | head -1"):gsub("%s+", "") end end
  end
  return cache.if_
end
local function gpu()
  local n = tonumber(sh("nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null"):match("%d+"))
  if n then return n end
  return tonumber(sh("cat /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -1"):match("%d+")) or 0
end
local function fmt(b) if b > 1048576 then return string.format("%.1f MB/s", b/1048576) end return string.format("%.0f KB/s", b/1024) end
local prev
local function netspeed()
  local i = iface(); local s = rd("/proc/net/dev") or ""
  local pat = i:gsub("%-", "%%-") .. ":%s*(%d+)" .. string.rep("%s+%d+", 7) .. "%s+(%d+)"
  local rx, tx = s:match(pat); rx, tx = tonumber(rx), tonumber(tx)
  if not rx then return 0, 0 end
  local d, u = 0, 0
  if prev then d, u = rx - prev[1], tx - prev[2] end
  prev = { rx, tx }; return math.max(d, 0), math.max(u, 0)
end

function conky_left()
  with_cr(function(cr)
    tick = tick + 1
    local cpu = tonumber(conky_parse("${cpu cpu0}")) or 0
    local ram = tonumber(conky_parse("${memperc}")) or 0
    if tick % 3 == 1 then cache.gpu = gpu() end
    push(H.cpu, cpu); push(H.ram, ram); push(H.gpu, cache.gpu or 0)
    card(cr, 0, 0, 640, 330)
    local w = text(cr, os.date("%H"), 36, 200, 170, 1, 1, 1, 1, true)
    text(cr, os.date("%M"), 36 + w + 6, 200, 170, 1, 0.118, 0.176, 1, true)
    text(cr, os.date("%A, %d %B"):upper(), 40, 245, 24, 1, 1, 1, 0.85, false)
    cairo_rectangle(cr, 40, 268, 120, 4); cairo_set_source_rgba(cr, 1, 0.118, 0.176, 1); cairo_fill(cr)
    card(cr, 0, 350, 640, 250)
    local rows = { { "CPU", H.cpu, cpu }, { "RAM", H.ram, ram }, { "GPU", H.gpu, cache.gpu or 0 } }
    for i, r in ipairs(rows) do
      local y = 350 + 28 + (i-1)*72
      text(cr, r[1], 30, y + 34, 16, 1, 1, 1, 0.8, true)
      spark(cr, r[2], 110, y, 400, 48, 100)
      text(cr, string.format("%d%%", r[3]), 610, y + 34, 22, 1, 1, 1, 1, true, "r")
    end
    card(cr, 0, 620, 640, 160)
    text(cr, "QUICK ACCESS", 30, 656, 13, 1, 0.118, 0.176, 1, true)
    local q = { { ">_", "Terminal" }, { "▤", "Files" }, { "◉", "Browser" }, { "</>", "Code" } }
    for i, it in ipairs(q) do
      local x = 30 + (i-1)*150
      rr(cr, x, 672, 130, 90, 16); cairo_set_source_rgba(cr, 1, 1, 1, 0.07); cairo_fill(cr)
      text(cr, it[1], x + 65, 716, 28, 1, 1, 1, 1, true, "c", "DejaVu Sans")
      text(cr, it[2], x + 65, 746, 13, 1, 1, 1, 0.7, false, "c")
    end
  end)
end

local mc = { t = "", a = "", s = "", p = 0 }
function conky_right()
  with_cr(function(cr)
    tick = tick + 1
    -- battery
    card(cr, 0, 0, 360, 250)
    local c, st = bat(); local cx, cy, rad = 95, 125, 60
    cairo_set_source_rgba(cr, 1, 1, 1, 0.10); cairo_set_line_width(cr, 12); cairo_arc(cr, cx, cy, rad, 0, 2*PI); cairo_stroke(cr)
    if c then
      for _, g in ipairs({ { 26, 0.10 }, { 18, 0.18 }, { 12, 1 } }) do
        cairo_set_source_rgba(cr, 1, 0.118, 0.176, g[2]); cairo_set_line_width(cr, g[1]); cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
        cairo_arc(cr, cx, cy, rad, -PI/2, -PI/2 + 2*PI*c/100); cairo_stroke(cr)
      end
      -- Crisp Cairo lightning/battery icon inside ring
      cairo_set_source_rgba(cr, 1, 0.118, 0.176, 1)
      cairo_move_to(cr, cx + 3, cy - 28)
      cairo_line_to(cr, cx - 8, cy - 11)
      cairo_line_to(cr, cx - 1, cy - 11)
      cairo_line_to(cr, cx - 4, cy + 2)
      cairo_line_to(cr, cx + 8, cy - 14)
      cairo_line_to(cr, cx + 1, cy - 14)
      cairo_close_path(cr)
      cairo_fill(cr)
      text(cr, c .. "%", cx, cy + 24, 22, 1, 1, 1, 1, true, "c")
    else text(cr, "AC", cx, cy + 9, 28, 1, 1, 1, 1, true, "c") end
    text(cr, "BATTERY", 190, 100, 13, 1, 0.118, 0.176, 1, true)
    text(cr, (st or "Plugged in"), 190, 135, 22, 1, 1, 1, 1, true)
    text(cr, c and (c .. "% remaining") or "No battery found", 190, 162, 14, 1, 1, 1, 0.65, false)
    -- network
    local d, u = netspeed(); push(H.dn, d); push(H.up, u)
    card(cr, 0, 270, 360, 250)
    text(cr, "NETWORK  " .. iface(), 26, 306, 13, 1, 0.118, 0.176, 1, true)
    text(cr, "▼ " .. fmt(d), 26, 342, 20, 1, 1, 1, 1, true, "l", "DejaVu Sans")
    text(cr, "▲ " .. fmt(u), 334, 342, 20, 1, 1, 1, 0.75, true, "r", "DejaVu Sans")
    local mx = 10240; for _, v in ipairs(H.dn) do mx = math.max(mx, v) end; for _, v in ipairs(H.up) do mx = math.max(mx, v) end
    spark(cr, H.dn, 26, 370, 308, 120, mx)
    cairo_set_source_rgba(cr, 1, 1, 1, 0.6); cairo_set_line_width(cr, 1.5)
    for i, v in ipairs(H.up) do
      local px, py = 26 + (i-1)*308/59, 490 - math.min(v/mx, 1)*120
      if i == 1 then cairo_move_to(cr, px, py) else cairo_line_to(cr, px, py) end
    end
    cairo_stroke(cr)
    -- media
    card(cr, 0, 540, 360, 240)
    if tick % 2 == 0 then
      mc.s = sh("playerctl status 2>/dev/null"):gsub("%s+$", "")
      mc.t = sh("playerctl metadata title 2>/dev/null"):gsub("%s+$", "")
      mc.a = sh("playerctl metadata artist 2>/dev/null"):gsub("%s+$", "")
      local pos = tonumber(sh("playerctl position 2>/dev/null")) or 0
      local len = (tonumber(sh("playerctl metadata mpris:length 2>/dev/null")) or 0) / 1e6
      mc.p = len > 0 and math.min(pos/len, 1) or 0
    end
    text(cr, "NOW PLAYING", 26, 576, 13, 1, 0.118, 0.176, 1, true)
    local title = mc.t ~= "" and mc.t or "Nothing playing"
    if #title > 26 then title = title:sub(1, 25) .. "…" end
    text(cr, title, 26, 626, 21, 1, 1, 1, 1, true)
    text(cr, mc.a ~= "" and mc.a or "playerctl", 26, 654, 15, 1, 1, 1, 0.65, false)
    rr(cr, 26, 684, 308, 5, 2.5); cairo_set_source_rgba(cr, 1, 1, 1, 0.15); cairo_fill(cr)
    rr(cr, 26, 684, math.max(308*mc.p, 5), 5, 2.5); cairo_set_source_rgba(cr, 1, 0.118, 0.176, 1); cairo_fill(cr)
    text(cr, "◀◀", 110, 745, 24, 1, 1, 1, 0.9, false, "c", "DejaVu Sans")
    text(cr, mc.s == "Playing" and "❚❚" or "▶", 180, 745, 28, 1, 0.118, 0.176, 1, true, "c", "DejaVu Sans")
    text(cr, "▶▶", 250, 745, 24, 1, 1, 1, 0.9, false, "c", "DejaVu Sans")
  end)
end
