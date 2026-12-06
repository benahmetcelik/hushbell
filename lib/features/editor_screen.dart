import 'package:app_core/app_core.dart';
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

  void _pro() => showProSheet(context, s);

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: a.hour, minute: a.minute),
      helpText: s.tr('set_time'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: s.hour24),
        child: child!,
      ),
    );
    if (t != null) {
      setState(() {
        a.hour = t.hour;
        a.minute = t.minute;
      });
    }
  }

  Widget _lockAvatar(bool locked) => locked ? const Icon(Icons.lock_rounded, size: 18) : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    const side = EdgeInsets.symmetric(horizontal: 16);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.tr(widget.isNew ? 'add_alarm' : 'edit_alarm')),
        actions: [
          if (!widget.isNew)
            IconButton(
              key: const Key('delete_alarm'),
              tooltip: s.tr('delete'),
              icon: const Icon(Icons.delete_rounded),
              onPressed: () async {
                await s.remove(a.id);
                if (context.mounted) Navigator.pop(context, false);
              },
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            height: 56,
            child: FilledButton(key: const Key('save_alarm'), onPressed: _save, child: Text(s.tr('save'))),
          ),
        ),
      ),
      body: ListView(children: [
        Center(
          child: TextButton(
            key: const Key('time_button'),
            onPressed: _pickTime,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8)),
            child: Semantics(
              hint: s.tr('set_time'),
              child: Text(s.fmtTime(a.hour, a.minute), style: t.displayLarge?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface)),
            ),
          ),
        ),
        SectionHeader(s.tr('repeat')),
        Padding(
          padding: side,
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                key: Key('day_$d'),
                showCheckmark: false,
                label: Text(s.tr('wd_$d')),
                selected: a.days.contains(d),
                onSelected: (v) => setState(() => v ? (a.days = [...a.days, d]..sort()) : a.days = a.days.where((e) => e != d).toList()),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: TextField(
            key: const Key('label_field'),
            controller: label,
            maxLength: 40,
            decoration: InputDecoration(labelText: s.tr('label')),
          ),
        ),
        SectionHeader(s.tr('sound')),
        RadioGroup<String>(
          groupValue: a.soundId,
          onChanged: (v) {
            if (v == null) return;
            s.canUseSound(v) ? setState(() => a.soundId = v) : _pro();
          },
          child: Column(children: [
            for (final snd in kSounds)
              RadioListTile<String>(
                key: Key('sound_${snd.id}'),
                value: snd.id,
                title: Text(s.tr(sound(snd.id))),
                secondary: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (snd.pro && !s.canUseSound(snd.id)) Icon(Icons.lock_rounded, size: 20, color: cs.onSurfaceVariant),
                  IconButton(
                    tooltip: s.tr('preview'),
                    icon: const Icon(Icons.play_arrow_rounded),
                    onPressed: () => s.audio is FakeRingAudio || s.canUseSound(snd.id) ? s.audio.start(snd.id, 0.5) : _pro(),
                  ),
                ]),
              ),
          ]),
        ),
        SectionHeader(s.tr('ramp'), key: const Key('ramp_header')),
        Padding(
          padding: side,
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
            const SizedBox(height: 8),
            Text(s.tr('ramp_summary', {'start': '${a.rampStartPct}', 'secs': '${a.rampSecs}'}),
                key: const Key('ramp_summary'), style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in kRampLengths)
                ChoiceChip(
                  showCheckmark: false,
                  key: Key('ramp_$l'),
                  avatar: l > 90 && !s.isPro ? _lockAvatar(true) : null,
                  label: Text('$l s'),
                  selected: a.rampSecs == l,
                  onSelected: (_) => l > 90 && !s.isPro ? _pro() : setState(() => a.rampSecs = l),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('vibe_ramp'),
          title: Text(s.tr('vibration_ramp')),
          value: a.vibrateRamp,
          onChanged: (v) => setState(() => a.vibrateRamp = v),
        ),
        SectionHeader(s.tr('pre_alarm')),
        SwitchListTile(
          key: const Key('pre_alarm'),
          title: Text(s.tr('pre_alarm_body', {'m': '${a.preAlarmMin ?? 20}'})),
          value: a.preAlarmMin != null,
          onChanged: (v) => setState(() => a.preAlarmMin = v ? 20 : null),
        ),
        if (a.preAlarmMin != null)
          Padding(
            padding: side,
            child: SegmentedButton<int>(
              key: const Key('pre_offset'),
              showSelectedIcon: false,
              segments: [for (final m in kPreAlarmChoices) ButtonSegment(value: m, label: Text(s.minLabel(m)))],
              selected: {a.preAlarmMin!},
              onSelectionChanged: (v) => setState(() => a.preAlarmMin = v.first),
            ),
          ),
        SectionHeader(s.tr('wake_task')),
        Padding(
          padding: side,
          child: SegmentedButton<TaskType>(
            key: const Key('task_type'),
            showSelectedIcon: false,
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in [3, 4, 5])
                ChoiceChip(
                  showCheckmark: false,
                  key: Key('notes_$n'),
                  avatar: n > 4 && !s.isPro ? _lockAvatar(true) : null,
                  label: Text(s.tr('notes_n', {'n': '$n'})),
                  selected: a.taskNotes == n,
                  onSelected: (_) => n > 4 && !s.isPro ? _pro() : setState(() => a.taskNotes = n),
                ),
            ]),
          ),
        SectionHeader(s.tr('snooze')),
        Padding(
          padding: side,
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in kSnoozeChoices)
              ChoiceChip(key: Key('snooze_$m'), showCheckmark: false, label: Text(s.minLabel(m)), selected: a.snoozeMin == m, onSelected: (_) => setState(() => a.snoozeMin = m)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(s.tr('snooze_max'), style: t.bodyLarge),
        ),
        Padding(
          padding: side,
          child: SegmentedButton<int>(
            key: const Key('snooze_max'),
            showSelectedIcon: false,
            segments: [for (var i = 0; i <= 3; i++) ButtonSegment(value: i, label: Text('$i'))],
            selected: {a.snoozeMax.clamp(0, 3)},
            onSelectionChanged: (v) => setState(() => a.snoozeMax = v.first),
          ),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}

void showProSheet(BuildContext context, AppState s) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProSheet(state: s),
    );

class ProSheet extends StatelessWidget {
  const ProSheet({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final price = s.core.iap.priceOf(kPro);
    final benefits = ['pro_b1', 'pro_b2', 'pro_b3', 'pro_b4', if (s.widgetSupported) 'pro_b5'];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.tr('go_pro'), style: t.headlineSmall),
        const SizedBox(height: 4),
        Text(s.tr(s.widgetSupported ? 'pro_list' : 'pro_list_nowidget'), style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 16),
        for (final b in benefits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(Icons.check_rounded, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(s.tr(b), style: t.bodyLarge)),
            ]),
          ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton(
            key: const Key('buy_pro'),
            onPressed: () async {
              if (!s.core.iap.available) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.core.l10n.t('core.store_unavailable'))));
                return;
              }
              if (await ParentalGate.ask(context, s.core.l10n)) await s.core.iap.buy(kPro);
            },
            child: Text(price == null ? s.tr('go_pro') : '${s.tr('go_pro')} · $price'),
          ),
        ),
        const SizedBox(height: 8),
        if (!s.isPro && !s.trialActive)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('try_sound'),
              icon: const Icon(Icons.smart_display_rounded),
              onPressed: () async {
                final ok = await s.watchForTrial();
                if (ok && context.mounted) Navigator.pop(context);
              },
              label: Text(s.tr('rewarded_try_sound')),
            ),
          ),
        Center(
          child: TextButton(
            key: const Key('restore_pro'),
            onPressed: () async {
              if (await ParentalGate.ask(context, s.core.l10n)) await s.core.iap.restore();
            },
            child: Text(s.tr('restore')),
          ),
        ),
      ]),
    );
  }
}
