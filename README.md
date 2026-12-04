# 殺 (SHA) — Stop Hesitating, Attack!

**殺 (SHA)** is the essential translation companion for *San Guo Sha* (SGS). 
Stop losing games to language barriers and start winning with strategy. 

## ⚔️ What is S.H.A.?
**S.H.A.** stands for **S**top **H**esitating, **A**ttack! 

Let’s be honest: squinting at "Traditional Chinese flavor text" mid-turn is a great way to get targeted by your friends. This app is a dedicated bridge for non-Mandarin speakers to parse complex card mechanics instantly. 

The goal is simple: **Read Before You Slash.**

## 🛡️ Why use 殺?
* **Zero Confusion:** Clear English translations for General skills, Gear, and Stratagems.
* **Speed:** Designed for quick lookups so you don't stall the game.
* **Authenticity:** Built for players, by players, using the traditional terminology you see on the cards.

## 📱 Installation
If you are using the Flutter build:
1. Clone this repo: `git clone https://github.com/Akari-light/san-guo-sha-translator.git`
2. Run `flutter pub get`
3. Launch the app and stop guessing your way through the Three Kingdoms.

---
*Disclaimer: This is a fan-made tool and is not affiliated with the official creators of San Guo Sha.*

## Web preview and release

Build the reference app with Flutter 3.41.6 using `flutter build web --release --pwa-strategy=none`.
The web workflow publishes the feature branch to the branch preview and `main`
to QA. The build information button shows the content revision on preview builds.

Configure `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN` in GitHub Actions.
Enable the account’s `workers.dev` subdomain in Cloudflare. Use a token scoped to
Workers deployments in that account. To promote or roll back, dispatch **SHA
web** with the full SHA of a tested commit on `main`. The workflow builds that
revision and deploys it to the production Worker.

### Online and same-Wi-Fi rooms

Web uses its deployment origin for online rooms. For a native build, set
`--dart-define=SHA_ROOM_ORIGIN=https://<worker>.<account>.workers.dev` to the
matching production, QA, or branch preview URL. Online is the default when that
origin is configured. The existing Same Wi-Fi mode is available on native.
