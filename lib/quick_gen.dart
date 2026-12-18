import 'models.dart';

// Tạo nhanh các hạng mục diện tích cho nhà phố từ vài thông số.
// Hệ số lấy từ bảng [coef] (cấu hình trong app) theo tên hạng mục.
// Diện tích mỗi tầng = dài × rộng, người dùng có thể sửa lại sau khi tạo.
List<Item> quickItems({
  required double length,
  required double width,
  int lau = 0,
  String foundation = '',
  bool basement = false,
  bool terrace = false,
  String roof = '',
  required Map<String, double> coef,
}) {
  if (length <= 0 || width <= 0) return [];
  Item mk(String name) => Item(name, 'rect', [length, width], coef[name] ?? 1);
  final n = lau < 0 ? 0 : (lau > 30 ? 30 : lau);
  return [
    if (foundation.isNotEmpty) mk(foundation),
    if (basement) mk('Tầng hầm'),
    mk('Tầng trệt'),
    for (var i = 1; i <= n; i++)
      Item('Lầu $i', 'rect', [length, width], coef['Lầu'] ?? 1),
    if (terrace) mk('Sân thượng'),
    if (roof.isNotEmpty) mk(roof),
  ];
}
