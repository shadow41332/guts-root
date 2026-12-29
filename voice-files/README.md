# OD Voice Files (Wwise WEM)

2323 audio files extracted from Orion Drift's PAK data.
These are Wwise Vorbis encoded (.wem format, codec 0xFFFF).

## To convert to WAV/OGG:
Use **vgmstream** (recommended):
```
vgmstream-cli -o output.wav input.wem
```

Or **ww2ogg** + **revorb**:
```
ww2ogg input.wem --pcb packed_codebooks_aoTuV_603.bin
revorb output.ogg
```

Download vgmstream: https://github.com/vgmstream/vgmstream/releases

## File info
- Codec: Wwise Vorbis (0xFFFF)  
- Sample rate: 48000 Hz
- Channels: Stereo (2ch)
- Total files: 2323
- Total size: ~209MB

## Contents
Includes ALL game audio from the main PAK: announcer voices (Scrap & Crankshaft),
SFX, ambient, music stingers, UI sounds, etc.
Announcer voice lines are typically 5KB-100KB files.
