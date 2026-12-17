class_name Pal
## The one palette everything is drawn from. The post-process shader snaps the
## rendered frame to these colors with ordered dithering, so lit 3D and hand-made
## sprites read as one piece of pixel art.
## Art director's rule: saturated yellow is reserved for the Sign and the King's
## influence. Brass here is tarnished brown, lamplight is amber-red.

const VOID := Color("0b0a10")
const INK := Color("17131d")
const SHADOW := Color("241c2b")
const DUSK := Color("352a3b")
const SLATE1 := Color("3b3e52")
const SLATE2 := Color("565c74")
const SLATE3 := Color("7d849c")
const MIST := Color("aab2c4")
const BONE := Color("e0dccf")
const BONE_SHADE := Color("b8ad94")
const PARCH := Color("d6c59c")
const PARCH_DARK := Color("ae9668")
const SEPIA := Color("4a3220")

const WOOD0 := Color("1e130e")
const WOOD1 := Color("321f15")
const WOOD2 := Color("4d301d")
const WOOD3 := Color("6b4527")
const WOOD4 := Color("8c5e36")
const WOOD5 := Color("ad7c4c")

const VEL0 := Color("21090d")
const VEL1 := Color("3a0f15")
const VEL2 := Color("5c171c")
const VEL3 := Color("822326")
const VEL4 := Color("a83a33")

const BRASS0 := Color("3a2c1c")
const BRASS1 := Color("5e4a2c")
const BRASS2 := Color("85693e")
const BRASS3 := Color("a88a56")
const BRASS4 := Color("c4aa7e")

const SKIN0 := Color("4a2c22")
const SKIN1 := Color("7a4a36")
const SKIN2 := Color("b07656")
const SKIN3 := Color("d9a07c")
const SKIN4 := Color("f0c8a4")

const STEEL0 := Color("2a3040")
const STEEL1 := Color("48536a")
const STEEL2 := Color("6f7d96")
const STEEL3 := Color("9fb0c6")
const STEEL4 := Color("d4e0ec")

const BLUE0 := Color("1d2c52")
const BLUE1 := Color("2d4a86")
const BLUE2 := Color("4b73b8")
const BLUE3 := Color("8ab0e0")

const PURP0 := Color("2a1a40")
const PURP1 := Color("44296a")
const PURP2 := Color("66449a")
const PURP3 := Color("8f6cc2")

const GREEN0 := Color("14261f")
const GREEN1 := Color("22402f")
const GREEN2 := Color("36603f")
const GREEN3 := Color("58875a")

const MOLD0 := Color("232b22")
const MOLD1 := Color("3a4634")
const MOLD2 := Color("56634a")

const TEAL0 := Color("1e4c52")
const TEAL1 := Color("2f7f86")
const TEAL2 := Color("5cb8b0")

const FIRE0 := Color("5a1608")
const FIRE1 := Color("9c2e10")
const FIRE2 := Color("d4561c")
const FIRE3 := Color("f08a3a")
const FIRE4 := Color("f8c080")

const COLD0 := Color("3a6a8c")
const COLD1 := Color("78b4d8")
const COLD2 := Color("c8ecf8")

## Warm limestone (St. Barnabé), between SHADOW and BONE_SHADE.
const STONE0 := Color("5b544b")
const STONE1 := Color("877d6f")

## Carcosa: pale lilac stone with violet shadows, and the rose of its suns.
## Kept red-leaning so warm sunlight turns it rose, not sand.
const PEARL0 := Color("5c4470")
const PEARL1 := Color("92769e")
const PEARL2 := Color("c8a8cc")
const ROSE := Color("d08c98")

## Reserved. Only the Sign and the King's influence.
const KING0 := Color("7a5a08")
const KING1 := Color("c99a10")
const KING2 := Color("f2cc2a")
const KING3 := Color("ffe886")

static var _all: PackedVector3Array


## Every palette color as linear-free RGB triples for the shader.
static func all() -> PackedVector3Array:
	if _all.is_empty():
		var script: Script = load("res://art/pal.gd")
		var consts: Dictionary = script.get_script_constant_map()
		for k in consts:
			var v: Variant = consts[k]
			if v is Color:
				var c: Color = v
				_all.append(Vector3(c.r, c.g, c.b))
	return _all
