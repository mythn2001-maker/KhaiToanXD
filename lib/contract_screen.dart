import 'layout.dart';
import 'zoom_view.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' show PdfColor;
import 'package:printing/printing.dart';
import 'config.dart';
import 'contract.dart';
import 'contract_pdf.dart';
import 'docx_export.dart';
import 'files.dart';
import 'models.dart';
import 'money_section.dart';
import 'pdf_style.dart';
import 'quote_terms.dart';
import 'ui.dart';

// Mục "Hợp đồng" của công trình: hai tab Thiết kế và Thi công.
// Hợp đồng lấy giá trị, đợt thanh toán và nội dung gói từ báo giá, nên số liệu hai văn bản luôn khớp.
class ContractScreen extends StatelessWidget {
  final Project project;
  final Company company;
  final VoidCallback onSave;
  const ContractScreen(
      {super.key,
      required this.project,
      required this.company,
      required this.onSave});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text('Hợp đồng · ${project.title}',
                overflow: TextOverflow.ellipsis),
            bottom: const TabBar(
                tabs: [Tab(text: 'Thiết kế'), Tab(text: 'Thi công')]),
          ),
          body: TabBarView(children: [
            _ContractTab(
                project: project, company: company, design: true, onSave: onSave),
            _ContractTab(
                project: project,
                company: company,
                design: false,
                onSave: onSave),
          ]),
        ),
      );
}

class _ContractTab extends StatefulWidget {
  final Project project;
  final Company company;
  final bool design;
  final VoidCallback onSave;
  const _ContractTab(
      {required this.project,
      required this.company,
      required this.design,
      required this.onSave});
  @override
  State<_ContractTab> createState() => _ContractTabState();
}

class _ContractTabState extends State<_ContractTab> {
  Project get pr => widget.project;
  bool get design => widget.design;

  void _changed() {
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    if (mounted) setState(() {});
  }

  // ── Thông tin chủ đầu tư và công trình ──
  Future<void> _editParties() async {
    final name = TextEditingController(text: pr.customer);
    final idNo = TextEditingController(text: pr.idNo);
    final idDate = TextEditingController(text: pr.idDate);
    final idPlace = TextEditingController(text: pr.idPlace);
    final home = TextEditingController(text: pr.homeAddr);
    final phone = TextEditingController(text: pr.phone);
    final mail = TextEditingController(text: pr.email);
    final addr = TextEditingController(text: pr.address);
    final scale = TextEditingController(text: pr.scale);
    final permit = TextEditingController(text: pr.permit);
    var kind = pr.kind;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Thông tin hợp đồng'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Chủ đầu tư (Bên A)',
                      style: Theme.of(d).textTheme.titleSmall)),
              field(name, 'Họ tên hoặc tên tổ chức'),
              field(idNo, 'CCCD / MST'),
              field(idDate, 'Ngày cấp'),
              field(idPlace, 'Nơi cấp'),
              field(home, 'Địa chỉ thường trú'),
              field(phone, 'Điện thoại', number: true),
              field(mail, 'Email'),
              const SizedBox(height: 14),
              Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Công trình',
                      style: Theme.of(d).textTheme.titleSmall)),
              field(addr, 'Địa điểm xây dựng'),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, children: [
                  for (final k in contractKinds)
                    ChoiceChip(
                        label: Text(k),
                        selected: kind == k,
                        onSelected: (v) => setS(() => kind = v ? k : '')),
                ]),
              ),
              field(scale, 'Quy mô (ví dụ: 1 trệt, 2 lầu, sân thượng)'),
              field(permit, 'Số giấy phép xây dựng (nếu có)'),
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
    pr.customer = name.text.trim();
    pr.idNo = idNo.text.trim();
    pr.idDate = idDate.text.trim();
    pr.idPlace = idPlace.text.trim();
    pr.homeAddr = home.text.trim();
    pr.phone = phone.text.trim();
    pr.email = mail.text.trim();
    pr.address = addr.text.trim();
    pr.scale = scale.text.trim();
    pr.permit = permit.text.trim();
    pr.kind = kind;
    _changed();
  }

  // ── Số hợp đồng, ngày ký, thời gian, bảo hành ──
  Future<void> _editTerms() async {
    final c = contractOf(pr, design);
    final no = TextEditingController(text: c['no']);
    final place = TextEditingController(text: c['place']);
    final days = TextEditingController(text: c['days']);
    final ws = TextEditingController(text: c['wStruct']);
    final wf = TextEditingController(text: c['wFinish']);
    var date = DateTime.tryParse(c['date']!) ?? DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: const Text('Số, ngày và điều khoản'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              field(no, 'Số hợp đồng'),
              TextButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text('Ngày ký: ${dmyDate(date)}'),
                  onPressed: () async {
                    final x = await showDatePicker(
                        context: d,
                        initialDate: clampDate(date),
                        firstDate: dateFirst,
                        lastDate: dateLast);
                    if (x != null) setS(() => date = x);
                  }),
              field(place, 'Nơi ký (địa điểm)'),
              field(days,
                  design ? 'Thời gian thiết kế (ngày làm việc)' : 'Thời gian thi công (ngày làm việc)',
                  number: true),
              if (!design) ...[
                field(ws, 'Bảo hành kết cấu (tháng)', number: true),
                field(wf, 'Bảo hành chống thấm, hoàn thiện (tháng)', number: true),
              ],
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
    saveContract(pr, design, {
      'no': no.text.trim().isEmpty ? c['no']! : no.text.trim(),
      'date':
          '${date.year}-${two(date.month)}-${two(date.day)}',
      'place': place.text.trim(),
      'days': days.text.trim(),
      'wStruct': ws.text.trim().isEmpty ? c['wStruct']! : ws.text.trim(),
      'wFinish': wf.text.trim().isEmpty ? c['wFinish']! : wf.text.trim(),
    });
    _changed();
  }

  // ── Đợt thanh toán: sửa theo ý chủ đầu tư, dùng chung cho báo giá và hợp đồng ──
  Future<void> _editPays() async {
    final cur = parsePaymentsOf(pr, design);
    final names = [for (final e in cur) TextEditingController(text: e.key)];
    final pcts = [for (final e in cur) TextEditingController(text: fmt(e.value))];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(builder: (d, setS) {
        final sum = pcts.fold(0.0, (a, c) => a + p(c.text));
        final good = (sum - 100).abs() < 0.001;
        return AlertDialog(
          title: const Text('Đợt thanh toán'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    'Đổi ở đây thì báo giá và hợp đồng cùng đổi. Tổng các đợt cần bằng 100%.',
                    style: TextStyle(fontSize: 13)),
                for (var i = 0; i < names.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: names[i],
                          minLines: 1,
                          maxLines: 3,
                          decoration: InputDecoration(
                              labelText: 'Đợt ${i + 1}',
                              border: const OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 64,
                        child: TextField(
                          controller: pcts[i],
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setS(() {}),
                          decoration: const InputDecoration(
                              labelText: '%', border: OutlineInputBorder()),
                        ),
                      ),
                      IconButton(
                          tooltip: 'Xoá đợt',
                          icon: const Icon(Icons.close),
                          onPressed: names.length <= 1
                              ? null
                              : () => setS(() {
                                    names.removeAt(i);
                                    pcts.removeAt(i);
                                  })),
                    ]),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Thêm đợt'),
                      onPressed: () => setS(() {
                            names.add(TextEditingController());
                            pcts.add(TextEditingController());
                          })),
                ),
                Text('Tổng: ${fmt(sum)}%',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: good ? Colors.green.shade700 : Colors.red)),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
            FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Lưu')),
          ],
        );
      }),
    );
    if (ok != true) return;
    final list = <MapEntry<String, double>>[
      for (var i = 0; i < names.length; i++)
        if (names[i].text.trim().isNotEmpty)
          MapEntry(names[i].text.trim(), p(pcts[i].text))
    ];
    setPayments(pr, design, payText(list));
    _changed();
  }

  // ── Hạn thu của một đợt (nhắc việc dùng hạn này) ──
  // Chọn ngày cụ thể, hoặc gắn với một giai đoạn tiến độ: hạn thu là ngày kết thúc giai đoạn
  // và tự đổi theo khi bạn dời giai đoạn trong màn hình Tiến độ.
  Future<void> _due(PayStage s) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.event),
              title: const Text('Chọn ngày cụ thể'),
              onTap: () => Navigator.pop(c, 'date')),
          if (pr.stages.isNotEmpty)
            ListTile(
                leading: const Icon(Icons.timeline),
                title: const Text('Gắn với giai đoạn tiến độ'),
                subtitle: const Text('Hạn thu là ngày kết thúc giai đoạn'),
                onTap: () => Navigator.pop(c, 'stage')),
          if (s.due.isNotEmpty || s.link.isNotEmpty)
            ListTile(
                leading: const Icon(Icons.event_busy),
                title: const Text('Bỏ hạn thu'),
                onTap: () => Navigator.pop(c, 'clear')),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'clear') {
      _clearDue(s);
    } else if (choice == 'date') {
      final now = DateTime.now();
      final x = await showDatePicker(
          context: context,
          helpText: 'Hạn thu đợt ${s.index + 1}',
          initialDate: clampDate(s.dueDate ?? now.add(const Duration(days: 7))),
          firstDate: dateFirst,
          lastDate: dateLast);
      if (x == null) return;
      setDue(pr, s.key, x);
      _changed();
    } else if (choice == 'stage') {
      final name = await showDialog<String>(
        context: context,
        builder: (d) => SimpleDialog(
          title: Text('Đợt ${s.index + 1} theo giai đoạn nào?'),
          children: [
            for (final g in pr.stages)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(d, g.name),
                child: Text(
                    '${g.name} · ${g.end > 0 ? 'kết thúc ${dmyDate(DateTime.fromMillisecondsSinceEpoch(g.end))}' : 'chưa có ngày'}'),
              ),
          ],
        ),
      );
      if (name == null) return;
      setLink(pr, s.key, name);
      _changed();
    }
  }

  void _clearDue(PayStage s) {
    if (s.due.isEmpty && s.link.isEmpty) return;
    setDue(pr, s.key, null);
    _changed();
  }

  // ── Ghi thu tiền cho một đợt ──
  Future<void> _collect(PayStage s) async {
    final r = await editEntry(context, pr, true,
        Expense(s.name, s.left > 0 ? s.left : s.amount,
            DateTime.now().millisecondsSinceEpoch, s.key));
    if (r == null) return;
    pr.receipts.add(r);
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final co = widget.company;
    final t = termsOf(pr, design);
    final total = design ? pr.designPayable : pr.buildPayable;
    final plan = payPlan(pr, design);
    final got = paidTotal(pr, design);
    final miss = missingInfo(pr, co, design);
    final c = contractOf(pr, design);
    final sum = paySumOf(t['pay'] ?? '');
    return adaptiveList(context, const EdgeInsets.all(16), [
      Side(Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                'Theo báo giá số ${t['no']} (${isFrozen(pr, design) ? 'đã chốt' : 'chưa chốt'})',
                style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 6),
            moneyRow('Giá trị hợp đồng', money(total), bold: true),
            moneyRow('Đã thu', money(got)),
            moneyRow('Còn phải thu', money(receivableOf(pr, design))),
            if (total > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(
                    value: (got / total).clamp(0.0, 1.0),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
      )),
      if (miss.isNotEmpty)
        Side(Card(
          color: Colors.amber.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Còn thiếu để in hợp đồng đầy đủ:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              for (final m in miss) Text('• $m'),
              const SizedBox(height: 4),
              const Text(
                  'Thông tin công ty (MST, người đại diện, ngân hàng) nhập ở biểu tượng Thông tin công ty ngoài màn hình chính. Chỗ thiếu sẽ in dấu chấm để điền tay.',
                  style: TextStyle(fontSize: 12.5)),
            ]),
          ),
        )),
      sectionTitle(context, 'Các bên và công trình',
          action: TextButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Sửa'),
              onPressed: _editParties)),
      Text('Chủ đầu tư: ${pr.customer.isEmpty ? 'chưa nhập' : pr.customer}\n'
          'Địa điểm: ${pr.address.isEmpty ? 'chưa nhập' : pr.address}\n'
          'Loại công trình: ${pr.kind.isEmpty ? 'chưa chọn' : pr.kind}'),
      sectionTitle(context, 'Số, ngày và điều khoản',
          action: TextButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Sửa'),
              onPressed: _editTerms)),
      Text('Số ${c['no']} · ngày ${dmy(c['date']!)}'
          '${c['days']!.isEmpty ? '' : ' · ${c['days']} ngày'}'
          '${design ? '' : ' · bảo hành ${c['wStruct']}/${c['wFinish']} tháng'}'),
      sectionTitle(context, 'Đợt thanh toán và thu tiền',
          action: TextButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Sửa đợt'),
              onPressed: _editPays)),
      if ((sum - 100).abs() > 0.001)
        Text('Tổng các đợt đang là ${fmt(sum)}%, cần bằng 100%.',
            style: TextStyle(color: Colors.red.shade700)),
      if (plan.isEmpty) const Text('Chưa có đợt thanh toán.'),
      for (final s in plan)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(child: Text('${s.index + 1}')),
          title: Text(s.name),
          subtitle: Text(
            '${fmt(s.pct)}% · ${money(s.amount)}'
            '${s.paid > 0 ? ' · đã thu ${money(s.paid)}' : ''}'
            '${s.due.isEmpty ? '' : ' · hạn ${dmy(s.due)}${s.overdue(DateTime.now()) ? ' (quá hạn)' : ''}'}'
            '${s.link.isEmpty ? '' : (s.due.isEmpty ? ' · gắn "${s.link}", giai đoạn chưa có ngày' : ' · theo "${s.link}"')}',
            style: s.overdue(DateTime.now())
                ? TextStyle(color: Colors.red.shade700)
                : null,
          ),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
                tooltip: s.due.isEmpty ? 'Đặt hạn thu' : 'Đổi hạn thu',
                icon: Icon(s.due.isEmpty ? Icons.event_available : Icons.event,
                    color: s.overdue(DateTime.now()) ? Colors.red : null),
                onPressed: () => _due(s)),
            s.done
                ? Icon(Icons.check_circle, color: Colors.green.shade700)
                : Text('Còn ${money(s.left)}',
                    style: TextStyle(
                        color: Colors.orange.shade900,
                        fontWeight: FontWeight.bold)),
          ]),
          onTap: () => _collect(s),
          onLongPress: () => _clearDue(s),
        ),
      const Text('Chạm vào một đợt để ghi tiền đã thu, biểu tượng lịch để đặt hạn thu (chọn ngày hoặc gắn với giai đoạn tiến độ, app sẽ nhắc nếu bật Nhắc việc), nhấn giữ để xoá hạn. Khoản thu cũng hiện trong Quản lý, mục Dòng tiền.',
          style: TextStyle(fontSize: 12.5)),
      const SizedBox(height: 16),
      FilledButton.icon(
        icon: const Icon(Icons.picture_as_pdf),
        label: const Text('Xem và xuất PDF hợp đồng'),
        onPressed: () async {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => ContractPreviewScreen(
                      project: pr,
                      company: co,
                      design: design,
                      onSave: widget.onSave)));
          if (mounted) setState(() {});
        },
      ),
    ]);
  }
}

// Đợt thanh toán hiện hành của một loại, dạng danh sách (tên, %)
List<MapEntry<String, double>> parsePaymentsOf(Project pr, bool design) =>
    parsePayments(termsOf(pr, design)['pay'] ?? '');

class ContractPreviewScreen extends StatefulWidget {
  final Project project;
  final Company company;
  final bool design;
  final VoidCallback onSave;
  const ContractPreviewScreen(
      {super.key,
      required this.project,
      required this.company,
      required this.design,
      required this.onSave});
  @override
  State<ContractPreviewScreen> createState() => _PreviewState();
}

class _PreviewState extends State<ContractPreviewScreen> {
  var version = 0;
  Project get pr => widget.project;
  bool get design => widget.design;

  Future<void> _export() async {
    freezeContract(pr, design); // chốt số và ngày hợp đồng khi xuất
    widget.onSave();
    setState(() {});
    final bytes =
        await buildContractPdf(pr, widget.company, design: design);
    if (!mounted) return;
    final kind = design ? 'thiết kế' : 'thi công';
    await saveOrShare(context, bytes,
        fileName('Hợp đồng $kind - ${pr.title}', 'pdf'), 'application/pdf');
  }

  // Xuất Word (.docx) để chỉnh sửa tiếp: cùng nội dung với bản PDF
  Future<void> _exportDocx() async {
    freezeContract(pr, design);
    widget.onSave();
    setState(() {});
    String hex(PdfColor c) =>
        (c.toInt() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    final st = pdfStyle;
    List<int>? logo;
    if (widget.company.logo.isNotEmpty) {
      try {
        logo = base64Decode(widget.company.logo);
      } catch (_) {}
    }
    final bytes = buildDocx(buildContract(pr, widget.company, design),
        accent: st.modern ? '33363B' : hex(st.palette.deep),
        company: widget.company.name,
        logo: logo);
    if (!mounted) return;
    final kind = design ? 'thiết kế' : 'thi công';
    await saveOrShare(context, bytes,
        fileName('Hợp đồng $kind - ${pr.title}', 'docx'), docxMime);
  }

  Future<void> _reissue() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Lập lại hợp đồng?'),
        content: const Text(
            'Hợp đồng sẽ lấy số và ngày của hôm nay. Thông tin số, ngày, thời gian, bảo hành đã sửa sẽ về mặc định.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Lập lại')),
        ],
      ),
    );
    if (ok != true) return;
    reissueContract(pr, design);
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    setState(() => version++);
  }

  @override
  Widget build(BuildContext context) {
    final c = contractOf(pr, design);
    return Scaffold(
      appBar: AppBar(title: const Text('Xem hợp đồng'), actions: [
        IconButton(
            tooltip: 'Lập lại hợp đồng',
            icon: const Icon(Icons.restart_alt),
            onPressed: _reissue),
        IconButton(
            tooltip: 'Xuất file Word (.docx)',
            icon: const Icon(Icons.description_outlined),
            onPressed: _exportDocx),
        IconButton(
            tooltip: 'Lưu / Chia sẻ PDF',
            icon: const Icon(Icons.ios_share),
            onPressed: _export),
      ]),
      body: Column(children: [
        Container(
          width: double.infinity,
          color: Color(pdfStyle.palette.tint.toInt()),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
              'Số ${c['no']} · Ngày ${dmy(c['date']!)} · '
              '${contractFrozen(pr, design) ? 'Đã chốt' : 'Chưa chốt, sẽ chốt khi xuất'}',
              style: const TextStyle(fontSize: 12.5)),
        ),
        Expanded(
          child: ZoomView(builder: (w) => PdfPreview(
                maxPageWidth: w,
              key: ValueKey(version),
              useActions: false,
              build: (_) =>
                  buildContractPdf(pr, widget.company, design: design))),
        ),
      ]),
    );
  }
}
