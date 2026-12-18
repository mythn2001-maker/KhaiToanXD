// Đọc số tiền, ngày, nội dung từ chữ nhận dạng được trên biên lai
class Receipt {
  final double amount;
  final DateTime? date;
  final String note;
  final bool income;
  Receipt(this.amount, this.date, this.note, this.income);
}

Receipt parseReceipt(String text) {
  final lines = [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim()
  ];
  // Chỉ nhận số có ngăn hàng nghìn hoặc có đơn vị tiền, tránh nhầm số tài khoản
  final money = RegExp(
      r'(?<![\d.,/])(\d{1,3}(?:[.,]\d{3})+|\d{4,11}(?=\s*(?:đ|VND|VNĐ)))(?![\d/])',
      caseSensitive: false);
  final key = RegExp(r'số tiền|so tien|tổng cộng|tong cong|thanh toán|thành tiền',
      caseSensitive: false);
  final unit = RegExp(r'\d\s*(đ|vnd|vnđ)(?![a-zà-ỹ])', caseSensitive: false);
  var amount = 0.0, best = 0;
  for (var i = 0; i < lines.length; i++) {
    for (final m in money.allMatches(lines[i])) {
      final v = double.parse(m[1]!.replaceAll(RegExp(r'[.,]'), ''));
      final score = key.hasMatch(lines[i]) || (i > 0 && key.hasMatch(lines[i - 1]))
          ? 3
          : (unit.hasMatch(lines[i]) ? 2 : 1);
      if (score > best || (score == best && v > amount)) {
        best = score;
        amount = v;
      }
    }
  }
  DateTime? date;
  final d = RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](20\d\d)').firstMatch(text);
  if (d != null) {
    final day = int.parse(d[1]!), month = int.parse(d[2]!);
    if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
      date = DateTime(int.parse(d[3]!), month, day);
    }
  }
  var note = '';
  final label = RegExp(r'^(nội dung|noi dung|diễn giải|lời nhắn)[^:]*:?\s*',
      caseSensitive: false);
  for (var i = 0; i < lines.length && note.isEmpty; i++) {
    if (!label.hasMatch(lines[i])) continue;
    note = lines[i].replaceFirst(label, '');
    if (note.isEmpty && i + 1 < lines.length) note = lines[i + 1];
  }
  final income = RegExp(r'nhận được|nhận tiền từ|phiếu thu|\+\s?\d{1,3}[.,]\d{3}',
          caseSensitive: false)
      .hasMatch(text);
  return Receipt(amount, date, note, income);
}
