import 'quote_doc.dart';
import 'docx_export.dart';
import 'dart:convert';
import 'zoom_view.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'files.dart';
import 'models.dart';
import 'pdf_export.dart';
import 'pdf_style.dart';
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
  var style = pdfStyle;

  @override
  void initState() {
    super.initState();
    loadPdfStyle().then((_) {
      if (!mounted || style == pdfStyle) return;
      setState(() {
        style = pdfStyle;
        version++;
      });
    });
  }

  Future<void> _pickStyle() async {
    final r = await showModalBottomSheet<PdfStyle>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _StyleSheet(initial: style),
    );
    if (r == null || r == style) return;
    await savePdfStyle(r);
    if (!mounted) return;
    setState(() {
      style = r;
      version++;
    });
  }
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

  Future<void> _word() async {
    freezeQuote(pr, widget.design);
    widget.onSave();
    setState(() {});
    final co = widget.company;
    final bytes = buildDocx(buildQuoteDoc(pr, co, widget.design),
        company: co.name,
        logo: co.logo.isEmpty ? null : base64Decode(co.logo));
    final kind = widget.design ? 'thiết kế' : 'thi công';
    await saveOrShare(context, bytes,
        fileName('Báo giá $kind - ${pr.title}', 'docx'), docxMime);
  }

  // Sửa nội dung riêng cho báo giá này; "Lập lại báo giá" để về mặc định
  Future<void> _editTerms() async {
    const labels = {
      'in': 'Nội dung công việc',
      'out': 'Không bao gồm',
      'pay': 'Đợt thanh toán',
      'days': 'Hiệu lực (ngày)',
    };
    final old = termsOf(pr, widget.design);
    final next = {for (final k in labels.keys) k: old[k] ?? ''};
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Sửa nội dung'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(children: [
              for (final e in labels.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextFormField(
                      initialValue: next[e.key],
                      minLines: 1,
                      maxLines: 8,
                      decoration: InputDecoration(labelText: e.value),
                      onChanged: (v) => next[e.key] = v),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (ok != true || !mounted || next.entries.every((e) => e.value == (old[e.key] ?? ''))) {
      return;
    }
    freezeQuote(pr, widget.design);
    (widget.design ? pr.dsnap : pr.bsnap).addAll(next);
    widget.onSave();
    setState(() => version++);
  }

  Future<void> _export() async {
    freezeQuote(pr, widget.design); // chốt số, ngày và điều khoản khi xuất
    widget.onSave();
    setState(() {});
    final bytes =
        await buildPdf(pr, widget.company, design: widget.design, style: style);
    if (!mounted) return;
    final kind = widget.design ? 'thiết kế' : 'thi công';
    await saveOrShare(context, bytes,
        fileName('Báo giá $kind - ${pr.title}', 'pdf'), 'application/pdf');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Xem báo giá'), actions: [
          IconButton(
              tooltip: 'Kiểu trình bày và màu PDF',
              icon: const Icon(Icons.palette_outlined),
              onPressed: _pickStyle),
          IconButton(
              tooltip: 'Lập lại báo giá',
              icon: const Icon(Icons.restart_alt),
              onPressed: _reissue),
          IconButton(
              tooltip: 'Sửa', icon: const Icon(Icons.edit), onPressed: _edit),
          IconButton(
              tooltip: 'Sửa nội dung báo giá',
              icon: const Icon(Icons.article_outlined),
              onPressed: _editTerms),
          IconButton(
              tooltip: 'Xuất Word',
              icon: const Icon(Icons.description_outlined),
              onPressed: _word),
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
              color: Color(style.palette.tint.toInt()),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                  'Số ${t['no']} · Ngày lập ${dmyDate(d)} · '
                  '${isFrozen(pr, widget.design) ? 'Đã chốt' : 'Chưa chốt, sẽ chốt khi xuất'}',
                  style: const TextStyle(fontSize: 12.5)),
            );
          }),
          Expanded(
            child: ZoomView(builder: (w) => PdfPreview(
                maxPageWidth: w,
                key: ValueKey(version),
                useActions: false,
                build: (_) => buildPdf(pr, widget.company,
                    design: widget.design, style: style))),
          ),
        ]),
      );
}

// Hộp chọn kiểu trình bày (2 kiểu) và màu (4 màu) cho file PDF
class _StyleSheet extends StatefulWidget {
  final PdfStyle initial;
  const _StyleSheet({required this.initial});
  @override
  State<_StyleSheet> createState() => _StyleSheetState();
}

class _StyleSheetState extends State<_StyleSheet> {
  late PdfStyle cur = widget.initial;

  Widget _layoutCard(PdfLayout l) {
    final on = cur.layout == l;
    final pal = cur.palette;
    final main = Color(pal.main.toInt());
    final modern = l == PdfLayout.modern;
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => cur = cur.copyWith(layout: l)),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: on ? cs.primary : Colors.black26, width: on ? 2.5 : 1),
          ),
          child: Column(children: [
            // hình thu nhỏ của trang giấy
            Container(
              height: 96,
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              color: modern ? Colors.white : Color(pal.bg.toInt()),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (modern)
                  Row(children: [
                    Expanded(child: Container(height: 4, color: main)),
                    const SizedBox(width: 2),
                    Expanded(child: Container(height: 4, color: const Color(0xFF33363B))),
                  ])
                else
                  Container(height: 1.5, color: main),
                const SizedBox(height: 8),
                Container(
                    height: 14,
                    decoration: BoxDecoration(
                        color: modern ? const Color(0xFF33363B) : main)),
                const SizedBox(height: 3),
                Container(height: 7, color: Colors.black12),
                const SizedBox(height: 3),
                Container(height: 7, color: Colors.black12),
                const Spacer(),
                Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: modern ? Color(pal.tint.toInt()) : main,
                    border: modern ? Border.all(color: main) : null,
                    borderRadius: BorderRadius.circular(modern ? 0 : 3),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Text(layoutNames[l]!,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(layoutHints[l]!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5)),
          ]),
        ),
      ),
    );
  }

  Widget _dot(PdfAccent a) {
    final on = cur.accent == a;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: () => setState(() => cur = cur.copyWith(accent: a)),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(palettes[a]!.main.toInt()),
              border: Border.all(
                  color: on ? Colors.black87 : Colors.transparent, width: 3),
            ),
            child: on
                ? const Icon(Icons.check, color: Colors.white)
                : null,
          ),
          const SizedBox(height: 4),
          Text(accentNames[a]!, style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Kiểu trình bày',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _layoutCard(PdfLayout.modern),
              const SizedBox(width: 12),
              _layoutCard(PdfLayout.soft),
            ]),
            const SizedBox(height: 18),
            const Text('Màu sắc',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [for (final a in PdfAccent.values) _dot(a)]),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Navigator.pop(context, cur),
                  child: const Text('Áp dụng')),
            ),
          ]),
        ),
      );
}
