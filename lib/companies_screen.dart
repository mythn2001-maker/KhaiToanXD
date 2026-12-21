import 'dart:convert';
import 'package:flutter/material.dart';
import 'models.dart';
import 'settings_screen.dart';
import 'ui.dart';

// Danh sách công ty: thêm, sửa, xoá, chọn mặc định
class CompaniesScreen extends StatefulWidget {
  final Company company;
  final VoidCallback onSave;
  const CompaniesScreen({super.key, required this.company, required this.onSave});
  @override
  State<CompaniesScreen> createState() => _CompaniesState();
}

class _CompaniesState extends State<CompaniesScreen> {
  Company get root => widget.company;

  void _changed() {
    widget.onSave();
    if (mounted) setState(() {});
  }

  Future<void> _edit(Company c) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => SettingsScreen(company: c, onSave: widget.onSave)));
    if (!mounted) return;
    setState(() {});
    // Máy chủ chỉ nhận tối đa khoảng 1 MB cho danh sách công ty
    if (utf8.encode(jsonEncode(root.toJson())).length > 900000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Logo quá nặng, sẽ không đồng bộ được. Hãy dùng logo nhỏ hơn.')));
    }
  }

  void _add() {
    if (root.id.isEmpty) root.id = 'c0';
    final c = Company()..id = 'c${DateTime.now().microsecondsSinceEpoch}';
    root.others.add(c);
    _changed();
    _edit(c);
  }

  Future<void> _delete(Company c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Xoá "${c.name}"?'),
        content: const Text('Công trình đang dùng sẽ chuyển về công ty mặc định.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Xoá')),
        ],
      ),
    );
    if (ok != true) return;
    root.others.remove(c);
    _changed();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Công ty')),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('Thêm công ty')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 88), children: [
          for (final c in root.all)
            Card(
              child: ListTile(
                leading: IconButton(
                    tooltip: 'Đặt làm mặc định',
                    icon: Icon(identical(c, root) ? Icons.star : Icons.star_border, color: brand),
                    onPressed: identical(c, root)
                        ? null
                        : () {
                            root.makeDefault(c);
                            _changed();
                          }),
                title: Text(c.name.isEmpty ? 'Chưa đặt tên' : c.name),
                subtitle: Text(identical(c, root) ? 'Mặc định' : c.phone),
                onTap: () => _edit(c),
                trailing: identical(c, root)
                    ? null
                    : IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(c)),
              ),
            ),
        ]),
      );
}
