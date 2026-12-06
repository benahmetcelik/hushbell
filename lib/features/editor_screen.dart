import 'package:app_core/app_core.dart';
import 'package:flutter/cupertino.dart' show CupertinoDatePicker, CupertinoDatePickerMode;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../domain/alarm.dart';
import '../services/ring_audio.dart';
import 'ramp_curve.dart';
import 'visuals.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.state, required this.alarm, this.isNew = false});
  final AppState state;
  final Alarm alarm;
  final bool isNew;
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late Alarm a = widget.alarm.copy();
  late final TextEditingController label = TextEditingController(text: a.label);
  AppState get s => widget.state;

  @override
  void dispose() {
    label.dispose();
    s.audio.stop();
    super.dispose();
  }

  Future<void> _save() async {
    a.label = label.text.trim();
    if (a.rampSecs > 90 && !s.isPro) a.rampSecs = 90;
    if (a.taskNotes > 4 && !s.isPro) a.taskNotes = 4;
    if (!s.canUseSound(a.soundId)) a.soundId = 'soft_bell';
    a.enabled = true;
    a.skipNext = false;
    final ok = await s.save(a);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.tr('limit_reached'))));
      return;
    }
    Navigator.pop(context, true);
  }

  void _pro() => showModalBottomSheet<void>(context: context, builder: (_) => ProSheet(state: s));

  Widget _section(String key) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Text(s.tr(key), style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    final initial = DateTime(2000, 1, 1, a.hour, a.minute);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.tr(widget.isNew ? 'add_alarm' : 'edit_alarm')),
        actions: [
          if (!widget.isNew)
            IconButton(
              key: const Key('delete_alarm'),
              tooltip: s.tr('delete'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await s.remove(a.id);
                if (context.mounted) Navigator.pop(context, false);
              },
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(key: const Key('save_alarm'), onPressed: _save, icon: const Icon(Icons.check), label: Text(s.tr('save'))),
        ),
      ),
      body: ListView(children: [
        SizedBox(
          height: 160,
          child: CupertinoDatePicker(
            key: const Key('time_wheel'),
            mode: CupertinoDatePickerMode.time,
            use24hFormat: s.hour24,
            initialDateTime: initial,
            onDateTimeChanged: (d) => setState(() {
              a.hour = d.hour;
              a.minute = d.minute;
            }),
          ),
        ),
        _section('repeat'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(spacing: 6, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                key: Key('day_$d'),
                label: Text(s.tr('wd_$d')),
                selected: a.days.contains(d),
                onSelected: (v) => setState(() => v ? (a.days = [...a.days, d]..sort()) : a.days = a.days.where((e) => e != d).toList()),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            key: const Key('label_field'),
            controller: label,
            maxLength: 40,
            decoration: InputDecoration(labelText: s.tr('label'), border: const OutlineInputBorder()),
          ),
        ),
        _section('sound'),
        for (final snd in kSounds)
          ListTile(
            key: Key('sound_${snd.id}'),
            dense: true,
            leading: Icon(a.soundId == snd.id ? Icons.radio_button_checked : Icons.radio_button_off),
            title: Text(s.tr(sound(snd.id))),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (snd.pro && !s.canUseSound(snd.id)) const Icon(Icons.lock_outline, size: 18),
              IconButton(
                tooltip: s.tr('preview'),
                icon: const Icon(Icons.play_arrow),
                onPressed: () => s.audio is FakeRingAudio || s.canUseSound(snd.id) ? s.audio.start(snd.id, 0.5) : _pro(),
              ),
            ]),
            onTap: () => s.canUseSound(snd.id) ? setState(() => a.soundId = snd.id) : _pro(),
          ),
        _section('ramp'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RampCurveEditor(
              startPct: a.rampStartPct,
              secs: a.rampSecs,
              allowLong: s.isPro,
              onChanged: (p, l) => setState(() {
                a.rampStartPct = p;
                a.rampSecs = l;
              }),
            ),
            Text(s.tr('ramp_summary', {'start': '${a.rampStartPct}', 'secs': '${a.rampSecs}'}), key: const Key('ramp_summary')),
            Wrap(spacing: 6, children: [
              for (final l in kRampLengths)
                ChoiceChip(
                  key: Key('ramp_$l'),
                  label: Text('$l s${l > 90 && !s.isPro ? ' 🔒' : ''}'),
                  selected: a.rampSecs == l,
                  onSelected: (_) => l > 90 && !s.isPro ? _pro() : setState(() => a.rampSecs = l),
                ),
            ]),
          ]),
        ),
        SwitchListTile(
          key: const Key('vibe_ramp'),
          title: Text(s.tr('vibration_ramp')),
          value: a.vibrateRamp,
          onChanged: (v) => setState(() => a.vibrateRamp = v),
        ),
        _section('pre_alarm'),
        SwitchListTile(
          key: const Key('pre_alarm'),
          title: Text(s.tr('pre_alarm')),
          subtitle: Text(s.tr('pre_alarm_body', {'m': '${a.preAlarmMin ?? 20}'})),
          value: a.preAlarmMin != null,
          onChanged: (v) => setState(() => a.preAlarmMin = v ? 20 : null),
        ),
        if (a.preAlarmMin != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              key: const Key('pre_offset'),
              segments: [for (final m in kPreAlarmChoices) ButtonSegment(value: m, label: Text(s.minLabel(m)))],
              selected: {a.preAlarmMin!},
              onSelectionChanged: (v) => setState(() => a.preAlarmMin = v.first),
            ),
          ),
        _section('wake_task'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<TaskType>(
            key: const Key('task_type'),
            segments: [
              ButtonSegment(value: TaskType.tapEcho, label: Text(s.tr('task_tap_echo'))),
              ButtonSegment(value: TaskType.none, label: Text(s.tr('task_none'))),
            ],
            selected: {a.task},
            onSelectionChanged: (v) => setState(() => a.task = v.first),
          ),
        ),
        if (a.task == TaskType.tapEcho)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(spacing: 6, children: [
              for (final n in [3, 4, 5])
                ChoiceChip(
                  key: Key('notes_$n'),
                  label: Text(s.tr('notes_n', {'n': '$n'}) + (n > 4 && !s.isPro ? ' 🔒' : '')),
                  selected: a.taskNotes == n,
                  onSelected: (_) => n > 4 && !s.isPro ? _pro() : setState(() => a.taskNotes = n),
                ),
            ]),
          ),
        _section('snooze'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 6, children: [
            for (final m in kSnoozeChoices)
              ChoiceChip(key: Key('snooze_$m'), label: Text(s.minLabel(m)), selected: a.snoozeMin == m, onSelected: (_) => setState(() => a.snoozeMin = m)),
          ]),
        ),
        ListTile(
          title: Text(s.tr('snooze_max')),
          trailing: DropdownButton<int>(
            key: const Key('snooze_max'),
            value: a.snoozeMax.clamp(0, 3),
            onChanged: (v) => setState(() => a.snoozeMax = v ?? 3),
            items: [for (var i = 0; i <= 3; i++) DropdownMenuItem(value: i, child: Text('$i'))],
          ),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}

class ProSheet extends StatelessWidget {
  const ProSheet({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.tr('go_pro'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(s.tr(s.widgetSupported ? 'pro_list' : 'pro_list_nowidget')),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('buy_pro'),
            onPressed: () async {
              if (!s.core.iap.available) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.core.l10n.t('core.store_unavailable'))));
                return;
              }
              if (await ParentalGate.ask(context, s.core.l10n)) await s.core.iap.buy(kPro);
            },
            child: Text('${s.tr('go_pro')}  ${s.core.iap.priceOf(kPro) ?? ''}'),
          ),
          if (!s.isPro && !s.trialActive)
            TextButton(
              key: const Key('try_sound'),
              onPressed: () async {
                final ok = await s.watchForTrial();
                if (ok && context.mounted) Navigator.pop(context);
              },
              child: Text(s.tr('rewarded_try_sound')),
            ),
        ]),
      ),
    );
  }
}
