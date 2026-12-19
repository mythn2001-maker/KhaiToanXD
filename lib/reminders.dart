import 'contract.dart';
import 'models.dart';

class Reminder {
  final DateTime when;
  final String title, body;
  Reminder(this.when, this.title, this.body);
}

DateTime _day(DateTime x) => DateTime(x.year, x.month, x.day);
String _dm(DateTime d) => '${two(d.day)}/${two(d.month)}';

// Lập danh sách nhắc việc từ dữ liệu công trình (hàm thuần, không đụng thiết bị).
// - Giai đoạn chưa xong: nhắc trước 1 ngày và đúng ngày đến hạn.
// - Ngày khởi công, ngày hoàn thành dự kiến: nhắc trước 1 ngày và đúng ngày.
// - Quá hạn: nhắc một lần ở lần đặt lịch tới (mỗi khi mở app).
// Chỉ lấy các mốc còn ở tương lai, sắp theo thời gian, tối đa [max] mục.
List<Reminder> planReminders(List<Project> projects, DateTime now,
    {int hour = 8, int max = 60}) {
  final today = _day(now);
  final out = <Reminder>[];
  DateTime at(DateTime d) => DateTime(d.year, d.month, d.day, hour);

  void add(DateTime day, String title, String body) {
    final w = at(day);
    if (w.isAfter(now)) out.add(Reminder(w, title, body));
  }

  // Mốc ngày: trước 1 ngày và đúng ngày
  void around(DateTime due, String title, String what) {
    if (due.isBefore(today)) return;
    add(due.subtract(const Duration(days: 1)), title, '$what vào ngày mai (${_dm(due)})');
    add(due, title, '$what hôm nay (${_dm(due)})');
  }

  // Quá hạn: nhắc ở mốc giờ gần nhất còn ở tương lai
  void overdue(DateTime due, String title, String body) {
    if (!due.isBefore(today)) return;
    final slot = at(today).isAfter(now) ? today : today.add(const Duration(days: 1));
    add(slot, title, body);
  }

  for (final pr in projects) {
    final title = 'Nhắc việc · ${pr.title}';
    for (final st in pr.stages) {
      if (st.pct >= 100 || st.end <= 0) continue;
      final due = _day(DateTime.fromMillisecondsSinceEpoch(st.end));
      around(due, title, 'Giai đoạn "${st.name}" đến hạn');
      final days = today.difference(due).inDays;
      overdue(due, title,
          'Giai đoạn "${st.name}" trễ $days ngày so với kế hoạch (${st.pct.round()}%)');
    }
    // Đợt thanh toán có đặt hạn thu mà chưa thu đủ
    for (final design in [true, false]) {
      for (final st in payPlan(pr, design)) {
        final due = st.dueDate;
        if (due == null || st.done) continue;
        final what =
            'Thu đợt ${st.index + 1} ${design ? 'thiết kế' : 'thi công'} (${money(st.left)})';
        around(due, title, what);
        overdue(
            due,
            title,
            'Đợt ${st.index + 1} ${design ? 'thiết kế' : 'thi công'} quá hạn thu '
            '${today.difference(due).inDays} ngày, còn phải thu ${money(st.left)}');
      }
    }
    final s = DateTime.tryParse(pr.start);
    if (s != null) around(_day(s), title, 'Khởi công');
    final e = DateTime.tryParse(pr.end);
    if (e != null && pr.progress < 100) {
      final due = _day(e);
      around(due, title, 'Hoàn thành dự kiến');
      if (pr.stages.isNotEmpty) {
        final days = today.difference(due).inDays;
        overdue(due, title,
            'Quá hạn hoàn thành $days ngày, tiến độ ${pr.progress.round()}%');
      }
    }
  }
  out.sort((a, b) => a.when.compareTo(b.when));
  return out.length > max ? out.sublist(0, max) : out;
}
