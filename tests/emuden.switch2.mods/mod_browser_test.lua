-- SPDX-FileCopyrightText: Copyright 2026 EmuDEN contributors
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline unit tests for emuden.switch2.mods over tests/den_mock.lua:
-- GameBanana API v11 parsing, Switch 2/Switch title mapping & fallback search,
-- multi-variant archive inspection & selective bundle install, Enable/Disable,
-- "Change mods" re-selection, and Uninstall.

local mock = require("den_mock")
local DIR = os.getenv("DEN_PLUGIN_DIR") or "plugins/emuden.switch2.mods"
local check = mock.check

local function json(v) return mock.json.encode(v) end

-- In-memory mock of the 6 Switch 2 / Switch title mod host functions on den.mods.
local function attach_title_mods_mock()
  local store = {} -- [system .. ":" .. tid] = { [mod_id] = record }
  local archive_catalog = {} -- [archive_path] = { format, detected_title_id, submods = {...} }

  local function norm_tid(raw)
    local s = tostring(raw or ""):gsub("^[Ss][Ww][Ii][Tt][Cc][Hh]2?:", "")
    return s:upper()
  end

  local function bucket(sys, tid)
    local key = tostring(sys) .. ":" .. norm_tid(tid)
    store[key] = store[key] or {}
    return store[key], norm_tid(tid)
  end

  mock.den.mods.list_installed = function(system, title_id)
    if type(system) == "table" then
      title_id = system.title_id
      system = system.system
    end
    local b = bucket(system, title_id)
    local out = {}
    for _, rec in pairs(b) do
      out[#out + 1] = mock.json.decode(json(rec))
    end
    table.sort(out, function(a, b2) return a.mod_id < b2.mod_id end)
    return out
  end

  mock.den.mods.inspect_archive = function(path)
    local info = archive_catalog[path]
    if not info then return nil, "archive not found in mock" end
    return mock.json.decode(json(info))
  end

  mock.den.mods.install_archive = function(o)
    local info = archive_catalog[o.archive_path]
    if not info then return nil, "archive not found" end
    local answer = table.remove(mock.answers, 1)
    mock.asks[#mock.asks + 1] = { kind = "confirm", title = "Install " .. o.name .. "?", answer = answer }
    if not answer then return nil, "cancelled" end
    local b, tid = bucket(o.system, o.title_id)
    local avail = {}
    for _, s in ipairs(info.submods) do avail[#avail + 1] = s.id end
    local sel = (o.selected_submods and #o.selected_submods > 0) and o.selected_submods or avail
    b[o.mod_id] = {
      mod_id = o.mod_id,
      name = o.name,
      version = o.version or "",
      source = o.source or "",
      enabled = true,
      installed_at = mock.clock,
      selected_submods = sel,
      available_submods = avail,
      can_change_mods = #avail > 1,
    }
    return {
      mod_id = o.mod_id,
      title_id = tid,
      enabled = true,
      files_extracted = #sel * 2,
      selected_submods = sel,
      available_submods = avail,
    }
  end

  mock.den.mods.set_enabled = function(o)
    local b = bucket(o.system, o.title_id)
    local rec = b[o.mod_id]
    if not rec then return nil, "that mod is not installed" end
    rec.enabled = o.enabled == true
    return true
  end

  mock.den.mods.update_selection = function(o)
    local b, tid = bucket(o.system, o.title_id)
    local rec = b[o.mod_id]
    if not rec then return nil, "that mod is not installed" end
    if type(o.selected_submods) ~= "table" or #o.selected_submods == 0 then
      return nil, "select at least one sub-mod"
    end
    rec.selected_submods = o.selected_submods
    return {
      mod_id = o.mod_id,
      title_id = tid,
      enabled = rec.enabled,
      files_extracted = #o.selected_submods * 2,
      selected_submods = o.selected_submods,
      available_submods = rec.available_submods,
    }
  end

  mock.den.mods.uninstall = function(o)
    local b = bucket(o.system, o.title_id)
    local answer = table.remove(mock.answers, 1)
    mock.asks[#mock.asks + 1] = { kind = "confirm", title = "Uninstall " .. tostring(o.mod_id) .. "?", answer = answer }
    if not answer then return nil, "cancelled" end
    b[o.mod_id] = nil
    return true
  end

  return store, archive_catalog
end

local function start()
  local plugin = mock.load(DIR)
  local store, archive_catalog = attach_title_mods_mock()

  mock.games = {
    { id = "switch2:0400486024DEC000", name = "The Legend of Zelda: Ocarina of Time", system = "switch2", size = 1000, cover = "game:oot" },
    { id = "switch2:0400D4201C6EA000", name = "Mario Tennis Fever", system = "switch2", size = 1000, cover = "game:mtf" },
    { id = "switch:01007EF00011E000", name = "The Legend of Zelda: Breath of the Wild", system = "switch", size = 1000, cover = "game:botw" },
    { id = "gba:emerald", name = "Pokemon Emerald", system = "gba", size = 500, cover = "game:gba" },
  }

  -- GameBanana API v11 routes
  mock.http_route("^https://gamebanana%.com/apiv11/Util/Search/Results.*_sModelName=Game", function(req)
    if req.url:find("Ocarina", 1, true) then
      return json({
        _aRecords = {
          { _idRow = 6021, _sName = "The Legend of Zelda: Ocarina of Time (N64)", _nModCount = 120 },
          { _idRow = 24901, _sName = "The Legend of Zelda: Ocarina of Time (Switch 2)", _nModCount = 42,
            _sIconUrl = "https://images.gamebanana.com/img/ico/games/oot_sw2.png" },
        },
      })
    end
    return json({
      _aRecords = {
        { _idRow = 24950, _sName = "Mario Tennis Fever", _nModCount = 15 },
      },
    })
  end)

  mock.http_route("^https://gamebanana%.com/apiv11/Mod/Index", function(req)
    if req.url:find("_nPage=2", 1, true) then
      return json({
        _aRecords = {
          {
            _idRow = 512999, _sName = "Clean HUD Tweaks", _sVersion = "1.0",
            _nLikeCount = 34, _aSubmitter = { _sName = "ModderB" },
            _aRootCategory = { _sName = "UI" },
          },
        },
        _aMetadata = { _nRecordCount = 2, _bIsComplete = true },
      })
    end
    return json({
      _aRecords = {
        {
          _idRow = 512345, _sName = "60 FPS + HUD Pack", _sVersion = "2.1",
          _nLikeCount = 420, _nViewCount = 9000,
          _aSubmitter = { _sName = "HyruleDev" },
          _aRootCategory = { _sName = "Performance" },
          _aPreviewMedia = {
            _aImages = {
              { _sBaseUrl = "https://images.gamebanana.com/img/ss/mods", _sFile530 = "530_oot.jpg" },
            },
          },
          _sProfileUrl = "https://gamebanana.com/mods/512345",
        },
      },
      _aMetadata = { _nRecordCount = 2, _bIsComplete = false },
    })
  end)

  mock.http_route("^https://gamebanana%.com/apiv11/Util/Search/Results.*_sModelName=Mod", function()
    return json({
      _aRecords = {
        {
          _idRow = 512345, _sName = "60 FPS + HUD Pack", _sVersion = "2.1",
          _nLikeCount = 420, _aSubmitter = { _sName = "HyruleDev" },
          _aRootCategory = { _sName = "Performance" },
        },
      },
      _aMetadata = { _nRecordCount = 1, _bIsComplete = true },
    })
  end)

  mock.http_route("^https://gamebanana%.com/apiv11/Mod/512345/ProfilePage", function()
    return json({
      _idRow = 512345,
      _sName = "60 FPS + HUD Pack",
      _sVersion = "2.1",
      _nLikeCount = 420,
      _nViewCount = 9000,
      _sText = "<p>Unlocks <b>60 FPS</b> &amp; adds Xbox HUD prompts.<br/>Includes optional intro skip.</p>",
      _sProfileUrl = "https://gamebanana.com/mods/512345",
      _aSubmitter = { _sName = "HyruleDev" },
      _aCategory = { _sName = "Performance" },
      _aPreviewMedia = {
        _aImages = {
          { _sBaseUrl = "https://images.gamebanana.com/img/ss/mods", _sFile530 = "530_oot.jpg" },
          { _sBaseUrl = "https://images.gamebanana.com/img/ss/mods", _sFile530 = "530_oot_2.jpg" },
        },
      },
      _aFiles = {
        {
          _idRow = 9001, _sFile = "oot_pack_legacy.rar", _nFilesize = 2048000,
          _nDownloadCount = 12, _sDescription = "Legacy RAR",
          _sDownloadUrl = "https://files.gamebanana.com/mods/oot_pack_legacy.rar",
        },
        {
          _idRow = 9002, _sFile = "oot_60fps_bundle_v21.zip", _nFilesize = 4194304,
          _nDownloadCount = 850, _sDescription = "All-in-one bundle",
          _sDownloadUrl = "https://files.gamebanana.com/mods/oot_60fps_bundle_v21.zip",
        },
      },
    })
  end)

  mock.http_route("^https://files%.gamebanana%.com/mods/", { status = 200, body = "PK-MOCK-ZIP" })

  archive_catalog["downloads/gb-512345_9002.zip"] = {
    format = "zip",
    detected_title_id = "0400486024DEC000",
    total_files = 5,
    total_size = 8192,
    submods = {
      { id = "60fps", name = "60fps", file_count = 2, total_size = 4096, has_romfs = true, has_exefs = true, has_patches = false },
      { id = "Xbox_HUD", name = "Xbox HUD", file_count = 2, total_size = 3072, has_romfs = true, has_exefs = false, has_patches = false },
      { id = "Skip_Intro", name = "Skip Intro", file_count = 1, total_size = 1024, has_romfs = false, has_exefs = false, has_patches = true },
    },
  }

  check(mock.open(), "plugin.open runs")
  return plugin, store, archive_catalog
end

-- 1. Catalog & GameBanana parser unit tests
do
  local plugin = start()
  local cat, gb = plugin.catalog, plugin.gb

  check(cat.extract_title_id("switch2:0400486024dec000") == "0400486024DEC000", "extracts uppercase title ID")
  check(cat.extract_title_id({ id = "switch:01007EF00011E000", name = "BotW" }) == "01007EF00011E000", "extracts from game table")
  check(cat.clean_query("Pok\195\169mon Pokopia [0400A3A01EE4C000] (Demo)") == "Pokemon Pokopia", "cleans title for search")

  local botw = cat.lookup({ id = "switch:01007EF00011E000", name = "Breath of the Wild", system = "switch" })
  check(botw.gb_id == 5866, "BotW has curated GameBanana ID")

  local oot = cat.lookup({ id = "switch2:0400486024DEC000", name = "The Legend of Zelda: Ocarina of Time", system = "switch2" })
  check(oot.title_id == "0400486024DEC000" and oot.gb_id == 26242, "OoT Switch 2 has pinned GameBanana Switch 2 ID")

  -- Name-based fallback recovers title_id & gb_id even when library id is a filename hash
  local by_name = cat.lookup({ id = "switch2:deadbeef1234", name = "The Legend of Zelda: Ocarina of Time", system = "switch2" })
  check(by_name.title_id == "0400486024DEC000" and by_name.gb_id == 26242, "name fallback resolves Switch 2 title ID and gb_id")
  check(cat.extract_title_id({ id = "switch2:hash99", name = "Mario Tennis Fever", system = "switch2" }) == "0400D4201C6EA000",
        "name fallback resolves Mario Tennis Fever title ID")

  local picked = cat.pick_best_game(
    { name = "The Legend of Zelda: Ocarina of Time", system = "switch2" },
    {
      { id = 7060, name = "The Legend of Zelda: Ocarina of Time (N64)", mod_count = 120 },
      { id = 26242, name = "The Legend of Zelda: Ocarina of Time (Switch 2)", mod_count = 42 },
    }
  )
  check(picked and picked.id == 26242, "pick_best_game prefers Switch 2 edition")

  -- Must NOT auto-match a different game in the same series (e.g. Mario Tennis Fever != Mario Tennis Aces)
  local wrong = cat.pick_best_game(
    { name = "Mario Tennis Fever", system = "switch2" },
    {
      { id = 6563, name = "Mario Tennis Aces", mod_count = 200 },
      { id = 6981, name = "Mario Power Tennis", mod_count = 30 },
    }
  )
  check(wrong == nil, "pick_best_game rejects mismatched sequel instead of picking wrong game")

  check(gb.clean_html("<p>Hello <b>World</b> &amp; friends<br/>Line 2</p>") == "Hello World & friends\nLine 2", "HTML cleanup strips tags and entities")
  check(gb.format_bytes(4194304) == "4.0 MB", "formats MB")
  check(gb.safe_download_url("https://files.gamebanana.com/mods/a.zip") ~= nil, "allows files.gamebanana.com")
  check(gb.safe_download_url("https://evil.example.com/a.zip") == nil, "blocks undeclared download host")
end

-- 2. Home screen filtering & game discovery
do
  start()
  check(mock.page().title == "Switch 2 Mod Browser", "home title")
  check(mock.find("game-switch2:0400486024DEC000") ~= nil, "lists Switch 2 game")
  check(mock.find("game-switch:01007EF00011E000") ~= nil, "lists Switch game")
  check(mock.find("game-gba:emerald") == nil, "hides non-Switch games")

  mock.action("home_search", nil, "tennis")
  check(mock.find("game-switch2:0400D4201C6EA000") ~= nil and mock.find("game-switch2:0400486024DEC000") == nil, "home search filters games")
  mock.action("home_search", nil, "")

  mock.action("home_tab", nil, "installed")
  check(mock.page().body[1].type == "empty", "With Mods tab empty before installs")
  mock.action("home_tab", nil, "all")
end

-- 3. Browse, paginate, search, multi-variant selective install, Enable/Disable, "Change mods", Uninstall
do
  local _, store = start()

  -- Open OoT Switch 2 -> resolves pinned GameBanana Switch 2 game 26242 and loads Popular mods
  mock.action("open_game", "switch2:0400486024DEC000")
  check(mock.storage["gb_game:0400486024DEC000"].id == 26242, "resolved and cached Switch 2 GameBanana game ID")
  check(mock.find("mod-512345") ~= nil, "Popular mod tile rendered")
  check(mock.find("more-btn") ~= nil, "Load more button shown when incomplete")

  -- Paginate
  mock.action("load_more")
  check(mock.find("mod-512999") ~= nil and mock.find("more-btn") == nil, "Load more appends page 2 and hides button")

  -- Search mods
  mock.action("search_mods", nil, "60 fps")
  check(mock.find("mod-512345") ~= nil, "mod search returns results")

  -- Open mod detail page
  mock.action("open_mod", "512345")
  local det = mock.find("mod-detail")
  check(det ~= nil and det.title == "60 FPS + HUD Pack", "mod detail shown")
  check(det.text:find("Unlocks 60 FPS & adds Xbox HUD prompts", 1, true) ~= nil, "HTML description cleaned")
  -- Supported .zip should be sorted before unsupported .rar (file-1 is zip, file-2 is rar)
  check(mock.find("file-1").label == "oot_60fps_bundle_v21.zip", "supported .zip sorted first")
  check(mock.find("file-2").label == "oot_pack_legacy.rar", "unsupported .rar shown after")

  -- Attempting RAR gives helpful toast
  mock.action("download_file", 2)
  check(mock.toasts[#mock.toasts]:find("RAR", 1, true) ~= nil, "RAR refused with helpful toast")

  -- Download supported .zip -> inspects -> opens Selective Bundle Picker!
  mock.action("download_file", 1)
  check(mock.find("submod-60fps") ~= nil and mock.find("submod-Xbox_HUD") ~= nil and mock.find("submod-Skip_Intro") ~= nil,
        "multi-variant bundle opens sub-mod picker")
  check(mock.find("picker-confirm").label == "Install selected (3)", "all 3 selected by default")

  -- Deselect Skip_Intro and confirm install
  mock.action("toggle_submod", "Skip_Intro")
  check(mock.find("submod-Skip_Intro").label == "[ ] Skip Intro", "sub-mod unchecked")
  check(mock.find("picker-confirm").label == "Install selected (2)", "count updates to 2")

  mock.answer(true)
  mock.action("picker_confirm")
  local installed_rec = store["switch2:0400486024DEC000"]["gb-512345"]
  check(installed_rec ~= nil and installed_rec.enabled == true, "mod installed and enabled")
  check(#installed_rec.selected_submods == 2 and installed_rec.selected_submods[1] == "60fps" and installed_rec.selected_submods[2] == "Xbox_HUD",
        "only selected sub-mods installed")
  check(mock.files["downloads/gb-512345_9002.zip"] == nil, "temporary download cleaned up after install")

  -- Switch to Installed tab and verify Enable/Disable + "Change mods" + Uninstall
  mock.den.ui.pop()
  mock.action("hub_tab", "installed")
  local inst_row = mock.find("inst-gb-512345")
  check(inst_row ~= nil and inst_row.value:find("Enabled", 1, true) and inst_row.value:find("2/3", 1, true),
        "Installed tab shows enabled status and sub-mod ratio")

  -- Open installed mod -> Disable
  mock.action("open_installed", "gb-512345")
  check(mock.find("change-mods-btn") ~= nil, "Change mods button shown for multi-submod bundle")
  mock.action("toggle_installed", "gb-512345")
  check(store["switch2:0400486024DEC000"]["gb-512345"].enabled == false, "Disable toggles enabled to false")
  check(mock.find("toggle-btn").label == "Enable", "button flips to Enable")

  -- "Change mods": deselect 60fps, select Skip_Intro, save changes
  mock.action("open_change_mods", "gb-512345")
  check(mock.find("submod-60fps").label == "[x] 60fps", "Change mods pre-selects current selection")
  check(mock.find("submod-Skip_Intro").label == "[ ] Skip Intro", "Change mods keeps unselected unchecked")
  mock.action("toggle_submod", "60fps")
  mock.action("toggle_submod", "Skip_Intro")
  mock.action("picker_confirm")
  local updated = store["switch2:0400486024DEC000"]["gb-512345"]
  check(#updated.selected_submods == 2 and updated.selected_submods[1] == "Xbox_HUD" and updated.selected_submods[2] == "Skip_Intro",
        "Change mods updated selected_submods")

  -- Re-enable
  mock.action("toggle_installed", "gb-512345")
  check(store["switch2:0400486024DEC000"]["gb-512345"].enabled == true, "re-enable works")

  -- Uninstall: cancel keeps it, accept deletes it
  mock.answer(false)
  mock.action("uninstall_mod", "gb-512345")
  check(store["switch2:0400486024DEC000"]["gb-512345"] ~= nil, "declining uninstall keeps mod")

  mock.answer(true)
  mock.action("uninstall_mod", "gb-512345")
  check(store["switch2:0400486024DEC000"]["gb-512345"] == nil, "accepting uninstall removes mod")
end

-- 4. Pre-scoped game launch from X-button game options menu (plugin.open{ game_id, title_id, game_name, system })
do
  local plugin = start()
  plugin.open{
    game_id = "switch2:0400486024DEC000",
    title_id = "0400486024DEC000",
    game_name = "The Legend of Zelda: Ocarina of Time",
    system = "switch2",
  }
  check(mock.den.ui.depth() == 1, "scoped open starts at depth 1 so Back returns to game options")
  check(mock.page().title == "The Legend of Zelda: Ocarina of Time", "scoped open shows game hub title")
  check(mock.find("mod-512345") ~= nil, "scoped open loads GameBanana mods for that game immediately")
  check(mock.find("all-games-btn") ~= nil, "scoped open offers All Games switch button")
  mock.action("show_all_games")
  check(mock.page().title == "Switch 2 Mod Browser", "All Games returns to full browser")
end

mock.finish()
