import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hushbell/app_state.dart';
import 'package:hushbell/data/alarm_repo.dart';
import 'package:hushbell/main.dart';
import 'package:hushbell/services/ring_audio.dart';
import 'package:hushbell/services/scheduler.dart';
import 'package:hushbell/services/widget_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeNotifier implements AlarmNotifier {
  List<PendingRing> pending = [];
  int replaceCalls = 0, permRequests = 0;
  PermissionStatus perms = const PermissionStatus(notifications: true, exactAlarm: true, fullScreen: true);
  @override
  Future<void> init(void Function(String payload) onTap) async {}
  @override
  Future<String?> launchPayload() async => null;
  @override
  Future<void> replaceAll(List<PendingRing> list) async {
    pending = list;
    replaceCalls++;
  }

  @override
  Future<PermissionStatus> status() async => perms;
  @override
  Future<void> requestAll() async => permRequests++;
}

Future<Storage> testStorage([Map<String, Object> init = const {}]) async {
  SharedPreferences.setMockInitialValues(init);
  return Storage.open();
}

Future<(AppState, FakeNotifier, FakeRingAudio)> makeState(
    {DateTime? now, DateTime Function()? clockFn, Map<String, Object> init = const {}, Storage? storage, bool widgetSupported = true}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final st = storage ?? await testStorage(init);
  final core = AppCore.assemble(appCoreConfig, st);
  final n = FakeNotifier();
  final a = FakeRingAudio();
  final clock = now ?? DateTime(2026, 12, 5, 6);
  final s = AppState(core, AlarmRepo(st), n, a, NoopWidgetSink(),
      now: clockFn ?? () => clock, planner: AlarmPlanner(), widgetSupported: widgetSupported);
  s.echoStep = const Duration(milliseconds: 5);
  return (s, n, a);
}
