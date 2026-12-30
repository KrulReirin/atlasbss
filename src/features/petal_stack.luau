--- Decides when a petal stack needs a petal now. No game access: tested offline.
---
--- One petal adds a stack and restarts the 8 second timer of the whole stack. Petals lie on the field
--- for 2 seconds and blooms drop some every 3 to 5 seconds, so a full stack only needs one of them.

const MAX_STACKS = 100

-- The next bloom can take this long to drop petals after the ones on the field are gone.
const SAFE_LEFT = 5

const function Due(stacks: number, left: number): boolean
	return stacks < MAX_STACKS or left <= SAFE_LEFT
end

return {
	MAX_STACKS = MAX_STACKS,
	SAFE_LEFT = SAFE_LEFT,
	Due = Due,
}
