const Remotes = require("@s/remotes")

const MODULES: { [string]: string } = {
	Cogmower = "LocalCogmowers",
	["Golden Cogmower"] = "LocalCogmowers",
	Cogturret = "LocalCogturrets",
	Mechsquito = "LocalMechsquitos",
	["Mega Mechsquito"] = "LocalMegaMechsquitos",
}

--- Models of the living robots of this kind.
return function(monster: string?): { Model }
	const models: { Model } = {}
	const name = MODULES[monster or ""]
	const module = if name then (Remotes.LocalAnimation :: any):FindFirstChild(name) else nil
	if not module then
		return models
	end

	--the game replaces this list whenever a robot dies
	const list = debug.getupvalue((require(module) :: any).Init, 1)
	for _, robot in (if type(list) == "table" then list else {}) :: any do
		if robot.Model and robot.Model.Parent then
			table.insert(models, robot.Model)
		end
	end
	return models
end
