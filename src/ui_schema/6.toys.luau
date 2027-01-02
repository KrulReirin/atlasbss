const UI = require("@s/ui_schema/builder")
const Field = require("@s/movement/field")
const Nectars = require("@s/utils/constants/planters/nectars")
const IsBeesmas = require("@s/remotes").IsBeesmas

return UI.Tab("Toys", "rbxassetid://10747361919", {
	UI.NavBar("Toys", {
		UI.Folder("Toys", {
			UI.Switch("Auto Toys", "toys_enabled", false),
			UI.Switch("Auto Honeystorm", "honeystorm", false),
			UI.Switch("Auto Wealth Clock", "wealth_clock", false),
			UI.Switch("Auto Sprout Summoner", "sprout_summoner", false),
			UI.Switch("Auto Bamboo Shoots", "bamboo_shoots", false, {
				Tooltip = "Uses your Rune at the Bamboo Field when it is ready and grows the shoots. Needs the Hive Combo Cadet badge and an active Hive Combo of the Rune's shape.",
			}),
			UI.Switch("Auto Meteor Shower", "meteor", false, { Cannon = true }),
		}, { Enabled = true }),

		UI.Folder("Dispensers", {
			UI.Switch("Auto Blueberry Dispenser", "dispenser_blueberry", false, { Group = true }),
			UI.Switch("Auto Honey Dispenser", "dispenser_honey", false, { Group = true }),
			UI.Switch("Auto Strawberry Dispenser", "dispenser_strawberry", false, { Group = true }),
			UI.Switch("Auto Treat Dispenser", "dispenser_treat", false, { Group = true }),
			UI.Switch("Auto Coconut Dispenser", "dispenser_coconut", false),
			UI.Switch("Auto Ant Pass Dispenser", "dispenser_antpass", false),
			UI.Switch("Auto Robo Pass Dispenser", "dispenser_robopass", false),
			UI.Switch("Auto Royal Jelly Dispenser", "dispenser_royaljelly", false, { Cannon = true }),
			UI.Switch("Auto Glue Dispenser", "dispenser_glue", false),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Beesmas", {
			UI.Switch("Auto Beesmas Feast", "beesmas_feast", false, { ShowIf = { Id = IsBeesmas } }),
			UI.Switch("Auto Candles", "candles", false),
			UI.Switch("Auto Gingerbread House", "gingerbread_house", false),
			UI.Switch("Auto Onett's Lid Art", "onett_lid_art", false),
			UI.Switch("Auto Samovar", "samovar", false),
			UI.Switch("Auto Stockings", "stockings", false),
			UI.Switch("Auto Snow Machine", "snow_machine", false),
			UI.Button("Check Gingerbread House", "check_gingerbread_house"),
		}, { Right = true }),

		UI.Folder("Memory Match", {
			UI.Switch("Auto Memory Match", "memorymatch_basic", false),
			UI.Switch("Auto Mega Memory Match", "memorymatch_mega", false),
			UI.Switch("Auto Night Memory Match", "memorymatch_night", false),
			UI.Switch("Auto Extreme Memory Match", "memorymatch_extreme", false),
			UI.Switch("Auto Winter Memory Match", "memorymatch_winter", false, { ShowIf = { Id = IsBeesmas } }),
			UI.Button("Configure Item Blacklist", "memorymatch_bl_open"),
		}),

		UI.Folder("Gummy Beacon", {
			UI.Switch("Auto Gummy Beacon", "gummy_beacon", false),
			UI.Switch("Auto Activate", "gummy_beacon_activate", false),
			UI.Dropdown("Allowed Fields", "gummy_beacon_fields_bl", nil, {}, {
				Field = true,
				Multiple = true,
				Blacklist = true,
				Values = Field.List,
			}),
		}, { Right = true }),
	}),
	UI.NavBar("Field Boosts", {
		UI.Folder("Boosters", {
			UI.Switch("Auto Boosters", "boosters_enabled", false),
			UI.Switch(
				"Require Field Booster",
				"boosters_required",
				false,
				{ Tooltip = "Requires a field booster before using any other boosters" }
			),
			UI.Dropdown(
				"Allowed Fields",
				"boosters_fields_bl",
				nil,
				{},
				{ Field = true, Multiple = true, Blacklist = true, Values = Field.List }
			),
			UI.Dropdown("Allowed Boosters", "boosters_allowed", {
				"Field Booster",
				"Blue Field Booster",
				"Red Field Booster",
				"Loaded Dice",
				"Smooth Dice",
				"Field Dice",
				"Glitter",
			}, nil, { Multiple = true }),

			UI.Switch("Farm Boosted Field", "boosters_farm", false, {
				Tooltip = "Farms an allowed field while it has more boost stacks than the chosen field",
			}),
			UI.Switch("Strong Boost Before Errands", "boosters_first", false, {
				Tooltip = "With 2 or more boost stacks, mobs, planters, toys, claims and quests wait until the boost ends",
			}),
			UI.Slider("Minimum Field Boost To Farm", "boosters_min", 1, 4, 1),
			UI.Slider("Wanted Field Boost", "boosters_wanted", 1, 4, 1),
			UI.Slider("Min Time Left To Roll Dice", "boosters_dice_time", 0, 120, 90),
		}, { Enabled = true }),

		UI.Folder("Wind Shrine", {
			UI.Switch("Auto Wind Shrine", "windshrine", false),
			UI.Switch("Farm Winds", "winds_farm", false),
			UI.Dropdown("Allowed Fields", "winds_fields_bl", nil, {}, {
				Field = true,
				Multiple = true,
				Blacklist = true,
				Values = Field.List,
			}),
			UI.TextBox("Item Name", "windshrine_item", "Gumdrops", { Width = 200 }),
			UI.TextBox("Amount", "windshrine_amount", 1, { Width = 200, Number = true }),
			UI.Button("Check Favour", "windshrine_check_favour"),
		}, { Right = true, Enabled_D = true }),
	}),
	UI.NavBar("Items", {
		UI.Folder("Stickers", {
			UI.Switch("Auto Sticker Stacker", "stacker", false),
			UI.Switch("Use Tickets If No Sticker", "stacker_tickets", true, {
				Indent = true,
				ShowIf = { Id = "stacker" },
			}),
			UI.Button("Configure Stickers", "sticker_stacker_open"),

			UI.Switch("Auto Discard Stickers", "stacker_discard", false, {
				Confirm = "Permanently discard unplaced stickers selected in Configure Stickers (Discard)?",
			}),
			UI.Button("Configure Stickers (Discard)", "sticker_discard_open"),

			UI.Switch("Collect Hidden Stickers", "hidden_stickers", false),

			UI.Switch("Auto Sticker Printer", "printer", false),
			UI.Dropdown("Egg Types", "printer_eggs", {
				"Basic Egg",
				"Silver Egg",
				"Gold Egg",
				"Diamond Egg",
				"Mythic Egg",
				"Star Egg",
				"Gifted Silver Egg",
				"Gifted Gold Egg",
				"Gifted Diamond Egg",
				"Gifted Mythic Egg",
			}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "printer" } }),
		}, { Enabled = true }),

		UI.Folder("Dapper Bear Shop", {
			UI.Switch("Auto Buy Beequips", "dapper", false),
			UI.Dropdown("Beequips To Buy", "dapper_buy", {
				"Candy Ring",
				"Rose Headband",
				"Autumn Sunhat",
				"Beret",
				"Camphor Lip Balm",
				"Bead Lizard",
				"Charm Bracelet",
				"Demon Talisman",
				"Pink Eraser",
				"Whistle",
				"Paperclip",
				"Camo Bandana",
				"Thumbtack",
				"Thimble",
				"Bandage",
				"Kazoo",
				"Bang Snap",
				"Smiley Sticker",
				"Bottle Cap",
				"Sweatband",
			}, nil, { Multiple = true }),
			UI.Slider("Allowed Slots", "dapper_slots", 1, 6, 6),
			UI.Slider("Lowest Potential", "dapper_potential", 0, 5, 4),
			UI.Slider("Most Honey (Billions)", "dapper_honey", 1, 1000, 100),
			UI.Slider("Tickets To Keep", "dapper_tickets", 0, 5000, 500),

			UI.Switch("Auto Delete Beequips", "bq_del", false),
			UI.Button("Configure Delete", "bqs_del_open"),

			UI.Switch("Show Real Potential", "bq_real_pot", false),
			UI.Switch("Show Wax Predictor", "bq_wax_predictor", false),
		}, { Right = true, Enabled_D = true }),
	}),

	UI.NavBar("Crafting", {
		UI.Folder("Materials", {
			UI.Switch("Auto Materials", "materials", false),
			UI.Button("Configure Materials", "materials_open"),
		}, { Enabled = true }),

		UI.Folder("Nectar Condenser", {
			UI.Switch("Auto Nectar Condenser", "condenser", false),
			UI.Dropdown("Nectars", "condenser_nectars", Nectars, nil, { Multiple = true }),
			UI.Slider("Hours Of Nectar To Keep", "condenser_keep", 0, 12, 8),
		}, { Right = true, Enabled_D = true }),

		UI.Folder("Blender", {
			UI.Switch("Auto Blender", "blender", false, {
				Tooltip = "Takes finished items and starts the next order. Never uses Tickets.",
			}),
			UI.Switch("Make Gear Materials First", "blender_prog", false, {
				Tooltip = "Makes what the next gear of Auto Progression is missing, only from its Allowed Materials.",
			}),
			UI.Dropdown("Items", "blender_items", {
				"RedExtract",
				"BlueExtract",
				"Glue",
				"Enzymes",
				"Oil",
				"Gumdrops",
				"MoonCharm",
				"Glitter",
				"StarJelly",
				"TropicalDrink",
				"PurplePotion",
				"SuperSmoothie",
				"SoftWax",
				"HardWax",
				"CausticWax",
				"SwirledWax",
				"FieldDice",
				"SmoothDice",
				"LoadedDice",
				"Turpentine",
			}, nil, { Multiple = true }),
			UI.Slider("Make Until I Have", "blender_goal", 1, 1000, 50),
			UI.Slider("Most Per Order", "blender_batch", 1, 500, 25),
			UI.Slider("Ingredients To Keep", "blender_reserve", 0, 10000, 100, { Step = 10 }),
			UI.Switch("Buy Missing Royal Jelly", "blender_rj_buy", false),
			UI.Slider("Honey To Keep (billions)", "blender_rj_keep", 0, 1000, 10),
			UI.Switch("Farm Coconuts For It", "coconut_fill", false, {
				Tooltip = "Farms the Coconut Field until the bag is full of Coconuts, then the chosen field again",
			}),
			UI.Slider("Farm Coconuts Below", "coconut_fill_low", 0, 480, 250, {
				Indent = true,
				ShowIf = { Id = "coconut_fill" },
			}),
		}, { Right = true, Enabled_D = true }),
	}),

	UI.NavBar("Hive", {
		UI.Folder("Royal Jelly", {
			UI.Label("Rolls the bees in these hive slots (column,row) until each is the wanted bee."),
			UI.Label("Gifted, event and mythic bees and bees with beequips are kept."),

			UI.Switch("Auto Royal Jelly", "hive_rj", false),
			UI.TextBox("Slots, like 4,9 1,10", "hive_rj_slots", ""),
			UI.Dropdown("Wanted Bee", "hive_rj_bee", {
				"Basic",
				"Bomber",
				"Brave",
				"Bumble",
				"Cool",
				"Hasty",
				"Looker",
				"Rad",
				"Rascal",
				"Stubborn",
				"Bubble",
				"Bucko",
				"Commander",
				"Demo",
				"Exhausted",
				"Fire",
				"Frosty",
				"Honey",
				"Rage",
				"Riley",
				"Shocked",
				"Baby",
				"Carpenter",
				"Demon",
				"Diamond",
				"Lion",
				"Music",
				"Ninja",
				"Shy",
				"Buoyant",
				"Fuzzy",
				"Precise",
				"Spicy",
				"Tadpole",
				"Vector",
			}, "Diamond"),
			UI.Switch("Must Be Gifted", "hive_rj_gifted", true),
			UI.Switch("Replace Ungifted Mythic Bees", "hive_rj_mythic", false),
			UI.Slider("Royal Jelly Limit (thousands)", "hive_rj_limit", 1, 500, 10),
			UI.Switch("Buy Royal Jelly With Honey", "hive_rj_buy", false),
			UI.Slider("Honey To Keep (billions)", "hive_rj_keep", 0, 1000, 10),
		}, { Enabled_D = true }),

		UI.Folder("Mutations", {
			UI.Label("Feeds Bitterberries to these bees until each has one of the wanted mutations."),

			UI.Switch("Auto Mutations", "hive_mutations", false),
			UI.TextBox("Slots, like 4,9 1,10", "hive_mutations_slots", ""),
			UI.Dropdown("Wanted Mutations", "hive_mutation_types", {
				"Convert Amount x",
				"Convert Amount +",
				"Gather Amount x",
				"Gather Amount +",
				"Attack x",
				"Attack +",
				"Energy",
				"Instant Conversion",
				"Movespeed",
				"Critical Chance",
				"Ability Rate",
			}, nil, { Multiple = true }),
			UI.Switch("Use Neonberries", "hive_neonberry", true, {
				Tooltip = "A radioactive bee mutates ten times as often. One Neonberry lasts about 10 minutes.",
			}),
			UI.Slider("Bitterberry Limit", "hive_berry_limit", 10, 5000, 500, { Step = 10 }),
		}, { Right = true, Enabled_D = true }),
	}),

	UI.NavBar("Progression", {
		UI.Folder("Progression", {
			UI.Label("Buys gear, hive slots and basic eggs in order. Route: blue."),

			UI.Switch("Auto Progression", "prog", false),
			UI.Dropdown("Allowed Materials", "prog_materials", {
				"Blueberry",
				"MagicBean",
				"SunflowerSeed",
				"Pineapple",
				"MoonCharm",
				"Stinger",
				"Gumdrops",
				"SoftWax",
				"RoyalJelly",
				"BlueExtract",
				"RedExtract",
				"Oil",
				"Enzymes",
				"Glue",
				"Glitter",
				"StarJelly",
				"TropicalDrink",
				"PurplePotion",
				"SuperSmoothie",
				"HardWax",
				"CausticWax",
				"SwirledWax",
				"Coconut",
				"SpiritPetal",
				"Diamond",
				"Turpentine",
				"ComfortingVial",
				"RefreshingVial",
			}, nil, { Multiple = true }),
			UI.Slider("Most Hive Slots", "prog_slots", 25, 50, 50),
			UI.TextBox("Import Route", "prog_import", nil, { Clear = true, Width = 200 }),
			UI.Button("Export Route", "prog_export"),
			UI.Button("Reset Route", "prog_reset"),
			UI.Space(10),

			UI.Label("Next hive slot: 0?", "prog_next_slot"),
			UI.Label("Next item: ?", "prog_next_item"),
			UI.Label("Requirements: ?", "prog_reqs"),
		}),
	}),

	--[[ UI.Folder("Progression", {
		UI.Label("Documentation and hive features are not done yet"),
		UI.Label("Default route is blue."),

		UI.Switch("Auto Progression", "prog", false),
		UI.TextBox("Import Route", "prog_import", nil, { Clear = true, Width = 200 }),
		UI.Button("Export Route", "prog_export"),
		UI.Button("Reset Route", "prog_reset"),
		UI.Space(10),

		UI.Label("Next hive slot: 0?", "prog_next_slot"),
		UI.Label("Next item: ?", "prog_next_item"),
		UI.Label("Requirements: ?", "prog_reqs"),
	}), ]]

	--todo pathfinding moon amulet
	--[[ UI.Folder("Auto Moon Amulet", {
		UI.Switch("Auto Moon Amulet", "moon_amulet", false, {
			Tooltip = "This will stop after finding an amulet to replace",
		}),
		UI.Button("Configure Amulet (Moon)", "moon_amulet_open"),
	}, { Right = true }), ]]

	--[[ UI.Folder("Auto Star Amulet", {
		UI.Switch(
			"Auto Star Amulet",
			"star_amulet",
			false,
			{ Cannon = true, Tooltip = "This will stop after finding an amulet to replace" }
		),
		UI.Switch("Roll Double Passive", "star_amulet_double", false),
		UI.Button("Configure Amulet (Star)", "star_amulet_open"),
		UI.Space(5),

		UI.Label("Available Rolls: 0?", "star_amulet_rolls"),
		UI.Button("Refresh Available Rolls", "star_amulet_refresh"),
	}, { Right = true }),

	UI.Folder("Hive", {
		UI.Button("Select Position (Bee)", "hive_bee_open"),
		UI.Switch("Auto Gifted Basic Bee", "hive_gifted_basic", false, { Bee = true }),
		UI.Switch("Purchase Basic Eggs", "hive_buy_eggs", true),
		UI.Slider("Amount To Purchase (Eggs)", "hive_eggs_amount", 5, 100, 10, { Step = 5 }),
		UI.Switch("Purchase Royal Jelly", "hive_buy_rj", true),
		UI.Slider("Amount To Purchase (RJ)", "hive_rj_amount", 10, 100, 100, { Step = 10 }),
		UI.Switch("Buy All At Once", "hive_buy_all", false),

		-- stylua: ignore
		UI.Label("Warning: Buying all at once using custom amounts that are not possible in the game (basic eggs >1) could be detected, use at your own risk"),
		UI.Space(10),

		UI.Switch("Auto Level Up Hive", "hive_lvl_up", false),
		UI.Switch("Auto Buy Treats", "hive_buy_treats", false),
		UI.Switch("Buy All At Once (Level)", "hive_lvl_up_buy_all", false),
		UI.Slider("Target Level", "hive_target_lvl", 2, 25, 10),

		UI.Label("Honey Needed: 0?", "hive_honey_needed"),
		UI.Button("Refresh Honey", "hive_refresh_honey"),
	}, { Right = true }), ]]
})
