"""Resolved-prototype expectations for Stargate Network. Values mirror stargate-network/README.md."""

import math
import os
import re
from pathlib import Path

from prototype_checks import KG

# The bulk materials delivered to the construction site, each a whole number of stacks, the kit, and
# the technology. Space Age is required, so there is no base game profile.
SPACE_AGE = {
    "requirements": [("tungsten-plate", 250), ("holmium-plate", 300), ("superconductor", 200), ("supercapacitor", 200)],
    "slots": 11,
    "kit": [("quantum-processor", 16), ("supercapacitor", 10), ("quality-module-3", 8), ("tungsten-plate", 50),
            ("refined-concrete", 100), ("superconductor", 50), ("holmium-plate", 50)],
    "packs": ["automation-science-pack", "logistic-science-pack", "chemical-science-pack",
              "production-science-pack", "utility-science-pack", "space-science-pack",
              "metallurgic-science-pack", "agricultural-science-pack", "electromagnetic-science-pack",
              "cryogenic-science-pack"],
    "prerequisites": ["quantum-processor", "fusion-reactor", "speed-module-3", "productivity-module-3",
                      "efficiency-module-3", "quality-module-3"],
}
# Space Age with Quality switched off: efficiency modules replace quality modules.
NO_QUALITY = {
    "kit": [("efficiency-module-3", 8) if name == "quality-module-3" else (name, n) for name, n in SPACE_AGE["kit"]],
    "prerequisites": [p for p in SPACE_AGE["prerequisites"] if p != "quality-module-3"],
}
# tests/mods/bte-stargate-network-bill-test replaces the bill with 150 iron plates, rounded up to 2 stacks.
OVERRIDDEN = {"requirements": [("iron-plate", 200)], "slots": 2}
ITEM_TYPES = ["item", "module", "capsule", "tool", "ammo", "armor", "gun", "repair-tool",
              "item-with-entity-data", "rail-planner", "spidertron-remote", "space-platform-starter-pack"]
BUILDINGS = ["bte-sgn-construction-site", "bte-sgn-assembling", "bte-sgn-gate"]


def check(t):
    global REQUIREMENTS, SLOTS, KIT_INGREDIENTS, STARGATE_PACKS, PREREQUISITES
    # The mod requires Space Age: a dump without it must fail here, not pass against other expectations.
    t.check("Space Age is loaded", "tungsten-plate" in t.raw.get("item", {}), True)
    profile = SPACE_AGE
    if "quality-module-3" not in t.raw.get("module", {}):
        profile = {**profile, **NO_QUALITY}
    bill = t.raw.get("mod-data", {}).get("bte-sgn-construction-bill", {}).get("data", {})
    if [r["name"] for r in bill.get("requirements", [])] == ["iron-plate"]:
        profile = {**profile, **OVERRIDDEN}
    REQUIREMENTS, SLOTS, KIT_INGREDIENTS = profile["requirements"], profile["slots"], profile["kit"]
    STARGATE_PACKS, PREREQUISITES = profile["packs"], profile["prerequisites"]
    check_kit(t)
    check_construction_plan(t)
    check_buildings(t)
    check_graphics(t)
    check_gui_sprites(t)
    check_addresses(t)
    check_technology(t)
    check_velarium(t)
    t.locale("bte-")


def sized(sprite):
    """The sprite with `size` spelled out as width and height, as the sprite sheet check reads them."""
    sheet = dict(sprite)
    if "size" in sheet:
        sheet.setdefault("width", sheet["size"])
        sheet.setdefault("height", sheet["size"])
    return sheet


def check_gui_sprites(t):
    """The gate window shows a diagram for each station mode (scripts/gui.lua), and the map shows the
    gate closed and open. Headless runs never load sprite files, so each file must be checked here."""
    for mode in ("single", "right", "left"):
        sprite = t.prototype("sprite", f"bte-sgn-station-{mode}")
        if sprite:
            t.check(f"station {mode} diagram", sprite.get("filename"),
                    f"__bte-stargate-network__/graphics/gui/station-{mode}.png")
            t.sprite_sheet(f"station {mode} diagram", sized(sprite))
    for name in ("bte-sgn-map", "bte-sgn-map-open"):
        sprite = t.prototype("sprite", name)
        if sprite:
            t.sprite_sheet(f"{name} map sprite", sized(sprite))


# The hand-picked Space Age addresses of stargate-network/PLAN.md, as coordinate glyph numbers, and
# their points of origin.
ADDRESSES = {
    "nauvis": ([18, 13, 19, 31, 3, 16], 0x2D36),
    "vulcanus": ([18, 12, 3, 6, 19, 8], 0x2D5E),
    "gleba": ([18, 13, 11, 19, 24, 10], 0x2D44),
    "fulgora": ([18, 23, 8, 1, 27, 32], 0x102C7),
    "aquilo": ([18, 12, 24, 6, 19, 26], 0x2D65),
}


def fnv(text):
    """FNV-1a, 32 bit, as prototypes/addresses.lua computes it."""
    h = 2166136261
    for byte in text.encode("utf-8"):
        h = ((h ^ byte) * 16777619) % 2**32
    return h


def xorshift(x):
    x = x or 1
    x ^= (x << 13) % 2**32
    x ^= x >> 17
    x ^= (x << 5) % 2**32
    return x


def draw(name, attempt):
    left, seed, coordinates = list(range(1, 33)), fnv(f"{name}#{attempt}"), []
    for _ in range(6):
        seed = xorshift(seed)
        coordinates.append(left.pop(seed % len(left)))
    return coordinates


def expected_addresses(planets, pool):
    """The table prototypes/addresses.lua builds, repeated independently."""
    result = {name: {"coordinates": c, "origin": o} for name, (c, o) in ADDRESSES.items() if name in planets}
    taken = {tuple(c) for c, _ in ADDRESSES.values()}
    origin_taken = set()
    for name in sorted(p for p in planets if p not in ADDRESSES):
        attempt = 0
        while tuple(draw(name, attempt)) in taken:
            attempt += 1
        coordinates = draw(name, attempt)
        taken.add(tuple(coordinates))
        start = fnv(f"{name}#origin") % len(pool)
        index = next(((start + step) % len(pool) for step in range(len(pool))
                      if (start + step) % len(pool) not in origin_taken), start)
        origin_taken.add(index)
        result[name] = {"coordinates": coordinates, "origin": pool[index]}
    return result


def check_addresses(t):
    """Every planet has a seven-glyph address (prototypes/addresses.lua), with signals for its glyphs."""
    for n in range(1, 33):
        signal = t.prototype("virtual-signal", f"bte-sgn-glyph-{n:02d}")
        if signal:
            t.check(f"glyph {n:02d} icon", signal.get("icon"), f"__bte-stargate-network__/graphics/glyphs/glyph-{n:02d}.png")
            t.sprite_sheet(f"glyph {n:02d} icon", {"filename": signal["icon"], "width": 64, "height": 64})
            t.check(f"glyph {n:02d} is in the glyph subgroup", signal.get("subgroup"), "bte-sgn-glyphs")
    table = t.raw.get("mod-data", {}).get("bte-sgn-addresses", {}).get("data", {}).get("planets", {})
    planets = sorted(t.raw.get("planet", {}))
    t.check("every planet has an address", sorted(table), planets)
    lua = (t.mods["bte-stargate-network"] / "prototypes" / "glyphs.lua").read_text(encoding="utf-8")
    pool = [int(cp, 16) for cp in re.findall(r"0x([0-9A-F]+),", lua.split("origin_pool", 1)[1])]
    expected = expected_addresses(planets, pool)
    for name in planets:
        address = table.get(name, {})
        coordinates = address.get("coordinates", [])
        t.check(f"{name} address", coordinates, expected[name]["coordinates"])
        t.check(f"{name} point of origin", address.get("origin"), expected[name]["origin"])
        t.check(f"{name} address has six different coordinate glyphs",
                len(set(coordinates)) == 6 and all(1 <= n <= 32 for n in coordinates), True)
        signal = t.prototype("virtual-signal", f"bte-sgn-origin-{name}")
        if signal:
            t.check(f"{name} origin signal named in the table", address.get("origin_signal"), f"bte-sgn-origin-{name}")
            icon = f"__bte-stargate-network__/graphics/glyphs/origin-{address.get('origin', 0):X}.png"
            t.check(f"{name} origin icon", signal.get("icon"), icon)
            t.sprite_sheet(f"{name} origin icon", {"filename": icon, "width": 64, "height": 64})
    t.check("addresses are unique", len({tuple(a.get("coordinates", [])) for a in table.values()}), len(table))
    if len([name for name in table if name not in ADDRESSES]) <= len(pool):
        t.check("points of origin are unique", len({a.get("origin") for a in table.values()}), len(table))
    # The "mod planets" run (tests/run-prototype-tests.sh) loads three test planets whose origins collide.
    if os.environ.get("BTE_EXPECT_TEST_PLANETS") == "1":
        test_planets = ["bte-sgn-test-alpha", "bte-sgn-test-beta", "bte-sgn-test-eta"]
        t.check("the test planets are loaded", [p for p in test_planets if p in table], test_planets)
        t.check("colliding test planets take the next free origins", [table.get(p, {}).get("origin") for p in test_planets],
                [pool[10], pool[11], pool[12]])
    # Every icon a planet could be given exists, and the folder holds no others (headless runs never load sprites).
    folder = t.mods["bte-stargate-network"] / "graphics" / "glyphs"
    origins = sorted(set(pool) | {o for _, o in ADDRESSES.values()})
    wanted = {f"glyph-{n:02d}" for n in range(1, 33)} | {f"origin-{cp:X}" for cp in origins}
    t.check("glyph folder holds exactly the needed icons", sorted(p.stem for p in folder.glob("*.png")), sorted(wanted))
    for cp in origins:
        t.sprite_sheet(f"origin U+{cp:X} icon", {"filename": f"__bte-stargate-network__/graphics/glyphs/origin-{cp:X}.png",
                                                  "width": 64, "height": 64})


def stack_size(t, name):
    for type_name in ITEM_TYPES:
        prototype = t.raw.get(type_name, {}).get(name)
        if prototype:
            return prototype["stack_size"]
    raise KeyError(name)


def check_kit(t):
    t.recipe("bte-sgn-construction-kit", time=60, category="crafting",
             ingredients=KIT_INGREDIENTS, results=[("bte-sgn-construction-kit", 1)])
    item = t.prototype("item", "bte-sgn-construction-kit")
    if item:
        t.check("kit places the construction site", item.get("place_result"), "bte-sgn-construction-site")
        t.check("kit stack size", item.get("stack_size"), 1)
        t.check("kit weight", item["weight"], 1000 * KG)
        lift = t.raw["utility-constants"]["default"]["default_rocket_lift_weight"]
        t.check("kits per cargo rocket", lift // item["weight"], 1)


def check_construction_plan(t):
    """The site's slots hold one stack of filtered space per stack of each material."""
    site = t.prototype("container", "bte-sgn-construction-site")
    plan = t.prototype("mod-data", "bte-sgn-construction")
    if site is None or plan is None:
        return
    data = plan["data"]
    t.check("construction plan materials", [(r["name"], r["amount"]) for r in data["requirements"]], REQUIREMENTS)
    first_slot = 1
    for requirement in data["requirements"]:
        slots = math.ceil(requirement["amount"] / stack_size(t, requirement["name"]))
        t.check(f"{requirement['name']} slot layout", (requirement["first_slot"], requirement["slots"]), (first_slot, slots))
        first_slot += slots
    t.check("construction site slots hold the whole bill", site["inventory_size"], first_slot - 1)
    t.check("construction site slot count", site["inventory_size"], SLOTS)
    t.check("construction plan build time (ticks)", data["build_ticks"], 3600)
    t.check("construction plan stages", data["stages"], 6)
    # Whole stacks, so a delivery can never exceed the bill.
    t.check("every bulk amount is a whole number of stacks",
            [(r["name"], r["amount"] % stack_size(t, r["name"])) for r in data["requirements"]],
            [(name, 0) for name, _ in REQUIREMENTS])
    t.check("construction site inventory has filters", site.get("inventory_type"), "with_filters_and_bar")
    t.check("construction site ignores quality slot bonus", site.get("quality_affects_inventory_size"), False)
    for name, _ in REQUIREMENTS:
        t.check(f"{name} is a valid item", any(name in t.raw.get(type_name, {}) for type_name in ITEM_TYPES), True)


def check_buildings(t):
    remnants = t.prototype("corpse", "bte-sgn-remnants")
    if remnants:
        t.check("remnants lie on the remnants layer", remnants.get("final_render_layer"), "remnants")
    for wreck in ("pit", "half"):
        corpse = t.prototype("corpse", "bte-sgn-remnants-" + wreck)
        if corpse:
            t.check(f"the {wreck} remnants lie on the remnants layer, as the gate's", [corpse.get("final_render_layer"),
                    corpse.get("tile_width"), corpse.get("tile_height")], ["remnants", 14, 14])
            t.check(f"the {wreck} remnants have their own wreck and shadow",
                    [layer.get("filename", "").rsplit("/", 1)[-1] for layer in corpse.get("animation", {}).get("layers", [])],
                    [f"remnants-{wreck}-main.png", f"remnants-{wreck}-shadow.png"])
    t.check("a destroyed construction site leaves the pit",
            (t.prototype("container", BUILDINGS[0]) or {}).get("corpse"), "bte-sgn-remnants-pit")
    t.check("an assembling gate has no corpse of its own: the script places its stage's",
            (t.prototype("simple-entity-with-owner", BUILDINGS[1]) or {}).get("corpse"), None)
    t.check("a destroyed gate leaves the finished gate's remnants",
            (t.prototype("assembling-machine", BUILDINGS[2]) or {}).get("corpse"), "bte-sgn-remnants")
    plan = (t.prototype("mod-data", "bte-sgn-construction") or {}).get("data", {})
    t.check("the plan names a wreck for each of the six pictures", plan.get("remnants"),
            ["bte-sgn-remnants-pit"] * 3 + ["bte-sgn-remnants-half"] * 2 + ["bte-sgn-remnants"])
    site = t.prototype("container", "bte-sgn-construction-site")
    assembling = t.prototype("simple-entity-with-owner", "bte-sgn-assembling")
    gate = t.prototype("assembling-machine", "bte-sgn-gate")
    for name, entity in zip(BUILDINGS, (site, assembling, gate)):
        if entity is None:
            continue
        t.check(f"{name} footprint", t.footprint(entity), (14, 14))
        # The 2x2 grid snaps the origin to even coordinates; the building's centre is one tile south-east of it,
        # so the rails (odd coordinates) and the 4 | rail | gap | rail | 4 layout fall on whole rail cells.
        t.check(f"{name} collision box", entity["collision_box"], [[-5.9, -5.9], [7.9, 7.9]])
        t.check(f"{name} selection box", entity["selection_box"], [[-6, -6], [8, 8]])
        t.check(f"{name} builds on the rails' 2x2 grid", entity.get("build_grid_size"), 2)
        t.check(f"{name} requires planetary gravity", entity.get("surface_conditions"),
                [{"property": "gravity", "min": 0.1}])
    if site:
        t.check("construction site returns the kit when mined", site.get("minable", {}).get("result"),
                "bte-sgn-construction-kit")
    for name, entity in (("assembling gate", assembling), ("gate", gate)):
        if entity is None:
            continue
        t.check(f"{name} cannot be mined", "minable" in entity, False)
        t.check(f"{name} cannot be deconstructed", "not-deconstructable" in entity.get("flags", []), True)
        t.check(f"{name} is not blueprintable", "not-blueprintable" in entity.get("flags", []), True)
        t.check(f"{name} cannot be copy-pasted", entity.get("allow_copy_paste"), False)
    if assembling:
        t.check("assembling gate starts on its first picture", assembling.get("random_variation_on_create"), False)
    if gate:
        # The gate is an assembling machine on a hidden no-op recipe, for its power, circuit condition, and veil.
        t.check("gate is powered through its capacitor", gate.get("energy_source", {}).get("type"), "void")
        t.check("gate runs the portal recipe", gate.get("fixed_recipe"), "bte-sgn-portal")
        t.check("gate takes no modules", gate.get("module_slots", 0), 0)
        t.check("gate has a circuit connection, for its Control post", "circuit_connector" in gate, True)
        t.check("no player wire reaches the gate itself, only its posts", gate.get("circuit_wire_max_distance"), 0)
        t.check("characters can walk into the gate",
                sorted(set(gate.get("collision_mask", {}).get("layers", {"player": True})) & {"player", "is_object"}), [])
    # The barriers over the machinery stop characters, spidertron legs, and vehicles.
    for name in ("bte-sgn-side-block", "bte-sgn-cabinet-block", "bte-sgn-rack-block"):
        barrier = t.prototype("simple-entity-with-owner", name)
        if barrier:
            t.check(f"{name} is on the barrier layer only", barrier.get("collision_mask", {}).get("layers"), {"bte-sgn-barrier": True})
    for kind, name, expected in (("character", "character", True), ("spider-leg", "spidertron-leg-1", True),
                                 ("car", "car", True), ("car", "tank", True), ("unit", "small-biter", True)):
        entity = t.prototype(kind, name)
        if entity:
            t.check(f"{name} collides with the gate's barriers: {expected}",
                    "bte-sgn-barrier" in entity.get("collision_mask", {}).get("layers", {}), expected)
    capacitor = t.prototype("electric-energy-interface", "bte-sgn-capacitor")
    if capacitor:
        source = capacitor.get("energy_source", {})
        t.check("capacitor draws as an ordinary consumer, not accumulator storage", source.get("usage_priority"), "secondary-input")
        t.check("capacitor charges at up to 1.25 GW (upkeep, leak, and 200 MW) and gives nothing back",
                (source.get("input_flow_limit"), source.get("output_flow_limit")), ("1250MW", "0W"))
        t.check("capacitor covers the gate", capacitor.get("collision_box"), [[-6.9, -6.9], [6.9, 6.9]])
        t.check("capacitor collides with nothing", capacitor.get("collision_mask", {}).get("layers"), {})
    power = t.prototype("mod-data", "bte-sgn-power")
    dialing = t.prototype("mod-data", "bte-sgn-dialing")
    t.check("a dial is seven chevrons of 2.5 s with the dialing computer and 0.75 s with a DHD, the computer at 10 % more energy",
            dialing and dialing["data"], {"chevrons": 7, "computer_chevron_ticks": 150, "dhd_chevron_ticks": 45, "computer_cost": 0.1,
                                          "limit_ticks": 38 * 3600, "warning_ticks": 35 * 3600, "critical_ticks": 2 * 3600,
                                          "kawoosh_reach": 12, "kawoosh_ticks": 90})
    # scripts/gate.lua's VEIL_FORM_TICKS: the kawoosh must be over before anything can travel.
    t.check("the kawoosh ends before the veils form (120 ticks)", dialing and dialing["data"]["kawoosh_ticks"] < 120, True)
    overload = t.prototype("projectile", "bte-sgn-overload")
    atomic = t.prototype("projectile", "atomic-rocket")
    if overload and atomic:
        def radii(action):
            found = []
            if isinstance(action, dict):
                if isinstance(action.get("radius"), (int, float)):
                    found.append(action["radius"])
                for value in action.values():
                    found += radii(value)
            elif isinstance(action, list):
                for value in action:
                    found += radii(value)
            return found
        t.check("the atomic rocket has blast radii to scale", len(radii(atomic["action"])) > 0, True)
        t.check("the overload blast is half as large again as an atomic rocket's (a reactor meltdown)",
                radii(overload["action"]), [r * 1.5 for r in radii(atomic["action"])])
    kawoosh = t.prototype("animation", "bte-sgn-kawoosh")
    if kawoosh:
        t.check("the kawoosh has 36 frames, drawn additively", (kawoosh.get("frame_count"), kawoosh.get("blend_mode")), (36, "additive"))
    glow = t.prototype("sprite", "bte-sgn-chevron-glow")
    if glow:
        t.check("the chevron glow is additive", glow.get("blend_mode"), "additive")
        t.check("and shows by day", glow.get("draw_as_glow"), True)
    for name in ("open-ticks", "kawoosh-ticks", "chevrons", "dialing", "connected", "receiving", "train-passing"):
        t.check(f"the gate's {name} output signal exists", t.prototype("virtual-signal", "bte-sgn-" + name) is not None, True)
    output = t.prototype("constant-combinator", "bte-sgn-output")
    if output:
        t.check("the circuit output cannot be selected", output.get("selectable_in_game"), False)
        t.check("nor collides", output.get("collision_mask", {}).get("layers"), {})
        t.check("nor is blueprinted", "not-blueprintable" in output.get("flags", []), True)
        t.check("nor is mined", output.get("minable"), None)
    t.check("a gate stores 10 GJ, upkeep 1 GW, charges at 1 GW, refills at 200 MW",
            power and [power.get("data", {}).get(k) for k in ("capacity", "upkeep", "charge_rate", "refill")], [10e9, 1e9, 1e9, 200e6])
    for name in ("bte-sgn-open", "bte-sgn-close", "bte-sgn-depart", "bte-sgn-arrive",
                 "bte-sgn-car-in", "bte-sgn-car-out"):
        sound = t.raw.get("sound", {}).get(name)
        t.check(f"{name} sound exists", sound is not None, True)
        if sound:
            file = re.fullmatch(r"__bte-stargate-network__/(.+)", sound.get("filename", ""))
            t.check(f"{name} file exists", bool(file) and (t.mods["bte-stargate-network"] / file[1]).is_file(), True)
    # Opening and shutdown never swap walls. Every power/frost state keeps the selected base,
    # below the back veil, with only the upper arch above travellers.
    for label, layer in (("body", "floor-mechanics-under-corpse"), ("top", "elevated-object")):
        companion = t.prototype("simple-entity-with-owner", f"bte-sgn-{label}")
        if not companion:
            continue
        t.check(f"{label} collides with nothing", companion.get("collision_mask", {}).get("layers"), {})
        order = "inner walls stay under the back veil throughout shutdown" if label == "body" else "arch stays above travellers"
        t.check(order, companion.get("render_layer"), layer)
        t.check(f"{label} keeps its variation", companion.get("random_variation_on_create"), False)
        layouts = [("main", []), ("main-single", []), ("main-double", ["chevrons-right"]),
                   ("main-double", ["chevrons-left"])] if label == "body" else [("top", [])]
        glow = "glow-lights" if label == "body" else "glow-lights-high"
        variations = companion.get("pictures", [])
        # Three lit states per layout, then one unlit variation per layout (no power reaches the gate),
        # then one yellow starting-up variation per layout.
        t.check(f"{label} has three states, an unlit and a starting picture per layout", len(variations), 5 * len(layouts))
        lit = 3 * len(layouts)
        for n, variation in enumerate(variations):
            starting = n >= lit + len(layouts)
            unlit = lit <= n < lit + len(layouts)
            base, arrows = layouts[n - lit - len(layouts)] if starting else layouts[n - lit] if unlit else layouts[n // 3]
            sprites = variation["layers"]
            suffix = base.removeprefix("main") if label == "body" else ""
            if unlit:
                parts = [base]
            elif starting or n % 3 < 2:
                parts = [base, glow + suffix, "glow-locks" + (suffix if label == "body" else "-high")]
            elif label == "body":
                parts = ["frost"] + (["frozen-ramp" + suffix] if suffix else [])
            else:
                parts = ["top-frozen"]
            t.check(f"{label} variation {n + 1} sheets", [s["filename"].rsplit("stargate-", 1)[-1] for s in sprites],
                    [f"{name}.png" for name in parts + arrows])
            if starting or (not unlit and n % 3 < 2):
                lamp = sprites[1]
                t.check(f"{label} lamps glow", (lamp.get("blend_mode"), lamp.get("draw_as_glow")), ("additive", True))
                ready = variations[0 if starting else (n // 3) * 3]["layers"][1].get("tint")
                t.check(f"{label} alarm and start-up change tint", lamp.get("tint") != ready, starting or n % 3 == 1)
            for sprite in sprites:
                name = sprite["filename"].rsplit("/", 1)[-1]
                t.sprite_sheet(f"{label} {name}", sprite)
                shift = exported_shift(t, sprite["filename"])
                t.check(f"{label} {name} shift puts the picture on the gate", [round(v, 4) for v in sprite["shift"]],
                        [round(shift[0], 4), round(shift[1] - 2, 4)])
    # Station mode (scripts/railway.lua): vanilla rails only the script places, on the rail layer alone so
    # they fit inside the gate yet still block and join player rails, and an invisible station.
    rail = t.prototype("straight-rail", "bte-sgn-rail")
    if rail:
        t.check("station rail is on the rail layer only", rail.get("collision_mask", {}).get("layers"), {"rail": True})
        t.check("station rail cannot be mined", "minable" in rail, False)
        vanilla = dict(t.prototype("straight-rail", "straight-rail").get("pictures", {}))
        pictures = dict(rail.get("pictures", {}))
        layers = pictures.pop("render_layers", {})
        vanilla.pop("render_layers", None)
        t.check("station rail keeps the vanilla look", pictures == vanilla, True)
        # Never drawn: the gate draws its own track on a ramp in the ground picture.
        t.check("station rail is drawn under the ground", set(layers.values()), {"zero"})
    splash = t.raw.get("animation", {}).get("bte-sgn-splash")
    t.check("each train carriage's splash exists, 16 frames", splash and splash.get("frame_count"), 16)
    hidden = t.prototype("straight-rail", "bte-sgn-rail-hidden")
    if hidden:
        t.check("hidden rail is drawn under the ground", set(hidden.get("pictures", {}).get("render_layers", {}).values()), {"zero"})
        t.check("hidden rail is on the rail layer only", hidden.get("collision_mask", {}).get("layers"), {"rail": True})
    station = t.prototype("train-stop", "bte-sgn-station")
    if station:
        t.check("station collides with nothing", station.get("collision_mask", {}).get("layers"), {})
        t.check("station cannot be mined", "minable" in station, False)
        t.check("station is not blueprintable", "not-blueprintable" in station.get("flags", []), True)
    # The tug (scripts/railway.lua): an invisible locomotive with almost no length and no fuel.
    tug = t.prototype("locomotive", "bte-sgn-tug")
    if tug:
        t.check("tug is hidden", tug.get("hidden"), True)
        t.check("tug cannot be mined", "minable" in tug, False)
        t.check("tug is not blueprintable", "not-blueprintable" in tug.get("flags", []), True)
        t.check("tug is not selectable", tug.get("selectable_in_game"), False)
        t.check("tug needs no fuel", tug.get("energy_source", {}).get("type"), "void")
        t.check("tug takes almost no rail", (tug.get("connection_distance"), tug.get("joint_distance")), (0, 0.1))
    portal = t.raw.get("recipe", {}).get("bte-sgn-portal")
    t.check("portal recipe exists", portal is not None, True)
    if portal:
        t.check("portal recipe is hidden", portal.get("hidden"), True)
        t.check("portal recipe has no ingredients or results",
                (portal.get("ingredients") or [], portal.get("results") or []), ([], []))
        t.check("portal recipe category", portal.get("categories"), ["bte-sgn-portal"])
    t.check("gate is sturdier than the site", (gate or {}).get("max_health", 0) > (site or {}).get("max_health", 0), True)


def exported_shift(t, filename):
    """The shift a generated sheet's .lua file records, which util.sprite_load adds to the prototype's own."""
    match = re.fullmatch(r"__([^/]+)__/(.+)\.png", filename)
    text = (t.mods[match[1]] / f"{match[2]}.lua").read_text()
    found = re.search(r"shift = \{(-?[\d.]+), (-?[\d.]+)\}", text)
    return [float(found[1]), float(found[2])]


def check_graphics(t):
    """Original tools/sprites art: platform and ring in main and shadow, with an additive light layer on the gate.

    The assembling gate has one picture per build stage, which the runtime switches between.
    """
    t.check("the gate strikes no arcs (Stargate's charging arc and its zap are gone)",
            "bte-sgn-charge-arc" in t.raw.get("beam", {}) or "bte-sgn-charge-zap" in t.raw.get("sound", {}), False)
    suffixes = ("glow-lights.png", "main.png", "frozen.png", "shadow.png")

    def layers(sprites):
        return [(next(x for x in suffixes if s["filename"].endswith(x)), bool(s.get("draw_as_shadow"))) for s in sprites]

    plain = [("main.png", False), ("shadow.png", True)]
    frozen = [("frozen.png", False), ("shadow.png", True)]
    site = t.prototype("container", "bte-sgn-construction-site")
    assembling = t.prototype("simple-entity-with-owner", "bte-sgn-assembling")
    gate = t.prototype("assembling-machine", "bte-sgn-gate")
    pictures = {}
    if site:
        pictures["construction site"] = [site["picture"]]
    if assembling:
        pictures.update({f"assembling stage {n}": [p] for n, p in enumerate(assembling["pictures"][:6], 1)})
        pictures.update({f"frozen assembling stage {n}": [p] for n, p in enumerate(assembling["pictures"][6:], 1)})
        # Six stages, then the same six frozen (scripts/construction.lua adds six while frozen).
        t.check("assembling gate stage pictures", len(assembling["pictures"]), 12)
        if site:
            t.check("the first build stage reuses the construction site's picture",
                    [s["filename"] for s in assembling["pictures"][0]["layers"]],
                    [s["filename"] for s in site["picture"]["layers"]])
    if gate:
        pictures["gate"] = [gate["graphics_set"]["animation"]]
        t.check("gate leaves the veil to its companions", gate["graphics_set"].get("working_visualisations"), None)
        t.check("the gate itself does not freeze: its heat store decides", gate.get("heating_energy"), None)
    store = t.prototype("reactor", "bte-sgn-heat-store")
    if store:
        buffer = store.get("heat_buffer", {})
        t.check("the heat store has twelve ports", len(buffer.get("connections", [])), 12)
        # The gate's art draws a heat port box at these ports (tools/sprites/lib/sgn-port-boxes.js,
        # PORT_BOXES, kept in step): four a side a tile towards the back, two on the back, two on the front.
        def at(position):
            return (position["x"], position["y"]) if isinstance(position, dict) else tuple(position)
        ports = sorted(at(c.get("position")) for c in buffer.get("connections", []))
        t.check("the heat ports sit where the gate's art expects them", ports, sorted([
            (-4.5, -5.5), (6.5, -5.5), (6.5, 7.5), (-4.5, 7.5),
            *[(7.5, y) for y in (-4.5, -1.5, 1.5, 4.5)], *[(-5.5, y) for y in (-4.5, -1.5, 1.5, 4.5)]]))
        # One reactor (40 MW) beside the gate brings it from 15 to 30 degrees, where it is warm as any
        # Aquilo building is, in 10 minutes, net of the gate's 5 MW draw.
        t.check("one reactor warms the gate in 10 minutes", round(1.4e9 * (30 - 15) / (40e6 - 5e6) / 60), 10)
        t.check("the heat store's capacity and top", (buffer.get("specific_heat"), buffer.get("max_temperature")), ("1.4GJ", 1000))
        t.check("it burns nothing", store.get("energy_source", {}).get("type"), "void")
        t.check("one patch for each port", len(store.get("heat_connection_patches_connected", [])), 12)
    if gate:
        resist = {r["type"]: r.get("percent") for r in gate.get("resistances", [])}
        t.check("lightning never harms a gate", resist.get("electric"), 100)
    bolt = t.prototype("lightning-attractor", "bte-sgn-lightning")
    if bolt:
        # It keeps all of each strike (1 GJ) for the gate's bank, which takes it (scripts/gate.lua,
        # Gate.update_lightning), and draws the bolt onto the top chevron from 12 tiles behind the centre.
        t.check("the gate's attractor keeps the whole strike", (bolt.get("efficiency"), bolt["energy_source"].get("drain")), (1, "0J"))
        t.check("its buffer holds ten strikes", bolt["energy_source"].get("buffer_capacity"), "10000MJ")
        t.check("it gives nothing to an electric network", bolt["energy_source"].get("output_flow_limit"), "0W")
        t.check("it makes no sound", bolt.get("working_sound"), None)
        t.check("the bolt lands on the top chevron", bolt.get("lightning_strike_offset"), [0, 7.3])
        t.check("the attractor collides with nothing", bolt.get("collision_mask", {}).get("layers"), {})
        t.check("the attractor is hidden", bolt.get("hidden"), True)
    heat = t.prototype("sprite", "bte-sgn-gate-heat")
    if heat:
        # Drawn as the game draws a heated pipe: tinted, with a copy as light. The glyphs glow with the
        # turning track instead (bte-sgn-track-heat, below).
        heat_layers = heat.get("layers", [])
        t.check("the gate's heat glow is the heat and its light", len(heat_layers), 2)
        t.check("one layer is light", sum(1 for layer in heat_layers if layer.get("draw_as_light")), 1)
        glyph_glow = (t.prototype("animation", "bte-sgn-track-heat") or {}).get("layers") or []
        t.check("the glyphs' glow has a light copy of every piece", (len(glyph_glow) % 2, sum(1 for l in glyph_glow if l.get("draw_as_light")) * 2 == len(glyph_glow)), (0, True))
        # Warmer than the heated pipe's own tint, to match one beside the gate (prototypes/entities.lua).
        t.check("tinted to match the game's heated pipes", heat_layers[0].get("tint") if heat_layers else None, [0.6, 0.52, 0.25, 0.6])
    # Sites and stages carry the gate's heat store (scripts/construction.lua): no thermometer any more.
    t.absent("assembling-machine", "bte-sgn-thermometer")
    frost = t.prototype("simple-entity-with-owner", "bte-sgn-site-frost")
    if frost:
        t.check("site frost draws its frozen site", frost["picture"]["layers"][0]["filename"].endswith("construction-site-frozen.png"), True)
        t.check("site frost collides with nothing", frost.get("collision_mask", {}).get("layers"), {})
    # The veil, whole, twice: a back part under every entity and a front part over them all, each its
    # cover (normal blending) and its light (additive), both drawn as glow.
    for name, layer, part in (("bte-sgn-veil", "lower-object-above-shadow", "back"),
                              ("bte-sgn-veil-top", "elevated-higher-object", "front")):
        companion = t.prototype("simple-entity-with-owner", name)
        if not companion:
            continue
        t.check(f"{name} render layer", companion.get("render_layer", "object"), layer)
        t.check(f"{name} collides with nothing", companion.get("collision_mask", {}).get("layers"), {})
        variations = companion.get("animations", [{}])
        # One variation per starting frame, so scripts/gate.lua can start the loop on its first frame.
        t.check(f"{name} variations", len(variations), 48)
        t.check(f"{name} variations start on every frame", sorted(v["layers"][-1]["frame_sequence"][0] for v in variations), list(range(1, 49)))
        cover, veil = variations[0]["layers"]
        for sheet, sprite, blend in ((f"cover-veil-{part}", cover, "normal"), (f"glow-veil-{part}", veil, "additive")):
            t.check(f"{name} draws {sheet}", sprite.get("filename", "").endswith(f"stargate-{sheet}.png"), True)
            t.check(f"{name} {sheet} blending", (sprite.get("blend_mode", "normal"), sprite.get("draw_as_glow")), (blend, True))
            t.check(f"{name} {sheet} keeps step", len(sprite.get("frame_sequence", [])), 48)
            t.sprite_sheet(f"{name} {sheet}.png", sprite)
            t.check(f"{name} {sheet} shift puts the veil on the gate", [round(v, 4) for v in sprite["shift"]],
                    # Drawn where the sheets say: rendered with the body (VEIL_DY 0 in prototypes/entities.lua).
                    (lambda shift: [round(shift[0], 4), round(shift[1] - 2, 4)])(exported_shift(t, sprite["filename"])))
        t.check(f"{name} frames", veil.get("frame_count"), 48)
        t.check(f"{name} loops every 192 ticks", round(48 / veil.get("animation_speed", 1)), 192)
    for label, [picture] in pictures.items():
        sprites = picture["layers"]
        # The gate's building is its body (above); the gate itself draws only the shadow.
        t.check(f"{label} layers", layers(sprites),
                [("shadow.png", True)] if label == "gate" else frozen if label.startswith("frozen") else plain)
        t.check(f"{label} glow layer is additive",
                [s.get("blend_mode") for s in sprites if s["filename"].endswith("glow-lights.png")],
                [])
        for sprite in sprites:
            t.sprite_sheet(f"{label} {sprite['filename'].rsplit('/', 1)[-1]}", sprite)
            # Every sprite is shifted with the boxes, one tile south-east of the origin.
            expected = [round(v + 1, 4) for v in exported_shift(t, sprite["filename"])]
            t.check(f"{label} {sprite['filename'].rsplit('/', 1)[-1]} shift follows the box",
                    [round(v, 4) for v in sprite["shift"]], expected)
    passage = t.raw.get("animation", {}).get("bte-sgn-passage")
    t.check("passage animation exists", passage is not None, True)
    if passage:
        t.check("passage is an additive glow of 32 frames",
                (passage.get("blend_mode"), passage.get("draw_as_glow"), passage.get("frame_count")), ("additive", True, 32))
        t.sprite_sheet("passage glow-passage.png", passage)
    # Opening and closing share one baked half-res sheet (closing plays opening in reverse).
    for name, seq_len in (("opening", 16), ("closing", 15)):
        transition = t.raw.get("animation", {}).get(f"bte-sgn-{name}")
        t.check(f"{name} animation exists", transition is not None, True)
        if transition:
            t.check(f"{name} uses stargate-opening.png", transition.get("filename", "").endswith("stargate-opening.png"), True)
            t.check(f"{name} blending and glow", (transition.get("blend_mode", "normal"), transition.get("draw_as_glow")), ("normal", True))
            t.check(f"{name} sequence length", len(transition.get("frame_sequence", [])), seq_len)
            t.sprite_sheet(f"{name} stargate-opening.png", transition)
    for name, icon in (("bte-sgn-construction-kit", "construction-kit"), ("bte-sgn-gate", "stargate")):
        prototype = t.raw["item" if "kit" in name else "assembling-machine"].get(name)
        if prototype:
            t.check(f"{name} icon", prototype.get("icon"), f"__bte-stargate-network__/graphics/icons/{icon}.png")


DIAL_SOUNDS = ("dial-spin-short", "dial-spin-long", "dial-chevron", "dial-lock", "dial-fail",
               *(f"dial-rumble-{length}-{part}" for length in ("short", "long") for part in (1, 2, 3)), "dial-incoming", "dhd-key", "dhd-dome",
               *(f"voice-encoded-{n}" for n in range(1, 7)), "voice-locked-7", "voice-will-not-lock", "voice-incoming")


def check_dial_sounds(t):
    """The dial's sounds (resources/audio/generate.py): each a prototype with its file in the mod, the
    voice carrying less far than the machinery."""
    audio = Path(__file__).resolve().parents[1] / "resources" / "audio"
    for name in DIAL_SOUNDS:
        sound = t.prototype("sound", "bte-sgn-" + name)
        if not sound:
            continue
        t.check(f"{name} plays its generated file", sound.get("filename"), f"__bte-stargate-network__/resources/audio/{name}.ogg")
        t.check(f"{name}.ogg is in the mod", (audio / f"{name}.ogg").is_file(), True)
        reach = sound.get("audible_distance_modifier")
        t.check(f"{name}'s reach lies in the documented 0 to 1", reach is None or 0 <= reach <= 1, True)
        if name.startswith("voice-"):
            t.check(f"{name} is heard only near the gate", reach is not None and reach < 1, True)
        if name in ("dial-spin-short", "dial-spin-long", "dial-chevron", "dial-rumble-short-1", "dial-rumble-long-1"):
            t.check(f"{name} plays at most twice at once", (sound.get("aggregation") or {}).get("max_count"), 2)


def check_files(t):
    """Every file the mod's prototypes name exists on disk: headless runs never load images or sounds, so
    a misnamed file (say, glyph-9.png for glyph-09.png) fails only in a game window."""
    root = Path(__file__).resolve().parents[1]
    prefix = "__bte-stargate-network__/"
    missing = set()

    def walk(value):
        if isinstance(value, dict):
            for item in value.values():
                walk(item)
        elif isinstance(value, list):
            for item in value:
                walk(item)
        elif isinstance(value, str) and value.startswith(prefix) and not (root / value[len(prefix):]).is_file():
            missing.add(value)

    for kind in t.raw.values():
        for prototype in kind.values():
            if isinstance(prototype, dict) and str(prototype.get("name", "")).startswith("bte-sgn-"):
                walk(prototype)
    t.check("every file the prototypes name exists", sorted(missing), [])


def check_dhd(t):
    """The DHD (prototypes/dhd.lua): its recipes from PLAN.md, and a 2x2 machine that freezes on Aquilo."""
    crystal = t.prototype("recipe", "bte-sgn-control-crystal")
    if crystal:
        t.check("control crystals are made in an electromagnetic plant", crystal.get("categories"), ["electromagnetics"])
        t.check("a control crystal takes holmium and a quantum processor",
                sorted((i["name"], i["amount"]) for i in crystal["ingredients"]), [("holmium-plate", 5), ("quantum-processor", 1)])
    recipe = t.prototype("recipe", "bte-sgn-dhd")
    if recipe:
        t.check("DHD ingredients", sorted((i["name"], i["amount"]) for i in recipe["ingredients"]),
                [("bte-sgn-control-crystal", 8), ("refined-concrete", 50), ("supercapacitor", 10), ("tungsten-plate", 20)])
        t.check("the DHD recipe makes one DHD", recipe.get("results"), [{"type": "item", "name": "bte-sgn-dhd", "amount": 1}])
    dhd = t.prototype("assembling-machine", "bte-sgn-dhd")
    if dhd:
        t.check("the DHD is 2x2", dhd.get("selection_box"), [[-1, -1], [1, 1]])
        t.check("the DHD freezes unless heated", dhd.get("heating_energy"), "50kW")
        t.check("the DHD is mined back into its item", dhd.get("minable", {}).get("result"), "bte-sgn-dhd")
        graphics = dhd.get("graphics_set", {})
        layers = graphics.get("animation", {}).get("layers", [])
        t.check("the DHD draws the drum and its shadow",
                [(layer.get("filename"), bool(layer.get("draw_as_shadow")), layer.get("scale")) for layer in layers],
                [("__bte-stargate-network__/graphics/entity/dhd/dhd-main.png", False, 0.5),
                 ("__bte-stargate-network__/graphics/entity/dhd/dhd-shadow.png", True, 0.5)])
        frozen = graphics.get("frozen_patch", {})
        t.check("a frozen DHD draws the frosted drum", frozen.get("filename"),
                "__bte-stargate-network__/graphics/entity/dhd/dhd-frozen.png")
        t.check("the frost covers the drum exactly", [frozen.get(k) for k in ("width", "height", "shift", "scale")],
                [layers[0].get(k) for k in ("width", "height", "shift", "scale")] if layers else None)
        # The lights scripts/console_lights.lua draws: a glow sprite a key and a rim lens, the centre
        # lens, and the lamps, each from its own sheet.
        names = [f"key-{n}" for n in range(1, 33)] + [f"chevron-{k}" for k in range(1, 8)] + ["glow-dome", "glow-lights"]
        sprites = [t.prototype("sprite", "bte-sgn-dhd-" + name) for name in names]
        store = t.prototype("reactor", "bte-sgn-dhd-heat-store")
        if store:
            buffer = store.get("heat_buffer", {})
            t.check("the dialing console's heat store: a port in each side, 16 MJ a degree, up to 1,000 °C",
                    [sorted(c.get("direction") for c in buffer.get("connections", [])), buffer.get("specific_heat"),
                     buffer.get("max_temperature")], [[0, 4, 8, 12], "16MJ", 1000])
            t.check("it keeps the console heated from inside its footprint", store.get("heating_radius"), 1)
        t.check("the hot console's glow sprites",
                [bool(t.prototype("sprite", "bte-sgn-dhd-" + name)) for name in ("heat", "heat-glyphs")], [True, True])
        icon = "__bte-stargate-network__/graphics/icons/dialing-console.png"
        icons = []
        for kind, name in (("assembling-machine", "bte-sgn-dhd"), ("item", "bte-sgn-dhd"), ("recipe", "bte-sgn-dhd-idle"),
                           ("reactor", "bte-sgn-dhd-heat-store"), ("corpse", "bte-sgn-dhd-remnants")):
            found = t.prototype(kind, name) or {}
            icons.append(found.get("icon") or (found.get("icons") or [{}])[0].get("icon"))
        t.check("the dialing console, its item, idle recipe, heat store, and remnants have its own icon", icons, [icon] * 5)
        crystal = t.prototype("item", "bte-sgn-control-crystal") or {}
        t.check("the Control Crystal has its own icon", crystal.get("icon"),
                "__bte-stargate-network__/graphics/icons/control-crystal.png")
        t.check("a destroyed dialing console leaves its own remnants", dhd.get("corpse"), "bte-sgn-dhd-remnants")
        wreck = t.prototype("corpse", "bte-sgn-dhd-remnants")
        if wreck:
            t.check("its remnants lie on the remnants layer, 2 by 2 tiles", [wreck.get("final_render_layer"),
                    wreck.get("tile_width"), wreck.get("tile_height")], ["remnants", 2, 2])
            layers = wreck.get("animation", {}).get("layers", [])
            t.check("its remnants have the wreck and its shadow, at scale 0.5",
                    [(layer.get("filename", "").rsplit("/", 1)[-1], layer.get("scale"), layer.get("draw_as_shadow", False)) for layer in layers],
                    [("dhd-remnants-main.png", 0.5, False), ("dhd-remnants-shadow.png", 0.5, True)])
        t.check("the dialing console has a glow sprite for each light",
                [bool(sprite) and sprite.get("filename") == f"__bte-stargate-network__/graphics/entity/dhd/dhd-{name}.png"
                 and sprite.get("draw_as_glow") and sprite.get("blend_mode") for sprite, name in zip(sprites, names)],
                ["additive"] * len(names))


def check_technology(t):
    t.technology("bte-sgn-experimental-gates", count=1000, time=60, packs=STARGATE_PACKS,
                 prerequisites=PREREQUISITES,
                 unlocks=["bte-sgn-construction-kit"])
    t.technology("bte-sgn-dial-home-device", count=2000, time=60, packs=STARGATE_PACKS,
                 prerequisites=["bte-sgn-experimental-gates"], unlocks=["bte-sgn-control-crystal", "bte-sgn-dhd"])
    check_dhd(t)
    check_dial_sounds(t)
    check_files(t)
    dhd = t.prototype("technology", "bte-sgn-dial-home-device")
    if dhd:
        # Stargate Rail Transit depends on it, so it must be researchable from the start.
        t.check("Dial Home Device is researchable", dhd.get("enabled", True), True)
    t.technology("bte-sgn-rail-transit", count=5000, time=60, packs=STARGATE_PACKS,
                 prerequisites=["bte-sgn-dial-home-device"])
    t.technology("bte-sgn-iris", count=10000, time=60, packs=[*STARGATE_PACKS, "promethium-science-pack"],
                 prerequisites=["bte-sgn-rail-transit", "promethium-science-pack"])
    # The iris is built at the gate from delivered materials, not crafted (prototypes/iris.lua).
    t.check("the iris is no craftable item", "bte-sgn-iris" in t.raw.get("item", {}) or "bte-sgn-iris" in t.raw.get("recipe", {}), False)
    bill = (t.prototype("mod-data", "bte-sgn-iris") or {}).get("data", {})
    t.check("the iris takes tungsten, holmium, superconductors, and quantum processors, over 60 s",
            (sorted((r["name"], r["amount"]) for r in bill.get("requirements", [])), bill.get("build_ticks")),
            ([("holmium-plate", 100), ("quantum-processor", 10), ("superconductor", 50), ("tungsten-plate", 200)], 3600))
    site = t.prototype("container", "bte-sgn-iris-site")
    if site:
        slots = sum(r.get("slots", 0) for r in bill.get("requirements", []))
        t.check("the fitting site has a filtered slot per stack of the bill", (site.get("inventory_size"), site.get("inventory_type")),
                (slots, "with_filters_and_bar"))
    # Belts through the gate: a hidden run and linked belt for every visible belt tier, at its speed.
    for belt in ("transport-belt", "fast-transport-belt", "express-transport-belt", "turbo-transport-belt"):
        source = t.prototype("transport-belt", belt) or {}
        run = t.prototype("transport-belt", "bte-sgn-belt-run-" + belt) or {}
        link = t.prototype("linked-belt", "bte-sgn-belt-link-" + belt) or {}
        t.check(f"the {belt} slot runs at its speed", (run.get("speed"), link.get("speed")), (source.get("speed"), source.get("speed")))
        t.check(f"the {belt} slot is hidden and cannot be mined", (run.get("hidden"), link.get("hidden"), run.get("minable"), link.get("minable")),
                (True, True, None, None))
        t.check(f"the {belt} slot needs no heat, out of a heat pipe's reach", run.get("heating_energy"), None)
    # One gate conveyor for every tier (tools/sprites/models/sgn-belt.js): its frames move it one tile,
    # so the script plays it at belt_speed * frames to keep pace with the items.
    conveyor = t.prototype("animation", "bte-sgn-belt-conveyor") or {}
    layer = (conveyor.get("layers") or [{}])[0]
    frames = (t.prototype("mod-data", "bte-sgn-belt-conveyor") or {}).get("data", {}).get("frames")
    t.check("the gate conveyor plays its frames over one tile", (layer.get("frame_count"), frames), (32, 32))
    light = (t.prototype("animation", "bte-sgn-belt-conveyor-light") or {}).get("layers") or [{}]
    t.check("its light is an animation of its own, as glow", (light[0].get("frame_count"), light[0].get("draw_as_glow")), (32, True))
    for name in ("bte-sgn-belt-edge", "bte-sgn-belt-edge-light", "bte-sgn-belt-frozen-north", "bte-sgn-belt-frozen-south"):
        t.check(f"{name} exists", t.prototype("sprite", name) is not None, True)
    t.check("no picture per tier remains", [n for n in t.names("animation", "bte-sgn-belt-") if n not in ("bte-sgn-belt-conveyor", "bte-sgn-belt-conveyor-light")], [])
    # The ring's turning track (prototypes/track.lua): three animations of 66 frames from their pieces,
    # and the frame count published for scripts/ring.lua.
    track = (t.prototype("mod-data", "bte-sgn-track") or {}).get("data", {})
    t.check("the track turns in 66 frames, two a tile of 33", (track.get("frames"), track.get("tiles"), track.get("origin_tile")), (66, 33, 32))
    for name in ("bte-sgn-track", "bte-sgn-track-top", "bte-sgn-track-heat"):
        layers = (t.prototype("animation", name) or {}).get("layers") or []
        t.check(f"{name} is made of pieces of 66 frames", (len(layers) > 1, {l.get("frame_count") for l in layers}), (True, {66}))
    t.check("one track for every planet: no per-planet origin pictures", t.names("sprite", "bte-sgn-origin-"), [])
    t.absent("virtual-signal", "bte-sgn-idc")  # removed on 2026-12-21, a v2 idea (PLAN.md)
    for name in ("iris", "iris-closed"):
        t.check(f"the {name} signal exists", t.prototype("virtual-signal", "bte-sgn-" + name) is not None, True)
    t.check("all stargate technologies", t.names("technology", "bte-sgn-"), [
        "bte-sgn-dial-home-device",
        "bte-sgn-experimental-gates",
        "bte-sgn-iris",
        "bte-sgn-rail-transit",
        "bte-sgn-velarium-processing",
    ])


# The velarium chain (PLAN.md, "Velarium"; README.md, "Velarium"): a chunk on the routes from Nauvis,
# crushed into ore, smelted into crude velarium, separated in a centrifuge into stable velarium and a
# little unstable velarium, which spoils, or is quenched in light oil into liquid velarium, then
# crystallized and encapsulated into pellets. Stable velarium smelts into plates.
VELARIUM_ITEMS = ["bte-sgn-velarium-chunk", "bte-sgn-velarium-ore", "bte-sgn-crude-velarium", "bte-sgn-stable-velarium",
                  "bte-sgn-unstable-velarium", "bte-sgn-velarium-plate", "bte-sgn-velarium-crystal", "bte-sgn-velarium-pellet"]
VELARIUM_RECIPES = ["bte-sgn-velarium-crushing", "bte-sgn-crude-velarium", "bte-sgn-velarium-separation", "bte-sgn-velarium-plate",
                    "bte-sgn-velarium-quenching", "bte-sgn-velarium-crystallization", "bte-sgn-velarium-pellet"]
# The routes from Nauvis carry the chunk (PLAN.md: "the three routes from Nauvis ... along their whole length").
VELARIUM_ROUTES = ["nauvis-vulcanus", "nauvis-gleba", "nauvis-fulgora"]
# At each spawn point, the velarium chunk's chance is this share of the route's other chunks' chances.
VELARIUM_SHARE = 0.11
# README.md, "Velarium", Items: stack size and weight.
VELARIUM_STACKS = {
    "bte-sgn-velarium-chunk": (1, 100 * KG),
    "bte-sgn-velarium-ore": (50, 5 * KG),
    "bte-sgn-crude-velarium": (50, 10 * KG),
    "bte-sgn-stable-velarium": (100, 10 * KG),
    "bte-sgn-unstable-velarium": (50, 10 * KG),
    "bte-sgn-velarium-plate": (100, 10 * KG),
    "bte-sgn-velarium-crystal": (50, 5 * KG),
    "bte-sgn-velarium-pellet": (100, 1 * KG),
}


def color(value):
    """A colour as (r, g, b) rounded to 3 places, from a dump's list or table."""
    if isinstance(value, dict):
        value = [value.get("r"), value.get("g"), value.get("b")]
    return tuple(round(c, 3) for c in (value or [])[:3])


def check_velarium(t):
    for name in VELARIUM_ITEMS:
        t.prototype("item", name)
    chunk = t.prototype("asteroid-chunk", "bte-sgn-velarium-asteroid-chunk") or {}
    t.check("the velarium asteroid chunk is mined into the chunk item", (chunk.get("minable") or {}).get("result"), "bte-sgn-velarium-chunk")
    item = t.raw.get("item", {})
    t.check("the chunk item stacks as Space Age's chunks do", (item.get("bte-sgn-velarium-chunk") or {}).get("stack_size"),
            (item.get("metallic-asteroid-chunk") or {}).get("stack_size"))
    unstable = item.get("bte-sgn-unstable-velarium") or {}
    t.check("unstable velarium spoils into stable velarium in 30 minutes, longer at higher quality",
            (unstable.get("spoil_ticks"), unstable.get("spoil_result"), unstable.get("quality_affects_spoil_ticks")),
            (30 * 60 * 60, "bte-sgn-stable-velarium", True))
    t.check("the pellet does not spoil", (item.get("bte-sgn-velarium-pellet") or {}).get("spoil_ticks"), None)
    t.check("the velarium items' stack sizes and weights, as README.md's Items table",
            {name: ((item.get(name) or {}).get("stack_size"), (item.get(name) or {}).get("weight")) for name in VELARIUM_ITEMS},
            VELARIUM_STACKS)
    fluid = t.prototype("fluid", "bte-sgn-liquid-velarium") or {}
    t.check("liquid velarium's pipe colours (A, picked on 2026-12-21)",
            (color(fluid.get("base_color")), color(fluid.get("flow_color"))), ((0.70, 0.50, 0.04), (0.15, 0.35, 1.00)))
    t.prototype("recipe", "bte-sgn-liquid-velarium-barrel")
    t.recipe("bte-sgn-velarium-crushing", time=2, category="crushing",
             ingredients=[("bte-sgn-velarium-chunk", 1)],
             results=[("bte-sgn-velarium-ore", 9), ("bte-sgn-velarium-chunk", 1, 0.3)])
    t.recipe("bte-sgn-crude-velarium", time=12.8, category="smelting",
             ingredients=[("bte-sgn-velarium-ore", 4)], results=[("bte-sgn-crude-velarium", 1)])
    t.recipe("bte-sgn-velarium-separation", time=12, category="centrifuging",
             ingredients=[("bte-sgn-crude-velarium", 10)],
             results=[("bte-sgn-stable-velarium", 8), ("bte-sgn-unstable-velarium", 1, 0.2)])
    t.recipe("bte-sgn-velarium-plate", time=3.2, category="smelting",
             ingredients=[("bte-sgn-stable-velarium", 1)], results=[("bte-sgn-velarium-plate", 1)])
    t.recipe("bte-sgn-velarium-quenching", time=2, category="chemistry",
             ingredients=[("bte-sgn-unstable-velarium", 1), ("light-oil", 20)], results=[("bte-sgn-liquid-velarium", 10)])
    t.recipe("bte-sgn-velarium-crystallization", time=5, category="chemistry",
             ingredients=[("bte-sgn-liquid-velarium", 10), ("sulfur", 1)], results=[("bte-sgn-velarium-crystal", 1)])
    t.recipe("bte-sgn-velarium-pellet", time=10, category="crafting",
             ingredients=[("bte-sgn-velarium-crystal", 1), ("plastic-bar", 2), ("steel-plate", 1)], results=[("bte-sgn-velarium-pellet", 100)])
    t.technology("bte-sgn-velarium-processing", count=500, time=60,
                 packs=["automation-science-pack", "logistic-science-pack", "chemical-science-pack", "space-science-pack"],
                 prerequisites=["space-science-pack", "uranium-processing"], unlocks=VELARIUM_RECIPES)
    recipes = t.raw.get("recipe", {})
    t.check("productivity modules work in every velarium recipe, as in vanilla",
            [name for name in VELARIUM_RECIPES if not (recipes.get(name) or {}).get("allow_productivity")], [])
    for route in VELARIUM_ROUTES:
        connection = t.prototype("space-connection", route) or {}
        spawns = [d for d in connection.get("asteroid_spawn_definitions", []) if d.get("asteroid") == "bte-sgn-velarium-asteroid-chunk"]
        t.check(f"the {route} route carries velarium chunks", (len(spawns), spawns[0].get("type") if spawns else None), (1, "asteroid-chunk"))
        others = {}
        for definition in connection.get("asteroid_spawn_definitions", []):
            if definition.get("type") == "asteroid-chunk" and definition.get("asteroid") != "bte-sgn-velarium-asteroid-chunk":
                for point in definition.get("spawn_points", []):
                    others[point["distance"]] = others.get(point["distance"], 0) + point["probability"]
        velarium = {point["distance"]: point["probability"] for spawn in spawns for point in spawn.get("spawn_points", [])}
        t.check(f"the {route} route's velarium chunks spawn where its other chunks do", sorted(velarium), sorted(others))
        t.check(f"the {route} route's velarium chunks are {VELARIUM_SHARE} times its other chunks at each spawn point",
                [d for d in others if not math.isclose(velarium.get(d, 0), VELARIUM_SHARE * others[d], rel_tol=1e-9)], [])
