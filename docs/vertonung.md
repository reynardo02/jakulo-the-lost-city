# Vertonung

Alle Dialoge sind mit KI-Stimmen gesprochen. Paul hat die Stimmen am 24.12.2026 ausgewählt. Hinweise,
Meldungen und Buchtexte bleiben stumm.

- **Modell:** Qwen3-TTS 1.7B (Lizenz Apache 2.0) spricht alle Zeilen, kostenlos, auch in verkauften Spielen. Die
  Stimmen sind mit VoiceDesign aus Beschreibungen erfunden.
- **Zwei Arten von Vorlagen:** `tools/voice/refs/<figur>.wav` bestimmt, wer spricht. `tools/voice/refs/spiel/` bestimmt,
  wie gesprochen wird. Die Aufnahme übernimmt Tempo, Pausen und Betonung der Spielvorlage: Ist sie langsam oder voller
  Pausen, klingt die ganze Figur so. Welche Zeile welche Stimmung bekommt, steht in `MOOD` in `collect_lines.py`.
- **Neue Spielvorlage:** Mit VoiceDesign einen Satz in der gewünschten Stimmung sprechen lassen (Anweisung auf Englisch,
  „talks quickly and fluently, hardly any pauses, not reading aloud“), auf etwa 5 bis 6 Silben je Sekunde bringen
  (`ffmpeg -af atempo`, höchstens 1,18) und mit `transfer.py` auf die Stimme der Figur übertragen (Chatterbox
  Multilingual, MIT). Text in `refs/spiel/refs.json` eintragen.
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
python3 tools/voice/generate.py <Qwen3-TTS-Base> <wav>                # nur fehlende sprechen (pip: qwen-tts)
python3 tools/voice/check_lines.py <wav> <sherpa-onnx-whisper-small>  # mit Whisper gegenhören
python3 tools/voice/export_lines.py <wav>                             # OGG und scripts/voice_lines.gd schreiben
godot --headless --fixed-fps 60 --path . -s res://tools/test_voice_over.gd
```

Chatterbox erwartet den Ordner mit `ve.pt`, `s3gen.pt`, `t3_mtl23ls_v2.safetensors`, `conds.pt`, `Cangjie5_TC.json` und
`grapheme_mtl_merged_expanded_v1.json` von huggingface.co/ResembleAI/chatterbox.

`export_lines.py` braucht alle WAVs; sie liegen im Projektordner unter `stimmen/zeilen/`.
Zeilen, die erst zur Laufzeit zusammengesetzt werden, stehen von Hand in `EXTRA` in `collect_lines.py`.
