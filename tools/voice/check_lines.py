"""Hört die WAVs von generate.py mit Whisper ab und meldet Zeilen, die vom Text abweichen.

python3 tools/voice/check_lines.py <WAV-Ordner> <sherpa-onnx-whisper-Ordner> [id ...]
Ausgabe: abweichende ids mit Text und Gehörtem, sortiert nach Abweichung.
"""
import difflib
import glob
import json
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy
import sherpa_onnx
import soundfile

wav_dir, model_dir, *ids = sys.argv[1:]
_rec = None


def plain(text):
    return re.sub(r"[^a-zäöüß]", "", text.lower().replace("30", "dreißig"))


def check(line):
    global _rec
    if _rec is None:
        part = lambda name: glob.glob(f"{model_dir}/*{name}")[0]
        _rec = sherpa_onnx.OfflineRecognizer.from_whisper(
            encoder=part("encoder.int8.onnx"), decoder=part("decoder.int8.onnx"), tokens=part("tokens.txt"),
            language="de", num_threads=1)
    wave, rate = soundfile.read(f"{wav_dir}/{line['id']}.wav", dtype="float32")
    stream = _rec.create_stream()
    # Whisper darf je Sekunde Ton nur wenige Wörter schreiben. Stille am Ende, sonst fehlt bei schnellen Zeilen der Schluss
    stream.accept_waveform(rate, numpy.concatenate([wave, numpy.zeros(4 * rate, "float32")]))
    _rec.decode_stream(stream)
    want, got = plain(line["spoken"]), plain(stream.result.text)
    score = difflib.SequenceMatcher(None, want, got, autojunk=False).ratio()
    pace = len(want) / (len(wave) / rate)
    return score, pace, line, stream.result.text


if __name__ == "__main__":
    lines = json.load(open("tools/voice/lines.json", encoding="utf8"))
    lines = [l for l in lines if (not ids or l["id"] in ids) and os.path.exists(f"{wav_dir}/{l['id']}.wav")]
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        rows = sorted(pool.map(check, lines), key=lambda r: r[0])
    bad = [r for r in rows if r[0] < 0.93 or r[1] < 5.0 or r[1] > 22]
    print(f"{len(rows)} geprüft, {len(bad)} auffällig")
    for score, pace, line, heard in bad:
        print(f"{score:.2f} {pace:4.1f}Z/s {line['id']} | {line['spoken']} | {heard}")
