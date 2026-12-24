"""Überträgt eine gespielte Aufnahme auf die Stimme einer Figur und kürzt lange Pausen. Damit entstehen die
Spielvorlagen in refs/spiel/ (Chatterbox Multilingual). Tempo und Betonung der Aufnahme bleiben erhalten.

python3 tools/voice/transfer.py <Modellordner> <figur> <ein.wav> <aus.wav>   (pip: chatterbox-tts "setuptools<81")
Nur für Vorlagen gedacht: Fertige Zeilen klingen nach der Übertragung undeutlicher als vorher.
"""
import os
import sys

import librosa
import numpy as np
import soundfile
import torch
from chatterbox.mtl_tts import ChatterboxMultilingualTTS

RATE = 16000  # damit arbeitet der Tokenizer
HOP = 160
PAUSE = 0.12  # Sekunden, die von einer längeren Pause bleiben


def tighten(wave):
    """Schneidet Pausen auf PAUSE Sekunden zusammen, mit kurzer Überblendung an der Schnittstelle."""
    wave, _ = librosa.effects.trim(wave, top_db=40)
    level = librosa.feature.rms(y=wave, frame_length=640, hop_length=HOP)[0]
    quiet = level < level.max() * 0.03
    side = int(PAUSE / 2 * RATE / HOP)
    parts, start, i = [], 0, 0
    while i < len(quiet):
        end = i
        while end < len(quiet) and quiet[end]:
            end += 1
        if end - i > 2 * side + 4:
            parts.append(wave[start:(i + side) * HOP])
            start = (end - side) * HOP
        i = max(end, i + 1)
    parts.append(wave[start:])
    out = parts[0]
    for part in parts[1:]:
        n = min(80, len(out), len(part))
        fade = np.linspace(0, 1, n)
        out = np.concatenate([out[:-n], out[-n:] * (1 - fade) + part[:n] * fade, part[n:]])
    return out.astype(np.float32)


def main():
    model_dir, who, source, target = sys.argv[1:]
    torch.set_num_threads(os.cpu_count())
    model = ChatterboxMultilingualTTS.from_local(model_dir, "cpu")
    model.prepare_conditionals(f"tools/voice/refs/{who}.wav")
    wave = tighten(librosa.load(source, sr=RATE)[0])
    torch.manual_seed(7)
    with torch.inference_mode():
        tokens, _ = model.s3gen.tokenizer(torch.from_numpy(wave)[None])
        out, _ = model.s3gen.inference(speech_tokens=tokens, ref_dict=model.conds.gen)
    soundfile.write(target, out.squeeze(0).numpy(), model.sr)


if __name__ == "__main__":
    main()
