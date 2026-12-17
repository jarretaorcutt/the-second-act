class_name Sprites
## Hand-placed pixel sprites. Each figure is designed as text at 16 x 24 (one
## character is one pixel), then refined in code to 32 x 48: an EPX pass
## doubles it while keeping hard edges and cleaning up diagonals, outlines are
## thinned back to one pixel, every material is shaded as a lit volume from
## the upper left, and the heroes' faces are drawn by hand at full resolution.
## 32 x 48 is one 5-ft square; the Large cloaker is 64 x 48, the Large King in
## Yellow 64 x 80 and the Huge aboleth 96 x 56. Every sprite stands on the
## bottom edge of its canvas.

const SCALE := 2

## Flat colors for the small pieces drawn 1:1 (cursor and the like).
const LEGEND := {
	"K": Pal.INK, "k": Pal.SHADOW, "D": Pal.DUSK,
	"S": Pal.SKIN3, "s": Pal.SKIN2, "L": Pal.SKIN4, "t": Pal.SKIN1,
	"e": Pal.INK,
	"1": Pal.STEEL0, "2": Pal.STEEL1, "3": Pal.STEEL2, "4": Pal.STEEL3, "5": Pal.STEEL4,
	"b": Pal.BLUE0, "B": Pal.BLUE1, "c": Pal.BLUE2,
	"y": Pal.BRASS1, "g": Pal.BRASS2, "G": Pal.BRASS3,
	"v": Pal.WOOD1, "w": Pal.WOOD2, "W": Pal.WOOD3,
	"p": Pal.PURP0, "P": Pal.PURP1, "q": Pal.PURP2, "Q": Pal.PURP3,
	"n": Pal.GREEN0, "N": Pal.GREEN1, "m": Pal.GREEN2, "M": Pal.GREEN3,
	"o": Pal.BONE_SHADE, "O": Pal.BONE,
	"r": Pal.VEL1, "R": Pal.VEL2, "x": Pal.VEL3, "X": Pal.VEL4,
	"u": Pal.SLATE1, "U": Pal.SLATE2,
}


## Shading ramps, darkest first. Source characters name a ramp and a step.
const RAMPS := {
	"dark": [Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1],
	"slate": [Pal.SHADOW, Pal.DUSK, Pal.SLATE1, Pal.SLATE2, Pal.SLATE3, Pal.MIST],
	"skin": [Pal.SKIN0, Pal.SKIN1, Pal.SKIN2, Pal.SKIN3, Pal.SKIN4],
	"steel": [Pal.STEEL0, Pal.STEEL1, Pal.STEEL2, Pal.STEEL3, Pal.STEEL4],
	"blue": [Pal.SHADOW, Pal.BLUE0, Pal.BLUE1, Pal.BLUE2, Pal.BLUE3],
	"brass": [Pal.BRASS0, Pal.BRASS1, Pal.BRASS2, Pal.BRASS3, Pal.BRASS4],
	"wood": [Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4, Pal.WOOD5],
	"purp": [Pal.SHADOW, Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.PURP3],
	"green": [Pal.INK, Pal.GREEN0, Pal.GREEN1, Pal.GREEN2, Pal.GREEN3],
	"bone": [Pal.SLATE2, Pal.SLATE3, Pal.BONE_SHADE, Pal.BONE],
	"vel": [Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4],
}

const MAT := {
	"k": ["dark", 2], "D": ["dark", 3],
	"T": ["skin", 0], "t": ["skin", 1], "s": ["skin", 2], "S": ["skin", 3], "L": ["skin", 4],
	"1": ["steel", 0], "2": ["steel", 1], "3": ["steel", 2], "4": ["steel", 3], "5": ["steel", 4],
	"b": ["blue", 1], "B": ["blue", 2], "c": ["blue", 3],
	"y": ["brass", 1], "g": ["brass", 2], "G": ["brass", 3],
	"v": ["wood", 1], "w": ["wood", 2], "W": ["wood", 3],
	"p": ["purp", 1], "P": ["purp", 2], "q": ["purp", 3], "Q": ["purp", 4],
	"n": ["green", 1], "N": ["green", 2], "m": ["green", 3], "M": ["green", 4],
	"o": ["bone", 2], "O": ["bone", 3],
	"r": ["vel", 1], "R": ["vel", 2], "x": ["vel", 3], "X": ["vel", 4],
	"u": ["slate", 2], "U": ["slate", 3],
}

## Hair ramps and which steps h (hair), H (lit hair), i (dark) and j (shine) use.
const HAIR := {
	"warden": {"ramp": [Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4], "i": 0, "h": 1, "H": 3, "j": 4},
	"archivist": {"ramp": [Pal.SLATE1, Pal.SLATE2, Pal.SLATE3, Pal.MIST, Pal.BONE], "i": 1, "h": 2, "H": 3, "j": 4},
	"understudy": {"ramp": [Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4, Pal.FIRE2], "i": 1, "h": 2, "H": 3, "j": 4},
}

## Coat ramps for the audience (a, A, z are steps 1, 2, 3), so the crowd is not one costume.
const COAT_RAMPS := [
	[Pal.VOID, Pal.SHADOW, Pal.DUSK, Pal.SLATE1, Pal.SLATE2],
	[Pal.VOID, Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3],
	[Pal.INK, Pal.MOLD0, Pal.MOLD1, Pal.MOLD2, Pal.GREEN3],
	[Pal.VOID, Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3],
]

## Faces drawn by hand at full resolution, pasted over the doubled sprite.
## "at" is the top-left pixel in the 32 x 48 sprite.
const HEADS := {
	"warden": {"at": Vector2i(8, 2), "rows": [
		"....KKKKKKK.....",
		"...KhHHjHHhhK...",
		"..KhHjjHHHhhhiK.",
		"..KhHHhhhhhhhiK.",
		"..KhhSLLLSSShiK.",
		"..KhSLLSSSSSsiK.",
		"..KSkkSSSkkSsiK.",
		".KsLOeSLSOeSstK.",
		".KtSSSSLtSSSstK.",
		"..KsSSSttSSSstK.",
		"..KtsStTTtSstK..",
		"...KttsstssttK..",
	]},
	"archivist": {"at": Vector2i(8, 2), "rows": [
		"...KKKKKKKK.....",
		"..KhHHjjHHhhK...",
		".KhHjjHHHHhhhK..",
		".KhHSLLLSSShhK..",
		".KhSkkkSSkkkhK..",
		".KhyOeySyOeyhK..",
		".KHSSSSLtSSSHK..",
		".KHHSSStSSSHHK..",
		".KHHHjHHHjHHHK..",
		".KhHHHtttHHHhK..",
		"..KhHHjHHHHhK...",
		"..KihHHjHHhiK...",
		"...KihHHHhiK....",
		"....KihHhiK.....",
	]},
	"understudy": {"at": Vector2i(6, 0), "rows": [
		"....................KK..",
		"...................KOOK.",
		".......KKKKKKKK...KOOK..",
		"......KnNNMMNNnK.KOoK...",
		".....KnNNMMMNNNnKKOoK...",
		"....KnNNMMNNNNNNnKoK....",
		"...KnnggGgggGgggnnK.....",
		"..KnnNNNNNNNNNNNNnnK....",
		"...KKhhHHHHHHHHhhKK.....",
		"....KhHtSSSSSSSShK......",
		"....KhSOeSSSSOeShK......",
		"....KhSSSSLtSSSShK......",
		".....KsSSSSSSSssK.......",
		".....KtsSStTtSstK.......",
	]},
	"cultist": {"at": Vector2i(8, 2), "rows": [
		"......KKKK......",
		".....KAAAaK.....",
		"....KAAzAAaK....",
		"...KAAzAAAAaK...",
		"...KAAkkkkkaK...",
		"..KAAkoOOOOkaK..",
		"..KAkOOOOOOkaK..",
		"..KAkKKOOKKkaK..",
		"..KAkOKOOKOkaK..",
		"..KAkOOOOOOkaK..",
		"..KAkoOOOOokaK..",
		"..KAAkoOOokAaK..",
		"...KAAkookAaK...",
		"...KAAAkkAAaK...",
	]},
}

const WARDEN := {"hair": [Pal.WOOD1, Pal.WOOD3], "rows": [
	"................",
	".....KKKKKK.....",
	"....KhhHHhhK....",
	"....KhHhhHhK....",
	"....KhSSSShK....",
	"....KSeSSeSK....",
	"....KsSSSSsK....",
	".....KssssK.....",
	"..KK22333322KK..",
	".K4443bBBb3444K.",
	".K433KbggbK334K.",
	".K3KSSSwwSSSK3K.",
	".K3KgGGGGGGgK3K.",
	"...KbbB55BbbK...",
	"...KggG45GggK...",
	"...K2bB45Bb2K...",
	"...K32b45b23K...",
	"...K32K45K23K...",
	"...K43K45K34K...",
	"...K43KK4K34K...",
	"...K43K..K34K...",
	"...K32K..K23K...",
	"..K1122KK2211K..",
	"..KKKKK..KKKKK..",
]}

const ARCHIVIST := {"hair": [Pal.SLATE3, Pal.MIST], "rows": [
	"KKK.............",
	"KGK..KKKKKK.....",
	"KgK.KhhHHhhK....",
	"KwK.KhSSSShK....",
	"KwK.KhOSSOhK....",
	"KwK.KHSttSHK....",
	"KwK.KHHssHHK....",
	"KwK..KHHHHK.....",
	"KwKKpPPPPPPpK...",
	"KwKpPPgQQgPPpK..",
	"KSSpPPPgqPPPpK..",
	"KwKpPPPgqPPKKKK.",
	"KwKpPPPgqPPKrRK.",
	"KwKppPPgqPSKRgK.",
	"KwKppPPgqPPKKKK.",
	"KwKpppPgqPPpK...",
	"KwKpppPgqPPppK..",
	"KwKppPPgqPPPpK..",
	"KwKppPPgqPPPppK.",
	"KwKppPPgqPPPppK.",
	"KwKpppPgqPPppppK",
	"KwKggGggGggGggK.",
	"KwK..KvvKvvK....",
	"KKK..KKKKKKK....",
]}

const UNDERSTUDY := {"hair": [Pal.VEL3, Pal.VEL4], "rows": [
	"............KK..",
	".....KKKKKK.KOK.",
	"....KmNNNNmKOK..",
	"...KnNNNNNNnK...",
	"....KhSSSShK....",
	"....KSeSSeSK....",
	"....KhSSsShK....",
	".....KssssK.....",
	"...KKnNmmNnKK...",
	"..KnnNmMMmNnnK..",
	"..KnKNmMMmNnnnK.",
	"..KnKNmMMmNnnnK.",
	"..5SKwwGwwwnnnK.",
	"..4KNmmmmNKnnK..",
	"..4KnNNNNnKnK...",
	"..4.KuUKUuK.....",
	".4..KuUKUuK.....",
	".4..KuUKUuK.....",
	".4..KuUKUuK.....",
	".4..KvwKwvK.....",
	"4...KvwKwvK.....",
	"4...KvwKwvK.....",
	"...KvvwKwvvK....",
	"...KKKKKKKKK....",
]}

const CULTIST := {"rows": [
	"................",
	"......KKKK......",
	".....KaAAaK.....",
	"....KaAkkAaK....",
	"....KaOOOOaK....",
	"....KaKOOKaK....",
	"....KaOOOOaK....",
	"....KAoOOoAK....",
	"...KaAKooKAaK...",
	"..KaAAzAAzAAaK..",
	"..KaKAAzzAAKaK..",
	"..KaKAAzzAAKaK..",
	"..KaKaAzzAaKaK..",
	"..KSKaAzzAaKSK..",
	"..w.KaAzzAaK....",
	".43.KaAzzAaK....",
	"4...KaaAAaaK....",
	"3..KaaAzzAaaK...",
	"...KaaAzzAaaK...",
	"...KaAAzzAAaK...",
	"..KaaAAzzAAaaK..",
	"..KaaaAzzAaaaK..",
	"..KaaKvKKvKaaK..",
	"..KKKKKKKKKKKK..",
]}

const CULTIST_BOW := {"rows": [
	"................",
	"......KKKK......",
	".....KaAAaK.....",
	"....KaAkkAaK....",
	"....KaOOOOaK....",
	"....KaKOOKaK....",
	"....KaOOOOaK....",
	"....KAoOOoAK....",
	"...KaAKooKAaK...",
	"..KaAAzAAzAAaK..",
	"..KaKAAzzAAKaK..",
	"K3333SwwwwS3333K",
	"..KaKAAvvAAKaK..",
	"...KaAAzzAAaK...",
	"...KaaAzzAaaK...",
	"...KaaAzzAaaK...",
	"...KaaAAAAaaK...",
	"...KaaAzzAaaK...",
	"...KaaAzzAaaK...",
	"...KaAAzzAAaK...",
	"..KaaAAzzAAaaK..",
	"..KaaaAzzAaaaK..",
	"..KaaKvKKvKaaK..",
	"..KKKKKKKKKKKK..",
]}

## Left half; mirrored to 32 wide (64 after doubling).
const CLOAKER_HALF := [
	"................",
	"............KKKK",
	"..........KKkkDD",
	"......KKKKkkDkkk",
	"...KKKkkkkkkDkkk",
	".KKkkkokkkkDkOxk",
	"KkkkkokkkkkDkOOk",
	"KkkkokkkkkkkDkkk",
	"KkkokkkkkkkkkDkk",
	"KkokkkkkkkkkkkDk",
	"KkokkkkkkkkkkkDk",
	".KkokkkkkkkkkkkD",
	".KkkokkkkkkKkkkk",
	"..KkkokkkkK.Kkkk",
	"..KkkkokkK...Kkk",
	"...KkkkoK....Kkk",
	"...KkkkK.....KkD",
	"....KkK......KkD",
	".....K.......KkD",
	"..............KD",
	"..............Kk",
	"...............K",
	"................",
	"................",
]

# --- The campaign's creatures -----------------------------------------------------
# Same method as the heroes: 16 x 24 designs (32 x 24 for Large, 48 wide for
# Huge), doubled and lit by _refine. Each creature's own materials are set in
# _creature(); decals are full-resolution touches laid over the finished sprite.

## Ghoul and ghast share a body: f skin, d hollows, E eyes, v/w rags.
const GHOUL := [
	"................",
	"................",
	"................",
	"................",
	"......KKKK......",
	".K...KffffK...K.",
	"KfKKKffffffKKKfK",
	".KffKfEffEfKffK.",
	"..KffffddffffK..",
	"...KKfKKKKfKK...",
	"..KffKffffKffK..",
	".KfffffddfffffK.",
	"KffKKfdffdfKKffK",
	"KfK.KffddffK.KfK",
	"KfK.KfdffdfK.KfK",
	"KffK.KffffK.KffK",
	".KfKKvwwwwvKKfK.",
	".KfKKvwvvwvKKfK.",
	".KffKffKKffKffK.",
	"..KfKfK..KfKfK..",
	"..KffKfKKfKffK..",
	"...KKKfKKfKKK...",
	"....KffKKffK....",
	".....KK..KK.....",
]

## A gaping mouth, fangs and the long tongue, at full resolution.
const GHOUL_MOUTH := {"at": Vector2i(11, 18), "rows": [
	".KKKKKKKK.",
	"KOKVVVVKOK",
	"KoVVxxVVoK",
	".KOVxXVOK.",
	"..KKXxKK..",
	"...KXxK...",
	"..KXxK....",
	".KXxK.....",
	".KXxK.....",
	".KXrK.....",
	"..KK......",
]}

## Long claws hanging from both hands.
const GHOUL_CLAWS := {"at": Vector2i(4, 42), "rows": [
	".O.O.O............O.O.O.",
	".O.O.o............o.O.O.",
	".o..o..............o..o.",
	"..o..................o..",
]}

## The ghast's claws, wet at the tips.
const GHAST_CLAWS := {"at": Vector2i(4, 42), "rows": [
	".o.o.o............o.o.o.",
	".o.o.x............x.o.o.",
	".x..x..............x..x.",
	"..r..................r..",
]}

## The ghast's carrion air: rising stench and flies.
const GHAST_AURA := {"at": Vector2i(0, 0), "rows": [
	"........m..........U.....m......",
	".......m..........K.......m.....",
	"........N...............N.......",
	".........N.....m.......N........",
	"........n.....m.........n.......",
	"..U..........N..................",
	"..K..........n..............U...",
	"............................K...",
]}

## The churchyard watchman: a, A, z greatcoat; O face and hands; y/F lantern.
const WATCHMAN := [
	".....KKKKKK.....",
	"....KkkkkkkK....",
	"....KkkkkkkK....",
	"..KKKDDDDDDKKK..",
	".KkkkkkkkkkkkkK.",
	"..KOOOOOOOOOOK..",
	".KOOOOOOOOOOOOK.",
	".KOOOOOOOOOOOOK.",
	".KOOOOOOOOOOOOK.",
	".KKOOOOOOOOOOKK.",
	"KaaAOOOOOOOOAaaK",
	"KaAAAzAAAAzAAAaK",
	"KaAAzAgAAgAzAAaK",
	"KaAKzAAAAAAzKAaK",
	"KaAKAAgAAgAAKAaK",
	"KooKzAAAAAAzKooK",
	".KyKKAgAAgAAaaK.",
	"KyyyKAAAAAAAaaK.",
	"KyFyKzAAAAAzaaK.",
	"KyFyKAAAAAAAaaK.",
	"KyyyKaAAzAAaaaK.",
	".KKKKkkKKKkkKK..",
	"...KkkkK.KkkkK..",
	"....KKK...KKK...",
]

## The watchman's face at full resolution: soft, white, creased like a grub.
const WATCHMAN_FACE := [
	"..KqqqqqqqqqqqqqqqqqqK..",
	".KoOOOOOOOOOOOOOOOOooqK.",
	".KOOOooooOOOOooooOOooqK.",
	"KoOOOqKKqOOOOqKKqOOoooqK",
	"KOOOOOOOOOOOOOOOOOOOooqK",
	"KOOooOOOOOOOOOOOOooOooqK",
	"KoOOOooOOOoqqoOOooOoooqK",
	"KqoOOOOooOqKKqOoOOoooqqK",
	".KqoOOOOOOOLLOOOOOoooqK.",
	".KqqoooooooooooooooqqqK.",
	"aaKqoOOOOOOOOOOOOooqqKaa",
	"aAaKKqqqqqqqqqqqqqqKKaAa",
]

## An empty brass roundel on the herald's staff: the Sign, not yet drawn.
const HERALD_ROUNDEL := {"at": Vector2i(0, 0), "rows": [
	"...KKKK...",
	"..KgGGgK..",
	".KGK..KgK.",
	"KgK....KgK",
	"KG......yK",
	"KgK....KyK",
	".KgK..KyK.",
	"..KgyyyK..",
	"...KwwK...",
], "pal": {"w": Pal.WOOD3}}

## St. Barnabé's organist: h hair, S/s face and hands, a/A frock coat, O
## cravat, u trousers, k shoes.
const ORGANIST := [
	"................",
	".....KKKKKK.....",
	"....KhhhhhhK....",
	"....KhhhhhhK....",
	"....KhhhhhhK....",
	"....KhhhhhhK....",
	"....KhhhhhhK....",
	"....KaaOOaaK....",
	"...KaAAOOAAaK...",
	"...KaAArrAAaK...",
	"...KaAKrrKAaK...",
	"...KaAKrrKAaK...",
	"...KaAKrrKAaK...",
	"...KaAKAAKAaK...",
	"...KaAKAAKAaK...",
	"...KSSKAAKSSK...",
	"....KSKAAKSK....",
	"...KaAAAAAAaK...",
	"...KaAAuuAAaK...",
	"...KaAKuuKAaK...",
	"...KaKKuuKKaK...",
	"....K.KuuK.K....",
	".....KkkkkK.....",
	"......KKKK......",
]

## The organist's head at full resolution: gaunt, sunken-eyed, hair parted.
const ORGANIST_HEAD := [
	"....KKKKKKKK....",
	"...KhjjhKhhhK...",
	"..KhjhhhKhhhiK..",
	"..KhhSSSLSShiK..",
	"..KhSLLSSSSSsK..",
	"..KhTTSSSSTTsK..",
	"..KhSKTSSTKSsK..",
	"...KSSSLtSSsK...",
	"...KtSSSttSsK...",
	"...KtSTTTTstK...",
	"....KtSSSStK....",
	".....KtsstK.....",
	"...KKaKOOKaKK...",
	"..KaaAKOOKAaaK..",
]

## The herald: k hood and robe, O mask and mantle, g brass, w staff, r book.
const HERALD := [
	"........KK......",
	".......KkkK.....",
	"......KkkkkK....",
	"..K..KkkkkkkK...",
	".KwKKkkkkkkkkK..",
	".KwKKkkOOOOkkK..",
	".KwKKkkKOOKkkK..",
	".KwKKkkOOOOkkK..",
	".KwKKkkoOOokkK..",
	".KwKkkkkookkkkK.",
	".KwKkkkkkkkkkkK.",
	".KwKkkkkggkkkkK.",
	".KwSkkkkkkkkkkK.",
	".KwKogkkkkkkgoK.",
	".KwKoogkkkkgooK.",
	".KwKooogkkgoooK.",
	".KwKooooggooooK.",
	".KwKooooooooooK.",
	".KwKooooooooooK.",
	".KwKooooooooooK.",
	".KwKooooooooooK.",
	".KwKooooooooooK.",
	".KwKggggggggggK.",
	"..K.KKKKKKKKKK..",
]

## The skum: hunched fish-man of the Lake of Hali.
const SKUM := [
	"................",
	"................",
	".......KK.......",
	"......KffK......",
	".....KffffK.....",
	"...KKffffffKK...",
	"..KEEffffffEEK..",
	"..KEEffffffEEK..",
	".KpKffffffffKpK.",
	"KppKffffffffKppK",
	"KpKffbbbbbbffKpK",
	".KfffBbbbbBfffK.",
	"KffKffbbbbffKffK",
	"KffKffBBBBffKffK",
	"KffKffbbbbffKffK",
	"KffKffBBBBffKffK",
	"KffKffbbbbffKffK",
	"KfWfKffffffKfWfK",
	"KfKfKKffffKKfKfK",
	".K.KKffKKffKK.K.",
	"...KffK..KffK...",
	"...KfK....KfK...",
	"..KfWfK..KfWfK..",
	"...KKK....KKK...",
]

## Round fish pupils and the wide, toothed mouth.
const SKUM_FACE := {"at": Vector2i(7, 13), "rows": [
	".KK............KK.",
	".KK............KK.",
	"..................",
	"..................",
	"...KKKKKKKKKKKK...",
	"..KOVOVVVVVVOVOK..",
	"..KVVVVVVVVVVVVK..",
	"...KxVVVVVVVVxK...",
	"....KKKKKKKKKK....",
]}

## The gibbering mouther: a low heap of flesh, Medium but wide. Its eyes and
## mouths are drawn over it at full resolution.
const GIBBERING_MOUTHER := [
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	".....KK.........",
	"....KffK..KK....",
	"...KffffKKffKK..",
	"..KfffffffffffK.",
	".KfffffffKffffK.",
	".KffffKfffKffffK",
	"KffffKffffffffK.",
	"KffffffffffffffK",
	"KffffffffffKfffK",
	"KffKffffffKffffK",
	"KfffKffffffffffK",
	"KffffffffffffffK",
	"KffffffffffffffK",
	"KffKfffffffffKfK",
	".KK.KKKKKKKKK.K.",
]

const MOUTHER_FACES := {"at": Vector2i(0, 21), "rows": [
	"..............KKKK..............",
	".............KOOOOK.............",
	"..........K..KOKKoK.............",
	".........KOK.KoKKoK.............",
	"..........K...KKKK....KKK.......",
	"......KKK............KKOOK......",
	".....KOOKK...........KKOoK......",
	".....KoOKK............KKK.......",
	"......KKK.......................",
	"..................K.............",
	".................KOK............",
	"....KKKK..........K......K......",
	"...KVOVOK...............KOK.....",
	"...KxXxVK....KKKKKK......K......",
	"....KKKK....KOVOVOVK.......K....",
	"..........KKKVVxXVVK......KOK...",
	"...K.....KOKKVOVOVOK.......K....",
	"..KOK.....KK.KKKKKK.............",
	"...K.................KKK........",
	"................KK..KVOVK.KK....",
	".......K.......KOKK..KKK.KOKK...",
	"......KOK.......KK........KK....",
	".......K........................",
]}

## The chaos beast: a body that will not hold one shape. Purple and raw flesh
## patched together, a second head budding, the base melting away.
const CHAOS_BEAST := [
	"................",
	".....KK.........",
	"....KppK........",
	"...KppppKK......",
	"..KpppppppK.KK..",
	"..KppppppppKppK.",
	"..KKppppppKppppK",
	".KppKpprrpppppK.",
	"KppppprrrrpppK..",
	"KppKpprrrrrpppK.",
	"KppKppprrrpppKpK",
	"KppKpppprppppKpK",
	".KpKpppppppppKpK",
	".KpKpprrppppKKpK",
	"KpppKpprrpppKppK",
	"KpKpKppppppppKK.",
	"KpKpKppprrpppK..",
	"KpKKKpppppppppK.",
	".K..KppppppppKpK",
	"...KppprrrppppK.",
	"..KpppppppppppK.",
	".KpppppppppppppK",
	"KppKppppKpppKppK",
	".KK.KKKK.KKK.KK.",
]

## The chaos beast's eyes, no two alike, and the maw down its chest.
const CHAOS_FACES := {"at": Vector2i(0, 7), "rows": [
	".........KKK....................",
	"........KOOOK...................",
	"........KOKoK....KK.............",
	".........KKK....KOKK............",
	".................KK......KK.....",
	"........................KXxK....",
	".........................KK.....",
	"...............KK...............",
	"..............KVOK..............",
	".............KOVVVK.............",
	".............KVVVOK.............",
	".............KOVVVK.............",
	".............KVVVOK.............",
	"..............KOVK..............",
	"...............KK...............",
	"................................",
	"................................",
	"..........KK....................",
	".........KXxK...................",
	"..........KK....................",
	"................................",
	"................................",
	"................................",
	"................................",
	".....................KK.........",
	"....................KKOK........",
	".....................KK.........",
]}

## The aboleth, Huge: 48 x 28, doubled to 96 x 56. Side on, facing left: a
## vast fish body, fins, tentacles under the head, pale belly.
const ABOLETH := [
	"................................................",
	"................................................",
	"................................................",
	".................KK.....KK..................K...",
	"................KffK...KffK....KK..........KfK..",
	"......KKKKKKKKKKKfffK.KffffK..KffK.........KfK..",
	"....KKbbbbbbbbbbffffKKfffffK.KfffK........KffK..",
	"...KbbbbbbbbbbbbbbffffffffffKfffffK.KK...KffK...",
	"..KbbbbbbbbbbbbbbbbffffbbbbbbfffffKKffK.KfffK...",
	".KbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbfffK.KfffK...",
	"KbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbKffffK...",
	"KbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbffK...",
	"KbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbffK...",
	"KbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbffK...",
	"KbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbffffK...",
	".KbbbbbbbbbbbbbbbbbboooooooooooooooooKKKKffffK..",
	"..KoooooooooooooooooooooooooooooooKKK....KfffK..",
	"..KtoooooooooooooottKKKKKKKKKKKKKK........KffK..",
	"..KtttooooooooooKtttttttttttttKKK..........KfK..",
	"..KtttKKtoooottttKKKKKtttttttttttKK.........K...",
	"..KtttKKttttKKttttttttKKKKKKKKKKKttKK...........",
	"...KtttKKtttttKKKttttttttttKK....KKttK..........",
	"....KtttKKtttttttKKKKKKKtttttK.....KK...........",
	".....KttttKKKttttttK....KKKKttK.................",
	"......KKtttK.KKKKKttK.......KK..................",
	"........KKtK......KKtK..........................",
	".........KttK.......K...........................",
	"..........KK....................................",
]

## The aboleth's row of eyes, its long mouth, gills and slime.
const ABOLETH_FACE := {"at": Vector2i(0, 13), "rows": [
	"..............333...............................................................................",
	"............33..................................................................................",
	"................................................................................................",
	"................................................................................................",
	"......................KKK.......................................................................",
	"...............KKK.....KXFXK............Z.......................................................",
	"................KXFXK...KKK..........Z..Z..Z....................................................",
	"........KKK......KKK.................Z...Z.Z....................................................",
	".........KXFXK........................Z..Z..Z...................................................",
	"..........KKK.........................Z..Z..Z...................................................",
	"......................................Z.Z...Z...................................................",
	".....................................Z..Z..Z....................................................",
	".....................................Z.....Z....................................................",
	"................................................................................................",
	"..KK............................................................................................",
	"..KVKKK.........................................................................................",
	"...KKVVKKKK.....................................................................................",
	".....KKKKVVVKKKKK...............................................................................",
	"..........KKKKKKVVKKKK..........................................................................",
	"...o............KKKKKK..........................................................................",
	".....ooo.................................................2......................................",
	".........ooooo..................................3........1......................................",
	"..............ooooooo.........3.................2...............................................",
	"..............................2.................2...............................................",
	"......3.......................1.................1...............................................",
	"......2.........................................................................................",
	"......2.........................................................................................",
	"......1.........................................................................................",
]}

## The King in Yellow, Large: the left half of 32 x 40, mirrored, doubled to
## 64 x 80. Crowned, hooded in a tattered yellow mantle, the pale mask that is
## not a mask, and nothing but dark inside the mantle. The KING ramp is his alone.
const KING_HALF := [
	".............KKc",
	"...........KKcKc",
	"..........KcKcKc",
	"..........KcKcKc",
	"..........Kccccc",
	"..........KKKKKK",
	".........KYYYYYY",
	"........KYyyyVVV",
	"........KyyVVVVV",
	".......KyyVVMMMM",
	".......KyyVVMMMM",
	".......KyyVVMMMM",
	".......KyyVVMMMM",
	".......KyyyVVMMM",
	".......KyyyyVVVM",
	"......KYyyyyyyVV",
	".....KYYyyyyyyyV",
	"....KYyyyyyyyyyV",
	"...KYyyyyyydyyyV",
	"...KyyyyKyydyyyV",
	"..KyyyyyKyydyyyV",
	"...KyyyyKyydyyyV",
	"..KyyyyyKyyydyyV",
	"...KyyyyKyyydyyV",
	"..KyydyyKyyydyyV",
	"...KydyyKyyydyyV",
	"..KyKyKyKyyydyyV",
	"..KyKKKyKyyydyyV",
	"...K...KyyydyyyV",
	"......KyyyydyyyV",
	"......KyyydyyyyV",
	".....KyyyydyyyyV",
	".....KyyyydyyyyV",
	"....KyyyydyyyyyV",
	"....KyyKydyyKyyV",
	"....KyKKydyKKyyV",
	".....K.KydK.KyKV",
	"........KdK.KyKK",
	".........K..KyK.",
	".............K..",
]

## The eyes of the mask: hollow, slanted, and nothing behind them.
const KING_EYES := {"at": Vector2i(26, 21), "rows": [
	".VV......VV.",
	"VVVV....VVVV",
	".VV......VV.",
]}

## Fallen, the King leaves only an empty mantle, the mask face up on it and
## the crown tipped over beside it (32 x 14, doubled to 64 x 28).
const KING_FALLEN := [
	"................................",
	"............KKKKKK..............",
	"...........KMMMMMMK.............",
	"..........KMMMMMMMMK..K.K.K.....",
	"......KKK.KMMMMMMMMK.KcKcKcK....",
	"....KKyyyKKMMMMMMMMKKccccccK....",
	"..KKyyyyyyKKMMMMMMKyyccccccKK...",
	".KyyyyydyyyyyyyyyyyyyyyyyyyyyK..",
	"KyyyydyyyydyyyyydyyyyydyyyyyyyK.",
	"KyyydyyyyydyyyyydyyyyyydyyyyyyyK",
	"KyydyyyyyydyyyyyydyyyyydyyyyyyyK",
	"KyydyyyyKydyyyyyydyyyKydyyyKyyyK",
	".KyKyyyKKydKyyKKydyKKKydKyKKyyK.",
	"..K.KKK..KK.KK..KKK...KyKK..KK..",
]

const KING_FALLEN_EYES := {"at": Vector2i(26, 8), "rows": [
	".VV...VV.",
	"VVVV.VVVV",
	".VV...VV.",
]}

## Masquers at the masque in Carcosa: even numbers are gentlemen in tails and
## top hats, odd ones ladies in gowns; every one wears a pale half-mask.
const MASQUER := [
	".....KKKKKK.....",
	"....KkkkkkkK....",
	"....KkkkkkkK....",
	"....KkkkkkkK....",
	"...KKAAAAAAKK...",
	"..KkkkkkkkkkkK..",
	"...KhOOOOOOhK...",
	"...KhOKOOKOhK...",
	"...KhSSSSSShK...",
	"....KSSSSSsK....",
	".....KsSSsK.....",
	"....KazOOzaK....",
	"...KaAzKKzAaK...",
	"..KaAAzOOzAAaK..",
	"..KaAKzOOzKAaK..",
	"..KaAKzOOzKAaK..",
	"..KOOKAOOAKOOK..",
	"..KaaKkkkkKaaK..",
	"..KaaKkkkkKaaK..",
	"..KaKKkKKkKKaK..",
	"...K.KkKKkK.K...",
	".....KkKKkK.....",
	"....KkkKKkkK....",
	".....KK..KK.....",
]

const MASQUER_LADY := [
	"................",
	"................",
	"......KKK.......",
	".....KhhhKK.....",
	"....KhhhhhhK....",
	"...KhhhhhhhhK...",
	"...KhOOOOOOhK...",
	"...KhOKOOKOhK...",
	"...KhSSSSSShK...",
	"....KSSSSSsK....",
	".....KsSSsK.....",
	"....KKKSSKKK....",
	"...KSSSSSSSSK...",
	"..KSSzAAAAzSSK..",
	"..KOKAAAAAAKOK..",
	"..KOKaAAAAaKOK..",
	"..KOOKAAAAKOOK..",
	"...KaAAzzAAaK...",
	"..KaAAAzzAAAaK..",
	"..KaAAAzzAAAaK..",
	".KaAAAAzzAAAAaK.",
	".KaAAAAzzAAAAaK.",
	"KaAAAAAzzAAAAAaK",
	".KKKKKKKKKKKKKK.",
]

## A gentleman's thin mouth; a lady's red lips and the plume in her hair.
const MASQUER_MOUTH := {"at": Vector2i(14, 19), "rows": [".tt."]}
const MASQUER_LIPS := {"at": Vector2i(14, 19), "rows": [".xXx"]}
const MASQUER_PLUME := {"at": Vector2i(19, 0), "rows": [
	".....KK",
	"....KOK",
	"...KOOK",
	"...KOoK",
	"..KOoK.",
	"..KOK..",
	".KOoK..",
	".KoK...",
]}

## Coat or gown, and hair, for masquer_0..3 (repeating): black, crimson,
## green, violet.
const MASQUER_COATS := [
	[Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1],
	[Pal.VOID, Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3],
	[Pal.INK, Pal.MOLD0, Pal.MOLD1, Pal.MOLD2, Pal.GREEN3],
	[Pal.VOID, Pal.SHADOW, Pal.PURP0, Pal.PURP1, Pal.PURP2],
]
const MASQUER_HAIR := [
	[Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4],
	[Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1],
	[Pal.SLATE1, Pal.SLATE2, Pal.SLATE3, Pal.MIST, Pal.BONE],
	[Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4, Pal.WOOD5],
]

static var _cache := {}


static func _draw(rows: Array, legend: Dictionary) -> Image:
	var h := rows.size()
	var w := String(rows[0]).length()
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row := String(rows[y])
		if row.length() != w:
			push_error("sprite row %d is %d wide, expected %d" % [y, row.length(), w])
		for x in mini(w, row.length()):
			var ch := row[x]
			if ch == "." or not legend.has(ch):
				continue
			img.set_pixel(x, y, legend[ch])
	return img


static func _legend(extra: Dictionary) -> Dictionary:
	var l := LEGEND.duplicate()
	l.merge(extra, true)
	return l


# --- Doubling -------------------------------------------------------------------

static func _at(src: Array, w: int, h: int, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= w or y >= h:
		return "."
	return src[y * w + x]


## EPX / Scale2x: each pixel becomes four, rounding off stair-step corners
## where two neighbours agree, so diagonals come out clean instead of blocky.
static func _epx(src: Array, w: int, h: int) -> Array:
	var ww := w * 2
	var out := []
	out.resize(ww * h * 2)
	for y in h:
		for x in w:
			var p: String = src[y * w + x]
			var a := _at(src, w, h, x, y - 1)
			var b := _at(src, w, h, x + 1, y)
			var c := _at(src, w, h, x - 1, y)
			var d := _at(src, w, h, x, y + 1)
			var p1 := p
			var p2 := p
			var p3 := p
			var p4 := p
			if c == a and c != d and a != b:
				p1 = a
			if a == b and a != c and b != d:
				p2 = b
			if d == c and d != b and c != a:
				p3 = c
			if b == d and b != a and d != c:
				p4 = d
			out[(2 * y) * ww + 2 * x] = p1
			out[(2 * y) * ww + 2 * x + 1] = p2
			out[(2 * y + 1) * ww + 2 * x] = p3
			out[(2 * y + 1) * ww + 2 * x + 1] = p4
	return out


## Builds a 2x sprite from a 16 x 24 design. mat maps characters to
## [ramp, step]; ramps holds the color ramps by name.
static func _refine(rows: Array, mat: Dictionary, ramps: Dictionary, head: Dictionary) -> Image:
	var w := String(rows[0]).length()
	var h := rows.size()
	var src := []
	for y in h:
		var row := String(rows[y])
		if row.length() != w:
			push_error("sprite row %d is %d wide, expected %d" % [y, row.length(), w])
		for x in w:
			src.append(row[x] if x < row.length() else ".")
	var big := _epx(src, w, h)
	var ww := w * 2
	var hh := h * 2
	var ramp := PackedStringArray()
	ramp.resize(ww * hh)
	var step := PackedInt32Array()
	step.resize(ww * hh)
	var flag := PackedByteArray()
	flag.resize(ww * hh)
	for i in ww * hh:
		var ch: String = big[i]
		if ch == "K" or ch == "e":
			ramp[i] = "K"
		elif mat.has(ch):
			ramp[i] = String(mat[ch][0])
			step[i] = int(mat[ch][1])
	# Outlines doubled are two pixels thick. Keep the outer pixel of each line
	# and turn the inner one into a dark edge of the material beside it.
	for sy in h:
		for sx in w:
			if src[sy * w + sx] != "K":
				continue
			var up := _at(src, w, h, sx, sy - 1)
			var dn := _at(src, w, h, sx, sy + 1)
			var lf := _at(src, w, h, sx - 1, sy)
			var rt := _at(src, w, h, sx + 1, sy)
			if up == "K" or dn == "K":
				if mat.has(rt):
					_edge(ramp, step, flag, ww, 2 * sx + 1, 2 * sy, 0, 1, mat[rt])
				elif mat.has(lf) and rt == ".":
					_edge(ramp, step, flag, ww, 2 * sx, 2 * sy, 0, 1, mat[lf])
			if lf == "K" or rt == "K":
				if mat.has(dn):
					_edge(ramp, step, flag, ww, 2 * sx, 2 * sy + 1, 1, 0, mat[dn])
				elif mat.has(up) and dn == ".":
					_edge(ramp, step, flag, ww, 2 * sx, 2 * sy, 1, 0, mat[up])
	if not head.is_empty():
		var at: Vector2i = head["at"]
		var patch: Array = head["rows"]
		for r in patch.size():
			var line := String(patch[r])
			for c in line.length():
				var i := (at.y + r) * ww + at.x + c
				var ch := line[c]
				flag[i] = 1
				ramp[i] = ""
				if ch == "K" or ch == "e":
					ramp[i] = "K"
				elif mat.has(ch):
					ramp[i] = String(mat[ch][0])
					step[i] = int(mat[ch][1])
	# Light from the upper left: across each run of one material, the left
	# third catches light and the right quarter turns away; top edges catch
	# light, bottom edges fall into shadow.
	var lit := step.duplicate()
	for y in hh:
		for x in ww:
			var i := y * ww + x
			var r := ramp[i]
			if r == "" or r == "K" or flag[i] != 0:
				continue
			var l := 0
			while x - l - 1 >= 0 and ramp[i - l - 1] == r:
				l += 1
			var rr := 0
			while x + rr + 1 < ww and ramp[i + rr + 1] == r:
				rr += 1
			var span := l + rr + 1
			var off := 0
			if span >= 3:
				var u := (l + 0.5) / span
				if u < 0.34:
					off += 1
				elif u > 0.74:
					off -= 1
			elif span == 2 and rr == 0:
				off -= 1
			var up_out := y == 0 or ramp[i - ww] != r
			var dn_out := y == hh - 1 or ramp[i + ww] != r
			if up_out and not dn_out and off <= 0:
				off += 1
			elif dn_out and not up_out:
				off -= 1
			var size: int = (ramps[r] as Array).size()
			lit[i] = clampi(step[i] + clampi(off, -1, 1), 0, size - 1)
	var img := Image.create_empty(ww, hh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in hh:
		for x in ww:
			var i := y * ww + x
			var r := ramp[i]
			if r == "":
				continue
			if r == "K":
				img.set_pixel(x, y, Pal.INK)
			else:
				var ra: Array = ramps[r]
				img.set_pixel(x, y, ra[clampi(lit[i], 0, ra.size() - 1)])
	return img


## Turns the still-dark pixels of a doubled outline into an edge of material m.
static func _edge(ramp: PackedStringArray, step: PackedInt32Array, flag: PackedByteArray, ww: int, x: int, y: int, dx: int, dy: int, m: Array) -> void:
	for k in 2:
		var i := (y + dy * k) * ww + x + dx * k
		if ramp[i] != "K":
			continue
		ramp[i] = String(m[0])
		step[i] = maxi(0, int(m[1]) - 1)
		flag[i] = 2


static func _mat_with(extra: Dictionary) -> Dictionary:
	var m := MAT.duplicate()
	m.merge(extra, true)
	return m


## Sprite image by name: warden, archivist, understudy, cultist_0..3,
## cultist_bow_0..3, cloaker, ghoul, ghast, watchman, organist, herald,
## masquer_N (any N: even gentlemen, odd ladies, coats by N % 4), skum,
## gibbering_mouther, chaos_beast, aboleth, king_in_yellow.
static func image(sprite_name: String) -> Image:
	if _cache.has(sprite_name):
		return _cache[sprite_name]
	var img: Image
	var ramps := RAMPS.duplicate()
	match sprite_name:
		"warden", "archivist", "understudy":
			var data: Dictionary = {"warden": WARDEN, "archivist": ARCHIVIST, "understudy": UNDERSTUDY}[sprite_name]
			var hair: Dictionary = HAIR[sprite_name]
			ramps["hair"] = hair["ramp"]
			var mat := _mat_with({"h": ["hair", hair["h"]], "H": ["hair", hair["H"]], "i": ["hair", hair["i"]], "j": ["hair", hair["j"]]})
			img = _refine(data["rows"], mat, ramps, HEADS[sprite_name])
		"cloaker":
			var rows: Array = []
			for r in CLOAKER_HALF:
				var half := String(r)
				rows.append(half + half.reverse())
			img = _refine(rows, MAT, ramps, {})
		_:
			var spec := _creature(sprite_name)
			if not spec.is_empty():
				img = _build(spec)
			else:
				var bow := sprite_name.begins_with("cultist_bow")
				var variant := int(sprite_name.get_slice("_", sprite_name.get_slice_count("_") - 1)) % COAT_RAMPS.size()
				ramps["coat"] = COAT_RAMPS[variant]
				var mat := _mat_with({"a": ["coat", 1], "A": ["coat", 2], "z": ["coat", 3]})
				img = _refine((CULTIST_BOW if bow else CULTIST)["rows"], mat, ramps, HEADS["cultist"])
	_cache[sprite_name] = img
	return img


## The design name without a numbered variant: masquer_2 -> masquer.
static func _base(sprite_name: String) -> String:
	if sprite_name.begins_with("masquer_"):
		return "masquer"
	return sprite_name


## Rows, ramps, materials, face and decals for a campaign creature; empty for
## the cultists, which take the older path.
static func _creature(sprite_name: String) -> Dictionary:
	match _base(sprite_name):
		"ghoul":
			return {"rows": GHOUL,
				"ramps": {"body": [Pal.MOLD0, Pal.MOLD1, Pal.MOLD2, Pal.SLATE3, Pal.MIST]},
				"mat": {"f": ["body", 3], "d": ["body", 2], "E": ["bone", 3]},
				"decals": [GHOUL_MOUTH, GHOUL_CLAWS]}
		"ghast":
			return {"rows": GHOUL,
				"ramps": {"body": [Pal.VOID, Pal.MOLD0, Pal.MOLD1, Pal.MOLD2, Pal.SLATE2]},
				"mat": {"f": ["body", 2], "d": ["body", 1], "E": ["vel", 4], "v": ["dark", 2], "w": ["dark", 3]},
				"decals": [GHOUL_MOUTH, GHAST_CLAWS, GHAST_AURA]}
		"watchman":
			return {"rows": WATCHMAN,
				"ramps": {"coat": [Pal.VOID, Pal.SHADOW, Pal.STEEL0, Pal.STEEL1, Pal.STEEL2],
					"fire": [Pal.FIRE0, Pal.FIRE1, Pal.FIRE2, Pal.FIRE3, Pal.FIRE4]},
				"mat": {"a": ["coat", 1], "A": ["coat", 2], "z": ["coat", 3], "F": ["fire", 3], "f": ["fire", 4], "q": ["bone", 1]},
				"head": {"at": Vector2i(4, 10), "rows": WATCHMAN_FACE}}
		"organist":
			return {"rows": ORGANIST,
				"ramps": {"coat": [Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1],
					"hair": [Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1]},
				"mat": {"a": ["coat", 2], "A": ["coat", 3], "h": ["hair", 3], "i": ["hair", 2], "j": ["hair", 4],
					"r": ["vel", 2], "u": ["slate", 3]},
				"head": {"at": Vector2i(8, 2), "rows": ORGANIST_HEAD}}
		"masquer":
			var n := absi(int(sprite_name.trim_prefix("masquer_")))
			return {"rows": MASQUER_LADY if n % 2 == 1 else MASQUER,
				"ramps": {"coat": MASQUER_COATS[n % MASQUER_COATS.size()], "hair": MASQUER_HAIR[n % MASQUER_HAIR.size()]},
				"mat": {"a": ["coat", 2], "A": ["coat", 3], "z": ["coat", 4], "h": ["hair", 2]},
				"decals": [MASQUER_LIPS, MASQUER_PLUME] if n % 2 == 1 else [MASQUER_MOUTH]}
		"skum":
			return {"rows": SKUM,
				"ramps": {"fish": [Pal.VOID, Pal.SHADOW, Pal.TEAL0, Pal.TEAL1, Pal.TEAL2],
					"belly": [Pal.SLATE2, Pal.SLATE3, Pal.MIST, Pal.BONE]},
				"mat": {"f": ["fish", 2], "W": ["fish", 3], "b": ["belly", 2], "B": ["belly", 1], "E": ["bone", 3], "p": ["vel", 2]},
				"decals": [SKUM_FACE]}
		"gibbering_mouther":
			return {"rows": GIBBERING_MOUTHER,
				"ramps": {"flesh": [Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.SKIN1, Pal.SKIN2]},
				"mat": {"f": ["flesh", 3]},
				"decals": [MOUTHER_FACES]}
		"chaos_beast":
			return {"rows": CHAOS_BEAST,
				"ramps": {"chaos": [Pal.SHADOW, Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.PURP3],
					"meat": [Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4]},
				"mat": {"p": ["chaos", 2], "r": ["meat", 2]},
				"decals": [CHAOS_FACES]}
		"aboleth":
			return {"rows": ABOLETH,
				"ramps": {"abo": [Pal.SHADOW, Pal.STEEL0, Pal.STEEL1, Pal.STEEL2, Pal.STEEL3],
					"fin": [Pal.VOID, Pal.SHADOW, Pal.TEAL0, Pal.TEAL1, Pal.TEAL2],
					"arm": [Pal.SHADOW, Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.PURP3]},
				"mat": {"b": ["abo", 2], "o": ["bone", 2], "f": ["fin", 2], "t": ["arm", 2]},
				"decals": [ABOLETH_FACE]}
		"king_in_yellow":
			return {"rows": KING_HALF, "mirror": true,
				"ramps": {"king": [Pal.BRASS0, Pal.KING0, Pal.KING1, Pal.KING2, Pal.KING3],
					"mask": [Pal.SLATE2, Pal.SLATE3, Pal.MIST, Pal.BONE],
					"void": [Pal.VOID, Pal.VOID, Pal.INK, Pal.SHADOW]},
				"mat": {"y": ["king", 1], "Y": ["king", 2], "d": ["king", 0], "c": ["king", 3], "M": ["mask", 3], "V": ["void", 1], "H": ["bone", 2]},
				"decals": [KING_EYES]}
		"king_in_yellow_fallen":
			return {"rows": KING_FALLEN,
				"ramps": {"king": [Pal.BRASS0, Pal.KING0, Pal.KING1, Pal.KING2, Pal.KING3],
					"mask": [Pal.SLATE2, Pal.SLATE3, Pal.MIST, Pal.BONE]},
				"mat": {"y": ["king", 1], "d": ["king", 0], "c": ["king", 3], "M": ["mask", 3]},
				"decals": [KING_FALLEN_EYES]}
		"herald":
			return {"rows": HERALD, "decals": [HERALD_ROUNDEL]}
	return {}


## Builds a creature from its spec: mirrored halves are joined, the design is
## refined like the heroes, then decals are laid on at full resolution.
static func _build(spec: Dictionary) -> Image:
	var ramps := RAMPS.duplicate()
	ramps.merge(spec.get("ramps", {}), true)
	var rows: Array = spec["rows"]
	if bool(spec.get("mirror", false)):
		var full := []
		for r in rows:
			var half := String(r)
			full.append(half + half.reverse())
		rows = full
	var img := _refine(rows, _mat_with(spec.get("mat", {})), ramps, spec.get("head", {}))
	for d in spec.get("decals", []):
		_decal(img, d)
	return img


## Colors for decals, by character; "." leaves the pixel alone and "_" clears it.
const DECAL := {
	"K": Pal.INK, "V": Pal.VOID, "k": Pal.SHADOW, "D": Pal.DUSK,
	"O": Pal.BONE, "o": Pal.BONE_SHADE, "u": Pal.SLATE2, "U": Pal.SLATE3, "M": Pal.MIST,
	"r": Pal.VEL2, "x": Pal.VEL3, "X": Pal.VEL4,
	"n": Pal.MOLD0, "N": Pal.MOLD1, "m": Pal.MOLD2,
	"1": Pal.TEAL0, "2": Pal.TEAL1, "3": Pal.TEAL2, "C": Pal.COLD1, "W": Pal.COLD2,
	"y": Pal.BRASS1, "g": Pal.BRASS2, "G": Pal.BRASS3, "h": Pal.BRASS4,
	"f": Pal.FIRE2, "F": Pal.FIRE3, "q": Pal.PURP2, "Q": Pal.PURP3,
	"T": Pal.SKIN0, "t": Pal.SKIN1, "s": Pal.SKIN2, "S": Pal.SKIN3, "L": Pal.SKIN4,
	"Z": Pal.STEEL0, "z": Pal.STEEL1,
}


## Lays a decal ({"at": Vector2i, "rows": [...], "pal": {...}}) over a sprite.
static func _decal(img: Image, d: Dictionary) -> void:
	var at: Vector2i = d["at"]
	var pal := DECAL.duplicate()
	pal.merge(d.get("pal", {}), true)
	var rows: Array = d["rows"]
	for r in rows.size():
		var line := String(rows[r])
		for c in line.length():
			var ch := line[c]
			var p := at + Vector2i(c, r)
			if ch == "." or p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
				continue
			if ch == "_":
				img.set_pixelv(p, Color(0, 0, 0, 0))
			elif pal.has(ch):
				img.set_pixelv(p, pal[ch])


static func texture(sprite_name: String) -> ImageTexture:
	var key := "tex:" + sprite_name
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(image(sprite_name))
	return _cache[key]


## How each sprite lies when it falls. "turn" (the default): a quarter turn,
## feet to the left. "flip": the whole canvas upside down (the cloaker).
## "belly": the figure alone upside down, on the ground, like a dead fish.
## "melt": the figure slumped into a low heap. "own": a drawing of its own,
## image(name + "_fallen").
const FALL := {"cloaker": "flip", "aboleth": "belly", "gibbering_mouther": "melt", "chaos_beast": "melt",
	"king_in_yellow": "own"}

## Portrait crop of each sprite (drawn into a 20 x 18 box); Rect2(6, 0, 20, 18)
## when not listed.
const HEAD_RECT := {
	"cloaker": Rect2(12, 4, 40, 36),
	"ghoul": Rect2(6, 4, 20, 18),
	"ghast": Rect2(6, 4, 20, 18),
	"watchman": Rect2(6, 2, 20, 18),
	"organist": Rect2(6, 0, 20, 18),
	"herald": Rect2(7, 0, 20, 18),
	"masquer": Rect2(6, 2, 20, 18),
	"skum": Rect2(6, 6, 20, 18),
	"gibbering_mouther": Rect2(6, 20, 20, 18),
	"chaos_beast": Rect2(6, 4, 20, 18),
	"aboleth": Rect2(8, 12, 20, 18),
	"king_in_yellow": Rect2(12, 2, 40, 36),
}


## The same sprite lying down, darkened; see FALL.
static func fallen(sprite_name: String) -> ImageTexture:
	var key := "fallen:" + sprite_name
	if _cache.has(key):
		return _cache[key]
	var base := image(sprite_name)
	var src := base.duplicate() as Image
	match String(FALL.get(_base(sprite_name), "turn")):
		"flip":
			src.flip_y()
		"belly":
			src = base.get_region(base.get_used_rect())
			src.flip_y()
		"melt":
			src = _melt(base)
		"own":
			src = image(sprite_name + "_fallen").duplicate() as Image
		_:
			src.rotate_90(CLOCKWISE)
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a > 0.0:
				src.set_pixel(x, y, c.darkened(0.35))
	var out := Image.create_empty(maxi(src.get_width(), base.get_width()), base.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i((out.get_width() - src.get_width()) / 2, out.get_height() - src.get_height()))
	var t := ImageTexture.create_from_image(out)
	_cache[key] = t
	return t


## The figure slumped: squashed to under half its height and a little wider,
## with the outline closed again wherever the squash opened it.
static func _melt(base: Image) -> Image:
	var src := base.get_region(base.get_used_rect())
	var w := src.get_width()
	var h := src.get_height()
	var nh := maxi(6, int(h * 0.45))
	var nw := w + 4
	var out := Image.create_empty(nw, nh, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in nh:
		var sy := int(round(float(y) * (h - 1) / (nh - 1)))
		# Lower rows spread outward, as a heap settles.
		var spread := float(y) / (nh - 1) * 2.0
		for x in nw:
			var fx := (x - nw / 2.0 + 0.5) / (1.0 + spread * 2.0 / w) + w / 2.0 - 0.5
			var sx := int(round(fx))
			if sx < 0 or sx >= w:
				continue
			out.set_pixel(x, y, src.get_pixel(sx, sy))
	var edged := out.duplicate() as Image
	for y in nh:
		for x in nw:
			if out.get_pixel(x, y).a == 0.0:
				continue
			for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var q := Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= nw or q.y >= nh or out.get_pixelv(q).a == 0.0:
					edged.set_pixel(x, y, Pal.INK)
					break
	return edged


## Head crop for portraits and the turn-order strip; see HEAD_RECT.
static func head(sprite_name: String) -> AtlasTexture:
	var key := "head:" + sprite_name
	if _cache.has(key):
		return _cache[key]
	var a := AtlasTexture.new()
	a.atlas = texture(sprite_name)
	a.region = HEAD_RECT.get(sprite_name, HEAD_RECT.get(_base(sprite_name), Rect2(6, 0, 20, 18)))
	_cache[key] = a
	return a


static func _from(img: Image, key: String) -> ImageTexture:
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


## A one-pixel ring for the ground under a token.
static func ring(diameter: int) -> ImageTexture:
	var key := "ring:%d" % diameter
	if _cache.has(key):
		return _cache[key]
	var img := Image.create_empty(diameter, diameter, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := diameter / 2.0 - 0.5
	for y in diameter:
		for x in diameter:
			var d := Vector2(x - r, y - r).length()
			if absf(d - (r - 0.5)) < 0.6:
				img.set_pixel(x, y, Color.WHITE)
	return _from(img, key)


## Dark oval to ground a sprite, denser toward the middle.
static func blob_shadow(w: int, h: int) -> ImageTexture:
	var key := "blob:%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var v := Vector2((x + 0.5 - w / 2.0) / (w / 2.0), (y + 0.5 - h / 2.0) / (h / 2.0)).length()
			if v <= 1.0:
				img.set_pixel(x, y, Color(Pal.VOID, 0.6 if v < 0.55 else (0.42 if v < 0.8 else 0.25)))
	return _from(img, key)


static func blood(size: int = 32) -> ImageTexture:
	var key := "blood:%d" % size
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := size / 16.0
	for i in 9:
		var c := Vector2(rng.randf_range(4, 12), rng.randf_range(4, 12)) * k
		var rad := rng.randf_range(1.0, 3.6) * k
		for y in size:
			for x in size:
				var d := Vector2(x, y).distance_to(c)
				if d <= rad:
					img.set_pixel(x, y, Pal.VEL2 if d < rad - 1.5 and rng.randf() < 0.8 else Pal.VEL1)
	for y in size:
		for x in size:
			if img.get_pixel(x, y).a > 0.0 and y > 0 and img.get_pixel(x, y - 1).a == 0.0 and rng.randf() < 0.5:
				img.set_pixel(x, y, Pal.VEL3)
	return _from(img, key)


## A small flame for wall sconces and footlights.
static func flame() -> ImageTexture:
	if _cache.has("flame"):
		return _cache["flame"]
	var rows := [
		"....X....",
		"....X....",
		"...XX....",
		"...XFX...",
		"..XFFX...",
		"..XFfFX..",
		".XFffFX..",
		".XFfffFX.",
		"XFffOffFX",
		"XFfOOOfFX",
		".XFfOfFX.",
		"..XFfFX..",
		"...XXX...",
		"..yGGGy..",
		"...yyy...",
		"....y....",
	]
	return _from(_draw(rows, {"X": Pal.FIRE2, "F": Pal.FIRE3, "f": Pal.FIRE4, "O": Pal.BONE, "y": Pal.BRASS1, "G": Pal.BRASS3}), "flame")


## Mouse pointer, drawn at 1x; scaled up when installed.
static func cursor() -> Image:
	var rows := [
		"K.........",
		"KK........",
		"KOK.......",
		"KOOK......",
		"KOOOK.....",
		"KOOOOK....",
		"KOOOOOK...",
		"KOOOOOOK..",
		"KOOOOOOOK.",
		"KOOOOKKKKK",
		"KOOKOK....",
		"KOK.KOK...",
		"KK..KOK...",
		"K....KOK..",
		".....KK...",
	]
	return _draw(rows, LEGEND)


## 9-slice frame for panels and buttons. Corner size 4.
static func frame(style: String) -> ImageTexture:
	var key := "frame:" + style
	if _cache.has(key):
		return _cache[key]
	var fill: Color = Color(Pal.INK, 0.93)
	var edge: Color = Pal.BRASS1
	var hi: Color = Pal.BRASS2
	var stud: Color = Pal.BRASS3
	match style:
		"active":
			edge = Pal.BRASS3
			hi = Pal.BRASS4
			stud = Pal.BONE
		"button":
			fill = Pal.SHADOW
		"button_hover":
			fill = Pal.DUSK
			edge = Pal.BRASS3
			hi = Pal.BRASS4
		"button_pressed":
			fill = Pal.VOID
			edge = Pal.BRASS2
			hi = Pal.BRASS1
		"button_disabled":
			fill = Pal.SHADOW
			edge = Pal.SLATE1
			hi = Pal.SLATE1
			stud = Pal.SLATE2
		"parchment":
			fill = Pal.PARCH
			edge = Pal.SEPIA
			hi = Pal.PARCH_DARK
			stud = Pal.SEPIA
	var s := 12
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in s:
		for x in s:
			var outer := x == 0 or y == 0 or x == s - 1 or y == s - 1
			var inner := x == 1 or y == 1 or x == s - 2 or y == s - 2
			var corner := (x <= 1 or x >= s - 2) and (y <= 1 or y >= s - 2)
			if corner and (x == 0 or x == s - 1) and (y == 0 or y == s - 1):
				continue
			if outer:
				img.set_pixel(x, y, edge)
			elif inner:
				img.set_pixel(x, y, hi if (x == 1 or y == 1) else Pal.VOID)
			else:
				img.set_pixel(x, y, fill)
	for p in [Vector2i(2, 2), Vector2i(s - 3, 2), Vector2i(2, s - 3), Vector2i(s - 3, s - 3)]:
		img.set_pixelv(p, stud)
	return _from(img, key)


## Every sprite name, in the order the contact sheet shows them.
const SHELVES := [
	["warden", "archivist", "understudy", "cultist_0", "cultist_1", "cultist_2", "cultist_bow_3", "cloaker"],
	["ghoul", "ghast", "watchman", "organist", "herald", "masquer_0", "masquer_1", "masquer_2", "masquer_3"],
	["skum", "gibbering_mouther", "chaos_beast", "aboleth", "king_in_yellow"],
]


## Every sprite and small piece of art side by side, scaled up, for review: one
## shelf per row of SHELVES, each sprite standing with its fallen self below.
static func contact_sheet(scale: int) -> Image:
	var extras: Array[Image] = [flame().get_image(), blood().get_image(), ring(30).get_image()]
	var w := 0
	var h := 3
	var tops: Array[int] = []
	for s in SHELVES.size():
		var shelf: Array = SHELVES[s]
		var sw := 3
		var stand := 0
		var lie := 0
		for n in shelf:
			sw += maxi(image(n).get_width(), fallen(n).get_width()) + 6
			stand = maxi(stand, image(n).get_height())
			lie = maxi(lie, fallen(n).get_height())
		if s == 0:
			for e in extras:
				sw += e.get_width() + 3
		w = maxi(w, sw)
		tops.append(h)
		h += stand + 7 + lie + 10
	var sheet := Image.create_empty(w + 3, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Pal.DUSK)
	for s in SHELVES.size():
		var shelf: Array = SHELVES[s]
		var stand := 0
		for n in shelf:
			stand = maxi(stand, image(n).get_height())
		var x := 3
		for n in shelf:
			var img := image(n)
			var fl: Image = fallen(n).get_image()
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, tops[s] + stand - img.get_height()))
			sheet.blend_rect(fl, Rect2i(Vector2i.ZERO, fl.get_size()), Vector2i(x, tops[s] + stand + 7))
			x += maxi(img.get_width(), fl.get_width()) + 6
		if s == 0:
			for e in extras:
				sheet.blend_rect(e, Rect2i(Vector2i.ZERO, e.get_size()), Vector2i(x, tops[s]))
				x += e.get_width() + 3
	sheet.resize(sheet.get_width() * scale, sheet.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return sheet
