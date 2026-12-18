import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'quick_gen.dart';
import 'ui.dart';

// Hộp thoại tạo nhanh các hạng mục diện tích cho nhà phố
Future<List<Item>?> showQuickDialog(BuildContext context) {
  final l = TextEditingController();
  final w = TextEditingController();
  final lau = TextEditingController(text: '2');
  final foundations = [
    for (final k in cfg.coef.keys)
      if (k.startsWith('Móng')) k
  ];
  final roofs = [
    for (final k in cfg.coef.keys)
      if (k.startsWith('Mái')) k
  ];
  var found = foundations.contains('Móng băng')
      ? 'Móng băng'
      : (foundations.isEmpty ? '' : foundations.first);
  var roof = roofs.contains('Mái BTCT')
      ? 'Mái BTCT'
      : (roofs.isEmpty ? '' : roofs.first);
  var hamOn = false, terOn = false;

  return showDialog<List<Item>>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      final items = quickItems(
        length: p(l.text),
        width: p(w.text),
        lau: p(lau.text).round(),
        foundation: found,
        basement: hamOn,
        terrace: terOn,
        roof: roof,
        coef: cfg.coef,
      );
      final area = items.fold(0.0, (a, e) => a + e.area);
      Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)));
      return AlertDialog(
        title: const Text('Tạo nhanh hạng mục'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Nhập kích thước một tầng. Các hạng mục được thêm vào danh sách '
                  'hiện có, bạn vẫn sửa từng hạng mục sau đó.',
                  style: TextStyle(fontSize: 13)),
              field(l, 'Chiều dài (m)', number: true, onChanged: (_) => setS(() {})),
              field(w, 'Chiều rộng (m)', number: true, onChanged: (_) => setS(() {})),
              field(lau, 'Số lầu (không tính tầng trệt)',
                  number: true, onChanged: (_) => setS(() {})),
              label('Móng'),
              Wrap(spacing: 6, children: [
                ChoiceChip(
                    label: const Text('Không'),
                    selected: found.isEmpty,
                    onSelected: (_) => setS(() => found = '')),
                for (final k in foundations)
                  ChoiceChip(
                      label: Text(k),
                      selected: found == k,
                      onSelected: (_) => setS(() => found = k)),
              ]),
              label('Mái'),
              Wrap(spacing: 6, children: [
                ChoiceChip(
                    label: const Text('Không'),
                    selected: roof.isEmpty,
                    onSelected: (_) => setS(() => roof = '')),
                for (final k in roofs)
                  ChoiceChip(
                      label: Text(k),
                      selected: roof == k,
                      onSelected: (_) => setS(() => roof = k)),
              ]),
              label('Thêm'),
              Wrap(spacing: 6, children: [
                FilterChip(
                    label: const Text('Tầng hầm'),
                    selected: hamOn,
                    onSelected: (v) => setS(() => hamOn = v)),
                FilterChip(
                    label: const Text('Sân thượng'),
                    selected: terOn,
                    onSelected: (v) => setS(() => terOn = v)),
              ]),
              const Divider(height: 24),
              Text(
                  items.isEmpty
                      ? 'Nhập chiều dài và chiều rộng để xem kết quả.'
                      : '${items.length} hạng mục, tổng diện tích quy đổi '
                          '${area.toStringAsFixed(2)} m²',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              if (items.isNotEmpty)
                Text(items.map((e) => e.name).join(', '),
                    style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: items.isEmpty ? null : () => Navigator.pop(c, items),
              child: const Text('Thêm vào báo giá')),
        ],
      );
    }),
  );
}
