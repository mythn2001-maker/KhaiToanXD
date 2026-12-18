import 'package:pdf/pdf.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Kiểu trình bày: theo hai mẫu báo giá
//  - modern: thanh đôi màu + đen than ở đầu trang, bảng đầu đen, khung tổng cộng viền màu
//  - soft:   nền kem nhạt, một đường kẻ màu, bảng đầu cùng màu chủ đạo, thanh tổng cộng đặc bo góc
enum PdfLayout { modern, soft }

enum PdfAccent { red, orange, cobalt, mint }

const layoutNames = {
  PdfLayout.modern: 'Hiện đại',
  PdfLayout.soft: 'Nhẹ nhàng',
};

const layoutHints = {
  PdfLayout.modern: 'Thanh màu đôi, bảng đầu đậm',
  PdfLayout.soft: 'Nền kem, một tông màu',
};

const accentNames = {
  PdfAccent.red: 'Đỏ nhấn',
  PdfAccent.orange: 'Vàng cam',
  PdfAccent.cobalt: 'Xanh coban',
  PdfAccent.mint: 'Xanh mint',
};

class PdfPalette {
  final PdfColor main; // màu chủ đạo: thanh, đường kẻ, nền bảng (kiểu nhẹ nhàng)
  final PdfColor deep; // đậm hơn: tiêu đề, tên công ty (kiểu nhẹ nhàng)
  final PdfColor tint; // nền nhạt: khung tổng cộng, dòng lẻ
  final PdfColor bg; // nền trang (kiểu nhẹ nhàng)
  final PdfColor line; // viền bảng (kiểu nhẹ nhàng)
  final PdfColor ink; // chữ màu đặt trên nền nhạt, đủ tương phản
  const PdfPalette(
      {required this.main,
      required this.deep,
      required this.tint,
      required this.bg,
      required this.line,
      required this.ink});
}

const palettes = {
  PdfAccent.red: PdfPalette(
    main: PdfColor.fromInt(0xFFD93A32),
    deep: PdfColor.fromInt(0xFF8E1F1B),
    tint: PdfColor.fromInt(0xFFFDECEA),
    bg: PdfColor.fromInt(0xFFFFFAF9),
    line: PdfColor.fromInt(0xFFE8C9C6),
    ink: PdfColor.fromInt(0xFFD93A32),
  ),
  // giữ đúng màu cam của bản cũ để báo giá cũ không đổi diện mạo
  PdfAccent.orange: PdfPalette(
    main: PdfColor.fromInt(0xFFE8722C),
    deep: PdfColor.fromInt(0xFF9A4310),
    tint: PdfColor.fromInt(0xFFFFF1E6),
    bg: PdfColor.fromInt(0xFFFFFBF6),
    line: PdfColor.fromInt(0xFFEBD3C0),
    ink: PdfColor.fromInt(0xFFE8722C),
  ),
  PdfAccent.cobalt: PdfPalette(
    main: PdfColor.fromInt(0xFF0047AB),
    deep: PdfColor.fromInt(0xFF0B2E6B),
    tint: PdfColor.fromInt(0xFFE8F0FC),
    bg: PdfColor.fromInt(0xFFF7FAFF),
    line: PdfColor.fromInt(0xFFC5D5EE),
    ink: PdfColor.fromInt(0xFF0047AB),
  ),
  PdfAccent.mint: PdfPalette(
    main: PdfColor.fromInt(0xFF1FA384),
    deep: PdfColor.fromInt(0xFF0E5E4C),
    tint: PdfColor.fromInt(0xFFE3F7F1),
    bg: PdfColor.fromInt(0xFFF5FCFA),
    line: PdfColor.fromInt(0xFFC3E3D9),
    ink: PdfColor.fromInt(0xFF11846A),
  ),
};

class PdfStyle {
  final PdfLayout layout;
  final PdfAccent accent;
  const PdfStyle(
      {this.layout = PdfLayout.modern, this.accent = PdfAccent.orange});

  PdfPalette get palette => palettes[accent]!;
  bool get modern => layout == PdfLayout.modern;

  PdfStyle copyWith({PdfLayout? layout, PdfAccent? accent}) =>
      PdfStyle(layout: layout ?? this.layout, accent: accent ?? this.accent);

  // Lưu dạng "modern|orange"
  String encode() => '${layout.name}|${accent.name}';

  // Chuỗi lạ hoặc rỗng thì dùng mặc định từng phần, không báo lỗi
  static PdfStyle decode(String? s) {
    final p = (s ?? '').split('|');
    PdfLayout l = PdfLayout.modern;
    PdfAccent a = PdfAccent.orange;
    if (p.isNotEmpty) {
      for (final v in PdfLayout.values) {
        if (v.name == p[0]) l = v;
      }
    }
    if (p.length > 1) {
      for (final v in PdfAccent.values) {
        if (v.name == p[1]) a = v;
      }
    }
    return PdfStyle(layout: l, accent: a);
  }

  @override
  bool operator ==(Object o) =>
      o is PdfStyle && o.layout == layout && o.accent == accent;
  @override
  int get hashCode => Object.hash(layout, accent);
}

// Kiểu đang chọn, dùng cho mọi lần xuất PDF cho tới khi đổi
PdfStyle pdfStyle = const PdfStyle();

const _prefKey = 'pdf_style';

Future<void> loadPdfStyle() async {
  try {
    final p = await SharedPreferences.getInstance();
    pdfStyle = PdfStyle.decode(p.getString(_prefKey));
  } catch (_) {}
}

Future<void> savePdfStyle(PdfStyle s) async {
  pdfStyle = s;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString(_prefKey, s.encode());
  } catch (_) {}
}
