import 'package:flutter/material.dart';
import 'excel_export.dart';
import 'models.dart';

class ExcelPreview extends StatelessWidget {
  final Project project;
  const ExcelPreview({super.key, required this.project});

  String _cell(Object v) => v is Fx
      ? _cell(v.v)
      : v is num
      ? (v.abs() >= 1000 ? group(v) : fmt(v.toDouble()))
      : '$v';

  @override
  Widget build(BuildContext context) {
    final sheets = excelSheets(project);
    return DefaultTabController(
      length: sheets.length,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('Xem file Excel'),
            actions: [
              IconButton(
                  tooltip: 'Lưu / Chia sẻ',
                  icon: const Icon(Icons.ios_share),
                  onPressed: () => exportExcel(context, project)),
            ],
            bottom: TabBar(tabs: [for (final n in sheets.keys) Tab(text: n)])),
        body: TabBarView(children: [
          for (final rows in sheets.values)
            SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder.all(color: Colors.grey),
                  children: [
                    for (final r in rows)
                      TableRow(children: [
                        // các dòng phải cùng số cột
                        for (var i = 0; i < rows.first.length; i++)
                          Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(i < r.length ? _cell(r[i]) : '')),
                      ]),
                  ],
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
