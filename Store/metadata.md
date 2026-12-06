# Store metadata

| Field | Value |
|---|---|
| Store name | Lullwake |
| Package / bundle id | com.benahmetcelik.lullwake |
| iOS cross-promo scheme | webkedi-lullwake |
| Category (Play) | Tools (alt: Lifestyle) |
| Category (App Store) | Utilities (alt: Lifestyle) |
| Target age (Play) | Everyone; follows Families rules (non-personalized ads, parental gate before external links and purchases); not a kids-directed app |
| Content rating | Everyone / PEGI 3 / Apple 4+ (no violence, no chat, no gambling, no location) |
| Contains ads | Yes (non-personalized only; one adaptive banner on Settings only; interstitial only after saving an alarm or leaving Settings, capped by app-core AdPolicy, never at launch, never in the ring/snooze/task flow, never within 30 min before/after a ring, never from a notification; opt-in rewarded "Pro sounds for 24 h") |
| In-app purchases | `lullwake_remove_ads` (non-consumable $2.99), `lullwake_pro` (non-consumable $4.99, includes remove ads: 5 extra sounds, 120 s ramp, 5-note task, 3-alarm widget on Android only; iOS listing/app omit the widget), `lullwake_tip` (consumable $1.99, no benefit) |
| Data collected | None by the app. Alarms stay on the device (no account, no location, no mic, no sensors, no health data). AdMob (non-personalized) as declared in Data safety |
| Permissions (Android) | INTERNET, POST_NOTIFICATIONS, USE_EXACT_ALARM (alarm-clock app: AlarmManager.setAlarmClock), SCHEDULE_EXACT_ALARM (≤ SDK 32), USE_FULL_SCREEN_INTENT (ring screen over the lock screen), RECEIVE_BOOT_COMPLETED (reschedule), WAKE_LOCK, VIBRATE; AD_ID removed |
| Play declarations | Exact-alarm use case = alarm clock app; full-screen intent = alarm |
| iOS | Local notifications (Time Sensitive, no Critical Alerts entitlement); notification chain per ring because third-party apps cannot ring over silent mode (stated in Settings); no ATT prompt; ITSAppUsesNonExemptEncryption=false. AlarmKit (iOS 26+) is a follow-up |
| Privacy policy URL | https://benahmetcelik.github.io/webkedi-privacy/ |
| Screenshots | Store/screenshots/{en,tr}/ (portrait), delivered by the asset-artist stage |
| AdMob ids | empty in GameBuild.json (Google test ids in the build), wired by release-manager; tools/build_release.sh injects them |
| Locales | en, tr (Fabrika adds the high-eCPM store locales from en) |
| Name check | 2026-12-06 rename (review 1224: "Hushbell" taken on the App Store by another developer). "Lullwake" checked: App Store search API exact + "lullawake"/"lulwake"/"lull wake": no title; Google Play search: no title. Re-check on both consoles at store_setup |
