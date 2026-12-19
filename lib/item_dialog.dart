import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'ui.dart';

const Map<String, String> shapes = {
  'rect': 'Chữ nhật',
  'direct': 'Nhập m²',
  'trap': 'Hình thang',
  'tri': 'Tam giác',
  'poly': 'Đa giác',
};

const Map<String, int> shapeCount = {
  'rect': 2,
  'direct': 1,
  'trap': 3,
  'tri': 3,
  'poly': 0,
};

Future<Item?> showItemDialog(BuildContext context, [Item? init]) {
  final it = init;
  final n = TextEditingController(text: it?.name ?? '');
  final k = TextEditingController(text: it == null ? '1' : fmt(it.k));
  final a = TextEditingController();
  final b = TextEditingController();
  final c = TextEditingController();
  final poly = TextEditingController(text: it?.poly ?? '');
  final note = TextEditingController(text: it?.note ?? '');
  var type = it?.type ?? 'rect';
  if (it != null && it.type != 'poly') {
    String g(int i) => i < it.v.length && it.v[i] != 0 ? fmt(it.v[i]) : '';
    a.text = g(0);
    b.text = g(1);
    c.text = g(2);
  }

  return showDialog<Item>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      void ch(String _) => setS(() {});
      List<double> vals() => [p(a.text), p(b.text), p(c.text)];
      final base = calcBase(type, vals(), poly.text);
      final area = base * p(k.text);
      final badTri = type == 'tri' &&
          p(a.text) > 0 &&
          p(b.text) > 0 &&
          p(c.text) > 0 &&
          base == 0;

      List<Widget> inputs() {
        switch (type) {
          case 'direct':
            return [field(a, 'Diện tích (m²)', number: true, onChanged: ch)];
          case 'trap':
            return [
              field(a, 'Đáy 1 (m)', number: true, onChanged: ch),
              field(b, 'Đáy 2 (m)', number: true, onChanged: ch),
              field(c, 'Chiều cao (m)', number: true, onChanged: ch),
            ];
          case 'tri':
            return [
              field(a, 'Cạnh 1 (m)', number: true, onChanged: ch),
              field(b, 'Cạnh 2 (m)', number: true, onChanged: ch),
              field(c, 'Cạnh 3 (m)', number: true, onChanged: ch),
            ];
          case 'poly':
            return [
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                    'Mỗi dòng một đỉnh "x y" (mét, lấy từ bản vẽ), theo thứ tự đi vòng quanh thửa đất.',
                    style: TextStyle(fontSize: 12)),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: poly,
                  minLines: 4,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  onChanged: ch,
                  decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '0 0\n10 0\n12 6\n0 5'),
                ),
              ),
            ];
          default:
            return [
              field(a, 'Dài (m)', number: true, onChanged: ch),
              field(b, 'Rộng (m)', number: true, onChanged: ch),
            ];
        }
      }

      final zero = area <= 0 &&
          !badTri &&
          (a.text.isNotEmpty || poly.text.isNotEmpty);
      return AlertDialog(
        title: Text(it == null ? 'Thêm hạng mục' : 'Sửa hạng mục'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 6, children: [
                for (final e in cfg.coef.entries)
                  ActionChip(
                      label: Text(e.key),
                      onPressed: () {
                        n.text = e.key;
                        k.text = fmt(e.value);
                        setS(() {});
                      }),
              ]),
              field(n, 'Tên'),
              const SizedBox(height: 12),
              const Text('Cách tính diện tích'),
              Wrap(spacing: 6, children: [
                for (final e in shapes.entries)
                  ChoiceChip(
                      label: Text(e.value),
                      selected: type == e.key,
                      onSelected: (_) => setS(() => type = e.key)),
              ]),
              ...inputs(),
              field(k, 'Hệ số', number: true, onChanged: ch),
              field(note, 'Ghi chú kỹ thuật (in ở cột Ghi chú của báo giá)'),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Diện tích: ${area.toStringAsFixed(2)} m²',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              if (zero)
                const Text('Diện tích phải lớn hơn 0',
                    style: TextStyle(color: Colors.red)),
              if (badTri)
                const Text('3 cạnh này không tạo thành tam giác',
                    style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
          FilledButton(
              onPressed: area <= 0
                  ? null
                  : () => Navigator.pop(
                  ctx,
                  Item(
                      n.text.trim().isEmpty ? 'Hạng mục' : n.text.trim(),
                      type,
                      vals().sublist(0, shapeCount[type]!),
                      p(k.text),
                      type == 'poly' ? poly.text.trim() : '')
                    ..note = note.text.trim()),
              child: const Text('Lưu')),
        ],
      );
    }),
  );
}
