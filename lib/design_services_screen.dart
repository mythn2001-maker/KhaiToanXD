import 'package:flutter/material.dart';
import 'config.dart';
import 'contract.dart' show fmt2;
import 'models.dart';
import 'ui.dart';

// Báo giá thiết kế nhiều dòng: mỗi dịch vụ có phạm vi, đơn vị (m² hoặc Gói), khối lượng và đơn giá riêng.
// Khi có ít nhất một dịch vụ đang bật, báo giá và hợp đồng tính theo các dòng này
// thay cho một dòng "tổng diện tích × đơn giá".
class DesignServicesScreen extends StatefulWidget {
  final Project project;
  final VoidCallback onSave;
  const DesignServicesScreen(
      {super.key, required this.project, required this.onSave});
  @override
  State<DesignServicesScreen> createState() => _State();
}

class _State extends State<DesignServicesScreen> {
  Project get pr => widget.project;

  void _changed() {
    // Có dịch vụ đang bật thì Loại thiết kế tự tắt (báo giá tính theo dịch vụ)
    if (pr.activeServices.isNotEmpty) pr.dtype = '';
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    if (mounted) setState(() {});
  }

  // Bộ dịch vụ mẫu, sửa giá và phạm vi được. Đơn giá lấy theo loại thiết kế đang chọn.
  void _preset() {
    final base = pr.dtype.isEmpty ? pr.designPrice : typePrice(pr.dtype);
    pr.dsvc = [
      DesignService('Thiết kế kiến trúc - kết cấu - điện nước',
          scope: 'Mặt bằng, mặt đứng, mặt cắt\nBản vẽ kết cấu\nBản vẽ điện nước',
          price: base),
      DesignService('Thiết kế nội thất',
          scope: 'Phối cảnh 3D nội thất\nBản vẽ triển khai nội thất',
          price: base,
          on: false),
      DesignService('Thiết kế cảnh quan, sân vườn',
          scope: 'Phối cảnh sân vườn\nBản vẽ cảnh quan',
          price: base,
          on: false),
      DesignService('Hồ sơ xin phép xây dựng',
          scope: 'Lập hồ sơ xin phép xây dựng',
          unit: 'Gói',
          qty: 1,
          price: 0,
          on: false),
    ];
    _changed();
  }

  Future<void> _edit(DesignService? e) async {
    final name = TextEditingController(text: e?.name ?? '');
    final scope = TextEditingController(text: e?.scope ?? '');
    final qty = TextEditingController(
        text: e == null || e.qty <= 0 ? '' : fmt(e.qty));
    final price =
        TextEditingController(text: e == null ? '' : group(e.price));
    var unit = e?.unit ?? 'm²';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: Text(e == null ? 'Thêm dịch vụ' : 'Sửa dịch vụ'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              field(name, 'Tên dịch vụ'),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: scope,
                  minLines: 2,
                  maxLines: 6,
                  decoration: const InputDecoration(
                      labelText: 'Phạm vi công việc (mỗi dòng một mục)',
                      border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                for (final u in const ['m²', 'Gói'])
                  ChoiceChip(
                      label: Text(u == 'm²' ? 'Tính theo m²' : 'Trọn gói'),
                      selected: unit == u,
                      onSelected: (_) => setS(() => unit = u)),
              ]),
              field(qty,
                  unit == 'm²'
                      ? 'Diện tích (m²), để trống = tổng diện tích thiết kế'
                      : 'Số lượng gói',
                  number: true),
              field(price, unit == 'm²' ? 'Đơn giá (đ/m²)' : 'Đơn giá (đ/gói)',
                  money: true),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
            FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final n = name.text.trim().isEmpty ? 'Dịch vụ' : name.text.trim();
    if (e == null) {
      pr.dsvc.add(DesignService(n,
          scope: scope.text.trim(),
          unit: unit,
          qty: unit == 'Gói' && p(qty.text) <= 0 ? 1 : p(qty.text),
          price: pm(price.text)));
    } else {
      e
        ..name = n
        ..scope = scope.text.trim()
        ..unit = unit
        ..qty = unit == 'Gói' && p(qty.text) <= 0 ? 1 : p(qty.text)
        ..price = pm(price.text);
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final area = pr.designArea;
    return Scaffold(
      appBar: AppBar(title: const Text('Dịch vụ thiết kế')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add),
          label: const Text('Thêm dịch vụ')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        Text(
            'Tổng diện tích thiết kế: ${area.toStringAsFixed(2)} m². '
            'Khi có dịch vụ đang bật, báo giá tính theo các dòng bên dưới thay cho đơn giá m² chung.',
            style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        if (pr.dsvc.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(children: [
              const Text('Chưa có dịch vụ nào.'),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Dùng bộ dịch vụ mẫu'),
                  onPressed: _preset),
            ]),
          ),
        for (var i = 0; i < pr.dsvc.length; i++)
          Card(
            child: ListTile(
              onTap: () => _edit(pr.dsvc[i]),
              leading: Switch(
                  value: pr.dsvc[i].on,
                  onChanged: (v) {
                    pr.dsvc[i].on = v;
                    _changed();
                  }),
              title: Text(pr.dsvc[i].name),
              subtitle: Text(
                  '${fmt2(pr.dsvc[i].qtyOf(area))} ${pr.dsvc[i].unit} × ${money(pr.dsvc[i].price)}'
                  ' = ${money(pr.dsvc[i].cost(area))}'
                  '${pr.dsvc[i].on ? '' : ' (đang tắt)'}'),
              trailing: IconButton(
                  tooltip: 'Xoá',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    pr.dsvc.removeAt(i);
                    _changed();
                  }),
            ),
          ),
        if (pr.dsvc.isNotEmpty)
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: moneyRow('Cộng các dịch vụ đang bật',
                  pr.activeServices.isEmpty ? 'Dùng đơn giá m² chung' : money(pr.designCost),
                  bold: true),
            ),
          ),
      ]),
    );
  }
}
