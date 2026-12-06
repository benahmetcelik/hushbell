import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'data/alarm_repo.dart';
import 'features/alarms_screen.dart';
import 'features/ring_screen.dart';
import 'features/settings_screen.dart';
import 'services/ring_audio.dart';
import 'services/scheduler.dart';
import 'services/widget_sync.dart';
import 'strings.dart';
import 'theme/app_theme.dart';

const appCoreConfig = AppCoreConfig(
  bundleId: kBundle,
  removeAdsId: kRemoveAds,
  productIds: {kRemoveAds, kPro},
  consumableIds: {kTip},
  implies: {kPro: {kRemoveAds}},
  strings: appStrings,
  // Real AdMob unit ids are injected by tools/build_release.sh from GameBuild.json (--dart-define);
  // empty means app-core falls back to Google test units.
  androidInterstitial: String.fromEnvironment('ADMOB_ANDROID_INTERSTITIAL'),
  iosInterstitial: String.fromEnvironment('ADMOB_IOS_INTERSTITIAL'),
  androidRewarded: String.fromEnvironment('ADMOB_ANDROID_REWARDED'),
  iosRewarded: String.fromEnvironment('ADMOB_IOS_REWARDED'),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final core = await AppCore.boot(appCoreConfig);
  final state = AppState(core, AlarmRepo(core.storage), LocalAlarmNotifier(), DeviceRingAudio(), HomeWidgetSink());
  await state.start();
  runApp(LullwakeApp(state: state));
}

void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final f in const ['Nunito', 'NotoSansArabic']) {
      yield LicenseEntryWithLineBreaks([f], await rootBundle.loadString('assets/fonts/OFL-$f.txt'));
    }
  });
}

class LullwakeApp extends StatelessWidget {
  const LullwakeApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([state.core.l10n, state]),
      builder: (context, _) => MaterialApp(
        title: 'Lullwake',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][state.themeMode],
        locale: state.core.l10n.locale,
        supportedLocales: const [Locale('en'), Locale('tr')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => Stack(children: [
          child!,
          if (state.ring != null) Positioned.fill(child: RingScreen(key: ValueKey(state.ring), state: state)),
        ]),
        home: Shell(state: state),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});
  final AppState state;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;
  AppState get s => widget.state;

  void _go(int i) {
    final leavingSettings = index == 1 && i == 0;
    setState(() => index = i);
    if (leavingSettings) s.naturalBreak('leave_settings');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: s.core.l10n,
      builder: (context, _) => Scaffold(
        body: IndexedStack(index: index, children: [
          AlarmsScreen(state: s, onSettings: () => _go(1)),
          AppSettingsScreen(state: s),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: _go,
          destinations: [
            NavigationDestination(key: const Key('nav_alarms'), icon: const Icon(Icons.alarm_rounded), label: s.tr('nav_alarms')),
            NavigationDestination(key: const Key('nav_settings'), icon: const Icon(Icons.settings_rounded), label: s.tr('nav_settings')),
          ],
        ),
      ),
    );
  }
}
