import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'files.dart';
import 'platform/fs.dart';
import 'log_section.dart' show photoFile, photoFileReady;
import 'receipt.dart';
import 'contract.dart';
import 'models.dart';
import 'ui.dart';

const cats = expenseCats;

// Lưu bản sao ảnh biên lai vào thư mục dữ liệu của app, trả về tên file
Future<String> saveReceiptPhoto(XFile src) async {
  final name = 'rc_${DateTime.now().microsecondsSinceEpoch}.jpg';
  await (await photoFile(name)).writeAsBytes(await src.readAsBytes());
  return name;
}

Future<void> deleteReceiptPhoto(String name) async {
  try {
    if (name.isNotEmpty) await (await photoFile(name)).delete();
  } catch (_) {}
}

Widget receiptThumb(String photo, {double size = 44}) => kIsWeb
    ? const SizedBox.shrink()
    : FutureBuilder<File>(
      future: photoFileReady(photo),
      builder: (_, s) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: size,
          height: size,
          child: s.data == null
              ? const SizedBox()
              : fileImage(s.data!,
                  fit: BoxFit.cover,
                  cacheWidth: (size * 3).round(),
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
        ),
      ),
    );

// Xem ảnh biên lai cỡ lớn, phóng to bằng hai ngón tay
void showReceiptPhoto(BuildContext context, String photo) => showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        insetPadding: const EdgeInsets.all(8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: FutureBuilder<File>(
              future: photoFileReady(photo),
              builder: (_, s) => s.data == null
                  ? const SizedBox(height: 120)
                  : InteractiveViewer(
                      maxScale: 5,
                      child: fileImage(s.data!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text('Không tìm thấy ảnh biên lai'))),
                    ),
            ),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Đóng')),
        ]),
      ),
    );

Future<Expense?> editEntry(BuildContext context, Project pr, bool income,
    [Expense? init]) {
  final n = TextEditingController(text: init?.name ?? '');
  final a = TextEditingController(
      text: init == null || init.amount <= 0 ? '' : group(init.amount));
  var date = init == null
      ? DateTime.now()
      : DateTime.fromMillisecondsSinceEpoch(init.date);
  var cat = init?.cat ?? 'Khác';
  var photo = init?.photo ?? '';
  var bad = false;
  // Gợi ý khoản thu theo đợt thanh toán của báo giá (thiết kế và thi công)
  final stages = [...payPlan(pr, true), ...payPlan(pr, false)];
  return showDialog<Expense>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(income ? 'Khoản thu' : 'Khoản chi'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              if (income)
                for (final st in stages)
                  ActionChip(
                      label: Text(
                          '${st.key.startsWith('TK') ? 'TK' : 'TC'} đợt ${st.index + 1}'),
                      onPressed: () {
                        n.text = st.name;
                        a.text = group(st.left > 0 ? st.left : st.amount);
                        setS(() => cat = st.key);
                      })
              else
                for (final k in cats)
                  ChoiceChip(
                      label: Text(k),
                      selected: cat == k,
                      onSelected: (_) => setS(() => cat = k)),
            ]),
            field(n, 'Nội dung'),
            field(a, 'Số tiền (đ)',
                money: true,
                error: bad ? 'Nhập số tiền lớn hơn 0' : null,
                onChanged: (_) {
                  if (bad) setS(() => bad = false);
                }),
            TextButton.icon(
                icon: const Icon(Icons.event),
                label: Text(dmyDate(date)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: c,
                      initialDate: clampDate(date),
                      firstDate: dateFirst,
                      lastDate: dateLast);
                  if (d != null) setS(() => date = d);
                }),
            if (photo.isNotEmpty)
              Row(children: [
                InkWell(
                    onTap: () => showReceiptPhoto(c, photo),
                    child: receiptThumb(photo, size: 64)),
                const SizedBox(width: 12),
                const Expanded(child: Text('Ảnh biên lai (bấm để xem)')),
                IconButton(
                    tooltip: 'Gỡ ảnh',
                    icon: const Icon(Icons.close),
                    onPressed: () => setS(() => photo = '')),
              ])
            else
              Wrap(spacing: 6, children: [
                for (final s in const [
                  (ImageSource.camera, 'Chụp ảnh biên lai', Icons.photo_camera),
                  (ImageSource.gallery, 'Chọn ảnh', Icons.image),
                ])
                  ActionChip(
                      avatar: Icon(s.$3, size: 18),
                      label: Text(s.$2),
                      onPressed: () async {
                        try {
                          final x = await ImagePicker().pickImage(
                              source: s.$1, maxWidth: 2000, imageQuality: 90);
                          if (x == null) return;
                          final n = await saveReceiptPhoto(x);
                          setS(() => photo = n);
                        } catch (_) {}
                      }),
              ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () {
                if (pm(a.text) <= 0) {
                  setS(() => bad = true);
                  return;
                }
                Navigator.pop(
                  c,
                  Expense(
                      n.text.trim().isEmpty
                          ? (income ? 'Thu tiền' : cat)
                          : n.text.trim(),
                      pm(a.text),
                      date.millisecondsSinceEpoch,
                      cat,
                      photo));
              },
              child: const Text('Lưu')),
        ],
      ),
    ),
  );
}

// Hộp thoại đặt dự toán chi theo nhóm; trả về null nếu huỷ
Future<Map<String, double>?> showBudgetDialog(BuildContext context, Project pr) {
  final ctl = {
    for (final k in cats)
      k: TextEditingController(
          text: (pr.budget[k] ?? 0) > 0 ? group(pr.budget[k]!) : '')
  };
  return showDialog<Map<String, double>>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Dự toán chi'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'Đặt số tiền dự kiến chi cho từng nhóm, để trống nếu không theo dõi. '
              'App cảnh báo khi đã chi từ 80% và khi vượt dự toán.',
              style: TextStyle(fontSize: 13)),
          for (final k in cats) field(ctl[k]!, '$k (đ)', money: true),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
        FilledButton(
            onPressed: () => Navigator.pop(c, {
                  for (final k in cats)
                    if (pm(ctl[k]!.text) > 0) k: pm(ctl[k]!.text)
                }),
            child: const Text('Lưu')),
      ],
    ),
  );
}

// Báo ngay khi một khoản chi làm nhóm vượt hoặc gần chạm dự toán
void _budgetAlert(BuildContext context, Project pr, String cat, BudgetLevel before) {
  if (!context.mounted) return;
  final after = pr.budgetLevelOf(cat);
  String? msg;
  var color = Colors.orange.shade800;
  if (after == BudgetLevel.over) {
    msg = 'Vượt dự toán $cat: ${money(pr.spentIn(cat) - (pr.budget[cat] ?? 0))}';
    color = Colors.red.shade700;
  } else if (after == BudgetLevel.warn && before == BudgetLevel.ok) {
    final pct = (pr.spentIn(cat) / (pr.budget[cat] ?? 1) * 100).round();
    msg = 'Đã chi $pct% dự toán $cat';
  }
  if (msg == null) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
}

class MoneySection extends StatelessWidget {
  final Project pr;
  final VoidCallback changed;
  const MoneySection({super.key, required this.pr, required this.changed});

  // Chụp biên lai: đọc chữ trên máy, điền sẵn, người dùng kiểm tra rồi bấm Lưu
  Future<void> _scan(BuildContext context, ImageSource src) async {
    try {
      final x = await ImagePicker()
          .pickImage(source: src, maxWidth: 2000, imageQuality: 90);
      if (x == null) return;
      final photo = await saveReceiptPhoto(x);
      // Đọc chữ tự động chỉ có trên điện thoại; trên web người dùng nhập tay
      final text =
          kIsWeb ? '' : await native.invokeMethod<String>('ocr', {'path': x.path});
      if (!context.mounted) return;
      final r = parseReceipt(text ?? '');
      final income = await showDialog<bool>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Ghi biên lai vào'),
          children: [
            for (final v in [r.income, !r.income])
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, v),
                  child: Text(
                      '${v ? 'Khoản thu' : 'Khoản chi'}${v == r.income ? ' (đề xuất)' : ''}')),
          ],
        ),
      );
      if (income == null || !context.mounted) {
        await deleteReceiptPhoto(photo);
        return;
      }
      if (r.amount == 0) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Không đọc được số tiền, hãy nhập tay')));
      }
      final e = await editEntry(
          context,
          pr,
          income,
          Expense(r.note, r.amount,
              (r.date ?? DateTime.now()).millisecondsSinceEpoch, 'Khác', photo));
      if (e == null) {
        await deleteReceiptPhoto(photo);
        return;
      }
      // Gỡ ảnh trong hộp thoại thì xoá file, tránh tồn ảnh không ai dùng
      if (e.photo != photo) await deleteReceiptPhoto(photo);
      final before = pr.budgetLevelOf(e.cat);
      (income ? pr.receipts : pr.expenses).add(e);
      changed();
      if (!income && context.mounted) _budgetAlert(context, pr, e.cat, before);
    } on PlatformException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Không đọc được biên lai: ${e.message}')));
      }
    }
  }

  List<Widget> _list(BuildContext context, List<Expense> list, bool income) => [
        sectionTitle(context, income ? 'Thu tiền khách' : 'Chi phí',
            action: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
                onPressed: () async {
                  final r = await editEntry(context, pr, income);
                  if (r != null) {
                    final before = pr.budgetLevelOf(r.cat);
                    list.add(r);
                    changed();
                    if (!income && context.mounted) {
                      _budgetAlert(context, pr, r.cat, before);
                    }
                  }
                })),
        for (var i = 0; i < list.length; i++)
          Dismissible(
            key: ObjectKey(list[i]),
            background: Container(color: Colors.red.shade200),
            onDismissed: (_) => removeWithUndo(context, list, i, changed),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: list[i].photo.isEmpty
                  ? null
                  : InkWell(
                      onTap: () => showReceiptPhoto(context, list[i].photo),
                      child: receiptThumb(list[i].photo)),
              title: Text(list[i].name),
              subtitle: Text(
                  '${dmyDate(DateTime.fromMillisecondsSinceEpoch(list[i].date))}'
                  '${income ? '' : ' · ${list[i].cat}'}'),
              trailing: Text(money(list[i].amount)),
              onTap: () async {
                final r = await editEntry(context, pr, income, list[i]);
                if (r != null) {
                  final before = pr.budgetLevelOf(r.cat);
                  list[i] = r;
                  changed();
                  if (!income && context.mounted) {
                    _budgetAlert(context, pr, r.cat, before);
                  }
                }
              },
            ),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final got = pr.receipts.fold(0.0, (a, e) => a + e.amount);
    final gotBuild = paidTotal(pr, false);
    final gotDesign = paidTotal(pr, true);
    final cash = got - pr.spent;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sectionTitle(context, 'Dòng tiền',
          action: TextButton.icon(
              icon: const Icon(Icons.savings_outlined),
              label: const Text('Dự toán chi'),
              onPressed: () async {
                final r = await showBudgetDialog(context, pr);
                if (r != null) {
                  pr.budget = r;
                  changed();
                }
              })),
      if (pr.overBudget.isNotEmpty)
        Card(
          color: Colors.red.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
                'Vượt dự toán chi: ${pr.overBudget.entries.map((e) => '${e.key} (+${money(e.value)})').join(', ')}',
                style: TextStyle(
                    color: Colors.red.shade800, fontWeight: FontWeight.bold)),
          ),
        ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            // Khối Thiết kế chỉ hiện khi dự án có giá trị thiết kế hoặc đã thu tiền thiết kế
            if (gotDesign > 0 || pr.designPayable > 0) ...[
              moneyRowTint('Giá trị thiết kế', money(pr.designPayable)),
              moneyRow('Đã thu', money(gotDesign)),
              moneyRow('Còn phải thu', money(receivableOf(pr, true))),
              const SizedBox(height: 6),
            ],
            moneyRowTint('Giá trị thi công', money(pr.buildPayable)),
            moneyRow('Đã thu', money(gotBuild)),
            moneyRow('Còn phải thu', money(receivableOf(pr, false))),
            const SizedBox(height: 6),
            moneyRowTint('Đã chi', money(pr.spent)),
            for (final k in cats)
              if (pr.expenses.any((e) => e.cat == k) || (pr.budget[k] ?? 0) > 0)
                moneyRow(
                    '   $k',
                    (pr.budget[k] ?? 0) > 0
                        ? '${money(pr.spentIn(k))} / ${money(pr.budget[k]!)}'
                        : money(pr.spentIn(k)),
                    color: switch (pr.budgetLevelOf(k)) {
                      BudgetLevel.over => Colors.red,
                      BudgetLevel.warn => Colors.orange.shade800,
                      _ => null,
                    }),
            const Divider(),
            moneyRow(cash < 0 ? 'Đang âm vốn' : 'Đang dư', money(cash),
                bold: true, color: cash < 0 ? Colors.red : null),
          ]),
        ),
      ),
      if (!kIsWeb) Wrap(spacing: 6, children: [
        ActionChip(
            avatar: const Icon(Icons.receipt_long),
            label: const Text('Chụp biên lai'),
            onPressed: () => _scan(context, ImageSource.camera)),
        ActionChip(
            avatar: const Icon(Icons.image),
            label: const Text('Ảnh biên lai có sẵn'),
            onPressed: () => _scan(context, ImageSource.gallery)),
      ]),
      ..._list(context, pr.receipts, true),
      ..._list(context, pr.expenses, false),
    ]);
  }
}
