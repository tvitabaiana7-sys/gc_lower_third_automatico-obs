obs = obslua

-- One Browser Source containing the whole lower third; no separate text sources.
local SOURCE_NAME = "GC Lower Third Automático"
local SCAN_MS = 500
local STOP_CONFIRM_SEC = 2.0
local WIDTH, HEIGHT, FPS = 1920, 1080, 30
local SHOW_SEC, HIDE_SEC, MOVE_MS, EXIT_DIRECTION = 8, 292, 800, "left"
local elapsed, last_scan, last_seen_playing = 0.0, 0.0, 0.0
local current_title = nil
local browser = nil
local last_url = nil

local function html_escape(s)
    s = s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
    s = s:gsub('"', "&quot;"):gsub("'", "&#39;")
    return s
end

local function url_encode(s)
    return (s:gsub("([^%w%-_%.~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end))
end

local function clean_title(path)
    if path == nil or path == "" then return nil end
    path = path:gsub("\\", "/"):gsub("%?.*$", "")
    local name = path:match("([^/]+)$") or path
    name = name:gsub("%.[^%.]+$", ""):gsub("[_]+", " ")
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    return name ~= "" and name or nil
end

local function html_for(title)
    local safe = html_escape(title or "")
    if not title then
        return '<!doctype html><html><body style="margin:0;background:transparent"></body></html>'
    end
    return '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><style>' ..
        '*{box-sizing:border-box}html,body{margin:0;width:100%;height:100%;overflow:hidden;background:transparent;font-family:Arial,Helvetica,sans-serif}' ..
        '.wrap{position:absolute;left:8%;bottom:11%;display:flex;flex-direction:column;align-items:flex-start;gap:7px;transform:translateX(-130%);opacity:0}' ..
        '.wrap.on{transform:translateX(0);opacity:1}.wrap.off-left{transform:translateX(-130%);opacity:0}.wrap.off-right{transform:translateX(130vw);opacity:0}' ..
        '.label{font-size:32px;line-height:1.08;font-weight:800;letter-spacing:.6px;color:#00ff00;text-shadow:2px 2px 4px #000}' ..
        '.title{font-size:44px;line-height:1.12;font-weight:700;color:#fff;text-shadow:2px 2px 5px #000}' ..
        '</style></head><body><div id="gc" class="wrap"><div class="label">VOCÊ ESTÁ ASSISTINDO</div><div class="title">' .. safe .. '</div></div>' ..
        '<script>const box=document.getElementById("gc");const showMs=' .. tostring(SHOW_SEC*1000) .. ';const hideMs=' .. tostring(HIDE_SEC*1000) .. ';const moveMs=' .. tostring(MOVE_MS) .. ';const exitSide="' .. EXIT_DIRECTION .. '";function animate(from,to,fromOpacity,toOpacity){box.getAnimations().forEach(a=>a.cancel());return box.animate([{transform:from,opacity:fromOpacity},{transform:to,opacity:toOpacity}],{duration:moveMs,easing:"cubic-bezier(.22,.8,.25,1)",fill:"forwards"}).finished}function show(){box.className="wrap";box.style.transform="translateX(-130%)";box.style.opacity="0";requestAnimationFrame(()=>animate("translateX(-130%)","translateX(0)",0,1).then(()=>setTimeout(()=>{const out=exitSide==="right"?"translateX(130vw)":"translateX(-130%)";animate("translateX(0)",out,1,0).then(()=>setTimeout(show,hideMs))},showMs)))}show();</script></body></html>'
end

local function make_url(title)
    return "data:text/html;charset=utf-8," .. url_encode(html_for(title))
end

local function current_scene()
    local scene_source = obs.obs_frontend_get_current_scene()
    if scene_source == nil then return nil, nil end
    return scene_source, obs.obs_scene_from_source(scene_source)
end

local function remove_old_gc_items(scene)
    if scene == nil then return end
    local items = obs.obs_scene_enum_items(scene)
    if items == nil then return end
    local refs = {}
    for _, item in pairs(items) do
        obs.obs_sceneitem_addref(item)
        refs[#refs+1] = item
    end
    obs.sceneitem_list_release(items)
    for _, item in ipairs(refs) do
        local src = obs.obs_sceneitem_get_source(item)
        local name = src and obs.obs_source_get_name(src) or ""
        if name == "GC Auto - Chamada" or name:match("^GC Auto %- Chamada %d+$") or
           name == "GC Auto - Título" or name:match("^GC Auto %- Título %d+$") or
           name == "GC Auto - Traço" or name:match("^GC Auto %- Traço %d+$") or
           name == "GC Automático" or name:match("^GC Automático %d+$") then
            obs.obs_sceneitem_remove(item)
        end
        obs.obs_sceneitem_release(item)
    end
end

local function ensure_browser()
    local scene_source, scene = current_scene()
    if scene == nil then
        if scene_source then obs.obs_source_release(scene_source) end
        return false
    end

    remove_old_gc_items(scene)
    if browser == nil then browser = obs.obs_get_source_by_name(SOURCE_NAME) end
    if browser == nil then
        local settings = obs.obs_data_create()
        obs.obs_data_set_string(settings, "url", "about:blank")
        obs.obs_data_set_int(settings, "width", WIDTH)
        obs.obs_data_set_int(settings, "height", HEIGHT)
        obs.obs_data_set_int(settings, "fps", FPS)
        obs.obs_data_set_bool(settings, "is_local_file", false)
        obs.obs_data_set_bool(settings, "shutdown", false)
        browser = obs.obs_source_create("browser_source", SOURCE_NAME, settings, nil)
        obs.obs_data_release(settings)
    end

    if browser ~= nil and obs.obs_scene_find_source_recursive(scene, SOURCE_NAME) == nil then
        local item = obs.obs_scene_add(scene, browser)
        if item ~= nil then
            local pos = obs.vec2(); pos.x=0; pos.y=0
            obs.obs_sceneitem_set_pos(item, pos)
        end
    end
    obs.obs_source_release(scene_source)
    return browser ~= nil
end

local function set_title(title)
    if not ensure_browser() then return end
    local url = make_url(title)
    if url == last_url then return end
    local settings = obs.obs_source_get_settings(browser)
    obs.obs_data_set_string(settings, "url", url)
    obs.obs_data_set_int(settings, "width", WIDTH)
    obs.obs_data_set_int(settings, "height", HEIGHT)
    obs.obs_data_set_int(settings, "fps", FPS)
    obs.obs_source_update(browser, settings)
    obs.obs_data_release(settings)
    last_url = url
end

local function get_playing_vlc_title()
    local all = obs.obs_enum_sources()
    local found = nil
    if all ~= nil then
        for _, src in ipairs(all) do
            if obs.obs_source_get_id(src) == "vlc_source" and
               obs.obs_source_media_get_state(src) == obs.OBS_MEDIA_STATE_PLAYING then
                local settings = obs.obs_source_get_settings(src)
                local playlist = obs.obs_data_get_array(settings, "playlist")
                if playlist ~= nil and obs.obs_data_array_count(playlist) > 0 then
                    local item = obs.obs_data_array_item(playlist, 0)
                    if item ~= nil then
                        found = clean_title(obs.obs_data_get_string(item, "value"))
                        obs.obs_data_release(item)
                    end
                end
                if playlist ~= nil then obs.obs_data_array_release(playlist) end
                obs.obs_data_release(settings)
                if found ~= nil then break end
            end
        end
        obs.source_list_release(all)
    end
    return found
end

local function tick()
    elapsed = elapsed + SCAN_MS / 1000.0
    if elapsed - last_scan < SCAN_MS / 1000.0 then return end
    last_scan = elapsed
    local found = get_playing_vlc_title()
    if found ~= nil then
        last_seen_playing = elapsed
        if found ~= current_title then
            current_title = found
            last_url = nil
            set_title(current_title)
        end
    elseif current_title ~= nil and elapsed - last_seen_playing >= STOP_CONFIRM_SEC then
        current_title = nil
        last_url = nil
        set_title(nil)
    end
end

function script_description()
    return "Lower third animado em Browser Source. A duração em ms é aplicada diretamente à animação de entrada e saída; ajuste os tempos e escolha a direção da saída."
end

function script_properties()
    local props = obs.obs_properties_create()
    obs.obs_properties_add_int(props, "show_sec", "Tempo na tela (segundos)", 1, 300, 1)
    obs.obs_properties_add_int(props, "hide_sec", "Tempo fora da tela (segundos)", 1, 7200, 1)
    obs.obs_properties_add_int(props, "move_ms", "Duração da entrada e saída (ms)", 100, 10000, 100)
    local direction = obs.obs_properties_add_list(props, "exit_direction", "Direção da saída", obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
    obs.obs_property_list_add_string(direction, "Esquerda", "left")
    obs.obs_property_list_add_string(direction, "Direita", "right")
    obs.obs_properties_add_int(props, "width", "Largura do canvas (px)", 640, 7680, 100)
    obs.obs_properties_add_int(props, "height", "Altura do canvas (px)", 360, 4320, 100)
    return props
end

function script_defaults(settings)
    obs.obs_data_set_default_int(settings, "show_sec", 8)
    obs.obs_data_set_default_int(settings, "hide_sec", 292)
    obs.obs_data_set_default_int(settings, "move_ms", 800)
    obs.obs_data_set_default_string(settings, "exit_direction", "left")
    obs.obs_data_set_default_int(settings, "width", 1920)
    obs.obs_data_set_default_int(settings, "height", 1080)
end

function script_update(settings)
    SHOW_SEC = obs.obs_data_get_int(settings, "show_sec")
    HIDE_SEC = obs.obs_data_get_int(settings, "hide_sec")
    MOVE_MS = obs.obs_data_get_int(settings, "move_ms")
    EXIT_DIRECTION = obs.obs_data_get_string(settings, "exit_direction")
    WIDTH = obs.obs_data_get_int(settings, "width")
    HEIGHT = obs.obs_data_get_int(settings, "height")
    if SHOW_SEC < 1 then SHOW_SEC = 8 end
    if HIDE_SEC < 1 then HIDE_SEC = 292 end
    if MOVE_MS < 100 then MOVE_MS = 800 end
    if MOVE_MS > 10000 then MOVE_MS = 10000 end
    if EXIT_DIRECTION ~= "right" then EXIT_DIRECTION = "left" end
    if WIDTH < 640 then WIDTH = 1920 end
    if HEIGHT < 360 then HEIGHT = 1080 end
    last_url = nil
    ensure_browser()
    if current_title ~= nil then set_title(current_title) end
end

function script_load(settings)
    SHOW_SEC = obs.obs_data_get_int(settings, "show_sec")
    HIDE_SEC = obs.obs_data_get_int(settings, "hide_sec")
    MOVE_MS = obs.obs_data_get_int(settings, "move_ms")
    EXIT_DIRECTION = obs.obs_data_get_string(settings, "exit_direction")
    WIDTH = obs.obs_data_get_int(settings, "width")
    HEIGHT = obs.obs_data_get_int(settings, "height")
    if SHOW_SEC <= 0 then SHOW_SEC = 8 end
    if HIDE_SEC <= 0 then HIDE_SEC = 292 end
    if MOVE_MS <= 0 then MOVE_MS = 800 end
    if MOVE_MS > 10000 then MOVE_MS = 10000 end
    if EXIT_DIRECTION ~= "right" then EXIT_DIRECTION = "left" end
    if WIDTH <= 0 then WIDTH = 1920 end
    if HEIGHT <= 0 then HEIGHT = 1080 end
    ensure_browser()
    obs.timer_add(tick, SCAN_MS)
end

function script_unload()
    obs.timer_remove(tick)
    if browser ~= nil then obs.obs_source_release(browser); browser = nil end
end
