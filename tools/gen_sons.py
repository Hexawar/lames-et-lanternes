"""Génère les bruitages (Stable Audio Open) et les musiques (ACE-Step) via ComfyUI.

Usage : python gen_sons.py <dossier_sortie> <cle1,cle2,...|bruitages|musiques> [graines]
  À lancer avec le Python de ComfyUI (D:\\ComfyUI\\venv), serveur démarré (voir gen_minis.py).
  Modèles : checkpoints/stable-audio-open-1.0.safetensors + text_encoders/t5_base.safetensors,
            checkpoints/ace_step_v1_3.5b.safetensors.
Sorties : <cle>_s<graine>.wav (bruitages, coupés et normalisés) ou .ogg (musiques, bouclées en fondu).
"""
import json
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np

SERVER = "http://127.0.0.1:8188"

SFX_STYLE = "High quality isolated sound effect for a fantasy video game, clean recording, no music, no voice. "
SFX_NEG = "music, melody, singing, speech, voice, talking, background noise, hiss, low quality, distorted"

# clé : (description, durée en secondes)
SFX = {
    "touche": ("A heavy steel sword slashing and hitting a creature, sharp metallic impact with a fleshy thud.", 1.5),
    "rate": ("A fast sword swing whoosh through the air, missing, no impact.", 1.0),
    "critique": ("A brutal critical sword strike: loud steel clang followed by a heavy crunching impact.", 1.8),
    "fleche": ("A bow string twang and an arrow whizzing quickly through the air.", 1.2),
    "sort": ("A magic spell being cast: a bright shimmering arcane whoosh with a sparkling energy burst.", 1.8),
    "explosion": ("A magical fireball explosion: a roaring burst of fire with a deep boom and crackling flames.", 2.5),
    "soin": ("A gentle healing spell: soft warm magical chimes rising, a soothing sparkling shimmer.", 2.0),
    "sacre": ("A holy divine spell: a bright angelic choir-like swell of light with a radiant shimmer.", 2.5),
    "mort_monstre": ("A monster dying: a short guttural growl that fades into a gasp, then a body falling to a stone floor.", 2.0),
    "heros_tombe": ("A warrior falls in battle: armor clattering onto a stone floor, a heavy dramatic thud.", 2.0),
    "coffre": ("A wooden treasure chest creaking open, followed by a jingle of gold coins.", 2.0),
    "pieces": ("A handful of gold coins jingling and clinking together.", 1.2),
    "potion": ("Drinking a potion: a glass cork pop, then liquid gulping, then a short magical sparkle.", 2.0),
    "escalier": ("Footsteps of several people descending stone stairs in a dungeon, echoing.", 2.5),
    "niveau": ("A triumphant magical level-up sound: a rising bright arpeggio of chimes with a sparkling flourish.", 2.5),
    "repos": ("A campfire being lit in a dungeon: a match strike, crackling small fire, calm.", 3.0),
    "alerte": ("A sudden alarm in a dungeon: a war horn blast with a dramatic drum hit, enemies spotted.", 2.5),
    "victoire": ("A short heroic victory fanfare played on brass and drums, triumphant ending.", 4.0),
    "defaite": ("A short sad defeat sting: a low ominous drone with a slow mournful descending tone.", 4.0),
    "pas": ("A single soft footstep with a leather boot on a stone dungeon floor.", 0.6),
    "clic": ("A short soft wooden click for a user interface button.", 0.4),
    "equiper": ("Equipping armor and a weapon: leather straps tightening and metal buckles clinking.", 1.5),
}

# Bruitages retenus (graine) : touche 2, rate 4, critique 5, fleche 1, sort 2, explosion 2, soin 2, sacre 5,
# mort_monstre 4, heros_tombe 2, coffre 3, pieces 2, potion 1, escalier 4, niveau 5, repos 4, alerte 3,
# victoire 2, defaite 3, pas 3, clic 1, equiper 4.
# Musiques retenues (graine) : menu 1, exploration 3, combat 2.

MUSIC_STYLE = "instrumental, fantasy role-playing game soundtrack, orchestral, loopable, no vocals"
# clé : (tags ACE-Step, durée en secondes)
MUSIC = {
    "menu": ("medieval fantasy tavern, lute, harp, soft flute, warm, calm, adventurous, 90 bpm", 90),
    "exploration": ("dark dungeon ambient, low strings drone, distant echoing percussion, mysterious, tense, slow, 70 bpm", 90),
    "combat": ("epic battle, fast war drums, staccato strings, brass hits, intense, heroic, 140 bpm", 75),
}


def post(path: str, data: dict) -> dict:
    req = urllib.request.Request(SERVER + path, data=json.dumps(data).encode(), headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req).read())


def get(path: str) -> bytes:
    return urllib.request.urlopen(SERVER + path).read()


def sfx_workflow(desc: str, seconds: float, seed: int, prefix: str) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "stable-audio-open-1.0.safetensors"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "t5_base.safetensors", "type": "stable_audio"}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": SFX_STYLE + desc, "clip": ["2", 0]}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": SFX_NEG, "clip": ["2", 0]}},
        "5": {"class_type": "ConditioningStableAudio", "inputs": {"positive": ["3", 0], "negative": ["4", 0],
                                                                  "seconds_start": 0.0, "seconds_total": seconds}},
        "6": {"class_type": "EmptyLatentAudio", "inputs": {"seconds": max(seconds + 0.5, 2.0), "batch_size": 1}},
        "7": {"class_type": "KSampler", "inputs": {"model": ["1", 0], "positive": ["5", 0], "negative": ["5", 1], "latent_image": ["6", 0],
                                                   "seed": seed, "steps": 50, "cfg": 5.0, "sampler_name": "dpmpp_3m_sde_gpu",
                                                   "scheduler": "exponential", "denoise": 1.0}},
        "8": {"class_type": "VAEDecodeAudio", "inputs": {"samples": ["7", 0], "vae": ["1", 2]}},
        "9": {"class_type": "SaveAudio", "inputs": {"audio": ["8", 0], "filename_prefix": prefix}},
    }


def music_workflow(tags: str, seconds: float, seed: int, prefix: str) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "ace_step_v1_3.5b.safetensors"}},
        "2": {"class_type": "TextEncodeAceStepAudio", "inputs": {"clip": ["1", 1], "tags": MUSIC_STYLE + ", " + tags,
                                                                 "lyrics": "[inst]", "lyrics_strength": 0.99}},
        "3": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["2", 0]}},
        "4": {"class_type": "EmptyAceStepLatentAudio", "inputs": {"seconds": seconds, "batch_size": 1}},
        "5": {"class_type": "ModelSamplingSD3", "inputs": {"model": ["1", 0], "shift": 5.0}},
        "6": {"class_type": "KSampler", "inputs": {"model": ["5", 0], "positive": ["2", 0], "negative": ["3", 0], "latent_image": ["4", 0],
                                                   "seed": seed, "steps": 50, "cfg": 5.0, "sampler_name": "euler",
                                                   "scheduler": "simple", "denoise": 1.0}},
        "7": {"class_type": "VAEDecodeAudio", "inputs": {"samples": ["6", 0], "vae": ["1", 2]}},
        "9": {"class_type": "SaveAudio", "inputs": {"audio": ["7", 0], "filename_prefix": prefix}},
    }


def run(workflow: dict, out: Path) -> Path:
    pid = post("/prompt", {"prompt": workflow})["prompt_id"]
    while True:
        hist = json.loads(get(f"/history/{pid}"))
        if pid in hist:
            break
        time.sleep(1)
    st = hist[pid].get("status", {})
    if st.get("status_str") == "error":
        raise RuntimeError(json.dumps(st.get("messages", []))[:2000])
    a = hist[pid]["outputs"]["9"]["audio"][0]
    q = urllib.parse.urlencode({"filename": a["filename"], "subfolder": a["subfolder"], "type": a["type"]})
    out.write_bytes(get(f"/view?{q}"))
    return out


def load(path: Path):
    import av
    with av.open(str(path)) as f:
        st = f.streams.audio[0]
        rate = st.rate
        rs = av.AudioResampler(format="fltp", layout="stereo", rate=rate)
        chunks = []
        for fr in f.decode(st):
            for o in rs.resample(fr):
                chunks.append(o.to_ndarray())
        for o in rs.resample(None):
            chunks.append(o.to_ndarray())
    return np.concatenate(chunks, axis=1).astype(np.float32), rate   # (canaux, échantillons)


def write_wav(path: Path, data: np.ndarray, rate: int) -> None:
    import wave
    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2").T.copy()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(data.shape[0])
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())


def write_ogg(path: Path, data: np.ndarray, rate: int) -> None:
    import av
    with av.open(str(path), "w", format="ogg") as f:
        # encodeur Vorbis natif de FFmpeg (libvorbis absent de PyAV) : marqué expérimental
        st = f.add_stream("vorbis", rate=rate, options={"strict": "experimental"})
        st.layout = "stereo"
        st.codec_context.bit_rate = 160000
        data = np.ascontiguousarray(data, dtype=np.float32)
        step = st.codec_context.frame_size or 1024
        for i in range(0, data.shape[1], step):
            fr = av.AudioFrame.from_ndarray(np.ascontiguousarray(data[:, i:i + step]), format="fltp", layout="stereo")
            fr.sample_rate = rate
            fr.pts = i
            for p in st.encode(fr):
                f.mux(p)
        for p in st.encode(None):
            f.mux(p)


def finish_sfx(data: np.ndarray, rate: int, max_s: float) -> np.ndarray:
    """Coupe le silence au début et à la fin, limite la durée, fondu de sortie, crête à -1 dB."""
    env = np.abs(data).max(axis=0)
    loud = np.where(env > env.max() * 0.01)[0]   # -40 dB : garde la queue du son
    if loud.size:
        start = max(0, loud[0] - int(0.01 * rate))
        end = min(data.shape[1], loud[-1] + int(0.05 * rate))
        data = data[:, start:end]
    data = data[:, : int((max_s + 0.3) * rate)]
    fade = min(int(0.08 * rate), data.shape[1])
    data[:, -fade:] *= np.linspace(1, 0, fade)
    data[:, : int(0.003 * rate)] *= np.linspace(0, 1, int(0.003 * rate))
    return data / max(np.abs(data).max(), 1e-6) * 0.89


def finish_music(data: np.ndarray, rate: int) -> np.ndarray:
    """Boucle sans coupure : la fin est fondue dans le début (3 s), crête à -1 dB."""
    x = int(3 * rate)
    head, body, tail = data[:, :x], data[:, x:-x], data[:, -x:]
    ramp = np.linspace(0, 1, x)
    blended = tail * (1 - ramp) + head * ramp
    data = np.concatenate([body, blended], axis=1)
    return data / max(np.abs(data).max(), 1e-6) * 0.89


def wait_server() -> None:
    for _ in range(180):
        try:
            urllib.request.urlopen(SERVER + "/system_stats", timeout=2)
            return
        except Exception:
            time.sleep(2)


def main() -> None:
    wait_server()
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    what = sys.argv[2]
    keys = list(SFX) if what == "bruitages" else list(MUSIC) if what == "musiques" else what.split(",")
    seeds = [int(s) for s in sys.argv[3].split(",")] if len(sys.argv) > 3 else [1]
    for key in keys:
        for seed in seeds:
            t0 = time.time()
            raw = out_dir / f"{key}_s{seed}_raw.flac"
            if key in SFX:
                desc, secs = SFX[key]
                run(sfx_workflow(desc, secs, seed, f"son_{key}"), raw)
                data, rate = load(raw)
                final = out_dir / f"{key}_s{seed}.wav"
                write_wav(final, finish_sfx(data, rate, secs), rate)
            else:
                tags, secs = MUSIC[key]
                run(music_workflow(tags, secs, seed, f"musique_{key}"), raw)
                data, rate = load(raw)
                final = out_dir / f"{key}_s{seed}.ogg"
                write_ogg(final, finish_music(data, rate), rate)
            print(f"{key} graine {seed} : {time.time() - t0:.0f} s -> {final}", flush=True)


if __name__ == "__main__":
    main()
