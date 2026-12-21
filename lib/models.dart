import 'format.dart';
import 'json_util.dart';
import 'quote_calc.dart';
import 'records.dart';

// Dữ liệu nằm ở các file riêng; models.dart xuất lại để nơi dùng không phải đổi import.
export 'format.dart';
export 'area_calc.dart';
export 'quote_calc.dart';
export 'records.dart';
export 'company.dart';
export 'workers.dart';

class Project {
  String id, name, address, phone, start, end;
  double designPrice, buildPrice;
  List<Item> items;
  List<Extra> extras;
  List<Stage> stages;
  List<Expense> expenses;
  int updated;
  List<Expense> receipts = [];
  List<Log> logs = [];
  Map<String, double> qty = {}; // khối lượng công tác
  String customer = '', note = '';
  String companyId = ''; // rỗng: công ty mặc định
  // Thông tin chủ đầu tư và công trình dùng cho hợp đồng
  String idNo = '', idDate = '', idPlace = '', homeAddr = '', email = '';
  String kind = '', scale = '', permit = '';
  Map<String, String> dcon = {}, bcon = {}; // hợp đồng đã chốt: thiết kế, thi công
  // Dịch vụ thiết kế nhiều dòng. Rỗng: tính như cũ (tổng diện tích × đơn giá).
  List<DesignService> dsvc = [];
  // Hạn thu từng đợt thanh toán: mã đợt ('TK:0', 'TC:2') → ngày yyyy-MM-dd
  Map<String, String> pdue = {};
  // Đợt thanh toán gắn với giai đoạn tiến độ (theo tên giai đoạn): hạn thu = ngày kết thúc giai đoạn
  Map<String, String> plink = {};
  List<Item>? _design; // hạng mục thiết kế, tách khỏi thi công
  // Dữ liệu cũ: chép một lần từ danh sách chung, sau đó độc lập
  List<Item> get designItems =>
      _design ??= [for (final e in items) Item.fromJson(e.toJson())];
  double get designArea => designItems.fold(0.0, (a, e) => a + e.area);
  Map<String, String> dsnap = {}, bsnap = {}; // điều khoản đã chốt: thiết kế, thi công
  String pack = '', level = 'Trung bình', dtype = ''; // dtype: loại thiết kế
  Map<String, double> sur = {}, packs = {}; // chốt theo công trình
  QuoteOpt dopt = QuoteOpt(), bopt = QuoteOpt(); // chiết khấu, VAT: thiết kế, thi công
  Map<String, double> budget = {}; // dự toán chi theo nhóm (Vật tư, Nhân công...)

  Project({
    required this.id,
    this.name = '',
    this.address = '',
    this.phone = '',
    this.start = '',
    this.end = '',
    this.designPrice = 150000,
    this.buildPrice = 6500000,
    List<Item>? items,
    List<Extra>? extras,
    List<Stage>? stages,
    List<Expense>? expenses,
    int? updated,
  })  : items = items ?? [],
        extras = extras ?? [],
        stages = stages ?? [],
        expenses = expenses ?? [],
        updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  // Nhận toàn bộ nội dung của [o] vào chính đối tượng này (giữ nguyên tham chiếu mà các
  // màn hình đang mở đang cầm). Dùng khi nhận bản mới hơn từ máy chủ.
  void copyFrom(Project o) {
    name = o.name;
    address = o.address;
    phone = o.phone;
    start = o.start;
    end = o.end;
    designPrice = o.designPrice;
    buildPrice = o.buildPrice;
    items = o.items;
    extras = o.extras;
    stages = o.stages;
    expenses = o.expenses;
    updated = o.updated;
    receipts = o.receipts;
    logs = o.logs;
    qty = o.qty;
    customer = o.customer;
    note = o.note;
    idNo = o.idNo;
    idDate = o.idDate;
    idPlace = o.idPlace;
    homeAddr = o.homeAddr;
    email = o.email;
    kind = o.kind;
    scale = o.scale;
    permit = o.permit;
    dcon = o.dcon;
    bcon = o.bcon;
    dsvc = o.dsvc;
    pdue = o.pdue;
    plink = o.plink;
    _design = o._design;
    dsnap = o.dsnap;
    bsnap = o.bsnap;
    pack = o.pack;
    level = o.level;
    dtype = o.dtype;
    sur = o.sur;
    packs = o.packs;
    dopt = o.dopt;
    bopt = o.bopt;
    budget = o.budget;
  }

  double get totalArea => items.fold(0.0, (a, e) => a + e.area);
  List<DesignService> get activeServices => [for (final e in dsvc) if (e.on) e];
  double get designCost => activeServices.isEmpty
      ? designArea * designPrice
      : activeServices.fold(0.0, (a, e) => a + e.cost(designArea));
  double get surPct => sur.values.fold(0.0, (a, e) => a + e);
  double get buildCost => totalArea * buildPrice * (1 + surPct / 100);
  double get extraCost => extras.fold(0.0, (a, e) => a + e.amount);
  double get buildTotal => buildCost + extraCost;
  double spentIn(String cat) =>
      expenses.where((e) => e.cat == cat).fold(0.0, (a, e) => a + e.amount);
  double get budgetTotal => budget.values.fold(0.0, (a, b) => a + (b > 0 ? b : 0));
  // Đã chi trong các nhóm có đặt dự toán
  double get spentBudgeted => [
        for (final c in budget.keys)
          if ((budget[c] ?? 0) > 0) spentIn(c)
      ].fold(0.0, (a, b) => a + b);
  BudgetLevel budgetLevelOf(String cat) =>
      budgetLevel(spentIn(cat), budget[cat] ?? 0);
  BudgetLevel get budgetLevelAll => budgetLevel(spentBudgeted, budgetTotal);
  // Các nhóm đã chi vượt dự toán, kèm số tiền vượt
  Map<String, double> get overBudget => {
        for (final c in budget.keys)
          if (budgetLevelOf(c) == BudgetLevel.over)
            c: spentIn(c) - (budget[c] ?? 0)
      };
  QuoteTotals get designTotals => calcTotals(designCost, dopt);
  QuoteTotals get buildTotals => calcTotals(buildTotal, bopt);
  double get designPayable => designTotals.total; // sau chiết khấu, đã gồm VAT
  double get buildPayable => buildTotals.total;
  double get spent => expenses.fold(0.0, (a, e) => a + e.amount);
  // Tiến độ chung có trọng số theo từng giai đoạn (mặc định bằng nhau)
  double get progress {
    final tw = stages.fold(0.0, (a, e) => a + e.w);
    if (tw <= 0) return 0;
    return stages.fold(0.0, (a, e) => a + e.pct * e.w) / tw;
  }
  // Tổng đã thu (cả thiết kế và thi công) và phần còn phải thu
  double get received => receipts.fold(0.0, (a, e) => a + e.amount);
  double get receivable {
    final v = designPayable + buildPayable - received;
    return v > 0 ? v : 0;
  }

  String get title => name.isEmpty ? 'Chưa đặt tên' : name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'addr': address,
        'phone': phone,
        'start': start,
        'end': end,
        'dp': designPrice,
        'bp': buildPrice,
        'items': items.map((e) => e.toJson()).toList(),
        'extras': extras.map((e) => e.toJson()).toList(),
        'stages': stages.map((e) => e.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'u': updated,
        'qty': qty,
        'receipts': receipts.map((e) => e.toJson()).toList(),
        'logs': logs.map((e) => e.toJson()).toList(),
        'pack': pack,
        'level': level,
        'dtype': dtype,
        'dsnap': dsnap,
        'bsnap': bsnap,
        'sur': sur,
        'packs': packs,
        'dopt': dopt.toJson(),
        'bopt': bopt.toJson(),
        'budget': budget,
        'co': companyId,
        'cus': customer,
        'note': note,
        'idn': idNo,
        'idd': idDate,
        'idp': idPlace,
        'home': homeAddr,
        'mail': email,
        'kind': kind,
        'scale': scale,
        'permit': permit,
        'dcon': dcon,
        'dsvc': [for (final e in dsvc) e.toJson()],
        'pdue': pdue,
        'plink': plink,
        'bcon': bcon,
        'ditems': designItems.map((e) => e.toJson()).toList(),
      };

  factory Project.fromJson(Map j) => _fixType(Project(
        id: jStr(j['id'], DateTime.now().microsecondsSinceEpoch.toString()),
        name: jStr(j['name']),
        address: jStr(j['addr']),
        phone: jStr(j['phone']),
        start: jStr(j['start']),
        end: jStr(j['end']),
        designPrice: jNum(j['dp'], 150000),
        buildPrice: jNum(j['bp'], 6500000),
        items: jMaps(j['items'], Item.fromJson),
        extras: jMaps(j['extras'], Extra.fromJson),
        stages: jMaps(j['stages'], Stage.fromJson),
        expenses: jMaps(j['expenses'], Expense.fromJson),
        updated: j['u'] is num ? (j['u'] as num).toInt() : null,
      )
        ..receipts = jMaps(j['receipts'], Expense.fromJson)
        ..logs = jMaps(j['logs'], Log.fromJson)
        ..qty = _nums(j['qty'])
        ..pack = jStr(j['pack'])
        ..dtype = jStr(j['dtype'])
        ..dsnap = jStrMap(j['dsnap'])
        ..bsnap = jStrMap(j['bsnap'])
        ..level = jStr(j['level'], 'Trung bình')
        ..sur = _nums(j['sur'])
        ..packs = _nums(j['packs'])
        ..dopt = QuoteOpt.fromJson(j['dopt'])
        ..bopt = QuoteOpt.fromJson(j['bopt'])
        ..budget = _nums(j['budget'])
        ..customer = jStr(j['cus'])
        ..note = jStr(j['note'])
        ..idNo = jStr(j['idn'])
        ..idDate = jStr(j['idd'])
        ..idPlace = jStr(j['idp'])
        ..homeAddr = jStr(j['home'])
        ..email = jStr(j['mail'])
        ..kind = jStr(j['kind'])
        ..scale = jStr(j['scale'])
        ..permit = jStr(j['permit'])
        ..dcon = jStrMap(j['dcon'])
        ..pdue = jStrMap(j['pdue'])
        ..plink = jStrMap(j['plink'])
        ..dsvc = [
          if (j['dsvc'] is List)
            for (final e in j['dsvc'])
              if (e is Map) DesignService.fromJson(e)
        ]
        ..bcon = jStrMap(j['bcon'])
        .._design = j['ditems'] is List ? jMaps(j['ditems'], Item.fromJson) : null)..companyId = jStr(j['co']);

  // Dữ liệu cũ vừa có dịch vụ đang bật vừa có loại thiết kế: bỏ loại (từ v3.5 hai cách tính loại trừ nhau)
  static Project _fixType(Project p) {
    if (p.activeServices.isNotEmpty) p.dtype = '';
    return p;
  }

  static Map<String, double> _nums(dynamic m) => {
        if (m is Map)
          for (final e in m.entries)
            if (e.value is num) '${e.key}': (e.value as num).toDouble()
      };

  String quoteText(bool design) {
    final b = StringBuffer(
        design ? 'BÁO GIÁ THIẾT KẾ: $title\n' : 'BÁO GIÁ THI CÔNG: $title\n');
    for (final e in design ? designItems : items) {
      b.writeln(
          '- ${e.name}: ${e.dims} × hệ số ${fmt(e.k)} = ${e.area.toStringAsFixed(2)} m²');
    }
    b.writeln('Tổng diện tích: ${(design ? designArea : totalArea).toStringAsFixed(2)} m²');
    if (design) {
      if (activeServices.isEmpty) {
        b.writeln('Thiết kế (${money(designPrice)}/m²): ${money(designCost)}');
      } else {
        for (final e in activeServices) {
          b.writeln('${e.name}: ${money(e.cost(designArea))}');
        }
      }
    } else {
      b.writeln('Thi công (${money(buildPrice)}/m²): ${money(buildCost)}');
      if (surPct > 0) b.writeln('Đã gồm phụ phí ${fmt(surPct)}%');
      for (final e in extras) {
        b.writeln('${e.name}: ${money(e.amount)}');
      }
    }
    final t = design ? designTotals : buildTotals;
    final o = design ? dopt : bopt;
    if (t.discount > 0) {
      b.writeln(
          'Chiết khấu${o.byPct ? ' (${fmt(o.disc)}%)' : ''}: -${money(t.discount)}');
    }
    if (t.vat > 0) b.writeln('VAT ${fmt(o.vat)}%: ${money(t.vat)}');
    b.writeln('TỔNG CỘNG: ${money(t.sum)}');
    if (t.rounded) b.writeln('GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN): ${money(t.total)}');
    b.write('Bằng chữ: ${moneyWords(t.total)}.');
    return b.toString();
  }
}
