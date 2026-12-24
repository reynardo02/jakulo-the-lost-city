"""Schneidet die WAVs von generate.py zu, gleicht die Lautstärke an und schreibt sie als OGG nach
assets/voice/. Erzeugt dazu scripts/voice_lines.gd (Text -> Aufnahme).

python3 tools/voice/export_lines.py <WAV-Ordner>
"""
import glob
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

wav_dir = sys.argv[1]
lines = json.load(open("tools/voice/lines.json", encoding="utf8"))
# Stille an beiden Enden weg, dann gleiche Lautheit für alle Figuren
TRIM = "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.03"
# Pausen mitten in der Zeile auf 0,3 Sekunden kürzen, sonst wirkt es abgelesen
PAUSES = "silenceremove=stop_periods=-1:stop_duration=0.3:stop_silence=0.3:stop_threshold=-42dB"
CHAIN = f"{TRIM},areverse,{TRIM},areverse,{PAUSES},loudnorm=I=-17:TP=-1.5:LRA=11,afade=t=in:d=0.01,apad=pad_dur=0.08"


def convert(line):
    target = f"assets/voice/{line['id']}.ogg"
    os.makedirs(os.path.dirname(target), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{wav_dir}/{line['id']}.wav", "-af", CHAIN,
                    "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "3",
                    "-map_metadata", "-1", "-fflags", "+bitexact", target], check=True)


with ThreadPoolExecutor(os.cpu_count()) as pool:
    list(pool.map(convert, lines))

# Aufnahmen zu Zeilen, die es nicht mehr gibt
known = {f"assets/voice/{l['id']}.ogg" for l in lines}
for old in glob.glob("assets/voice/*/*.ogg"):
    if old not in known:
        os.remove(old)
        if os.path.exists(old + ".import"):
            os.remove(old + ".import")

out = ["extends RefCounted", "## Welche Aufnahme zu welchem Text gehört. Erzeugt von tools/voice/export_lines.py, nicht von Hand ändern.", ""]
for name, wanted in (("EXACT", False), ("PATTERNS", True)):
    out.append(f"const {name} := {{")
    out += [f"\t{json.dumps(l['text'], ensure_ascii=False)}: \"{l['id']}\"," for l in lines if ("*" in l["text"]) == wanted]
    out += ["}", ""]
open("scripts/voice_lines.gd", "w", encoding="utf8").write("\n".join(out).rstrip() + "\n")
print(len(lines), "Aufnahmen")
