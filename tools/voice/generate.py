"""Spricht die Zeilen aus lines.json mit Qwen3-TTS (Base, Stimmklon aus der Referenz je Figur).

python3 tools/voice/generate.py <Modellordner> <Referenzordner> <Ausgabeordner> [--seed N] [id ...]
Der Referenzordner enthält <figur>.wav und refs.json ({"figur": "gesprochener Text"}).
Hat eine Zeile ein "ref", kommt die Stimmlage aus dieser Aufnahme, der Klang der Stimme aus <figur>.wav.
Vorhandene WAVs werden übersprungen, außer sie sind als id genannt.
"""
import json
import os
import sys
import time

import soundfile
import torch
from qwen_tts import Qwen3TTSModel

model_dir, ref_dir, out_dir, *rest = sys.argv[1:]
seed = 7
if "--seed" in rest:
    at = rest.index("--seed")
    seed = int(rest[at + 1])
    del rest[at:at + 2]
lines = json.load(open("tools/voice/lines.json", encoding="utf8"))
refs = json.load(open(os.path.join(ref_dir, "refs.json"), encoding="utf8"))
todo = [l for l in lines if (l["id"] in rest if rest else not os.path.exists(f"{out_dir}/{l['id']}.wav"))]
torch.set_num_threads(os.cpu_count())
model = Qwen3TTSModel.from_pretrained(model_dir, device_map="cpu", dtype=torch.bfloat16, attn_implementation="sdpa")
for who, ref in sorted({(l["who"], l.get("ref", l["who"])) for l in todo}):
    prompt = model.create_voice_clone_prompt(ref_audio=f"{ref_dir}/{ref}.wav", ref_text=refs[ref])
    if ref != who:
        base = model.create_voice_clone_prompt(ref_audio=f"{ref_dir}/{who}.wav", ref_text=refs[who])
        prompt[0].ref_spk_embedding = base[0].ref_spk_embedding
    mine = sorted((l for l in todo if (l["who"], l.get("ref", l["who"])) == (who, ref)), key=lambda l: len(l["spoken"]))
    os.makedirs(f"{out_dir}/{who}", exist_ok=True)
    for i in range(0, len(mine), 8):
        batch = mine[i:i + 8]
        start = time.time()
        torch.manual_seed(seed)
        # 12,5 Schritte je Sekunde; großzügig begrenzt, damit eine entgleiste Zeile nicht ewig läuft
        limit = int(max(len(l["spoken"]) for l in batch) / 13 * 12.5 * 2.2) + 40
        waves, rate = model.generate_voice_clone(text=[l["spoken"] for l in batch], language=["German"] * len(batch),
                                                 voice_clone_prompt=prompt * len(batch), max_new_tokens=limit)
        for l, wave in zip(batch, waves):
            soundfile.write(f"{out_dir}/{l['id']}.wav", wave, rate)
        print(ref, len(batch), f"{sum(map(len, waves)) / rate:.0f}s Ton in {time.time() - start:.0f}s", flush=True)
