--- Number in an icon link, whichever of the two link forms the game uses.
const function AssetId(icon: string): number?
	const match = string.match(icon, "%d+")
	return if match then tonumber(match) else nil
end

return {
	AssetId = AssetId,
}
