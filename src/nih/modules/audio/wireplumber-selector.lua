local BLUEZ_SINK_PATTERN = "bluez_output*"

local log = Log.open_topic("custom-selector")
local combine_module_args = assert(Conf.get_section_as_json("custom.combine-stream")):to_string()
local combine_module = nil

local function switch_distributed_sink(has_bluez)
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
  name = "custom-selector/switch-distribuded-sink",
  interests = {
    EventInterest {
      Constraint { "event.type", "c", "node-added", "node-removed" },
      Constraint { "media.class", "=", "Audio/Sink" },
      Constraint { "node.name", "matches", BLUEZ_SINK_PATTERN },
    },
  },
  execute = function(event)
    local node_om = get_node_om(event)
    switch_distributed_sink(has_bluez_sink(node_om))
  end,
}:register()
