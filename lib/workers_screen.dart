import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'settings_store.dart';
import 'store.dart';
import 'files.dart';
import 'ui.dart';

class WorkersScreen extends StatefulWidget {
  const WorkersScreen({super.key});
  @override
  State<WorkersScreen> createState() => _WorkersState();
}

class _WorkersState extends State<WorkersScreen> {
  List list = [];
  Store? st;

  @override
  void initState() {
    super.initState();
    openStore().then((s) async {
      final l = await loadWorkers(s);
      if (!mounted) return;
      setState(() {
        st = s;
        list = l;
      });
    });
  }

  Future<void> _changed() async {
    if (mounted) setState(() {});
    try {
      await saveWorkers(st!, list);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không ghi được danh bạ: $e')));
      }
    }
  }

  Future<void> _edit([int? i]) async {
    final old = i == null ? {} : list[i];
    final n = TextEditingController(text: old['n'] ?? '');
    final j = TextEditingController(text: old['j'] ?? '');
    final t = TextEditingController(text: old['t'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Thầu / thợ'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!kIsWeb)
              TextButton.icon(
                icon: const Icon(Icons.contacts),
                label: const Text('Chọn từ danh bạ điện thoại'),
                onPressed: () async {
                  final r = await native.invokeMapMethod<String, String>('contact');
                  if (r == null) return;
                  n.text = r['n'] ?? '';
                  t.text = r['t'] ?? '';
                }),
            field(n, 'Tên'),
            field(j, 'Nghề (xây, điện, nước...)'),
            field(t, 'Số điện thoại'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (ok != true) return;
    final w = {'n': n.text.trim(), 'j': j.text.trim(), 't': t.text.trim()};
    if (i == null) {
      list.add(w);
    } else {
      list[i] = w;
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Danh bạ thợ')),
        floatingActionButton: FloatingActionButton(
            onPressed: st == null ? null : _edit,
            child: const Icon(Icons.person_add)),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          for (var i = 0; i < list.length; i++)
            Card(
              child: Column(children: [
                ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(list[i]['n'],
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${list[i]['j']} · ${list[i]['t']}'),
                  onTap: () => _edit(i),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  callButtons(context, '${list[i]['t']}'),
                  IconButton(
                      tooltip: 'Sao chép số',
                      icon: const Icon(Icons.copy),
                      onPressed: () => Clipboard.setData(
                          ClipboardData(text: list[i]['t']))),
                  IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () =>
                          removeWithUndo(context, list, i, _changed)),
                ]),
              ]),
            ),
        ]),
      );
}
