require 'cairo'

local function rounded_rect(cr, x, y, w, h, r)
    cairo_new_sub_path(cr)
    cairo_arc(cr, x + w - r, y + r, r, -math.pi / 2, 0)
    cairo_arc(cr, x + w - r, y + h - r, r, 0, math.pi / 2)
    cairo_arc(cr, x + r, y + h - r, r, math.pi / 2, math.pi)
    cairo_arc(cr, x + r, y + r, r, math.pi, 3 * math.pi / 2)
    cairo_close_path(cr)
end

local function draw_glass_card(cr, x, y, w, h, r)
    -- Frosted dark glass fill
    rounded_rect(cr, x, y, w, h, r)
    cairo_set_source_rgba(cr, 0.06, 0.07, 0.10, 0.62)
    cairo_fill_preserve(cr)

    -- Apple-style specular glass border (brighter on top, subtle on bottom)
    local pat = cairo_pattern_create_linear(x, y, x, y + h)
    cairo_pattern_add_color_stop_rgba(pat, 0.0, 1.0, 1.0, 1.0, 0.22)
    cairo_pattern_add_color_stop_rgba(pat, 0.4, 1.0, 1.0, 1.0, 0.07)
    cairo_pattern_add_color_stop_rgba(pat, 1.0, 1.0, 1.0, 1.0, 0.04)
    cairo_set_source(cr, pat)
    cairo_set_line_width(cr, 1.2)
    cairo_stroke(cr)
    cairo_pattern_destroy(pat)

    -- Subtle crimson accent bar at top-left
    cairo_set_source_rgba(cr, 1.0, 0.12, 0.18, 0.85)
    cairo_set_line_width(cr, 2.5)
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
    cairo_move_to(cr, x + 20, y + 1.5)
    cairo_line_to(cr, x + 76, y + 1.5)
    cairo_stroke(cr)
end

local function draw_ring(cr, cx, cy, radius, thickness, pct)
    local start_angle = -math.pi / 2
    local end_angle = start_angle + (2 * math.pi * (pct / 100.0))

    -- Track
    cairo_set_line_width(cr, thickness)
    cairo_set_source_rgba(cr, 1.0, 1.0, 1.0, 0.12)
    cairo_arc(cr, cx, cy, radius, 0, 2 * math.pi)
    cairo_stroke(cr)

    -- Glow
    cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
    cairo_set_line_width(cr, thickness + 3)
    cairo_set_source_rgba(cr, 1.0, 0.12, 0.18, 0.25)
    cairo_arc(cr, cx, cy, radius, start_angle, end_angle)
    cairo_stroke(cr)

    -- Crimson active arc
    cairo_set_line_width(cr, thickness)
    cairo_set_source_rgba(cr, 1.0, 0.12, 0.18, 0.95)
    cairo_arc(cr, cx, cy, radius, start_angle, end_angle)
    cairo_stroke(cr)
end

function conky_draw_clock_glass()
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(
        conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height
    )
    local cr = cairo_create(cs)
    draw_glass_card(cr, 2, 2, conky_window.width - 4, conky_window.height - 4, 18)
    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

function conky_draw_status_glass(bat_dev)
    if conky_window == nil then return end
    local cs = cairo_xlib_surface_create(
        conky_window.display, conky_window.drawable,
        conky_window.visual, conky_window.width, conky_window.height
    )
    local cr = cairo_create(cs)
    draw_glass_card(cr, 2, 2, conky_window.width - 4, conky_window.height - 4, 18)

    local pct = 100
    if bat_dev ~= nil and bat_dev ~= "" and bat_dev ~= "NONE" then
        local val = tonumber(conky_parse("${battery_percent " .. bat_dev .. "}"))
        if val ~= nil then pct = val end
    end
    draw_ring(cr, 44, 48, 22, 5, pct)

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end
