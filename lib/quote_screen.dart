import 'layout.dart';
import 'package:flutter/material.dart';
import 'settings_store.dart';
import 'config.dart';
import 'models.dart';
import 'ui.dart';
import 'item_dialog.dart';
import 'quick_dialog.dart';
import 'preview_screen.dart';
import 'design_services_screen.dart';

class QuoteScreen extends StatefulWidget {
  final Project project;
  final bool design; // true: báo giá thiết kế, false: báo giá thi công
  final Company company;
  final VoidCallback onSave;
  const QuoteScreen({
    super.key,
    required this.project,
    required this.design,
    required this.company,
    required this.onSave,
  });
  @override
  State<QuoteScreen> createState() => _QuoteState();
}

class _QuoteState extends State<QuoteScreen> {
  Project get pr => widget.project;
  List<Item> get items => widget.design ? pr.designItems : pr.items;
  bool get design => widget.design;
  late final priceCtl =
      TextEditingController(text: group(design ? pr.designPrice : pr.buildPrice));

  QuoteOpt get opt => design ? pr.dopt : pr.bopt;
  String _discText() =>
      opt.disc == 0 ? '' : (opt.byPct ? fmt(opt.disc) : group(opt.disc));
  late final discCtl = TextEditingController(text: _discText());
  late final vatCtl =
      TextEditingController(text: opt.vat == 0 ? '' : fmt(opt.vat));

  // Đọc lại ô chiết khấu và VAT rồi tính lại
  void _opt() {
    opt.disc = opt.byPct ? p(discCtl.text) : pm(discCtl.text);
    opt.vat = p(vatCtl.text);
    _changed();
  }

  void _discMode(bool byPct) {
    opt.byPct = byPct;
    opt.disc = 0;
    discCtl.text = '';
    _changed();
  }

  void _changed() {
    if (design) {
      pr.designPrice = pm(priceCtl.text);
    } else {
      pr.buildPrice = pm(priceCtl.text);
    }
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    if (mounted) setState(() {});
  }

  void _pick(String pack, String level) {
    pr.pack = pack;
    pr.level = level;
    pr.packs = Map.of(cfg.packs);
    if (pack == 'Trọn gói') {
      pr.packs[pack] = cfg.packs[pack]! + cfg.levels[level]!;
    }
    priceCtl.text = group(pr.packs[pack]!);
    _changed();
  }

  // Có ít nhất một dịch vụ thiết kế đang bật: báo giá tính theo dịch vụ, không theo loại
  bool get _svcOn => pr.activeServices.isNotEmpty;
  bool _typeOn(String t) => !_svcOn && pr.dtype == t;

  void _type(String t) {
    pr.dtype = t;
    priceCtl.text = group(typePrice(t));
    _changed();
  }

  // Bật/tắt một loại thiết kế: bật loại này thì loại kia tắt và các dịch vụ thiết kế tắt theo.
  // Khi chưa dùng dịch vụ, không được tắt hết cả hai loại.
  void _toggleType(String t, bool on) {
    if (!on) {
      if (_typeOn(t)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
              content: Text(
                  'Phải chọn một loại thiết kế. Bật loại còn lại để đổi, hoặc dùng Dịch vụ thiết kế.')));
      }
      return;
    }
    if (_svcOn) {
      for (final e in pr.dsvc) {
        e.on = false;
      }
    }
    _type(t);
  }

  Future<void> _editType(String t) async {
    final price = TextEditingController(text: group(typePrice(t)));
    final body = TextEditingController(text: cfg.text['$t - nội dung']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Sửa $t'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            field(price, 'Đơn giá (đ/m²)', money: true),
            const SizedBox(height: 10),
            TextField(
                controller: body,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                    labelText: 'Nội dung công việc (mỗi dòng một mục)')),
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
    cfg.text['$t - đơn giá'] = '${pm(price.text).round()}';
    cfg.text['$t - nội dung'] = body.text.trim();
    try {
      await saveConfigNow();
    } catch (_) {}
    if (!mounted) return;
    if (_typeOn(t)) {
      _type(t);
    } else {
      setState(() {});
    }
  }

  Future<void> _services() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                DesignServicesScreen(project: pr, onSave: widget.onSave)));
    if (mounted) setState(() {});
  }

  // Sao chép hạng mục diện tích qua lại giữa báo giá thiết kế và báo giá thi công
  Future<void> _copyFromOther() async {
    final src = design ? pr.items : pr.designItems;
    final from = design ? 'báo giá thi công' : 'báo giá thiết kế';
    final msg = ScaffoldMessenger.of(context);
    if (src.isEmpty) {
      msg
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Chưa có hạng mục nào trong $from để sao chép.')));
      return;
    }
    final on = List<bool>.filled(src.length, true);
    final res = await showDialog<({List<Item> picked, bool replace})>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) {
          List<Item> picked() => [
                for (var i = 0; i < src.length; i++)
                  if (on[i]) Item.fromJson(src[i].toJson())
              ];
          final n = on.where((e) => e).length;
          return AlertDialog(
            title: Text('Sao chép từ $from'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView(shrinkWrap: true, children: [
                for (var i = 0; i < src.length; i++)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: on[i],
                    onChanged: (v) => setS(() => on[i] = v ?? false),
                    title: Text(src[i].name),
                    subtitle: Text(
                        '${src[i].dims} × hệ số ${fmt(src[i].k)} = ${src[i].area.toStringAsFixed(2)} m²'),
                  ),
              ]),
            ),
            actionsOverflowAlignment: OverflowBarAlignment.end,
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(d),
                  child: const Text('Huỷ')),
              if (items.isNotEmpty)
                TextButton(
                    onPressed: n == 0
                        ? null
                        : () => Navigator.pop(
                            d, (picked: picked(), replace: true)),
                    child: const Text('Thay thế')),
              FilledButton(
                  onPressed: n == 0
                      ? null
                      : () => Navigator.pop(
                          d, (picked: picked(), replace: false)),
                  child: Text('Thêm vào ($n)')),
            ],
          );
        },
      ),
    );
    if (res == null || res.picked.isEmpty || !mounted) return;
    final before = [...items];
    if (res.replace) items.clear();
    items.addAll(res.picked);
    _changed();
    msg
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar( showCloseIcon: true, persist: false, duration: const Duration(seconds: 5),
        content: Text(
            'Đã ${res.replace ? 'thay bằng' : 'thêm'} ${res.picked.length} hạng mục.'),
        action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () {
              items
                ..clear()
                ..addAll(before);
              _changed();
            }),
      ));
  }

  Future<void> _preview() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => PreviewScreen(
                project: pr,
                company: widget.company,
                design: design,
                onSave: widget.onSave)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totals = design ? pr.designTotals : pr.buildTotals;
    return Scaffold(
      appBar: AppBar(
        title: Text(
            '${design ? "Báo giá thiết kế" : "Báo giá thi công"} · ${pr.title}',
            overflow: TextOverflow.ellipsis),
      ),
      bottomNavigationBar: Material(
        color: Colors.white,
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(children: [
            Expanded(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(totals.rounded ? 'Giá trị hợp đồng (Làm tròn)' : 'Tổng cộng',
                        style: const TextStyle(fontSize: 12)),
                    Text(money(totals.total),
                        style: const TextStyle(
                            fontSize: 19,
                            color: brand,
                            fontWeight: FontWeight.w800)),
                  ]),
            ),
            FilledButton.icon(
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Xuất báo giá'),
                onPressed: _preview),
          ]),
        ),
      ),
      body: adaptiveList(context, const EdgeInsets.all(14), [
        panel([
        sectionTitle(context, 'Diện tích',
            action: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                  tooltip: design
                      ? 'Sao chép hạng mục từ báo giá thi công'
                      : 'Sao chép hạng mục từ báo giá thiết kế',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy_all),
                  onPressed: _copyFromOther),
              TextButton.icon(
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Tạo nhanh'),
                  onPressed: () async {
                    final r = await showQuickDialog(context);
                    if (r != null && r.isNotEmpty) {
                      items.addAll(r);
                      _changed();
                    }
                  }),
              TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm'),
                  onPressed: () async {
                    final r = await showItemDialog(context);
                    if (r != null) {
                      items.add(r);
                      _changed();
                    }
                  }),
            ])),
        if (items.isEmpty)
          const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Chưa có hạng mục. Bấm "Thêm" để nhập.')),
        if (items.length > 1)
          const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('Nhấn giữ một dòng rồi kéo lên/xuống để sắp xếp thứ tự.',
                  style: TextStyle(fontSize: 12, color: Colors.black54))),
        // Nhấn giữ để kéo đổi thứ tự; vuốt ngang để xoá (có hoàn tác)
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: items.length,
          // onReorderItem: chỉ số đích đã trừ sẵn phần tử bị nhấc ra; reorderList nhận chỉ số theo quy ước cũ nên cộng lại 1 khi kéo xuống
          onReorderItem: (from, to) {
            reorderList(items, from, to > from ? to + 1 : to);
            _changed();
          },
          proxyDecorator: (child, index, animation) => Material(
              elevation: 6,
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              child: child),
          itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
            key: ObjectKey(items[i]),
            index: i,
            child: Dismissible(
              key: ValueKey('del-${identityHashCode(items[i])}'),
              background: Container(color: Colors.red.shade200),
              onDismissed: (_) {
                removeWithUndo(context, items, i, _changed);
              },
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(items[i].name),
                subtitle: Text('${items[i].dims} × hệ số ${fmt(items[i].k)}'),
                trailing: Text('${items[i].area.toStringAsFixed(2)} m²',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () async {
                  final r = await showItemDialog(context, items[i]);
                  if (r != null) {
                    items[i] = r;
                    _changed();
                  }
                },
              ),
            ),
          ),
        ),
        ]),
        if (design)
          panel([
            sectionTitle(context, 'Loại thiết kế'),
            Row(children: [
              for (final t in designTypes)
                Expanded(
                    child: Padding(
                  padding: EdgeInsets.only(
                      right: t == designTypes.last ? 0 : 8),
                  child: TypeTile(
                      title: t,
                      price: '${money(typePrice(t))}/m²',
                      selected: _typeOn(t),
                      onTap: () => _toggleType(t, !_typeOn(t)),
                      onEdit: () => _editType(t)),
                )),
            ]),
            if (!_svcOn && pr.dtype.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 2),
                child: Text(
                    (cfg.text['${pr.dtype} - nội dung'] ?? '')
                        .split('\n')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .join(' · '),
                    style:
                        const TextStyle(fontSize: 12, color: Colors.black54)),
              ),
          ]),
        if (!design)
          panel([
          sectionTitle(context, 'Gói thi công'),
          Wrap(spacing: 6, children: [
            for (final k in cfg.packs.keys)
              ChoiceChip(
                  label: Text(k),
                  selected: pr.pack == k,
                  onSelected: (_) => _pick(k, pr.level)),
          ]),
          if (pr.pack == 'Trọn gói')
            Wrap(spacing: 6, children: [
              for (final k in cfg.levels.keys)
                ChoiceChip(
                    label: Text(k),
                    selected: pr.level == k,
                    onSelected: (_) => _pick(pr.pack, k)),
            ]),
        ]),
        if (design)
          panel([
            sectionTitle(context, 'Dịch vụ thiết kế',
                action: TextButton.icon(
                    icon: const Icon(Icons.tune),
                    label: Text(pr.dsvc.isEmpty ? 'Thiết lập' : 'Sửa'),
                    onPressed: _services)),
            Text(pr.activeServices.isEmpty
                ? 'Đang tính một dòng: tổng diện tích × đơn giá. Thiết lập để chia nhiều dòng (kiến trúc, nội thất, cảnh quan, hồ sơ xin phép). Bật dịch vụ thì Loại thiết kế tự tắt.'
                : '${pr.activeServices.length} dịch vụ đang bật · ${money(pr.designCost)}. Loại thiết kế ở trên đã tắt; đơn giá m² bên dưới không dùng khi có dịch vụ.'),
          ]),
        panel([
        sectionTitle(context,
            design ? 'Đơn giá thiết kế (đ/m²)' : 'Đơn giá thi công (đ/m²)'),
        field(priceCtl, 'Đơn giá', money: true, onChanged: (_) => _changed()),
        ]),
        if (!design)
          panel([
          sectionTitle(context, 'Phụ phí'),
          Wrap(spacing: 6, children: [
            for (final e in {...cfg.sur, ...pr.sur}.entries)
              FilterChip(
                  label: Text('${e.key} +${fmt(e.value)}%'),
                  selected: pr.sur.containsKey(e.key),
                  onSelected: (on) {
                    on ? pr.sur[e.key] = e.value : pr.sur.remove(e.key);
                    _changed();
                  }),
          ]),
          sectionTitle(context, 'Chi phí phát sinh',
              action: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm'),
                  onPressed: () async {
                    final r = await askNameAmount(context,
                        'Thêm khoản phát sinh', 'Tên khoản (ép cọc, hồ bơi...)');
                    if (r != null) {
                      pr.extras.add(r);
                      _changed();
                    }
                  })),
          for (var i = 0; i < pr.extras.length; i++)
            Dismissible(
              key: ObjectKey(pr.extras[i]),
              background: Container(color: Colors.red.shade200),
              onDismissed: (_) {
                removeWithUndo(context, pr.extras, i, _changed);
              },
              child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(pr.extras[i].name),
                  trailing: Text(money(pr.extras[i].amount))),
            ),
        ]),
        panel([
        sectionTitle(context, 'Chiết khấu và VAT'),
        Wrap(spacing: 6, children: [
          ChoiceChip(
              label: const Text('Chiết khấu %'),
              selected: opt.byPct,
              onSelected: (_) => _discMode(true)),
          ChoiceChip(
              label: const Text('Chiết khấu số tiền'),
              selected: !opt.byPct,
              onSelected: (_) => _discMode(false)),
        ]),
        field(discCtl, opt.byPct ? 'Chiết khấu (%)' : 'Chiết khấu (đ)',
            number: opt.byPct, money: !opt.byPct, onChanged: (_) => _opt()),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          for (final v in const [0.0, 8.0, 10.0])
            ChoiceChip(
                label: Text(v == 0 ? 'Không VAT' : 'VAT ${fmt(v)}%'),
                selected: opt.vat == v,
                onSelected: (_) {
                  vatCtl.text = v == 0 ? '' : fmt(v);
                  _opt();
                }),
        ]),
        field(vatCtl, 'VAT (%)', number: true, onChanged: (_) => _opt()),
        ]),
        panel([
        sectionTitle(context, 'Làm tròn giá trị hợp đồng'),
        Wrap(spacing: 6, children: [
          for (final e in roundSteps.entries)
            ChoiceChip(
                label: Text(e.key),
                selected: opt.round == e.value,
                onSelected: (_) {
                  opt.round = e.value;
                  _changed();
                }),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              design
                  ? 'Gói thiết kế thường làm tròn đến hàng trăm nghìn (100.000 đ – 500.000 đ).'
                  : 'Gói thi công thường làm tròn đến hàng triệu (1.000.000 đ).',
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ),
        ]),
        const SizedBox(height: 8),
        Side(Card(
          color: cs.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              moneyRow('Tổng diện tích', '${(design ? pr.designArea : pr.totalArea).toStringAsFixed(2)} m²'),
              if (design)
                moneyRow('Thiết kế', money(pr.designCost))
              else ...[
                moneyRow('Thi công', money(pr.buildCost)),
                moneyRow('Phát sinh', money(pr.extraCost)),
              ],
              if (totals.discount > 0 || totals.vat > 0) ...[
                const Divider(),
                moneyRow('Cộng', money(totals.subtotal)),
                if (totals.discount > 0)
                  moneyRow(
                      'Chiết khấu${opt.byPct ? ' (${fmt(opt.disc)}%)' : ''}',
                      money(-totals.discount)),
                if (totals.vat > 0)
                  moneyRow('VAT ${fmt(opt.vat)}%', money(totals.vat)),
              ],
              const Divider(),
              moneyRow('TỔNG CỘNG', money(totals.sum), bold: true),
              if (totals.rounded) ...[
                moneyRow('Làm tròn',
                    '${totals.total - totals.sum >= 0 ? '+' : ''}${money(totals.total - totals.sum)}'),
                const Divider(),
                moneyStack('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN)', money(totals.total),
                    note: 'Bằng chữ: ${moneyWords(totals.total)}.'),
              ] else
                Text('Bằng chữ: ${moneyWords(totals.total)}.',
                    style: const TextStyle(fontSize: 13)),
            ]),
          ),
        )),
      ]),
    );
  }
}

// Một loại thiết kế dạng ô gọn: chạm để chọn (loại kia tự tắt), bút để sửa giá và nội dung
class TypeTile extends StatelessWidget {
  final String title, price;
  final bool selected;
  final VoidCallback onTap, onEdit;
  const TypeTile(
      {super.key,
      required this.title,
      required this.price,
      required this.selected,
      required this.onTap,
      required this.onEdit});
  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFFFFEFE4) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: selected ? brand : Colors.black12,
                width: selected ? 1.5 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 0, 6),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 20, color: selected ? brand : Colors.black38),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: selected ? null : Colors.black54)),
                      Text(price,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                    ]),
              ),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: const Icon(Icons.edit, size: 18),
                  onPressed: onEdit),
            ]),
          ),
        ),
      );
}
