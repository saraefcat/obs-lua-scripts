--[[
OBS Hotkey Number Counter
-------------------------

Version: 1.0.0
Author: saraefcat
License: MIT
Repository: https://github.com/saraefcat/obs-lua-scripts

キーボードショートカットで数値を増減し、
OBSのテキストソースへ表示するLuaスクリプトです。

対応:
  - テキスト（GDI+）
  - テキスト（FreeType 2）

機能:
  - カウントアップ
  - カウントダウン
  - リセット
  - 前置き／後置きテキスト
  - 0埋め
  - 現在値とホットキー設定の保存
]]

local obs = obslua

local source_name = ""
local current_count = 0
local reset_value = 0
local step_value = 1
local prefix_text = ""
local suffix_text = ""
local zero_padding = 0

local hotkey_increment_id = obs.OBS_INVALID_HOTKEY_ID
local hotkey_decrement_id = obs.OBS_INVALID_HOTKEY_ID
local hotkey_reset_id = obs.OBS_INVALID_HOTKEY_ID

local KEY_CURRENT_COUNT = "current_count"
local KEY_HOTKEY_INCREMENT = "hotkey_increment"
local KEY_HOTKEY_DECREMENT = "hotkey_decrement"
local KEY_HOTKEY_RESET = "hotkey_reset"


-- OBSのテキストソースかどうかを判定します。
-- バージョン付きID（例: _v2、_v3）にも対応します。
local function is_text_source(source)
    local source_id = obs.obs_source_get_id(source)
    if source_id == nil then
        return false
    end

    local base_id = string.gsub(source_id, "_v%d+$", "")
    return base_id == "text_gdiplus"
        or base_id == "text_ft2_source"
end


-- 数値部分を表示用文字列に変換します。
local function format_number(value)
    value = math.floor(value)

    if zero_padding <= 0 then
        return tostring(value)
    end

    local format_string = "%0" .. tostring(zero_padding) .. "d"

    -- 負数の場合は符号と絶対値を分け、
    -- 例: -1、4桁指定 → -0001 とします。
    if value < 0 then
        return "-" .. string.format(format_string, math.abs(value))
    end

    return string.format(format_string, value)
end


local function build_display_text()
    return prefix_text .. format_number(current_count) .. suffix_text
end


-- 対象のテキストソースを更新します。
local function update_text_source()
    if source_name == nil or source_name == "" then
        obs.script_log(
            obs.LOG_WARNING,
            "[Number Counter] 対象テキストソースが選択されていません。"
        )
        return false
    end

    local source = obs.obs_get_source_by_name(source_name)
    if source == nil then
        obs.script_log(
            obs.LOG_WARNING,
            "[Number Counter] テキストソースが見つかりません: " .. source_name
        )
        return false
    end

    if not is_text_source(source) then
        obs.script_log(
            obs.LOG_WARNING,
            "[Number Counter] 選択されたソースは対応するテキストソースではありません: "
                .. source_name
        )
        obs.obs_source_release(source)
        return false
    end

    local settings = obs.obs_data_create()
    obs.obs_data_set_string(settings, "text", build_display_text())
    obs.obs_source_update(source, settings)

    obs.obs_data_release(settings)
    obs.obs_source_release(source)
    return true
end


local function increment_count()
    current_count = current_count + step_value
    update_text_source()
end


local function decrement_count()
    current_count = current_count - step_value
    update_text_source()
end


local function reset_count()
    current_count = reset_value
    update_text_source()
end


-- ホットキーは押した瞬間だけ処理します。
-- 離したときのイベントは無視します。
local function on_increment_hotkey(pressed)
    if not pressed then
        return
    end

    increment_count()
end


local function on_decrement_hotkey(pressed)
    if not pressed then
        return
    end

    decrement_count()
end


local function on_reset_hotkey(pressed)
    if not pressed then
        return
    end

    reset_count()
end


local function on_increment_button_clicked(props, property)
    increment_count()
    return false
end


local function on_decrement_button_clicked(props, property)
    decrement_count()
    return false
end


local function on_reset_button_clicked(props, property)
    reset_count()
    return false
end


local function on_refresh_button_clicked(props, property)
    update_text_source()
    return false
end


function script_description()
    return [[
キーボードショートカットで数値を増減し、
選択したOBSテキストソースへ表示します。

ホットキーは、このスクリプトを追加した後に
「設定」→「ホットキー」から割り当ててください。

現在値はOBS終了後も保存されます。
]]
end


function script_defaults(settings)
    obs.obs_data_set_default_string(settings, "source_name", "")
    obs.obs_data_set_default_int(settings, "reset_value", 0)
    obs.obs_data_set_default_int(settings, "step_value", 1)
    obs.obs_data_set_default_string(settings, "prefix_text", "")
    obs.obs_data_set_default_string(settings, "suffix_text", "")
    obs.obs_data_set_default_int(settings, "zero_padding", 0)
    obs.obs_data_set_default_int(settings, KEY_CURRENT_COUNT, 0)
end


function script_properties()
    local props = obs.obs_properties_create()

    local source_property = obs.obs_properties_add_list(
        props,
        "source_name",
        "対象テキストソース",
        obs.OBS_COMBO_TYPE_EDITABLE,
        obs.OBS_COMBO_FORMAT_STRING
    )

    local sources = obs.obs_enum_sources()
    if sources ~= nil then
        for _, source in ipairs(sources) do
            if is_text_source(source) then
                local name = obs.obs_source_get_name(source)
                obs.obs_property_list_add_string(
                    source_property,
                    name,
                    name
                )
            end
        end

        obs.source_list_release(sources)
    end

    obs.obs_properties_add_int(
        props,
        "reset_value",
        "リセット値",
        -999999999,
        999999999,
        1
    )

    obs.obs_properties_add_int(
        props,
        "step_value",
        "1回あたりの増減値",
        1,
        999999999,
        1
    )

    obs.obs_properties_add_text(
        props,
        "prefix_text",
        "前置きテキスト",
        obs.OBS_TEXT_DEFAULT
    )

    obs.obs_properties_add_text(
        props,
        "suffix_text",
        "後置きテキスト",
        obs.OBS_TEXT_DEFAULT
    )

    obs.obs_properties_add_int(
        props,
        "zero_padding",
        "0埋め桁数（0で無効）",
        0,
        12,
        1
    )

    obs.obs_properties_add_button(
        props,
        "increment_button",
        "カウントアップ",
        on_increment_button_clicked
    )

    obs.obs_properties_add_button(
        props,
        "decrement_button",
        "カウントダウン",
        on_decrement_button_clicked
    )

    obs.obs_properties_add_button(
        props,
        "reset_button",
        "リセット",
        on_reset_button_clicked
    )

    obs.obs_properties_add_button(
        props,
        "refresh_button",
        "現在値で表示を更新",
        on_refresh_button_clicked
    )

    return props
end


function script_update(settings)
    source_name = obs.obs_data_get_string(settings, "source_name")
    reset_value = obs.obs_data_get_int(settings, "reset_value")
    step_value = obs.obs_data_get_int(settings, "step_value")
    prefix_text = obs.obs_data_get_string(settings, "prefix_text")
    suffix_text = obs.obs_data_get_string(settings, "suffix_text")
    zero_padding = obs.obs_data_get_int(settings, "zero_padding")

    -- 設定変更時に現在値をリセットしないことが重要です。
    update_text_source()
end


local function load_hotkey(settings, settings_key, hotkey_id)
    local hotkey_array = obs.obs_data_get_array(settings, settings_key)
    obs.obs_hotkey_load(hotkey_id, hotkey_array)
    obs.obs_data_array_release(hotkey_array)
end


local function save_hotkey(settings, settings_key, hotkey_id)
    local hotkey_array = obs.obs_hotkey_save(hotkey_id)
    obs.obs_data_set_array(settings, settings_key, hotkey_array)
    obs.obs_data_array_release(hotkey_array)
end


function script_load(settings)
    current_count = obs.obs_data_get_int(settings, KEY_CURRENT_COUNT)

    hotkey_increment_id = obs.obs_hotkey_register_frontend(
        "obs_number_counter.increment",
        "数値カウンター: カウントアップ",
        on_increment_hotkey
    )

    hotkey_decrement_id = obs.obs_hotkey_register_frontend(
        "obs_number_counter.decrement",
        "数値カウンター: カウントダウン",
        on_decrement_hotkey
    )

    hotkey_reset_id = obs.obs_hotkey_register_frontend(
        "obs_number_counter.reset",
        "数値カウンター: リセット",
        on_reset_hotkey
    )

    load_hotkey(settings, KEY_HOTKEY_INCREMENT, hotkey_increment_id)
    load_hotkey(settings, KEY_HOTKEY_DECREMENT, hotkey_decrement_id)
    load_hotkey(settings, KEY_HOTKEY_RESET, hotkey_reset_id)

    update_text_source()
end


function script_save(settings)
    obs.obs_data_set_int(settings, KEY_CURRENT_COUNT, current_count)

    save_hotkey(
        settings,
        KEY_HOTKEY_INCREMENT,
        hotkey_increment_id
    )

    save_hotkey(
        settings,
        KEY_HOTKEY_DECREMENT,
        hotkey_decrement_id
    )

    save_hotkey(
        settings,
        KEY_HOTKEY_RESET,
        hotkey_reset_id
    )
end


function script_unload()
    if hotkey_increment_id ~= obs.OBS_INVALID_HOTKEY_ID then
        obs.obs_hotkey_unregister(hotkey_increment_id)
        hotkey_increment_id = obs.OBS_INVALID_HOTKEY_ID
    end

    if hotkey_decrement_id ~= obs.OBS_INVALID_HOTKEY_ID then
        obs.obs_hotkey_unregister(hotkey_decrement_id)
        hotkey_decrement_id = obs.OBS_INVALID_HOTKEY_ID
    end

    if hotkey_reset_id ~= obs.OBS_INVALID_HOTKEY_ID then
        obs.obs_hotkey_unregister(hotkey_reset_id)
        hotkey_reset_id = obs.OBS_INVALID_HOTKEY_ID
    end
end
