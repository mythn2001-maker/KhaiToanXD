import 'package:flutter/material.dart';
import 'models.dart';
import 'ui.dart';

class GanttScreen extends StatefulWidget {
  final Project pr;
  final VoidCallback onSave;
  const GanttScreen({super.key, required this.pr, required this.onSave});
  @override
  State<GanttScreen> createState() => _GanttState();
}

class _GanttState extends State<GanttScreen> {
  DateTime _d(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

  Future<void> _pick(Stage s) async {
    final r = await showDateRangePicker(
        context: context,
        firstDate: dateFirst,
        lastDate: dateLast,
        initialDateRange: s.start == 0
            ? null
            : () {
                final a = clampDate(_d(s.start)), b = clampDate(_d(s.end));
                return DateTimeRange(start: a, end: b.isBefore(a) ? a : b);
              }());
    if (r == null) return;
    s.start = r.start.millisecondsSinceEpoch;
    s.end = r.end.millisecondsSinceEpoch;
    widget.onSave();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final stages = widget.pr.stages;
    final set = stages.where((s) => s.start > 0);
    const day = 86400000;
    final from = set.fold<int>(0, (a, s) => a == 0 || s.start < a ? s.start : a);
    final to = set.fold<int>(0, (a, s) => s.end > a ? s.end : a) + day;
    final now = DateTime.now().millisecondsSinceEpoch;
    return Scaffold(
      appBar: AppBar(title: const Text('Tiến độ Gantt')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(stages.isEmpty
            ? 'Hãy thêm giai đoạn ở màn hình Quản lý trước.'
            : set.isEmpty
                ? 'Chạm vào giai đoạn để chọn ngày.'
                : '${dmyDate(_d(from))} đến ${dmyDate(_d(to - day))}. Đỏ là trễ hạn.'),
        for (final s in stages)
          InkWell(
            onTap: () => _pick(s),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s.name} · ${s.pct.round()}%'
                        '${s.start == 0 ? ' · chưa có ngày' : ' · ${dmyDate(_d(s.start))} đến ${dmyDate(_d(s.end))}'}'),
                    if (s.start > 0)
                      LayoutBuilder(builder: (_, c) {
                        final k = c.maxWidth / (to - from);
                        final w = (s.end + day - s.start) * k;
                        final color = s.pct < 100 && now > s.end + day
                            ? Colors.red
                            : Colors.teal;
                        return Container(
                          height: 16,
                          width: w,
                          margin: EdgeInsets.only(
                              left: (s.start - from) * k, top: 4),
                          color: color.withAlpha(60),
                          alignment: Alignment.centerLeft,
                          child: Container(width: w * s.pct / 100, color: color),
                        );
                      }),
                  ]),
            ),
          ),
      ]),
    );
  }
}
