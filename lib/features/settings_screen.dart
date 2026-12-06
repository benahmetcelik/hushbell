import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../domain/alarm.dart';
import 'editor_screen.dart' show ProSheet;
import 'visuals.dart';

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) => Column(children: [
        Expanded(
          child: CoreSettingsScreen(
            l10n: s.core.l10n,
            iap: s.core.iap,
            ads: s.core.ads,
            crossPromo: s.core.crossPromo,
            removeAdsId: kRemoveAds,
            adsRemoved: () => s.adsRemoved,
            extra: [
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(s.tr('go_pro')),
                subtitle: Text(s.isPro ? s.tr('pro_active') : s.tr(s.widgetSupported ? 'pro_desc' : 'pro_desc_nowidget')),
                onTap: s.isPro ? null : () => showModalBottomSheet<void>(context: context, builder: (_) => ProSheet(state: s)),
              ),
              ListTile(
                key: const Key('tip_jar'),
                leading: const Icon(Icons.favorite_border),
                title: Text(s.tr('tip_title')),
                subtitle: Text(s.tr('tip_sub')),
                trailing: Text(s.core.iap.priceOf(kTip) ?? ''),
                onTap: () async {
                  if (!s.core.iap.available) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.core.l10n.t('core.store_unavailable'))));
                    return;
                  }
                  if (await ParentalGate.ask(context, s.core.l10n)) await s.core.iap.buy(kTip);
                },
              ),
              SwitchListTile(
                key: const Key('hour24'),
                secondary: const Icon(Icons.schedule),
                title: Text(s.tr('hour24')),
                value: s.hour24,
                onChanged: s.setHour24,
              ),
              ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: Text(s.tr('theme')),
                subtitle: Wrap(spacing: 8, children: [
                  for (var i = 0; i < kThemeSeeds.length; i++)
                    ChoiceChip(
                      key: Key('theme_$i'),
                      avatar: CircleAvatar(backgroundColor: kThemeSeeds[i], radius: 8),
                      label: Text(s.tr('theme_$i') + (kThemeIsPro[i] && !s.isPro ? ' 🔒' : '')),
                      selected: s.themeIndex == i,
                      onSelected: (_) => kThemeIsPro[i] && !s.isPro
                          ? showModalBottomSheet<void>(context: context, builder: (_) => ProSheet(state: s))
                          : s.setTheme(i),
                    ),
                ]),
              ),
              ListTile(
                leading: const Icon(Icons.show_chart),
                title: Text(s.tr('default_ramp')),
                trailing: DropdownButton<int>(
                  key: const Key('def_ramp'),
                  value: s.defaultRampSecs.clamp(30, 90),
                  onChanged: (v) => s.setDefaults(ramp: v),
                  items: [for (final l in kRampLengths.where((e) => e <= 90)) DropdownMenuItem(value: l, child: Text('$l s'))],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.snooze),
                title: Text(s.tr('default_snooze')),
                trailing: DropdownButton<int>(
                  key: const Key('def_snooze'),
                  value: s.defaultSnooze,
                  onChanged: (v) => s.setDefaults(snooze: v),
                  items: [for (final m in kSnoozeChoices) DropdownMenuItem(value: m, child: Text(s.minLabel(m)))],
                ),
              ),
              ListTile(
                key: const Key('reliability'),
                leading: const Icon(Icons.verified_outlined),
                title: Text(s.tr('reliability_title')),
                subtitle: Text(s.tr('reliability_sub')),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReliabilityScreen(state: s))),
              ),
              if (s.widgetSupported)
                ListTile(key: const Key('widget_help'), leading: const Icon(Icons.widgets_outlined), title: Text(s.tr('widget_help'))),
            ],
          ),
        ),
        CoreBanner(
          adsRemoved: s.adsRemoved,
          androidUnit: const String.fromEnvironment('ADMOB_ANDROID_BANNER'),
          iosUnit: const String.fromEnvironment('ADMOB_IOS_BANNER'),
        ),
      ]),
    );
  }
}

class ReliabilityScreen extends StatefulWidget {
  const ReliabilityScreen({super.key, required this.state});
  final AppState state;
  @override
  State<ReliabilityScreen> createState() => _ReliabilityScreenState();
}

class _ReliabilityScreenState extends State<ReliabilityScreen> {
  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    s.refreshPerms();
  }

  Widget _row(String key, bool? ok, {String? hint}) => ListTile(
        leading: ok == null
            ? Icon(Icons.info_outline, color: Theme.of(context).colorScheme.primary)
            : Icon(ok ? Icons.check_circle : Icons.error_outline, color: ok ? Colors.green : Theme.of(context).colorScheme.error),
        title: Text(s.tr(key)),
        subtitle: Text(hint ?? s.tr(ok == true ? 'granted' : 'denied')),
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(s.tr('reliability_title'))),
        body: ListView(children: [
          _row('perm_notifications', s.perms.notifications),
          _row('perm_exact_alarm', s.perms.exactAlarm),
          _row('perm_fullscreen', s.perms.fullScreen),
          _row('perm_battery', null, hint: s.tr('perm_battery_hint')),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OutlinedButton(key: const Key('grant_perms'), onPressed: () async { await s.askPermissions(); await s.refreshPerms(); }, child: Text(s.tr('grant'))),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('test_alarm'),
                onPressed: () async {
                  await s.scheduleTest();
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.tr('test_scheduled'))));
                },
                child: Text(s.tr('test_alarm')),
              ),
              const SizedBox(height: 16),
              Text(s.tr('ios_silent_note')),
            ]),
          ),
        ]),
      ),
    );
  }
}
