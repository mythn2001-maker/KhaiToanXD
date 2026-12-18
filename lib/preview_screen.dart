import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'files.dart';
import 'models.dart';
import 'pdf_export.dart';
import 'quote_terms.dart';
import 'ui.dart';

class PreviewScreen extends StatefulWidget {
  final Project project;
  final Company company;
  final bool design;
  final VoidCallback onSave;
  const PreviewScreen(
      {super.key,
      required this.project,
      required this.company,
      required this.design,
      required this.onSave});
  @override
  State<PreviewScreen> createState() => _PreviewState();
}

class _PreviewState extends State<PreviewScreen> {
  var version = 0;
  Project get pr => widget.project;

  Future<void> _edit() async {
    final c = [pr.customer, pr.address, pr.phone, pr.note]
        .map((s) => TextEditingController(text: s))
        .toList();
    const labels = ['Tên khách hàng', 'Địa chỉ', 'Số điện thoại', 'Ghi chú'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Sửa thông tin'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < c.length; i++) field(c[i], labels[i]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (ok != true) return;
    pr.customer = c[0].text.trim();
    pr.address = c[1].text.trim();
    pr.phone = c[2].text.trim();
    pr.note = c[3].text.trim();
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    setState(() => version++);
  }

  Future<void> _reissue() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Lập lại báo giá?'),
        content: const Text('Báo giá sẽ lấy ngày hôm nay, số báo giá mới và '
            'điều khoản theo cấu hình hiện tại (đợt thanh toán, hiệu lực, nội dung gói).'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Lập lại')),
        ],
      ),
    );
    if (ok != true) return;
    reissueQuote(pr, widget.design);
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    setState(() => version++);
  }

  Future<void> _export() async {
    freezeQuote(pr, widget.design); // chốt số, ngày và điều khoản khi xuất
    widget.onSave();
    setState(() {});
    final bytes = await buildPdf(pr, widget.company, design: widget.design);
    if (!mounted) return;
    final kind = widget.design ? 'thiết kế' : 'thi công';
    await saveOrShare(context, bytes,
        fileName('Báo giá $kind - ${pr.title}', 'pdf'), 'application/pdf');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Xem báo giá'), actions: [
          IconButton(
              tooltip: 'Lập lại báo giá',
              icon: const Icon(Icons.restart_alt),
              onPressed: _reissue),
          IconButton(
              tooltip: 'Sửa', icon: const Icon(Icons.edit), onPressed: _edit),
          IconButton(
              tooltip: 'Lưu / Chia sẻ',
              icon: const Icon(Icons.ios_share),
              onPressed: _export),
        ]),
        body: Column(children: [
          Builder(builder: (_) {
            final t = termsOf(pr, widget.design);
            final d = DateTime.tryParse(t['date']!) ?? DateTime.now();
            return Container(
              width: double.infinity,
              color: const Color(0xFFFFEFE4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                  'Số ${t['no']} · Ngày lập ${dmyDate(d)} · '
                  '${isFrozen(pr, widget.design) ? 'Đã chốt' : 'Chưa chốt, sẽ chốt khi xuất'}',
                  style: const TextStyle(fontSize: 12.5)),
            );
          }),
          Expanded(
            child: PdfPreview(
                key: ValueKey(version),
                useActions: false,
                build: (_) =>
                    buildPdf(pr, widget.company, design: widget.design)),
          ),
        ]),
      );
}
