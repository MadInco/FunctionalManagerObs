local obs = obslua
local class = dofile("oop.lua")

FieldType = class()

local TypeMap = {
    int = {
        add = "obs_properties_add_int",
        get = "obs_data_get_int",
        set_default = "obs_data_set_default_int",
    },

    float = {
        add = "obs_properties_add_float",
        get = "obs_data_get_double",
        set_default = "obs_data_set_default_double",
    },

    int_slider = {
        add = "obs_properties_add_int_slider",
        get = "obs_data_get_int",
        set_default = "obs_data_set_default_int",
    },

    float_slider = {
        add = "obs_properties_add_float_slider",
        get = "obs_data_get_double",
        set_default = "obs_data_set_default_double",
    },

    text = {
        add = "obs_properties_add_text",
        get = "obs_data_get_string",
        set_default = "obs_data_set_default_string",
    },

    bool = {
        add = "obs_properties_add_bool",
        get = "obs_data_get_bool",
        set_default = "obs_data_set_default_bool",
    },

    -- list специально вынесен отдельно, потому что требует больше логики:
    -- OBS_COMBO_TYPE_LIST / OBS_COMBO_FORMAT_STRING / INT / FLOAT
    -- и добавление элементов через obs_property_list_add_*
}

function FieldType:new(prefix, name, kind)
    local meta = TypeMap[kind]
    assert(meta, string.format("Unknown field type: %s", tostring(kind)))
    assert(type(name) == "string" and name ~= "", "Field name must be non-empty")

    local obj = setmetatable({}, self)

    if prefix ~= nil and prefix ~= "" then
        obj.id = prefix .. "_" .. name
    else
        obj.id = name
    end

    obj.kind = kind
    obj.meta = meta

    return obj
end

function FieldType:_obs_call(fn_name, ...)
    if obs == nil then
        error("OBS API is not available", 3)
    end

    local fn = obs[fn_name]

    if type(fn) ~= "function" then
        error(string.format("Missing OBS function: %s", fn_name), 3)
    end

    return fn(...)
end

function FieldType:add(props, label, ...)
    return self:_obs_call(
        self.meta.add,
        props,
        self.id,
        label,
        ...
    )
end

function FieldType:get(settings)
    assert(self.meta.get, string.format("Field type '%s' has no generic getter", self.kind))

    return self:_obs_call(
        self.meta.get,
        settings,
        self.id
    )
end

function FieldType:set_default(settings, value)
    assert(self.meta.set_default, string.format("Field type '%s' has no generic default setter", self.kind))

    return self:_obs_call(
        self.meta.set_default,
        settings,
        self.id,
        value
    )
end
