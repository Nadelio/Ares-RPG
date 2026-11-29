local Registry = require("core.registry")

local Loader = {}
Loader.loaded_mods = {}
Loader.CORE_VERSION = "0.0.0-alpha.6" -- alpha/pre-release #6

local function parse_semver(version)
    if type(version) ~= "string" then
        return nil
    end

    version = version:match("^%s*(.-)%s*$")
    local core_and_prerelease = version:gsub("%+.*$", "")
    local core, prerelease = core_and_prerelease:match("^([0-9]+%.?[0-9]*%.?[0-9]*)%-?(.*)$")

    if not core or core == "" then
        return nil
    end

    local parts = {}
    for part in core:gmatch("[0-9]+") do
        table.insert(parts, tonumber(part))
    end

    while #parts < 3 do
        table.insert(parts, 0)
    end

    return {
        major = parts[1],
        minor = parts[2],
        patch = parts[3],
        prerelease = prerelease ~= "" and prerelease or nil
    }
end

local function compare_semver(left, right)
    local left_version = type(left) == "table" and left or parse_semver(left)
    local right_version = type(right) == "table" and right or parse_semver(right)

    assert(left_version, ("Invalid semantic version '%s'"):format(tostring(left)))
    assert(right_version, ("Invalid semantic version '%s'"):format(tostring(right)))

    for _, key in ipairs({ "major", "minor", "patch" }) do
        if left_version[key] ~= right_version[key] then
            return left_version[key] < right_version[key] and -1 or 1
        end
    end

    if left_version.prerelease == right_version.prerelease then
        return 0
    end

    if not left_version.prerelease then
        return 1
    end

    if not right_version.prerelease then
        return -1
    end

    local left_parts = {}
    local right_parts = {}

    for part in left_version.prerelease:gmatch("[^.]+") do
        table.insert(left_parts, part)
    end

    for part in right_version.prerelease:gmatch("[^.]+") do
        table.insert(right_parts, part)
    end

    local length = math.max(#left_parts, #right_parts)

    for index = 1, length do
        local left_part = left_parts[index]
        local right_part = right_parts[index]

        if left_part == nil then
            return -1
        end

        if right_part == nil then
            return 1
        end

        if left_part ~= right_part then
            local left_number = tonumber(left_part)
            local right_number = tonumber(right_part)

            if left_number and right_number then
                if left_number ~= right_number then
                    return left_number < right_number and -1 or 1
                end
            elseif left_number then
                return -1
            elseif right_number then
                return 1
            else
                return left_part < right_part and -1 or 1
            end
        end
    end

    return 0
end

Loader.parse_semver = parse_semver
Loader.compare_semver = compare_semver

local function dependency_entries(dependencies)
    if type(dependencies) ~= "table" then
        return {}
    end

    local entries = {}

    for index = 1, #dependencies do
        table.insert(entries, { id = dependencies[index], constraint = nil })
    end

    for id, constraint in pairs(dependencies) do
        if type(id) == "string" then
            table.insert(entries, { id = id, constraint = constraint })
        end
    end

    return entries
end

local function count_keys(tbl)
    local count = 0

    for _ in pairs(tbl) do
        count = count + 1
    end

    return count
end

local function require_category(category, directory, loaded)
    loaded = loaded or {}

    if not love.filesystem.getInfo(directory, "directory") then
        return loaded
    end

    local items = love.filesystem.getDirectoryItems(directory)

    table.sort(items)

    for _, item in ipairs(items) do
        local item_path = directory .. "/" .. item

        if love.filesystem.getInfo(item_path, "directory") then
            require_category(category, item_path, loaded)
        elseif item:sub(-4) == ".lua" then
            local name = item:sub(1, -5)
            local module_path = directory:gsub("/", ".") .. "." .. name

            require(module_path)

            if not Registry[category][name] then
                error(("Module '%s' did not register itself in Registry.%s"):format(module_path, category))
            end

            table.insert(loaded, name)
        end
    end

    return loaded
end

local function load_manifest(mod_name, mod_root)
    local manifest_path = mod_root .. "/mod.lua"
    local manifest = { name = mod_name }

    if love.filesystem.getInfo(manifest_path, "file") then
        manifest = require(mod_root:gsub("/", ".") .. ".mod")
    end

    manifest.id = manifest.id or mod_name
    manifest.name = manifest.name or manifest.id
    manifest.description = manifest.description or ""
    manifest.version = manifest.version or "0.0.0"
    manifest.dependencies = manifest.dependencies or {}
    manifest.root = mod_root

    assert(type(manifest.version) == "string", ("Mod '%s' version must be a string"):format(manifest.id))
    assert(parse_semver(manifest.version), ("Mod '%s' has invalid version '%s'"):format(manifest.id, manifest.version))
    assert(type(manifest.description) == "string", ("Mod '%s' description must be a string"):format(manifest.id))
    assert(type(manifest.dependencies) == "table", ("Mod '%s' dependencies must be a table"):format(manifest.id))

    for _, dependency in ipairs(dependency_entries(manifest.dependencies)) do
        assert(type(dependency.id) == "string", ("Mod '%s' dependency names must be strings"):format(manifest.id))

        if dependency.constraint ~= nil then
            local constraint_type = type(dependency.constraint)
            assert(
                constraint_type == "string" or constraint_type == "table",
                ("Mod '%s' dependency '%s' has an invalid version constraint"):format(manifest.id, dependency.id)
            )

            if constraint_type == "table" then
                local minimum = dependency.constraint.min or dependency.constraint[1]
                local maximum = dependency.constraint.max or dependency.constraint[2]

                assert(minimum == nil or type(minimum) == "string", ("Mod '%s' dependency '%s' minimum must be a string"):format(manifest.id, dependency.id))
                assert(maximum == nil or type(maximum) == "string", ("Mod '%s' dependency '%s' maximum must be a string"):format(manifest.id, dependency.id))
                assert(minimum == nil or parse_semver(minimum), ("Mod '%s' dependency '%s' has invalid minimum '%s'"):format(manifest.id, dependency.id, minimum))
                assert(maximum == nil or parse_semver(maximum), ("Mod '%s' dependency '%s' has invalid maximum '%s'"):format(manifest.id, dependency.id, maximum))
            else
                assert(parse_semver(dependency.constraint), ("Mod '%s' dependency '%s' has invalid version '%s'"):format(manifest.id, dependency.id, dependency.constraint))
            end
        end
    end

    return manifest
end

local function register_alias(alias_to_id, alias, manifest)
    if not alias or alias == "" then
        return
    end

    local existing = alias_to_id[alias]

    if existing and existing ~= manifest.id then
        error(("Mod alias '%s' is ambiguous between '%s' and '%s'"):format(alias, existing, manifest.id))
    end

    alias_to_id[alias] = manifest.id
end

local function discover_mods(mods_root)
    local mods = love.filesystem.getDirectoryItems(mods_root)
    local mods_by_id = {}
    local alias_to_id = {}

    table.sort(mods)

    for _, mod_name in ipairs(mods) do
        local mod_root = mods_root .. "/" .. mod_name

        if love.filesystem.getInfo(mod_root, "directory") then
            local manifest = load_manifest(mod_name, mod_root)

            if mods_by_id[manifest.id] then
                error(("Duplicate mod id: %s"):format(manifest.id))
            end

            mods_by_id[manifest.id] = manifest
            register_alias(alias_to_id, manifest.id, manifest)
            register_alias(alias_to_id, mod_name, manifest)
            register_alias(alias_to_id, manifest.name, manifest)
        end
    end

    return mods_by_id, alias_to_id
end

local function order_mods(mods_by_id, alias_to_id)
    local incoming = {}
    local dependents = {}
    local ordered = {}

    for id in pairs(mods_by_id) do
        incoming[id] = 0
        dependents[id] = {}
    end

    for id, manifest in pairs(mods_by_id) do
        for _, dependency in ipairs(dependency_entries(manifest.dependencies)) do
            local dependency_id = dependency.id

            if dependency_id ~= "core" then
                dependency_id = alias_to_id[dependency_id] or dependency_id
            end

            if dependency_id ~= "core" then
                if not mods_by_id[dependency_id] then
                    error(("Mod '%s' depends on missing mod '%s'"):format(id, dependency.id))
                end

                incoming[id] = incoming[id] + 1
                table.insert(dependents[dependency_id], id)
            end
        end
    end

    local ready = {}

    for id, pending in pairs(incoming) do
        if pending == 0 then
            table.insert(ready, id)
        end
    end

    table.sort(ready)

    while #ready > 0 do
        local id = table.remove(ready, 1)
        local manifest = mods_by_id[id]

        table.insert(ordered, manifest)
        table.sort(dependents[id])

        for _, dependent in ipairs(dependents[id]) do
            incoming[dependent] = incoming[dependent] - 1

            if incoming[dependent] == 0 then
                table.insert(ready, dependent)
                table.sort(ready)
            end
        end
    end

    if #ordered ~= count_keys(mods_by_id) then
        local unresolved = {}

        for id, pending in pairs(incoming) do
            if pending > 0 then
                table.insert(unresolved, id)
            end
        end

        table.sort(unresolved)
        error(("Circular mod dependencies: %s"):format(table.concat(unresolved, ", ")))
    end

    return ordered
end

local function init_systems(system_names, events, world, map, logger)
    for _, name in ipairs(system_names) do
        local system = Registry.systems[name]

        if system and type(system.init) == "function" then
            system.init(events, world, map, logger)
        end
    end
end

function Loader.load_core_content()
    require_category("components", "core/components")
    require_category("systems", "core/systems")
    require_category("prefabs", "core/prefabs")
end

function Loader.load_mod_content(events, world, map, logger)
    local mods_root = "mods"

    --? In a fused exe, love.filesystem.mount cannot access the mods/ directory
    --? next to the .exe. Mods must go in the Love2D save directory instead,
    --? which is always in the search path automatically:
    --?   Windows: %APPDATA%\Roaming\AresRPG\mods\
    --?   MacOS:   ~/Library/Application Support/AresRPG/mods/
    --?   Linux:   ~/.local/share/AresRPG/mods/

    if not love.filesystem.getInfo(mods_root, "directory") then
        return {}
    end

    local loaded_mods = {}

    local mods_by_id, alias_to_id = discover_mods(mods_root)

    for _, manifest in ipairs(order_mods(mods_by_id, alias_to_id)) do
        if not Loader.loaded_mods[manifest.id] and not manifest.disabled then
            local core_constraint = manifest.dependencies.core

            if core_constraint then
                local minimum
                local maximum

                if type(core_constraint) == "table" then
                    minimum = core_constraint.min or core_constraint[1]
                    maximum = core_constraint.max or core_constraint[2]
                else
                    minimum = core_constraint
                end

                if minimum and compare_semver(Loader.CORE_VERSION, minimum) < 0 then
                    error(("Mod '%s' requires core >= %s, but core is %s"):format(manifest.id, minimum, Loader.CORE_VERSION))
                end

                if maximum and compare_semver(Loader.CORE_VERSION, maximum) > 0 then
                    error(("Mod '%s' requires core <= %s, but core is %s"):format(manifest.id, maximum, Loader.CORE_VERSION))
                end
            end

            for _, dependency in ipairs(dependency_entries(manifest.dependencies)) do
                if dependency.constraint and dependency.id ~= "core" then
                    local dependency_id = alias_to_id[dependency.id] or dependency.id
                    local dependency_manifest = mods_by_id[dependency_id]
                    local minimum
                    local maximum

                    if type(dependency.constraint) == "table" then
                        minimum = dependency.constraint.min or dependency.constraint[1]
                        maximum = dependency.constraint.max or dependency.constraint[2]
                    else
                        minimum = dependency.constraint
                    end

                    if dependency_manifest and minimum and compare_semver(dependency_manifest.version, minimum) < 0 then
                        error(("Mod '%s' requires dependency '%s' >= %s, but it is %s"):format(manifest.id, dependency.id, minimum, dependency_manifest.version))
                    end

                    if dependency_manifest and maximum and compare_semver(dependency_manifest.version, maximum) > 0 then
                        error(("Mod '%s' requires dependency '%s' <= %s, but it is %s"):format(manifest.id, dependency.id, maximum, dependency_manifest.version))
                    end
                end
            end

            require_category("components", manifest.root .. "/components")
            local mod_systems = require_category("systems", manifest.root .. "/systems")
            require_category("prefabs", manifest.root .. "/prefabs")
            init_systems(mod_systems, events, world, map, logger)

            if type(manifest.init) == "function" then
                manifest.init(events, world, map, logger)
            end

            Loader.loaded_mods[manifest.id] = manifest
            table.insert(loaded_mods, manifest)
        end
    end

    return loaded_mods
end

return Loader