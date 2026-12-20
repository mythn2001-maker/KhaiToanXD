import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';

class MoneyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue a, TextEditingValue b) {
    final t = b.text.replaceAll(RegExp(r'[^0-9]'), '');
    final s = t.isEmpty ? '' : group(double.parse(t));
    // giữ con trỏ sau cùng chữ số đang gõ, không nhảy về cuối
    final at = b.selection.baseOffset < 0
        ? b.text.length
        : b.selection.baseOffset.clamp(0, b.text.length).toInt();
    final digits = RegExp(r'[0-9]').allMatches(b.text.substring(0, at)).length;
    var pos = 0, seen = 0;
    while (pos < s.length && seen < digits) {
      if (RegExp(r'[0-9]').hasMatch(s[pos])) seen++;
      pos++;
    }
    return TextEditingValue(
        text: s, selection: TextSelection.collapsed(offset: pos));
  }
}

// Xoá một dòng, cho phép hoàn tác
// Chuyển phần tử từ vị trí [from] sang vị trí [to] theo quy ước của ReorderableListView
// (to tính trước khi bỏ phần tử ra). Trả về false nếu chỉ số sai hoặc không đổi chỗ.
bool reorderList<T>(List<T> list, int from, int to) {
  if (from < 0 || from >= list.length || to < 0 || to > list.length) {
    return false;
  }
  if (to > from) to--;
  if (to == from) return false;
  list.insert(to, list.removeAt(from));
  return true;
}

void removeWithUndo<T>(
    BuildContext context, List<T> list, int i, VoidCallback changed) {
  final x = list.removeAt(i);
  changed();
  final m = ScaffoldMessenger.of(context);
  m.clearSnackBars();
  m.showSnackBar(SnackBar(
    content: const Text('Đã xoá'),
    persist: false,
    duration: const Duration(seconds: 4),
    action: SnackBarAction(
        label: 'Hoàn tác',
        onPressed: () {
          list.insert(i > list.length ? list.length : i, x);
          changed();
        }),
  ));
}

Widget field(TextEditingController c, String label,
        {bool number = false,
        bool money = false,
        String? error,
        ValueChanged<String>? onChanged}) =>
    Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: c,
        onChanged: onChanged,
        inputFormatters: money ? [MoneyFormatter()] : null,
        keyboardType: money
            ? TextInputType.number
            : number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
            labelText: label,
            errorText: error,
            border: const OutlineInputBorder()),
      ),
    );

Widget sectionTitle(BuildContext context, String t, {Widget? action}) =>
    Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Row(children: [
        Expanded(
            child: Text(t, style: Theme.of(context).textTheme.titleMedium)),
        if (action != null) action,
      ]),
    );

Widget moneyRow(String a, String b, {bool bold = false, Color? color}) {
  final st = TextStyle(
      fontSize: bold ? 18 : 15,
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      color: color);
  // Nhãn dài thì tự xuống dòng; số tiền luôn nằm gọn trong khung (thu nhỏ nếu cần), không bị lấn ra ngoài
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(child: Text(a, style: st)),
      const SizedBox(width: 8),
      Flexible(
        flex: 0,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(b, style: st, maxLines: 1, softWrap: false),
        ),
      ),
    ]),
  );
}

// Dòng nổi bật (nền cam nhạt, chữ đậm) để dễ phân biệt các mục chính
Widget highlightRow(String a, String b) {
  const st = TextStyle(
      fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFB45309));
  return Container(
    margin: const EdgeInsets.symmetric(vertical: 3),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
        color: const Color(0xFFFFEFE4), borderRadius: BorderRadius.circular(8)),
    child: Row(children: [
      Expanded(child: Text(a, style: st)),
      const SizedBox(width: 8),
      Flexible(
        flex: 0,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(b, style: st, maxLines: 1, softWrap: false),
        ),
      ),
    ]),
  );
}

Future<String?> askText(BuildContext context, String title, String label,
    [String init = '']) {
  final c = TextEditingController(text: init);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: field(c, label),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
        FilledButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: const Text('OK')),
      ],
    ),
  );
}

Future<Extra?> askNameAmount(BuildContext context, String title,
    String nameLabel, {List<String> chips = const []}) {
  final n = TextEditingController();
  final a = TextEditingController();
  return showDialog<Extra>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (chips.isNotEmpty)
            Wrap(spacing: 6, children: [
              for (final s in chips)
                ActionChip(label: Text(s), onPressed: () => n.text = s),
            ]),
          field(n, nameLabel),
          field(a, 'Số tiền (đ)', money: true),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
        FilledButton(
            onPressed: () => Navigator.pop(
                c, Extra(n.text.trim().isEmpty ? 'Khoản mục' : n.text.trim(), pm(a.text))),
            child: const Text('Lưu')),
      ],
    ),
  );
}

const brand = Color(0xFFE8722C), ink = Color(0xFF1F2937);

ThemeData appTheme() {
  final cs = ColorScheme.fromSeed(seedColor: brand).copyWith(
      primary: brand,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFFFEFE4),
      onPrimaryContainer: ink,
      secondaryContainer: const Color(0xFFFFEFE4),
      onSecondaryContainer: const Color(0xFFB4530F),
      surface: const Color(0xFFF5F6F8),
      onSurface: ink);
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder line(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c));
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        titleTextStyle:
            TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w700)),
    cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 1.5,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: round(14)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        enabledBorder: line(const Color(0xFFD1D5DB)),
        focusedBorder: line(brand)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: brand, foregroundColor: Colors.white),
    chipTheme: ChipThemeData(backgroundColor: Colors.white, shape: round(20)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: round(12))),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white),
  );
}

// Khung thẻ trắng gom một nhóm nội dung
Widget panel(List<Widget> children) => Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

// Nút gọi điện và mở Zalo cho một số điện thoại
Widget callButtons(BuildContext context, String phone) {
  Future<void> open(String method) async {
    final n = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final m = ScaffoldMessenger.of(context);
    if (n.isEmpty) {
      m.showSnackBar(const SnackBar(content: Text('Chưa có số điện thoại')));
      return;
    }
    try {
      await const MethodChannel('app/native').invokeMethod(method, {'phone': n});
    } on PlatformException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Không mở được: ${e.message}')));
    }
  }

  return Row(mainAxisSize: MainAxisSize.min, children: [
    IconButton.filledTonal(
        tooltip: 'Gọi điện',
        icon: const Icon(Icons.call, color: Color(0xFF15803D)),
        onPressed: () => open('dial')),
    TextButton(
        onPressed: () => open('zalo'),
        child: const Text('Zalo',
            style: TextStyle(
                color: Color(0xFF0068FF), fontWeight: FontWeight.w800))),
  ]);
}

// Khoảng ngày cho hộp chọn ngày: 2020 đến cuối năm hiện tại + 15
final dateFirst = DateTime(2020);
DateTime get dateLast => DateTime(DateTime.now().year + 15, 12, 31);
DateTime clampDate(DateTime d) =>
    d.isBefore(dateFirst) ? dateFirst : (d.isAfter(dateLast) ? dateLast : d);
