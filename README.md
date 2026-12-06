# Lullwake

Flutter app on `app-core` (farm id `gentle-dawn-alarm`, store name Lullwake). Soft alarm clock: editable Dawn Ramp curve,
pre-alarm nudge, Tap Echo wake task (fails open after 3 misses), one-tap snooze, reliability checklist, Android widget. Offline.

- Test: `flutter test` (32 `nextRing` fixtures -> `Store/qa/nextring_fixtures.txt`, ramp/echo/scheduler/DST/ads/widget tests)
- Audio: `python3 tools/gen_audio.py` regenerates the self-made CC0 sounds in `assets/audio/`
- Release: `tools/build_release.sh [android] [ios]` (upload key from keys/upload.env, outputs in `Builds/`)
- Android rings through `AndroidScheduleMode.alarmClock` (AlarmManager.setAlarmClock) + full-screen intent.
  iOS uses a notification chain (8 per ring, 45 s apart); AlarmKit is a follow-up.
