# Vertonung

Alle Dialoge sind mit KI-Stimmen gesprochen. Paul hat die Stimmen am 24.12.2026 ausgewählt. Hinweise,
Meldungen und Buchtexte bleiben stumm.

- **Modell:** Qwen3-TTS 1.7B (VoiceDesign für die Referenzstimmen, Base für alle Zeilen), Lizenz Apache 2.0,
  kostenlos, auch in verkauften Spielen erlaubt. Die Stimmen sind aus Beschreibungen erfunden.
- **Steam:** KI-Stimmen müssen beim Veröffentlichen im Inhaltsfragebogen angegeben werden.
- **Im Spiel:** Autoload `VoiceOver` (`scripts/voice_over.gd`) sucht zu jedem Untertitel die Aufnahme in
  `assets/voice/<figur>/`. `say()`, `_say()`, `GameState.flash_event()` und `flash_message()` sprechen von selbst,
  wenn es zum Text eine Aufnahme gibt. Eigener Bus `Voice`, Regler „Stimmen“ in den Optionen.
- **Rollen:** Leo spricht auch den Epilog und den Stadtblick in Level 6. Die Stimme des Wächter-Priesters
  sprechen auch die Wachen in Level 3 und der Torwächter in Level 7.

## Zeile geändert oder neu?

Die Aufnahme hängt am genauen Wortlaut. Eine geänderte Zeile bleibt stumm, bis sie neu gesprochen ist.

```
python3 tools/voice/collect_lines.py                                  # Zeilen aus dem Spiel sammeln
python3 tools/voice/generate.py <Qwen3-TTS-Base> tools/voice/refs <wav>   # nur fehlende sprechen (pip: qwen-tts)
python3 tools/voice/check_lines.py <wav> <sherpa-onnx-whisper-small>  # mit Whisper gegenhören
python3 tools/voice/export_lines.py <wav>                             # OGG und scripts/voice_lines.gd schreiben
godot --headless --fixed-fps 60 --path . -s res://tools/test_voice_over.gd
```

`export_lines.py` braucht alle WAVs; die vom ersten Lauf liegen im Projektordner unter `stimmen/zeilen/`.
Zeilen, die erst zur Laufzeit zusammengesetzt werden, stehen von Hand in `EXTRA` in `collect_lines.py`.
