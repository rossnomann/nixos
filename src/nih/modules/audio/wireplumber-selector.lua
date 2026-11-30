local common = require("common-utils")
local device_utils = require("device-info-cache")

local ALSA_PCI_DEVICE = "alsa_card.pci-0000_00_1f.3"
local ALSA_PCI_SINK = "alsa_output.pci-0000_00_1f.3.analog-stereo"
local BLUEZ_SINK_PATTERN = "bluez_output*"

local log = Log.open_topic("custom-selector")
local combine_module_args = assert(Conf.get_section_as_json("custom.combine-stream")):to_string()

local combine_module = nil

local function update_distributed_sink(has_bluez)
  if has_bluez and not combine_module then
    log.info("Loading distributed stereo")
    combine_module = LocalModule("libpipewire-module-combine-stream", combine_module_args, {})
  elseif not has_bluez and combine_module then
    log.info("Unloading distributed stereo")
    combine_module:unload()
    combine_module = nil
  end
end

local function get_node_om(event)
  local source = event:get_source()
  return source:call("get-object-manager", "node")
end

local function has_bluez_sink(om)
  local obj = om:lookup {
    type = "Node",
    Constraint { "media.class", "=", "Audio/Sink" },
    Constraint { "node.name", "matches", BLUEZ_SINK_PATTERN }
  }
  return obj ~= nil
end

SimpleEventHook {
  name = "custom-selector/select-alsa-pci-route",
  after = {
    "device/find-stored-routes",
    "device/find-best-routes",
  },
  before = {
    "device/apply-route-props",
    "device/apply-routes",
  },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-routes" },
      Constraint { "device.name", "=", ALSA_PCI_DEVICE },
    },
  },
  execute = function(event)
    local device = event:get_subject()
    local props = event:get_properties()
    local info = device_utils:get_device_info(device)
    if not info then
      return
    end
    local raw_ids = props["profile.active-device-ids"]
    local active_ids = raw_ids and Json.Raw(raw_ids):parse()
    if not active_ids then
      return
    end

    local routes = event:get_data("selected-routes") or Properties()

    local node_om = get_node_om(event)
    local has_bluez = has_bluez_sink(node_om)

    for _, device_id in ipairs(active_ids) do
      local speaker = nil
      local headphone = nil
      for _, route in pairs(info.route_infos) do
        if route.direction == "Output"
            and common.arrayContains(route.devices, device_id)
            and (
              not route.profiles
              or common.arrayContains(route.profiles, info.active_profile)
            ) then
          if route.name == "analog-output-speaker" then
            speaker = route
          elseif route.name == "analog-output-headphones" then
            headphone = route
          end
        end
      end

      local target = nil
      if has_bluez then
        target = speaker
      elseif headphone and headphone.available == "yes" then
        target = headphone
      else
        target = speaker
      end
      if target then
        routes[tostring(device_id)] = Json.Object { index = target.index, }:to_string()
      end
    end
    event:set_data("selected-routes", routes)
  end,
}:register()

local function get_device_profile(device)
  for param in device:iterate_params("Profile") do
    local profile = common.parseParam(param, "Profile")
    if profile then
      return profile
    end
  end
  return nil
end

local function get_active_device_ids(profile)
  local ids = {}
  for _, class in ipairs(profile.classes or {}) do
    if type(class) == "table" then
      for i = 1, #class - 1 do
        if class[i] == "card.profile.devices" and type(class[i + 1]) == "table" then
          for _, id in ipairs(class[i + 1]) do
            table.insert(ids, id)
          end
        end
      end
    end
  end
  return ids
end

SimpleEventHook {
  name = "custom-selector/dispatch-alsa-pci-routes",
  interests = {
    EventInterest {
      Constraint { "event.type", "c", "node-added", "node-removed" },
      Constraint { "media.class", "=", "Audio/Sink" },
      Constraint { "node.name", "matches", BLUEZ_SINK_PATTERN },
    },
  },
  execute = function(event)
    local source = event:get_source()
    local node_om = get_node_om(event)
    update_distributed_sink(has_bluez_sink(node_om))

    local device_om = source:call("get-object-manager", "device")
    local device = device_om:lookup {
      type = "Device",
      Constraint { "device.name", "=", ALSA_PCI_DEVICE },
    }
    if not device then
      return
    end
    local profile = get_device_profile(device)
    if not profile then
      return
    end
    local active_ids = get_active_device_ids(profile)
    if #active_ids == 0 then
      return
    end
    source:call("push-event", "select-routes", device, Properties {
      ["profile.changed"] = false,
      ["profile.name"] = profile.name,
      ["profile.active-device-ids"] = Json.Array(active_ids):to_string(),
    })
  end,
}:register()

SimpleEventHook {
  name = "custom-selector/set-alsa-pci-volume",
  after = {
    "device/apply-routes",
  },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-routes" },
      Constraint { "device.name", "=", ALSA_PCI_DEVICE },
    },
  },
  execute = function(event)
    local node_om = get_node_om(event)
    local node = node_om:lookup {
      type = "Node",
      Constraint { "node.name", "=", ALSA_PCI_SINK },
    }
    if not node then
      return false
    end

    local mixer = Plugin.find("mixer-api")
    if not mixer then
      log.warning("Mixer API not found")
      return false
    end
    local volume = has_bluez_sink(node_om) and 3.375 or 1.0
    mixer:call(
      "set-volume",
      node["bound-id"],
      { volume = volume }
    )
  end,
}:register()
