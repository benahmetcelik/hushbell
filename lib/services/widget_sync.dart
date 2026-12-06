import 'package:home_widget/home_widget.dart';

const kAndroidWidget = 'com.benahmetcelik.lullwake.NextAlarmWidget';

abstract class WidgetSink {
  Future<void> publish(String line1, List<String> more);
}

class NoopWidgetSink implements WidgetSink {
  final published = <String>[];
  @override
  Future<void> publish(String line1, List<String> more) async => published.add(line1);
}

class HomeWidgetSink implements WidgetSink {
  @override
  Future<void> publish(String line1, List<String> more) async {
    try {
      await HomeWidget.saveWidgetData<String>('hb_line1', line1);
      await HomeWidget.saveWidgetData<String>('hb_more', more.join('\n'));
      await HomeWidget.updateWidget(qualifiedAndroidName: kAndroidWidget);
    } catch (_) {}
  }
}
