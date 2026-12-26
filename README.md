# LC Life Counter

Ein Lebenspunkte-Zähler für Sammelkartenspiele, gebaut mit Flutter.
Läuft als Android-App und im Browser (auch auf dem iPhone).

## Funktionen

- 2 bis 6 Spieler, jedes Feld zum jeweiligen Spieler gedreht
- Antippen links/rechts: −1/+1, gedrückt halten: in Zehnerschritten
- Startleben 20, 30 oder 40
- Gift, Commander-Schaden, Energie, Erfahrung, Monarch und Initiative
- Namen und Farben pro Spieler
- Verlauf aller Änderungen und Rückgängig
- „Wer beginnt?“ (W20), W6, W20 und Münzwurf
- Bildschirm bleibt an, Spielstand wird gespeichert

## Im Browser nutzen

Die Web-Version wird bei jedem Push auf `main` automatisch über
GitHub Pages veröffentlicht (siehe `.github/workflows/deploy-web.yml`).

Auf dem iPhone: Link in Safari öffnen, dann **Teilen → Zum Home-Bildschirm**.

## Selbst bauen

```
flutter pub get
flutter test
flutter build apk --release   # Android
flutter build web --release   # Browser
```
