import 'layout.dart';
import 'package:flutter/material.dart';
import 'models.dart';
import 'ui.dart';
import 'excel_preview.dart';
import 'gantt_screen.dart';
import 'materials_screen.dart';
import 'money_section.dart';
import 'log_section.dart';

class ManageScreen extends StatefulWidget {
  final Project project;
  final VoidCallback onSave;
  const ManageScreen({super.key, required this.project, required this.onSave});
  @override
  State<ManageScreen> createState() => _ManageState();
}

class _ManageState extends State<ManageScreen> {
  Project get pr => widget.project;
  late final addr = TextEditingController(text: pr.address);
  late final cus = TextEditingController(text: pr.customer);
  late final phone = TextEditingController(text: pr.phone);

  void _changed() {
    pr.customer = cus.text.trim();
    pr.address = addr.text.trim();
    pr.phone = phone.text.trim();
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    if (mounted) setState(() {});
  }

  Future<void> _pickDate(bool isStart) async {
    final cur =
        DateTime.tryParse(isStart ? pr.start : pr.end) ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: clampDate(cur),
      firstDate: dateFirst,
      lastDate: dateLast,
    );
    if (d == null) return;
    final iso = d.toIso8601String().substring(0, 10);
    if (isStart) {
      pr.start = iso;
    } else {
      pr.end = iso;
    }
    _changed();
  }

  Future<void> _addStage() async {
    final n = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Thêm giai đoạn'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final s in const [
                'Móng',
                'Thân thô',
                'Xây tô',
                'Điện nước',
                'Hoàn thiện',
                'Bàn giao'
              ])
                ActionChip(label: Text(s), onPressed: () => n.text = s),
            ]),
            field(n, 'Tên giai đoạn'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(c, n.text.trim()),
              child: const Text('Lưu')),
        ],
      ),
    );
    if (r != null) {
      pr.stages.add(Stage(r.isEmpty ? 'Giai đoạn' : r, 0));
      _changed();
    }
  }

  // Tỷ trọng: giai đoạn nặng hơn (lớn hơn) thì ảnh hưởng nhiều hơn đến tiến độ chung
  Future<void> _editWeight(Stage st) async {
    final n = TextEditingController(text: fmt(st.w));
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Tỷ trọng: ${st.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Mặc định 1. Đặt 2 nếu giai đoạn này nặng gấp đôi '
              'giai đoạn có tỷ trọng 1.'),
          field(n, 'Tỷ trọng', number: true),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(c, n.text), child: const Text('Lưu')),
        ],
      ),
    );
    if (r == null) return;
    final v = p(r);
    if (v > 0) {
      st.w = v;
      _changed();
    }
  }

  void _open(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text('Quản lý · ${pr.title}', overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
                tooltip: 'Tiến độ Gantt',
                icon: const Icon(Icons.view_timeline),
                onPressed: () => _open(GanttScreen(pr: pr, onSave: _changed))),
            IconButton(
                tooltip: 'Vật tư',
                icon: const Icon(Icons.inventory_2),
                onPressed: () =>
                    _open(MaterialsScreen(pr: pr, onSave: _changed))),
            IconButton(
                tooltip: 'Xem / xuất Excel',
                icon: const Icon(Icons.table_view),
                onPressed: () => _open(ExcelPreview(project: pr))),
          ]),
      body: adaptiveList(context, const EdgeInsets.all(16), [
        panel([
        sectionTitle(context, 'Thông tin công trình'),
        field(cus, 'Tên khách hàng', onChanged: (_) => _changed()),
        field(addr, 'Địa chỉ công trình', onChanged: (_) => _changed()),
        field(phone, 'Số điện thoại khách', onChanged: (_) => _changed()),
        Align(
            alignment: Alignment.centerRight,
            child: callButtons(context, phone.text)),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ngày khởi công'),
          trailing: Text(dmy(pr.start)),
          onTap: () => _pickDate(true),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ngày hoàn thành dự kiến'),
          trailing: Text(dmy(pr.end)),
          onTap: () => _pickDate(false),
        ),
        ]),
        panel([
        sectionTitle(context, 'Tiến độ',
            action: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
                onPressed: _addStage)),
        if (pr.stages.isEmpty)
          const Text('Chưa có giai đoạn. Bấm "Thêm" để tạo (Móng, Thân thô...).')
        else ...[
          Text('Tiến độ chung: ${pr.progress.round()}%',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Text('Chạm tên giai đoạn để đặt tỷ trọng.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: pr.progress / 100, minHeight: 10),
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < pr.stages.length; i++)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: InkWell(
                onTap: () => _editWeight(pr.stages[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(pr.stages[i].w == 1
                      ? pr.stages[i].name
                      : '${pr.stages[i].name} (tỷ trọng ${fmt(pr.stages[i].w)})'),
                ),
              )),
              Text('${pr.stages[i].pct.round()}%'),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  removeWithUndo(context, pr.stages, i, _changed);
                },
              ),
            ]),
            Slider(
              value: pr.stages[i].pct.clamp(0.0, 100.0).toDouble(),
              min: 0,
              max: 100,
              divisions: 20,
              label: '${pr.stages[i].pct.round()}%',
              onChanged: (v) => setState(() => pr.stages[i].pct = v),
              onChangeEnd: (_) => _changed(),
            ),
          ]),
        ]),
        Side(panel([MoneySection(pr: pr, changed: _changed)])),
        panel([LogSection(pr: pr, changed: _changed)]),
        const SizedBox(height: 24),
      ]),
    );
  }
}
