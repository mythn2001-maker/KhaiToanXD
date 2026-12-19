import 'area_calc.dart';
import 'json_util.dart';

const expenseCats = ['Vật tư', 'Nhân công', 'Thiết bị', 'Khác'];

enum BudgetLevel { none, ok, warn, over }

// none: chưa đặt dự toán; warn: đã chi từ 80% dự toán; over: chi vượt dự toán
BudgetLevel budgetLevel(double spent, double budget, {double warnAt = 0.8}) {
  if (budget <= 0) return BudgetLevel.none;
  if (spent > budget) return BudgetLevel.over;
  if (spent >= budget * warnAt) return BudgetLevel.warn;
  return BudgetLevel.ok;
}

// ───────── Chiết khấu và VAT ─────────

class Item {
  String name;
  String type;
  List<double> v;
  String poly;
  double k;
  String note = ''; // ghi chú kỹ thuật, in ở cột Ghi chú của báo giá
  Item(this.name, this.type, this.v, this.k, [this.poly = '']);

  double get base => calcBase(type, v, poly);
  double get area => base * k;
  String get dims => dimsText(type, v, poly);

  Map<String, dynamic> toJson() => {
        'n': name,
        't': type,
        'v': v,
        'p': poly,
        'k': k,
        if (note.isNotEmpty) 'nt': note,
      };

  factory Item.fromJson(Map j) {
    final name = jStr(j['n'], 'Hạng mục');
    if (j.containsKey('l')) {
      // dữ liệu bản cũ: dài × rộng
      return Item(name, 'rect', [jNum(j['l']), jNum(j['w'])], jNum(j['k'], 1))
        ..note = jStr(j['nt']);
    }
    return Item(
        name,
        jStr(j['t'], 'rect'),
        [
          if (j['v'] is List)
            for (final e in j['v']) jNum(e)
        ],
        jNum(j['k'], 1),
        jStr(j['p']))
      ..note = jStr(j['nt']);
  }
}

// Một dòng dịch vụ của báo giá thiết kế (kiến trúc, nội thất, cảnh quan, hồ sơ xin phép...)
// Khối lượng qty <= 0 và đơn vị m² nghĩa là lấy theo tổng diện tích thiết kế.
class DesignService {
  String name, scope, unit;
  double qty, price;
  bool on;
  DesignService(this.name,
      {this.scope = '',
      this.unit = 'm²',
      this.qty = 0,
      this.price = 0,
      this.on = true});

  double qtyOf(double designArea) =>
      qty > 0 ? qty : (unit == 'm²' ? designArea : 1);
  double cost(double designArea) => on ? qtyOf(designArea) * price : 0;

  Map<String, dynamic> toJson() => {
        'n': name,
        's': scope,
        'u': unit,
        'q': qty,
        'p': price,
        'on': on,
      };
  factory DesignService.fromJson(Map j) => DesignService(
        jStr(j['n'], 'Dịch vụ'),
        scope: jStr(j['s']),
        unit: jStr(j['u'], 'm²'),
        qty: jNum(j['q']),
        price: jNum(j['p']),
        on: j['on'] != false,
      );
}

class Extra {
  String name;
  double amount;
  Extra(this.name, this.amount);
  Map<String, dynamic> toJson() => {'n': name, 'a': amount};
  factory Extra.fromJson(Map j) =>
      Extra(jStr(j['n'], 'Khoản khác'), jNum(j['a']));
}

class Stage {
  String name;
  double pct;
  double w = 1; // tỷ trọng của giai đoạn trong tiến độ chung
  int start = 0, end = 0;
  Stage(this.name, this.pct);
  Map<String, dynamic> toJson() =>
      {'n': name, 'p': pct, 's': start, 'e': end, 'w': w};
  factory Stage.fromJson(Map j) {
    final w = jNum(j['w'], 1);
    final p = jNum(j['p']);
    return Stage(jStr(j['n'], 'Giai đoạn'), p.isFinite ? p.clamp(0.0, 100.0).toDouble() : 0.0)
      ..start = jInt(j['s'])
      ..end = jInt(j['e'])
      ..w = w.isFinite && w > 0 ? w : 1;
  }
}

class Expense {
  String name;
  double amount;
  int date;
  String cat;
  String photo; // tên file ảnh biên lai (rc_<số>.jpg), rỗng nếu không có
  Expense(this.name, this.amount, this.date, [this.cat = 'Khác', this.photo = '']);
  Map<String, dynamic> toJson() => {
        'n': name,
        'a': amount,
        'd': date,
        'c': cat,
        if (photo.isNotEmpty) 'f': photo,
      };
  factory Expense.fromJson(Map j) => Expense(
      jStr(j['n']), jNum(j['a']), jInt(j['d']), jStr(j['c'], 'Khác'), jStr(j['f']));
}

class Log {
  int date;
  String note, photo;
  Log(this.date, this.note, this.photo);
  Map<String, dynamic> toJson() => {'d': date, 't': note, 'f': photo};
  factory Log.fromJson(Map j) =>
      Log(jInt(j['d']), jStr(j['t']), jStr(j['f']));
}
