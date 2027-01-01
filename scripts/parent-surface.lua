-- Interior Surfaces from any Mod that declares their Parent Surface
local ParentSurface = {}

ParentSurface.functionName = "get_parent_surface"

-- It's possible for an interior to contain itself; 101 matches the Factorissimo recursion this replaced
ParentSurface.maxDepth = 101

-- The Parent of a Surface, from Factorissimo or the first Remote Interface that claims it
---@param surface LuaSurface
---@param position MapPosition
---@return { surface: LuaSurface, position: MapPosition } | nil
function ParentSurface.Get(surface, position)
    local factoryParent = Factorissimo.GetParent(surface, position)
    if factoryParent then
        return factoryParent
    end

    for interfaceName, functions in pairs(remote.interfaces) do
        if functions[ParentSurface.functionName] then
            local parent = remote.call(interfaceName, ParentSurface.functionName, surface.index, position)
            if type(parent) == "table"
                    and type(parent.surface_index) == "number"
                    and type(parent.position) == "table"
                    and type(parent.position.x) == "number"
                    and type(parent.position.y) == "number"
            then
                local parentSurface = game.get_surface(parent.surface_index)
                if parentSurface then
                    return { surface = parentSurface, position = parent.position }
                end
            end
        end
    end
    return nil
end

-- Find the outermost Parent of a Surface, if it is an Interior at all
---@param surface LuaSurface
---@param position MapPosition
---@return { surface: LuaSurface, position: MapPosition } | nil
function ParentSurface.GetOutermost(surface, position)
    local outermost = nil
    local depth = 0
    while true do
        local parent = ParentSurface.Get(surface, position)
        if not parent then
            return outermost
        end
        depth = depth + 1
        if depth > ParentSurface.maxDepth then
            return nil
        end
        outermost = parent
        surface, position = parent.surface, parent.position
    end
end

-- Whether the Surface is an Interior inside of a Sandbox
---@param surface LuaSurface
---@param position MapPosition
function ParentSurface.IsInteriorInsideSandbox(surface, position)
    local outermost = ParentSurface.GetOutermost(surface, position)
    return outermost ~= nil and Sandbox.IsSandboxSurface(outermost.surface)
end

return ParentSurface
