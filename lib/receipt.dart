// Đọc số tiền, ngày, nội dung từ chữ nhận dạng được trên biên lai.
// Bản nhận dạng trên máy hay đọc sai dấu tiếng Việt, nên mọi so khớp từ khoá
// đều bỏ dấu và không phân biệt hoa thường.
class Receipt {
  final double amount;
  final DateTime? date;
  final String note;
  final bool income;
  Receipt(this.amount, this.date, this.note, this.income);
}

const _from = 'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ';
const _to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

// Bỏ dấu, chữ thường, giữ nguyên độ dài chuỗi để cắt lại đúng chỗ trên bản gốc
String plain(String s) {
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = _from.indexOf(c);
    b.write(i < 0 ? (c == '₫' ? 'd' : c) : _to[i]);
  }
  return b.toString();
}

final _num = RegExp(
    r'(?<![\d.,/])([+-]?\s?)(\d{1,3}(?:[.,]\d{3})+|\d{4,11}(?=\s*(?:đ|₫|vnd|vnđ|d\b)))(?![\d/])',
    caseSensitive: false);
final _key = RegExp(
    r'so tien|tong cong|tong tien|thanh toan|thanh tien|amount|total|chuyen khoan|giao dich');
final _unit = RegExp(r'\d\s*(đ|₫|vnd|vnđ)(?![a-zà-ỹ])', caseSensitive: false);
// Dòng chứa số tài khoản, mã giao dịch, điện thoại: không lấy số tiền ở đó
final _skip = RegExp(
    r'tai khoan|\bstk\b|so the|account|ma gd|ma giao dich|ma tham chieu|\bref\b|so dien thoai|\bsdt\b|hotline|\bmst\b|ma so thue|so du|\bphi\b');
final _label = RegExp(
    r'^(noi dung( chuyen khoan| chuyen tien| ck| gd| giao dich)?|dien giai|loi nhan|loi nhac|tin nhan|mo ta|ghi chu|message|description|content|remark|nd)\b[^:]*:\s*|^(noi dung( chuyen khoan| chuyen tien| ck| gd| giao dich)?|dien giai|loi nhan|loi nhac|tin nhan|mo ta|ghi chu|message|description|content|remark)\s*$');
// Dòng là tên một trường khác, không phải phần nối tiếp của nội dung
final _other = RegExp(
    r'ma giao dich|ma gd|so tien|thoi gian|ngay|gio|nguoi |ngan hang|tai khoan|phi |so du|trang thai|\bstk\b|ben |den |tu |amount|date|time|fee|from|to:');
// Dòng tiêu đề chung, không phải nội dung chi
final _header = RegExp(
    r'thanh cong|giao dich|hoa don|bien lai|bien nhan|phieu|cong hoa|doc lap|cam on|chuyen khoan|vietcombank|techcombank|mbbank|bidv|vietinbank|agribank|momo|zalopay|vnpay|tpbank|acb|sacombank|chi tiet|xac nhan|hoan tat|receipt|success');

Receipt parseReceipt(String text) {
  final lines = [
    for (final l in text.replaceAll('\r', '').split('\n'))
      if (l.trim().isNotEmpty) l.trim()
  ];
  final pl = [for (final l in lines) plain(l)];

  var amount = 0.0, best = 0;
  for (var i = 0; i < lines.length; i++) {
    if (_skip.hasMatch(pl[i]) && !_key.hasMatch(pl[i])) continue;
    for (final m in _num.allMatches(lines[i])) {
      final v = double.parse(m[2]!.replaceAll(RegExp(r'[.,]'), ''));
      if (v < 1000) continue;
      final keyed = _key.hasMatch(pl[i]) || (i > 0 && _key.hasMatch(pl[i - 1]));
      final score = keyed ? 3 : (_unit.hasMatch(lines[i]) ? 2 : 1);
      if (score > best || (score == best && v > amount)) {
        best = score;
        amount = v;
      }
    }
  }

  DateTime? date;
  final all = plain(text);
  final d = RegExp(r'(\d{1,2})\s?[/\-.]\s?(\d{1,2})\s?[/\-.]\s?(20\d\d)')
      .firstMatch(all);
  final v = RegExp(r'ngay\s*(\d{1,2})\s*thang\s*(\d{1,2})\s*nam\s*(20\d\d)')
      .firstMatch(all);
  final iso = RegExp(r'(20\d\d)-(\d{1,2})-(\d{1,2})').firstMatch(all);
  int? dd, mm, yy;
  if (d != null) {
    dd = int.parse(d[1]!);
    mm = int.parse(d[2]!);
    yy = int.parse(d[3]!);
  } else if (v != null) {
    dd = int.parse(v[1]!);
    mm = int.parse(v[2]!);
    yy = int.parse(v[3]!);
  } else if (iso != null) {
    yy = int.parse(iso[1]!);
    mm = int.parse(iso[2]!);
    dd = int.parse(iso[3]!);
  }
  if (dd != null && mm != null && yy != null) {
    if (dd >= 1 && dd <= 31 && mm >= 1 && mm <= 12) date = DateTime(yy, mm, dd);
  }

  // Nội dung: ưu tiên dòng có nhãn "Nội dung", "Diễn giải", "Lời nhắn"...
  var note = '';
  for (var i = 0; i < lines.length && note.isEmpty; i++) {
    final m = _label.firstMatch(pl[i]);
    if (m == null) continue;
    note = lines[i].substring(m.end).trim();
    if (note.isEmpty) {
      final parts = <String>[];
      for (var j = i + 1; j < lines.length && parts.length < 2; j++) {
        if (_other.hasMatch(pl[j]) ||
            (_num.hasMatch(lines[j]) && _unit.hasMatch(lines[j]))) {
          break;
        }
        parts.add(lines[j]);
      }
      note = parts.join(' ');
    }
  }
  // Không có nhãn: lấy dòng chữ đầu tiên trông như tên cửa hàng hoặc nội dung
  if (note.isEmpty) {
    for (var i = 0; i < lines.length; i++) {
      final letters = RegExp(r'[a-zà-ỹ]', caseSensitive: false).allMatches(lines[i]).length;
      final digits = RegExp(r'\d').allMatches(lines[i]).length;
      if (letters < 4 || digits > letters / 2) continue;
      if (_header.hasMatch(pl[i]) || _other.hasMatch(pl[i]) || _key.hasMatch(pl[i])) continue;
      note = lines[i];
      break;
    }
  }
  if (note.length > 80) note = note.substring(0, 80).trim();

  final income = RegExp(
          r'nhan duoc|nhan tien tu|phieu thu|tien vao|ghi co|\+\s?\d{1,3}[.,]\d{3}')
      .hasMatch(all);
  return Receipt(amount, date, note, income);
}
