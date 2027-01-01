-- Sandbox membership is recorded by on_player_changed_surface, which fires after the script that moved
-- the player returns. So each test either acts or asserts, and the framework's tick between tests
-- separates the two.
ticks_between_tests(1)

local interfaceName = "bpsb-test-interior"
local player = nil
local lab = nil
local inside = nil
local forceLab = nil
local originalIsolation = nil
local originalAdmin = nil
local originalOnlyAdminsReset = nil

-- surface index -> the answer the fake provider gives
local parents = {}
local interior, nested, loop

local function recorded()
  return storage.players[player.index].insideSandbox
end

local function element(name)
  return ToggleGUI.FindByName(player, name)
end

before_all(function()
  player = game.players[1]
  originalIsolation = settings.global[Settings.isolationLevel].value
  originalAdmin = player.admin
  originalOnlyAdminsReset = settings.global[Settings.onlyAdminsForceReset].value
  settings.global[Settings.isolationLevel] = { value = Isolation.full }
  storage.players[player.index].selectedSandbox = Sandbox.player

  remote.add_interface(interfaceName, {
    get_parent_surface = function(surface_index, position)
      return parents[surface_index]
    end,
  })
  interior = game.create_surface("bpsb-test-interior")
  nested = game.create_surface("bpsb-test-nested")
  loop = game.create_surface("bpsb-test-loop")
end)

after_all(function()
  remote.remove_interface(interfaceName)
  for _, surface in pairs({ interior, nested, loop }) do
    if surface.valid then game.delete_surface(surface) end
  end
  settings.global[Settings.isolationLevel] = { value = originalIsolation }
  settings.global[Settings.onlyAdminsForceReset] = { value = originalOnlyAdminsReset }
  player.admin = originalAdmin
end)

test("Leaves any sandbox an earlier suite left the player in", function()
  if recorded() ~= nil then Sandbox.Toggle(player.index) end
end)

test("Toggles into the sandbox", function()
  assert.is_nil(recorded())
  Sandbox.Toggle(player.index)
end)

test("Is recorded as inside the sandbox", function()
  lab = player.surface
  inside = recorded()
  assert.is.truthy(Sandbox.IsSandboxSurface(lab))
  assert.is.truthy(inside)
end)

test("Moves into an interior of the sandbox", function()
  parents[interior.index] = { surface_index = lab.index, position = { x = 0, y = 0 } }
  player.teleport({ 0, 0 }, interior)
end)

test("Is still inside the sandbox", function()
  assert.are_equal(interior.name, player.surface.name)
  assert.are_equal(inside, recorded())
  assert.is.truthy(Controllers.IsGod(player))
  assert.is.truthy(Sandbox.IsSandboxForce(player.force))
  assert.is.truthy(Sandbox.IsPlayerInsideSandbox(player))
end)

test("Greys out or hides the sandbox controls the interior refuses", function()
  local dropdown = element(ToggleGUI.selectedSandboxDropdown)
  local reset = element(ToggleGUI.resetButton)
  assert.is.truthy(player.gui.left[ToggleGUI.name].visible)
  assert.is.falsy(dropdown.enabled)
  assert.are.same({ "gui-description." .. ToggleGUI.selectedSandboxDropdown .. "-interior" }, dropdown.tooltip)
  assert.is.falsy(reset.enabled)
  assert.are.same({ "gui-description." .. ToggleGUI.resetButton .. "-interior" }, reset.tooltip)
  assert.is.falsy(element(ToggleGUI.surfacePropsButton).visible)
end)

test("Toggles while inside the interior", function()
  Sandbox.Toggle(player.index)
end)

test("Is refused, and stays in the interior", function()
  assert.are_equal(interior.name, player.surface.name)
  assert.are_equal(inside, recorded())
end)

test("Moves into an interior nested in the interior", function()
  parents[nested.index] = { surface_index = interior.index, position = { x = 0, y = 0 } }
  player.teleport({ 0, 0 }, nested)
end)

test("Is still inside the sandbox, through both interiors", function()
  assert.are_equal(inside, recorded())
  assert.are_equal(lab.name, ParentSurface.GetOutermost(nested, { x = 0, y = 0 }).surface.name)
end)

test("Picks up items while inside an interior", function()
  player.get_main_inventory().insert({ name = "copper-plate", count = 5 })
end)

test("Returns to the sandbox surface", function()
  player.teleport({ 0, 0 }, lab)
end)

test("Restores the sandbox controls on the sandbox surface", function()
  local dropdown = element(ToggleGUI.selectedSandboxDropdown)
  local reset = element(ToggleGUI.resetButton)
  assert.is.truthy(dropdown.enabled)
  assert.are.same({ "gui-description." .. ToggleGUI.selectedSandboxDropdown }, dropdown.tooltip)
  assert.is.truthy(reset.enabled)
  assert.are.same({ "gui-description." .. ToggleGUI.resetButton }, reset.tooltip)
  assert.is.truthy(element(ToggleGUI.surfacePropsButton).visible)
end)

test("Toggles out of the sandbox", function()
  Sandbox.Toggle(player.index)
end)

test("Toggles back into the sandbox", function()
  assert.is_nil(recorded())
  Sandbox.Toggle(player.index)
end)

test("Still has the items picked up inside the interior", function()
  assert.are_equal(5, player.get_main_inventory().get_item_count("copper-plate"))
end)

test("Moves into the interior again", function()
  player.teleport({ 0, 0 }, interior)
end)

test("Changes the isolation level while inside the interior", function()
  assert.are_equal(inside, recorded())
  settings.global[Settings.isolationLevel] = { value = Isolation.none }
end)

test("Has been exited from the sandbox and the interior", function()
  assert.is_nil(recorded())
  assert.is.falsy(Sandbox.IsSandboxSurface(player.surface))
  assert.are_not_equal(interior.name, player.surface.name)
  settings.global[Settings.isolationLevel] = { value = Isolation.full }
end)

test("Toggles into the sandbox once more", function()
  Sandbox.Toggle(player.index)
end)

test("Moves into an interior of an ordinary surface", function()
  assert.is.truthy(recorded())
  parents[interior.index] = { surface_index = game.surfaces["nauvis"].index, position = { x = 0, y = 0 } }
  player.teleport({ 0, 0 }, interior)
end)

test("Has left the sandbox", function()
  assert.is_nil(recorded())
  player.teleport({ 0, 0 }, "nauvis")
end)

test("Gives up on an interior that contains itself", function()
  parents[loop.index] = { surface_index = loop.index, position = { x = 0, y = 0 } }
  assert.is_nil(ParentSurface.GetOutermost(loop, { x = 0, y = 0 }))
end)

test("Ignores malformed answers", function()
  parents[loop.index] = { surface_index = lab.index, position = { 1, 2 } }
  assert.is_nil(ParentSurface.Get(loop, { x = 0, y = 0 }))
  parents[loop.index] = { surface_index = 4000000, position = { x = 0, y = 0 } }
  assert.is_nil(ParentSurface.Get(loop, { x = 0, y = 0 }))
  parents[loop.index] = "nonsense"
  assert.is_nil(ParentSurface.Get(loop, { x = 0, y = 0 }))
end)

test("Enters the force sandbox as a non-admin, with resets limited to admins", function()
  player.admin = false
  settings.global[Settings.onlyAdminsForceReset] = { value = true }
  storage.players[player.index].selectedSandbox = Sandbox.force
  Sandbox.Toggle(player.index)
end)

test("Moves into an interior of the force sandbox", function()
  assert.are_equal(Sandbox.force, recorded())
  assert.is.falsy(element(ToggleGUI.resetButton).enabled)
  forceLab = player.surface
  parents[interior.index] = { surface_index = forceLab.index, position = { x = 0, y = 0 } }
  player.teleport({ 0, 0 }, interior)
end)

test("Picks the personal sandbox from the dropdown, then returns to the force sandbox", function()
  local dropdown = element(ToggleGUI.selectedSandboxDropdown)
  dropdown.selected_index = Sandbox.player
  ToggleGUI.OnGuiDropdown({ player_index = player.index, element = dropdown })
  player.teleport({ 0, 0 }, forceLab)
end)

test("Still limits reset to admins on the force sandbox", function()
  assert.are_equal(forceLab.name, player.surface.name)
  assert.are_equal(Sandbox.force, recorded())
  assert.are_equal(Sandbox.player, storage.players[player.index].selectedSandbox)
  local reset = element(ToggleGUI.resetButton)
  assert.is.falsy(reset.enabled)
  assert.are.same({ "gui-description." .. ToggleGUI.resetButton .. "-only-admins" }, reset.tooltip)
end)
