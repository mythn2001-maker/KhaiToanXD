import 'package:flutter/material.dart';
import 'layout.dart';
import 'models.dart';
import 'ui.dart';

// Một công trình gồm 4 mục: tab ở trên (máy tính) hoặc thanh dưới (điện thoại)
class ProjectScreen extends StatefulWidget {
  final List<Widget Function()> pages;
  final Project project;
  final Company company;
  final VoidCallback onSave;
  const ProjectScreen(
      {super.key,
      required this.pages,
      required this.project,
      required this.company,
      required this.onSave});
  @override
  State<ProjectScreen> createState() => _ProjectState();
}

class _ProjectState extends State<ProjectScreen> {
  static const _tabs = [
    (Icons.design_services, 'Thiết kế'),
    (Icons.construction, 'Thi công'),
    (Icons.description, 'Hợp đồng'),
    (Icons.assignment, 'Quản lý'),
  ];
  int i = 0;

  void _select(int v) {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => i = v);
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final pr = widget.project, root = widget.company;
    final current = root.byId(pr.companyId);
    Widget page = KeyedSubtree(
        key: ValueKey('$i-${current.id}'), child: widget.pages[i]());
    // Có từ hai công ty trở lên thì hiện ô chọn nhanh
    if (root.others.isNotEmpty) {
      page = Column(children: [
        Material(
          color: Colors.white,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DropdownButton<String>(
                isExpanded: true,
                value: current.id,
                items: [
                  for (final c in root.all)
                    DropdownMenuItem(
                        value: c.id,
                        child: Text(c.name.isEmpty ? 'Chưa đặt tên' : c.name,
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) {
                  setState(() => pr.companyId = v!);
                  pr.updated = DateTime.now().millisecondsSinceEpoch;
                  widget.onSave();
                },
              ),
            ),
          ),
        ),
        Expanded(
            child: MediaQuery.removePadding(
                context: context, removeTop: true, child: page)),
      ]);
    }
    return Scaffold(
      body: !wide
          ? page
          : Column(children: [
              Material(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    for (var t = 0; t < _tabs.length; t++)
                      TextButton.icon(
                          style: TextButton.styleFrom(
                              backgroundColor:
                                  t == i ? const Color(0xFFFFEFE4) : null,
                              foregroundColor: t == i ? brand : ink),
                          icon: Icon(_tabs[t].$1, size: 18),
                          label: Text(_tabs[t].$2),
                          onPressed: () => _select(t)),
                  ]),
                ),
              ),
              Expanded(child: page),
            ]),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: i,
              indicatorColor: const Color(0xFFFFEFE4),
              onDestinationSelected: _select,
              destinations: [
                for (final t in _tabs)
                  NavigationDestination(icon: Icon(t.$1), label: t.$2),
              ],
            ),
    );
  }
}
