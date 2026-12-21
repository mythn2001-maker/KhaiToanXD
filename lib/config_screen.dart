import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'ui.dart';

class ConfigScreen extends StatefulWidget {
  final VoidCallback onSave;
  const ConfigScreen({super.key, required this.onSave});
  @override
  State<ConfigScreen> createState() => _ConfigState();
}

class _ConfigState extends State<ConfigScreen> {
  VoidCallback get onSave => widget.onSave;
  var gen = 0; // đổi số này để dựng lại toàn bộ ô nhập (sau khi khôi phục mặc định)

  // Cảnh báo khi tổng tỷ lệ các đợt thanh toán khác 100%
  Widget _paySum(String key) {
    final s = cfg.paymentSum(key);
    final ok = (s - 100).abs() < 0.001;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Tổng tỷ lệ: ${fmt(double.parse(s.toStringAsFixed(2)))}%'
        '${ok ? '' : ' (nên bằng 100%)'}',
        style: TextStyle(fontSize: 12, color: ok ? null : Colors.red),
      ),
    );
  }

  Widget _num(Map<String, double> m, String k,
          {bool money = false, bool deletable = false}) =>
      _NumField(
        key: ValueKey('$gen-$k'),
        m: m,
        k: k,
        money: money,
        onSave: onSave,
        onDelete: deletable ? () => _delete(m, k) : null,
      );

  void _delete(Map<String, double> m, String k) {
    final v = m.remove(k);
    onSave();
    setState(() {});
    final sm = ScaffoldMessenger.of(context);
    sm.clearSnackBars();
    sm.showSnackBar(SnackBar( showCloseIcon: true, persist: false, duration: const Duration(seconds: 5),
      content: Text('Đã xoá "$k"'),
      action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () {
            m[k] = v ?? 0;
            onSave();
            if (mounted) setState(() {});
          }),
    ));
  }

  Future<void> _add(Map<String, double> m, String title, String unit) async {
    final n = TextEditingController(), v = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          field(n, 'Tên (Gara, Giếng trời...)'),
          field(v, unit, number: true),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Thêm')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final name = n.text.trim();
    if (name.isEmpty || m.containsKey(name)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(name.isEmpty ? 'Chưa nhập tên' : '"$name" đã có')));
      return;
    }
    m[name] = p(v.text);
    onSave();
    setState(() {});
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Khôi phục mặc định?'),
        content: const Text('Toàn bộ đơn giá, hệ số, phụ phí và nội dung PDF '
            'trong màn hình này về giá trị ban đầu. Các mục bạn tự thêm sẽ mất. '
            'Báo giá đã chốt không bị ảnh hưởng.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Khôi phục')),
        ],
      ),
    );
    if (ok != true) return;
    cfg.reset();
    onSave();
    setState(() => gen++);
  }

  // ── Bộ cấu hình: lưu nhiều bộ hệ số, đơn giá, nội dung (ví dụ nhà phố, biệt thự) và đổi nhanh ──
  Future<String?> _askName(String title, [String init = '']) async {
    final c = TextEditingController(text: init);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: field(c, 'Tên bộ cấu hình (ví dụ: Nhà phố)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Lưu')),
        ],
      ),
    );
    final n = c.text.trim();
    return ok == true && n.isNotEmpty ? n : null;
  }

  Future<void> _saveProfile() async {
    final n = await _askName('Lưu cấu hình hiện tại thành bộ mới');
    if (n == null) return;
    cfg.saveProfile(n);
    onSave();
    setState(() {});
  }

  Future<void> _useProfile(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Dùng bộ "$name"?'),
        content: const Text(
            'Hệ số, đơn giá và nội dung PDF hiện tại sẽ được thay bằng bộ này. '
            'Nếu chưa lưu cấu hình hiện tại thành bộ, các chỗ bạn đã sửa sẽ mất. '
            'Báo giá và hợp đồng đã chốt không bị ảnh hưởng.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Dùng')),
        ],
      ),
    );
    if (ok != true) return;
    cfg.applyProfile(name);
    onSave();
    setState(() => gen++);
  }

  void _overwriteProfile(String name) {
    cfg.saveProfile(name);
    onSave();
    setState(() {});
    final sm = ScaffoldMessenger.of(context);
    sm.clearSnackBars();
    sm.showSnackBar(SnackBar(content: Text('Đã cập nhật bộ "$name" theo cấu hình hiện tại')));
  }

  void _deleteProfile(String name) {
    final v = cfg.profiles.remove(name);
    onSave();
    setState(() {});
    final sm = ScaffoldMessenger.of(context);
    sm.clearSnackBars();
    sm.showSnackBar(SnackBar( showCloseIcon: true, persist: false, duration: const Duration(seconds: 5),
      content: Text('Đã xoá bộ "$name"'),
      action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () {
            if (v != null) cfg.profiles[name] = v;
            onSave();
            if (mounted) setState(() {});
          }),
    ));
  }

  Widget _profiles() => SizedBox(
      width: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        sectionTitle(context, 'Bộ cấu hình',
            action: TextButton.icon(
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Lưu thành bộ'),
                onPressed: _saveProfile)),
        if (cfg.profiles.isEmpty)
          const Text(
              'Lưu cấu hình hiện tại thành một bộ (ví dụ Nhà phố, Biệt thự) để đổi nhanh giữa các bộ hệ số, đơn giá và nội dung PDF.',
              style: TextStyle(fontSize: 13)),
        for (final n in cfg.profiles.keys.toList())
          Card(
            child: ListTile(
              title: Text(n),
              onTap: () => _useProfile(n),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: 'Cập nhật bộ này theo cấu hình hiện tại',
                    icon: const Icon(Icons.save_as_outlined),
                    onPressed: () => _overwriteProfile(n)),
                IconButton(
                    tooltip: 'Xoá bộ',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteProfile(n)),
              ]),
            ),
          ),
      ]));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Hệ số và đơn giá'), actions: [
          IconButton(
              tooltip: 'Khôi phục mặc định',
              icon: const Icon(Icons.settings_backup_restore),
              onPressed: _reset),
        ]),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            _profiles(),
            sectionTitle(context, 'Đơn giá 3 gói (đ/m²)'),
            for (final k in cfg.packs.keys) _num(cfg.packs, k, money: true),
            sectionTitle(context, 'Mức hoàn thiện, cộng vào trọn gói (đ/m²)'),
            for (final k in cfg.levels.keys) _num(cfg.levels, k, money: true),
            sectionTitle(context, 'Hệ số diện tích (0.5 = 50%)',
                action: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Thêm'),
                    onPressed: () =>
                        _add(cfg.coef, 'Thêm hệ số', 'Hệ số (0.5 = 50%)'))),
            for (final k in cfg.coef.keys.toList())
              _num(cfg.coef, k, deletable: true),
            sectionTitle(context, 'Phụ phí (%)',
                action: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Thêm'),
                    onPressed: () => _add(cfg.sur, 'Thêm phụ phí', 'Phụ phí (%)'))),
            for (final k in cfg.sur.keys.toList())
              _num(cfg.sur, k, deletable: true),
            sectionTitle(context, 'Nội dung PDF'),
            for (final k in cfg.text.keys) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextFormField(
                  key: ValueKey('$gen-t-$k'),
                  initialValue: cfg.text[k],
                  minLines: 1,
                  maxLines: 6,
                  decoration: InputDecoration(
                      labelText: k, border: const OutlineInputBorder()),
                  onChanged: (s) {
                    cfg.text[k] = s;
                    onSave();
                    if (k.startsWith('Đợt thanh toán')) setState(() {});
                  },
                ),
              ),
              if (k.startsWith('Đợt thanh toán')) _paySum(k),
            ],
          ]),
        ),
      );
}

class _NumField extends StatefulWidget {
  final Map<String, double> m;
  final String k;
  final bool money;
  final VoidCallback onSave;
  final VoidCallback? onDelete;
  const _NumField(
      {super.key,
      required this.m,
      required this.k,
      required this.money,
      required this.onSave,
      this.onDelete});
  @override
  State<_NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<_NumField> {
  late final c = TextEditingController(
      text: widget.money ? group(widget.m[widget.k]!) : fmt(widget.m[widget.k]!));
  var empty = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: widget.money ? [MoneyFormatter()] : null,
          decoration: InputDecoration(
            labelText: widget.k,
            errorText: empty ? 'Đang để trống, sẽ tính là 0' : null,
            border: const OutlineInputBorder(),
            suffixIcon: widget.onDelete == null
                ? null
                : IconButton(
                    tooltip: 'Xoá',
                    icon: const Icon(Icons.close),
                    onPressed: widget.onDelete),
          ),
          onChanged: (s) {
            setState(() => empty = s.trim().isEmpty);
            widget.m[widget.k] = widget.money ? pm(s) : p(s);
            widget.onSave();
          },
        ),
      );
}
