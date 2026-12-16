# PremadeCompass

Gruppensuche-Helfer für WoW Midnight (CompassFamily): Landesflaggen in Listen und Tooltips, Filter für die Gruppensuche, Seller-/Spam-Blocker (Leader-Blockliste), Bewerber-Filter nach Sprache, Inhalte-Filter (M+ Season-Dungeons, Raids, Boss-Kills).

## Wie die Season-Updates laufen

```
data/season.json  ──►  Release-Workflow (täglich, automatisch)
                        ├─ Season-Check: fragt Raider.IO nach den Dungeons/Raids der aktuellen Season
                        ├─ prüft die Daten und baut SeasonData.lua
                        ├─ setzt eine neue Version und schreibt das Changelog
                        └─ lädt sie auf CurseForge hoch (nur wenn sich Daten geändert haben)
```

- **Dungeons:** `data/season.json` enthält die Challenge-Map-IDs der M+-Season. Das Addon liest die Namen in der Sprache des Spielers aus dem Client und zeigt im Tab „Inhalte“ nur diese Dungeons.
- **Raids:** Der Season-Check liest die Raids der neuesten Erweiterung über die Blizzard-API (Journal-IDs, Namen in allen Sprachen). Das Addon liest die Namen in der Spielersprache aus dem Client. Weltbosse und andere unerwünschte Einträge lassen sich über `raid_exclude` (Journal-IDs) in `data/season.json` ausschließen. Ohne Daten nutzt das Addon den Abenteuerführer.
- Das Addon lädt im Spiel nichts aus dem Internet; neue Daten kommen mit dem nächsten Addon-Update.

## Einmalige Einrichtung

1. Repo `CompassFamilyDev/PremadeCompass` auf GitHub anlegen, den Inhalt des Ordners hochladen.
2. In `PremadeCompass.toc` die Zeile `## X-Curse-Project-ID:` mit der CurseForge-Projekt-ID ergänzen (Projekt auf curseforge.com/members/compassfamilydev/projects anlegen).
3. CurseForge-API-Token als Repo-Secret `CF_API_KEY` speichern (*Settings → Secrets and variables → Actions*).
4. Auf develop.battle.net einen API-Client anlegen und die Werte als Secrets `BLIZZARD_CLIENT_ID` und `BLIZZARD_CLIENT_SECRET` speichern.
5. *Settings → Actions → General*: „Read and write permissions“ einschalten.
6. *Actions → Release → Run workflow* einmal von Hand starten.

Commit-Nachrichten im Format `English || Deutsch` landen im Changelog.

## Lizenz

Alle Rechte vorbehalten, siehe LICENSE.txt. Drittanbieter-Teile (Flaggen, Realm-Daten) behalten ihre Lizenz, siehe CREDITS.md.
