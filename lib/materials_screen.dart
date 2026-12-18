import 'package:flutter/material.dart';
import 'models.dart';
import 'ui.dart';

const xm = 'Xi măng PCB40 (kg)', cv = 'Cát bê tông (m³)', cm = 'Cát xây trát (m³)';
const da = 'Đá 1×2 (m³)', gach = 'Gạch (viên)', thep = 'Thép (kg)';

Map<String, double> _bt(double x, double c, double d) => {xm: x, cv: c, da: d};
// Vữa M75 PCB40: 261 kg xi măng, 1,15 m³ cát cho 1 m³ vữa (mã 12.10244)
Map<String, double> _xay(double t, double vien, double lit) =>
    {gach: vien * t, xm: lit * t * 0.261, cm: lit * t * 0.00115};
Map<String, double> _trat(double lit) => {xm: lit * 0.261, cm: lit * 0.00115};

// Định mức cho 1 đơn vị công tác, theo Phụ lục 7 Thông tư 38
final Map<String, Map<String, double>> norms = {
  'Bê tông M200 (m³)': _bt(256, 0.518, 0.846),
  'Bê tông M250 (m³)': _bt(298, 0.509, 0.830),
  'Bê tông M300 (m³)': _bt(338, 0.499, 0.815),
  'Tường 9cm, gạch ống 9×9×19 (m²)': _xay(0.09, 545, 160),
  'Tường 19cm, gạch ống 9×9×19 (m²)': _xay(0.19, 515, 190),
  'Tường 19cm, gạch ống 8×8×19 (m²)': _xay(0.19, 640, 210),
  'Tường 9cm, gạch thẻ 4,5×9×19 (m²)': _xay(0.09, 974, 256),
  'Trát 1,5cm tường gạch ống (m²)': _trat(18.2),
  'Trát 1,5cm bề mặt khác (m²)': _trat(17),
  'Cốt thép theo bản vẽ (kg)': {thep: 1},
};

Map<String, double> materialsOf(Project pr) {
  final r = <String, double>{};
  pr.qty.forEach((work, q) {
    norms[work]?.forEach((m, v) => r[m] = (r[m] ?? 0) + v * q);
  });
  return r;
}

class MaterialsScreen extends StatefulWidget {
  final Project pr;
  final VoidCallback onSave;
  const MaterialsScreen({super.key, required this.pr, required this.onSave});
  @override
  State<MaterialsScreen> createState() => _MaterialsState();
}

class _MaterialsState extends State<MaterialsScreen> {
  @override
  Widget build(BuildContext context) {
    final pr = widget.pr;
    final total = materialsOf(pr);
    return Scaffold(
      appBar: AppBar(title: const Text('Ước tính vật tư')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          const Text('Nhập khối lượng công tác lấy từ bản vẽ.'),
          for (final k in norms.keys)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextFormField(
                initialValue: pr.qty[k] == null ? '' : fmt(pr.qty[k]!),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: k, border: const OutlineInputBorder()),
                onChanged: (s) {
                  pr.qty[k] = p(s);
                  widget.onSave();
                  setState(() {});
                },
              ),
            ),
          sectionTitle(context, 'Vật tư cần dùng'),
          for (final e in total.entries)
            if (e.value > 0) moneyRow(e.key, e.value.toStringAsFixed(1)),
          if ((total[xm] ?? 0) > 0)
            moneyRow('Xi măng quy bao 50 kg', '${(total[xm]! / 50).ceil()}'),
          const SizedBox(height: 12),
          const Text('Bê tông: đá 1×2, độ sụt 2-4 cm. Vữa xây, trát M75. '
              'App không cộng thêm hao hụt.'),
        ]),
      ),
    );
  }
}
