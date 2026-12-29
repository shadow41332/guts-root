# How to rejoin the split files

## Voice files (od-voice-files.zip)
```bash
cat od-voices-aa od-voices-ab od-voices-ac > od-voice-files.zip
unzip od-voice-files.zip
```

## Game data (od-game-data.zip)
```bash
cat od-gamedata-aa od-gamedata-ab > od-game-data.zip
unzip od-game-data.zip
```

## On Windows (PowerShell)
```powershell
cmd /c copy /b od-voices-aa+od-voices-ab+od-voices-ac od-voice-files.zip
```
