"""Génère des figurines via ComfyUI (Flux schnell GGUF) puis les détoure avec rembg.

Usage : python gen_minis.py <dossier_sortie> <cle1,cle2,...|all|decor|objets> [graines]
  all   : les 13 figurines (héros et monstres)
  decor : textures de sol, mur, escalier et coffres
"""
import json
import sys
import time
import urllib.request
import urllib.parse
from pathlib import Path

SERVER = "http://127.0.0.1:8188"

STYLE = ("Hand-painted 28mm fantasy tabletop miniature figurine, photographed in a studio, "
         "single figure standing on a small round black plastic base, full body visible from head to base, "
         "three-quarter front view, centered, plain light grey background, soft even lighting, sharp focus, "
         "vivid acrylic paint job with strong readable colors. ")

SUBJECTS = {
    # héros : couleurs reprises de l'interface (rouge, vert, bleu, or, orange, violet, sarcelle) ;
    # barbare, paladin et rodeur : graine 1
    "guerrier": "A sturdy fighter in steel chainmail and a bright red tabard, holding a longsword and a round red shield.",
    "roublard": "A nimble rogue in dark leather armor with a bright green hooded cloak, holding a rapier, a short bow on the back.",
    "magicien": "A wizard in long bright blue robes with a pointed blue hat, holding a wooden staff with a glowing orb.",
    "clerc": "A cleric in silver scale armor with a golden yellow surcoat bearing a sun symbol, holding a mace and a shield.",
    "barbare": "A muscular barbarian warrior with bare arms and chest, wild long hair, wearing fur and bright orange leather straps, holding a huge two-handed greatsword.",
    "paladin": "A holy knight paladin in shining full plate armor with a bright violet tabard and violet cape, holding a longsword and a kite shield with a radiant emblem.",
    "rodeur": "A ranger archer in leather armor with a bright teal hooded cloak, drawing a longbow, a quiver of arrows on the back, a short sword at the hip.",
    # classes du SRD (C4) : vert citron, rose, cyan, sable, magenta ;
    # graine 1 (druide, barde, occultiste), 2 (ensorceleur, moine : socle blanc en graine 1)
    "druide": "A druid in brown leather and fur clothing with a bright lime green hooded cape, a crown of green leaves on the head, holding a gnarled wooden staff and a round wooden shield.",
    "barde": "A bard in a bright pink and white doublet, a pink feathered hat, holding a wooden lute in one hand, a rapier at the belt.",
    "ensorceleur": "An adult human sorcerer man with heroic adult proportions, a normal human face with round human ears, short dark hair, no horns, a few tiny cyan scales on the cheekbones, wearing long flowing bright cyan robes with silver trim, crackling bright cyan magic lightning in one open raised hand, the other hand empty, no staff.",
    "moine": "A barefoot monk with a shaved bald head, wearing simple sand-colored tan robes with a brown sash belt, in an unarmed martial arts fighting stance, fists raised.",
    "occultiste": "A sinister warlock in a dark hooded coat with bright magenta trim, holding a glowing bright magenta orb of occult energy in one hand, a dagger at the belt, menacing look.",
    # monstres
    "rat": "A giant rat the size of a dog, brown fur, long naked tail, red eyes, crouching and snarling.",
    "kobold": "A kobold, a small reptilian humanoid with orange-brown scales and a dog-like snout, holding a dagger and a sling.",
    "gobelin": "A goblin, a small green-skinned humanoid with long pointed ears, ragged leather armor, holding a curved scimitar.",
    "squelette": "An undead skeleton warrior made of pale bones, wearing a rusty helmet, holding a short sword.",
    "zombie": "A shambling zombie with grey-green rotting skin and torn peasant clothes, arms reaching forward.",
    "loup": "A grey wolf, snarling, standing on four legs, side view.",
    "orc": "A muscular orc warrior with grey-green skin, tusks, crude black armor, holding a huge two-handed greataxe.",
    "gobelours": "A bugbear, a tall hairy goblinoid with brown fur, bear-like face and yellow eyes, holding a spiked morningstar.",
    "ogre": "A huge fat ogre brute with dull tan skin, wearing a loincloth, holding an enormous wooden club, menacing.",
    # monstres des niveaux 6 à 20
    "goule": "A ghoul, a gaunt hunched undead humanoid with pale grey-green skin, long sharp claws and a fanged grin.",
    "necrophage": "A wight, an undead warrior in dark corroded armor and a tattered black cloak, glowing pale blue eyes, holding a longsword.",
    "ours_hibou": "An owlbear monster: the massive furry body of a brown grizzly bear standing on its hind legs, with the feathered head and hooked beak of a great horned owl, big bear paws with claws.",
    "minotaure": "A minotaur, a huge muscular bull-headed humanoid with reddish-brown fur and big horns, holding a massive greataxe.",
    "ettin": "An ettin, a hulking giant with two separate ugly heads side by side on its broad shoulders, dirty tan skin, crude furs, holding a battleaxe in each hand.",
    "troll": "A troll, a tall lanky green-skinned monster with long arms, warty rubbery skin, long claws and a long nose.",
    "geant_collines": "A hill giant, an enormous dim-witted brute with tan skin, wearing crude hides, holding a tree trunk as a club.",
    "geant_givre": "A frost giant, a towering warrior with pale icy blue skin, a white braided beard, fur and iron armor, holding a greataxe.",
    "hydre": "A hydra, a big green scaly reptile with five long snake-like necks and snapping dragon heads.",
    "geant_feu": "A fire giant, a towering warrior with coal-black skin and a flaming orange beard, heavy dark iron armor, holding a greatsword.",
    "golem_pierre": "A stone golem, a massive humanoid construct carved from grey stone blocks, glowing runes on its chest.",
    "jeune_dragon_rouge": "A young red dragon, crimson scales, wings half spread, horns, standing on four legs and roaring.",
    "geant_tempetes": "A storm giant, a majestic towering giant with pale violet-blue skin, long silver hair, a bronze breastplate, holding a greatsword crackling with lightning.",
    "ver_pourpre": "A purple worm, a gigantic segmented purple worm rearing up from the ground, a huge round mouth full of teeth.",
    "golem_fer": "An iron golem, a massive humanoid armored construct made of dark riveted iron plates, glowing furnace eyes.",
    "dragon_rouge_adulte": "A huge ancient-looking adult red dragon, deep crimson scales, wings fully spread, long horns, breathing fire, very menacing.",
    "balor": "A balor, a towering demon with dark red skin, huge bat wings, wreathed in flames, holding a flaming sword and a fiery whip.",
    # monstres des thèmes de donjon (C7) : graine 1, sauf spectre et otyugh (graine 2)
    "spectre": "A specter, a translucent pale blue ghostly figure in a hooded tattered shroud, floating, no legs, long clawed hands, glowing white eyes.",
    "momie": "A mummy, an undead humanoid wrapped in dirty yellowed linen bandages, glowing eyes in the dark face, arms reaching forward, wearing a gold collar.",
    "araignee_geante": "A giant spider the size of a pony, eight long hairy dark purple-black legs, big round abdomen with a red mark, fangs, many shiny eyes.",
    "otyugh": "An otyugh, a bloated round three-legged sewer monster with a huge toothy mouth, two long tentacles with spiked ends, an eye stalk on top, olive-brown leathery skin.",
    "armure_animee": "An animated suit of empty steel plate armor walking by itself, dark empty helmet visor, holding a longsword, no person inside.",
    "gargouille": "A gargoyle, a crouching winged demonic statue of grey stone with horns, bat wings and claws, stone texture.",
    "golem_chair": "A flesh golem, a hulking patchwork giant stitched together from pale mismatched body parts, crude stitches, metal bolts, ragged trousers.",
    # seigneur du dernier chapitre de la campagne (P2b) : graine 3
    "porte_nuit": "A towering gaunt dark lord of shadows in long flowing tattered robes of midnight black and deep violet, a tall crown of black iron spikes, a pale skull-like face with glowing violet eyes, holding up an extinguished black iron lantern in one clawed hand, wisps of dark violet smoke curling around the robes.",
}


# Décor : textures de case vues du dessus (pas de détourage) et accessoires façon figurine (détourés).
TILE_STYLE = ("Top-down orthographic view, square tabletop dungeon map tile, hand-painted fantasy game texture, "
              "flat even lighting, no shadows from the side, fills the whole frame edge to edge, no border, no text. ")

TILES = {
    "sol": "Old dungeon floor made of four large worn grey flagstones with dark mortar lines, small cracks, a little dust.",
    "mur": "Solid mass of dark rough natural cave rock seen from above, uneven craggy dark grey-brown stone surface, no bricks, no tiles, no frame, no pattern grid.",
    "escalier": "A stone staircase going down into darkness, steps receding from bottom to top, dark hole at the top, grey stone frame.",
    # thèmes de donjon (C7) ; les cavernes gardent le mur de roche du donjon
    # (luminosité ramenée à celle de sol / mur, voir tile_texture ; graine 2 pour les cinq)
    "sol_crypte": "Old crypt floor made of four large worn pale blue-grey flagstones with dark mortar lines, cracks, a few small scattered bones, dust.",
    "mur_crypte": "Solid mass of dark bluish-black rough stone rubble and packed grave earth seen from above, a few roots, no bricks, no tiles, no frame, no pattern grid.",
    "sol_caverne": "Natural cave floor of uneven packed light brown earth with a few flat stones and small pebbles, no tiles, no grid.",
    "sol_forteresse": "Dwarven hall floor made of four large polished warm reddish-tan granite flagstones with thin straight gold inlaid lines along the joints.",
    "mur_forteresse": "Solid mass of very dark reddish-brown rough hewn granite seen from above, uneven chiselled dark stone surface, no bricks, no tiles, no frame, no pattern grid.",
}

PROPS = {
    "coffre": "A sturdy wooden treasure chest with iron bands and a golden lock, lid closed, standing on the ground, no base.",
    "coffre_ouvert": "A wooden treasure chest with iron bands, lid wide open, empty inside, standing on the ground, no base.",
    # pièges et porte secrète (C8), posés sur la case de sol : graine 1, sauf piege_eboulement (graine 2)
    "piege_fosse": "An open square pit trap in a stone floor, broken wooden trapdoor planks around a dark deep hole with sharp wooden stakes at the bottom, seen from above at a steep angle.",
    "piege_flechettes": "A square grey stone pressure plate slightly sunk into the ground, three small red-feathered poison darts stuck in it, seen from above at a steep angle.",
    "piege_flammes": "A square bronze grate pressure plate with a burst of bright orange flame shooting up from it, seen from above at a steep angle.",
    "piege_eboulement": "A small heap of fallen grey rocks and rubble with a frayed tripwire rope, seen from above at a steep angle.",
    "porte_secrete": "A thick grey stone slab secret door pivoted half open on a central pivot, dark gap behind it, seen from above at a steep angle.",
    # salles spéciales (C9), posées sur la case de sol : graine 1 (fontaine, autel), 2 (prisonnier, grimoire)
    "evenement_fontaine": "A small round stone fountain basin carved with glowing blue runes, filled with clear sparkling blue water, a thin stream of water pouring from a carved stone spout in the middle, seen from above at a steep angle.",
    "evenement_autel": "A small ancient grey stone altar block carved with golden holy sun symbols, a golden offering chalice and two lit white candles on top, seen from above at a steep angle.",
    "evenement_prisonnier": "A ragged human prisoner in torn grey clothes sitting on the ground against a short stone post, both wrists locked in big iron shackles, thick heavy black iron chains clearly visible stretched from his shackles to an iron ring on the stone post, seen from above at a steep angle.",
    "evenement_grimoire": "A large open ancient spellbook resting on a small wooden lectern, its pages covered with softly glowing purple runes, seen from above at a steep angle.",
}


# Objets générés debout puis couchés en diagonale (angle en degrés, sens antihoraire).
ROTATE = {"arc_court": -40, "arc_long": -40, "langue_de_feu": 140, "masse_de_l_aube": -40, "fleau_des_dragons": 140, "brise_rouages": -40, "arc_de_la_sentinelle": -40, "dague": 140, "epee_deux_mains": 140, "masse": -40,
          "baguette_projectiles": -40, "baguette_toile": -40, "baguette_boules_de_feu": -40}
# Images retenues (graines) : arbalete 34, arc_court 45, arc_long 42, dague 42 (tournée de 180°),
# epee_deux_mains 41, masse 41 ; epee_courte et epee_longue viennent du prompt epee_deux_mains, graines 43 et 51.
# Objets magiques (C10) : graine 1 pour tous, sauf anneau_regeneration (graine 2) et parchemin_sommeil (graine 5).
# Objets uniques (C11) : graine 1 pour tous, sauf anneau_de_vigilance et arc_de_la_sentinelle (graine 2, instructions refaites).

# Objets (icônes de l'écran de gestion) : style accessoire de figurine, détourés.
ITEMS = {
    "dague": "A single small steel dagger standing perfectly vertical, point up, seen flat from the side: a short straight double-edged blade with a central ridge and a sharp symmetrical point, one small straight crossguard, a short leather-wrapped grip and a round steel pommel. Symmetrical, simple, correct shape, nothing else.",
    "baton": "A long plain wooden quarterstaff, lying diagonally.",
    "masse": "A single medieval flanged mace standing perfectly vertical, head up, seen flat from the side: a heavy steel head made of six vertical flanges arranged around the top of the shaft, a straight steel and wood handle, a leather-wrapped grip and a small round pommel at the bottom. Symmetrical, simple, correct shape, one-handed weapon, nothing else.",
    "epee_courte": "A steel short sword with a simple crossguard, lying diagonally.",
    "rapiere": "A slender steel rapier with an elegant swept golden hilt, lying diagonally.",
    "epee_longue": "A steel longsword with a cross-shaped guard and leather grip, lying diagonally.",
    "hache": "A one-handed steel battleaxe with a wooden haft, lying diagonally.",
    "epee_deux_mains": "A single huge two-handed greatsword standing perfectly vertical, point up, seen flat from the side: one very long straight double-edged steel blade with a central fuller and a symmetrical point, one single wide straight crossguard, a long leather-wrapped grip for two hands and a round steel pommel. Symmetrical, simple, correct shape, only one sword, nothing else.",
    "arc_court": "A single wooden short bow seen from the side, standing upright: one smoothly curved recurve wooden limb with a leather-wrapped grip in the middle, and one thick, clearly visible, taut bowstring running in a perfectly straight vertical line from the top tip to the bottom tip, the bow forming a D shape. No arrow, nothing else.",
    "arbalete": "A single medieval crossbow lying flat on the ground, photographed straight from above (flat lay, top-down view), placed diagonally: the thick wooden stock runs straight from the lower left corner (shoulder butt) to the upper right; at the upper right end a thick curved steel bow is fixed across the stock at a right angle, its two arms curving slightly forward; the bowstring is drawn back in a V shape to a metal latch in the middle of the stock. No bolt. Simple, symmetrical, correct crossbow shape like a classic RPG inventory icon.",
    "arc_long": "A single tall yew longbow seen from the side, standing upright: one long, gently curved wooden stave with a leather-wrapped grip in the middle, and one thick, clearly visible, taut bowstring running in a perfectly straight vertical line from the top tip to the bottom tip. No arrow, nothing else.",
    "armure_cuir": "A brown leather armor vest on its own, front view.",
    "cuir_cloute": "A brown studded leather armor vest with many metal rivets, front view.",
    "chemise_mailles": "A short sleeveless chainmail vest armor made entirely of small interlocking steel rings, no fabric, front view.",
    "armure_ecailles": "A scale mail armor coat made of overlapping steel scales, front view.",
    "demi_plate": "A steel half plate armor breastplate with shoulder pauldrons, front view.",
    "cotte_mailles": "A full steel chain mail hauberk with long sleeves, front view.",
    "harnois": "A complete shiny steel full plate armor suit with helmet, front view.",
    "bouclier": "A round wooden shield with a steel rim and boss, painted blue, front view.",
    "amulette": "A golden amulet with a glowing blue gemstone on a gold chain.",
    "potion": "A round glass potion bottle with a cork, filled with glowing red liquid.",
    # objets magiques (C10) : parchemins, baguettes, anneaux, capes
    "parchemin_sommeil": "Only one single rolled-up parchment scroll (just one roll, not two) lying diagonally, slightly unrolled at one end, tied in the middle with a pale blue ribbon and closed with a round deep blue wax seal. Blank parchment, no writing.",
    "parchemin_soins": "A single rolled-up parchment scroll lying diagonally, slightly unrolled at one end, tied in the middle with a bright green ribbon and closed with a round green wax seal. Blank parchment, no writing.",
    "parchemin_boule_de_feu": "A single rolled-up parchment scroll lying diagonally, slightly unrolled at one end, tied in the middle with a bright red ribbon and closed with a round red wax seal, small glowing embers around it. Blank parchment, no writing.",
    "parchemin_retour_a_la_vie": "A single rolled-up parchment scroll lying diagonally, slightly unrolled at one end, tied in the middle with a golden ribbon and closed with a round golden wax seal, soft warm golden glow around it. Blank parchment, no writing.",
    "baguette_projectiles": "A single short magic wand standing perfectly vertical, tip up, about as long as a forearm, a thick sturdy rod clearly visible: polished dark brown wood with a silver handle at the bottom and a large glowing violet crystal at the tip, violet sparks. Simple, nothing else, not a staff, not a spear.",
    "baguette_toile": "A single short magic wand standing perfectly vertical, tip up, about as long as a forearm, a thick sturdy rod clearly visible: pale ivory bone wrapped with white spider silk threads and cobwebs, a silver spider ornament at the tip. Simple, nothing else, not a staff, not a spear.",
    "baguette_boules_de_feu": "A single short magic wand standing perfectly vertical, tip up, about as long as a forearm, a thick sturdy rod clearly visible: charred black wood with a gold handle at the bottom and a large glowing orange fire gem at the tip, small flames around the gem. Simple, nothing else, not a staff, not a spear.",
    "anneau_protection": "A single small finger ring, a piece of jewelry, close-up macro view from a three-quarter angle: a thin round polished silver band forming a perfect circle with an empty round hole in the middle clearly visible, one small round blue sapphire set on top of the band. Small, simple, elegant, nothing else, not a shield, not a pendant.",
    "anneau_liberte": "A single small finger ring, a piece of jewelry, close-up macro view from a three-quarter angle: a thin round polished gold band forming a perfect circle with an empty round hole in the middle clearly visible, the band engraved with tiny feathers, two small golden wings on top of the band. Small, simple, elegant, nothing else, not a shield, not a pendant.",
    "anneau_regeneration": "A single small finger ring, a piece of jewelry, close-up macro view from a three-quarter angle: a thin round polished gold band forming a perfect circle with an empty round hole in the middle clearly visible, one round green emerald set on top of the band, a soft green glow. Small, simple, elegant, nothing else, not a shield, not a pendant.",
    "cape_protection": "A long bright royal blue cloak with a hood on its own, with silver embroidered trim along the edges, displayed flat and spread open, front view, a round silver clasp at the collar, well lit.",
    "cape_deplacement": "A long bright violet cloak with a hood on its own, displayed flat and spread open, front view, well lit, its edges shimmering and blurred with a faint ghostly double outline in light violet, as if shifting.",
    # objets uniques (C11) : ornés, plus précieux que les objets ordinaires
    "langue_de_feu": "A single ornate magic flaming longsword standing perfectly vertical, point up, seen flat from the side: a straight double-edged blade glowing red-hot orange like molten metal, engulfed in bright orange and yellow fire from the crossguard to the tip, big flames licking all along both edges of the blade, an ornate golden crossguard shaped like small flames, a red leather grip and a round ruby pommel. Symmetrical, correct shape, only one sword, nothing else.",
    "masse_de_l_aube": "A single ornate holy mace standing perfectly vertical, head up, seen flat from the side: a polished silver and gold flanged head shaped like a radiant sun with short golden rays, glowing with warm white-gold light, a straight white and gold handle with a leather-wrapped grip. Symmetrical, correct shape, one-handed weapon, nothing else.",
    "fleau_des_dragons": "A single huge ornate two-handed greatsword standing perfectly vertical, point up, seen flat from the side: one very long straight dark steel blade engraved with red dragon runes, a wide crossguard shaped like two spread dragon wings, a long dark red leather grip and a pommel carved as a dragon head. Symmetrical, correct shape, only one sword, nothing else.",
    "brise_rouages": "A single ornate one-handed battleaxe standing perfectly vertical, head up, seen flat from the side: a heavy dwarven steel axe head with a crescent blade engraved with glowing blue runes and small brass gears, a straight dark wooden haft bound with brass bands. Correct shape, nothing else.",
    "arc_de_la_sentinelle": "A single wooden recurve longbow, classic fantasy RPG inventory icon, standing upright, its two limbs strongly curved so the whole bow forms a big letter D: pale white-gold polished wood with silver tips curling backwards, a dark green leather grip in the middle with one bright green emerald set above it. One thick dark bowstring, clearly visible, attached to the top tip and to the bottom tip and running in a straight vertical line on the flat side of the D. No arrow, nothing else.",
    "harnois_d_adamantium": "A complete full plate armor suit with helmet made of dark gunmetal adamantine metal with a faint purple-blue sheen and polished silver trim, front view, standing on its own.",
    "amulette_de_cicatrisation": "A silver amulet on a silver chain: a round pendant holding a glowing soft red heart-shaped ruby surrounded by small silver leaves, a gentle warm healing glow.",
    "anneau_de_vigilance": "A single small finger ring, a piece of jewelry, close-up macro view from a three-quarter angle: a thick round band of polished silver forming a perfect circle with an empty round hole in the middle clearly visible, the band engraved with fine lines; on top of the band a round silver setting holding a polished golden amber gemstone carved like a watchful eye, with a dark vertical slit pupil in the middle like a cat's eye, softly glowing. The gem sits centered on top of the band. Small, elegant, nothing else, not a shield, not a pendant.",
    "cape_des_braises": "A long dark charcoal-grey cloak with a hood on its own, displayed flat and spread open, front view, well lit, its whole lower half burning with bright glowing orange embers and lively flames, glowing orange cracks like hot coals running up the fabric, a round copper clasp at the collar.",
}


def workflow(prompt: str, seed: int, prefix: str) -> dict:
    return {
        "1": {"class_type": "UnetLoaderGGUF", "inputs": {"unet_name": "flux1-schnell-Q4_K_S.gguf"}},
        "2": {"class_type": "DualCLIPLoader", "inputs": {"clip_name1": "t5xxl_fp8_e4m3fn.safetensors", "clip_name2": "clip_l.safetensors", "type": "flux"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["2", 0]}},
        "5": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["4", 0]}},
        "6": {"class_type": "EmptySD3LatentImage", "inputs": {"width": 1024, "height": 1024, "batch_size": 1}},
        "7": {"class_type": "KSampler", "inputs": {"model": ["1", 0], "positive": ["4", 0], "negative": ["5", 0], "latent_image": ["6", 0],
                                                    "seed": seed, "steps": 4, "cfg": 1.0, "sampler_name": "euler", "scheduler": "simple", "denoise": 1.0}},
        "8": {"class_type": "VAEDecode", "inputs": {"samples": ["7", 0], "vae": ["3", 0]}},
        "9": {"class_type": "SaveImage", "inputs": {"images": ["8", 0], "filename_prefix": prefix}},
    }


def post(path: str, data: dict) -> dict:
    req = urllib.request.Request(SERVER + path, data=json.dumps(data).encode(), headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req).read())


def get(path: str):
    return urllib.request.urlopen(SERVER + path).read()


def prompt_for(key: str) -> str:
    if key in TILES:
        return TILE_STYLE + TILES[key]
    if key in PROPS or key in ITEMS:
        desc = PROPS.get(key) or ITEMS[key]
        return STYLE.replace("single figure standing on a small round black plastic base, full body visible from head to base, ", "single prop, whole object visible, ").replace("Hand-painted 28mm fantasy tabletop miniature figurine", "Hand-painted fantasy game item") + desc
    if key in PROPS:
        return STYLE.replace("single figure standing on a small round black plastic base, full body visible from head to base, ", "single prop, whole object visible, ") + PROPS[key]
    return STYLE + SUBJECTS[key]


def generate(key: str, seed: int, out_dir: Path) -> Path:
    pid = post("/prompt", {"prompt": workflow(prompt_for(key), seed, f"mini_{key}")})["prompt_id"]
    while True:
        hist = json.loads(get(f"/history/{pid}"))
        if pid in hist:
            break
        time.sleep(1)
    img = hist[pid]["outputs"]["9"]["images"][0]
    q = urllib.parse.urlencode({"filename": img["filename"], "subfolder": img["subfolder"], "type": img["type"]})
    raw = out_dir / f"{key}_s{seed}_raw.png"
    raw.write_bytes(get(f"/view?{q}"))
    return raw


def tile_texture(raw: Path, final: Path, key: str = "") -> None:
    from PIL import Image, ImageEnhance, ImageStat
    im = Image.open(raw).convert("RGB")
    w, h = im.size
    m = int(min(w, h) * 0.04)  # on rogne un peu les bords (souvent plus sombres)
    im = im.crop((m, m, w - m, h - m)).resize((128, 128), Image.LANCZOS)
    # Textures de thème : même luminosité moyenne que le sol / mur du donjon, pour que
    # les murs restent sombres et les sols clairs quel que soit le thème.
    base = key.split("_")[0]
    ref = Path(__file__).resolve().parent.parent / "assets" / "decor" / f"{base}.png"
    if "_" in key and ref.exists():
        target = ImageStat.Stat(Image.open(ref).convert("L")).mean[0]
        mean = ImageStat.Stat(im.convert("L")).mean[0]
        im = ImageEnhance.Brightness(im).enhance(max(0.3, min(2.5, target / max(1.0, mean))))
    im.save(final)


def cutout(raw: Path, final: Path, session, key: str = "") -> None:
    from PIL import Image
    from rembg import remove
    im = Image.open(raw).convert("RGBA")
    cut = remove(im, session=session)
    bbox = cut.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox()
    if bbox:
        cut = cut.crop(bbox)
    if key in ROTATE:
        # objet long et fin généré debout : on le couche en diagonale pour remplir l'icône
        cut = cut.rotate(ROTATE[key], resample=Image.BICUBIC, expand=True)
        cut = cut.crop(cut.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox())
    w, h = cut.size
    side = max(w, h)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    # figurine posée en bas du carré (le socle touche le bas)
    canvas.paste(cut, ((side - w) // 2, (side - h) // 2 if key in ROTATE else side - h), cut)
    canvas.resize((128, 128), Image.LANCZOS).save(final)


def main() -> None:
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    if sys.argv[2] == "all":
        keys = list(SUBJECTS)
    elif sys.argv[2] == "objets":
        keys = list(ITEMS)
    elif sys.argv[2] == "decor":
        keys = list(TILES) + list(PROPS)
    else:
        keys = sys.argv[2].split(",")
    seeds = [int(s) for s in sys.argv[3].split(",")] if len(sys.argv) > 3 else [1]
    from rembg import new_session
    session = new_session("isnet-general-use")
    for key in keys:
        for seed in seeds:
            t0 = time.time()
            raw = generate(key, seed, out_dir)
            final = out_dir / (f"{key}.png" if len(seeds) == 1 else f"{key}_s{seed}.png")
            if key in TILES:
                tile_texture(raw, final, key)
            else:
                cutout(raw, final, session, key)
            print(f"{key} graine {seed} : {time.time() - t0:.0f} s -> {final}", flush=True)


if __name__ == "__main__":
    main()
