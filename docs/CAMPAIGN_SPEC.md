# The Second Act: campaign spec

The working contract for the full campaign: chapter ids, creature ids and
sizes, and the rules that carry between chapters. The story itself is in
`docs/STORY.md`; the player-facing text is in `game/data/campaign.json`.

## Sources

Everything named here from the old stories is in the public domain:

* Robert W. Chambers, *The King in Yellow* (1895): "The Repairer of
  Reputations", "The Mask", "In the Court of the Dragon", "The Yellow Sign";
  Hastur, Carcosa, the Lake of Hali, Hali, Aldebaran, the Hyades, Cassilda,
  Camilla, the Stranger, the Pallid Mask, the Phantom of Truth, the Yellow
  Sign (as a name), the play and its two acts, "Cassilda's Song", Mr. Wilde,
  Hawberk the armourer, the Imperial Dynasty of America, the Lethal Chamber,
  the church of St. Barnabé, the churchyard watchman.
* Ambrose Bierce, "An Inhabitant of Carcosa" (1886) and "Haïta the Shepherd"
  (1891), where Carcosa and Hastur first appear.

Not used: anything first written after 1929 (for example later authors'
creatures and the "Hastur Mythos" additions), any trademark, and the words
named in the OGL Section 7 note in the README. The Yellow Sign's look is our
own design; until it is commissioned the game shows it only as an empty roundel.

## The six chapters

Chapter titles and all the story text are in `game/data/campaign.json` and
`docs/STORY.md`; the chapters' opening and reveal lines in `encounters.json`
are copied from there.

| # | Encounter id | Place | Foes | Hidden one (reveal) |
|---|---|---|---|---|
| I | `the_house` | The theatre, New York, 1920: the premiere of the play | cult acolytes | cloaker, as the black curtain |
| II | `the_repairer` | Mr. Wilde's rooms above Hawberk's armour shop, Bleecker Street | cult acolytes (Wilde's clients), a herald | gibbering mouther, in the iron safe |
| III | `the_churchyard` | The churchyard beside the Hamilton on Washington Square, night | ghouls | ghast, as the church watchman on the steps |
| IV | `the_court_of_the_dragon` | The church of St. Barnabé, Paris | chaos beasts, cult acolytes, a herald | one chaos beast, as the organist |
| V | `the_lake_of_hali` | The shore where the cloud-waves break | skum | aboleth, under the black water |
| VI | `carcosa` | The masque in Carcosa, under twin suns and black stars | heralds, masquers (cult acolytes), chaos beast | the King in Yellow, as the Stranger |

The party (the Warden, the Archivist, the Understudy) stays at 10th level.

## Creatures

| id | Name | Size (squares) | Source | Notes |
|---|---|---|---|---|
| `cult_acolyte` | Cult acolyte | Medium (1) | ours, SRD rules | exists |
| `cloaker` | Cloaker | Large (2) | SRD | exists, with moan and shadow shift |
| `gibbering_mouther` | Gibbering mouther | Medium (1) | SRD | needs gibbering, spittle |
| `ghoul` | Ghoul | Medium (1) | SRD | needs paralysis (elves immune) |
| `ghast` | Ghast | Medium (1) | SRD (ghoul entry) | new: paralysis (elves not immune), stench |
| `chaos_beast` | Chaos beast | Medium (1) | SRD | needs corporeal instability |
| `skum` | Skum | Medium (1) | SRD | exists |
| `aboleth` | Aboleth | Huge (3) | SRD | needs enslave, mucus cloud |
| `herald` | Herald of the Sign | Medium (1) | ours, SRD rules | new: cult captain, CR about 5, casts a few SRD spells or has a fear power |
| `king_in_yellow` | The King in Yellow | Large (2) | ours (Chambers' figure), SRD rules | new: final foe, CR about 12, outsider; tattered yellow mantle and a pale mask that is not a mask |

Sprites are named by creature id (`ghoul`, `ghast`, `skum`, `aboleth`,
`gibbering_mouther`, `chaos_beast`, `herald`, `king_in_yellow`); Medium is
32 x 48, Large 64 x 48 or taller, Huge 96 wide.

## Reveals

An encounter's `reveal` names the hidden creature's `monster` id and, when
several share the id, its `name`. While hidden it is not a target and does not
threaten. The scene shows `reveal.mask_sprite` in its place (a sprite id, for a
creature that passes as human) or `reveal.prop` (a set piece: a texture id
such as `iron_safe`, drawn as a box `reveal.prop_size` big), or nothing (the
aboleth under the water). It unfolds when hurt or when it acts; everyone who sees
it makes the Sanity check in `reveal.loss`.

## Between chapters

* Victory leads to the next chapter's card, then the chapter. Defeat offers
  the chapter again from its start.
* A night's rest between chapters: hit points and prepared spells come back.
* Sanity does not come back. It carries from chapter to chapter.
* A hero who died returns for the next chapter (house rule, "the play is not
  finished with them") and loses 1d6 Sanity.
* Progress saves to `user://campaign.json` after each chapter.
