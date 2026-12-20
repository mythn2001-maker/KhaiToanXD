import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'reminders.dart';

// Lớp mỏng bao quanh flutter_local_notifications (bản 22.x).
// Thời điểm nhắc là thời điểm tuyệt đối (giờ máy đổi sang UTC) nên không cần dò múi giờ.
class Notifier {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'nhac_viec',
      'Nhắc việc công trình',
      channelDescription:
          'Nhắc giai đoạn đến hạn, ngày khởi công và ngày hoàn thành dự kiến',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _p.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    if (kIsWeb || _ready) return; // thông báo hẹn giờ chỉ có trên điện thoại
    await _p.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notify'),
      ),
    );
    _ready = true;
  }

  // Android 13 trở lên cần người dùng cho phép; bản thấp hơn luôn trả về true
  static Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  static Future<bool> enabled() async {
    if (kIsWeb) return false;
    await init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  static Future<void> showTest() async {
    if (kIsWeb) return;
    await init();
    await _p.show(
      id: 1,
      title: 'Khái toán XD',
      body: 'Nhắc việc đang hoạt động.',
      notificationDetails: _details,
    );
  }

  static Future<void> clear() async {
    if (kIsWeb) return;
    await init();
    await _p.cancelAll();
  }

  // Xoá lịch cũ rồi đặt lại theo danh sách mới. Trả về số nhắc đã đặt được.
  static Future<int> sync(List<Reminder> plan) async {
    if (kIsWeb) return 0;
    await init();
    await _p.cancelAll();
    var n = 0;
    final now = DateTime.now();
    for (final r in plan) {
      if (!r.when.isAfter(now)) continue;
      try {
        await _p.zonedSchedule(
          id: 100 + n,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.when, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        n++;
      } catch (_) {}
    }
    return n;
  }
}
