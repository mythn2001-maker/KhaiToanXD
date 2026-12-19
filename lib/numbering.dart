import 'models.dart';

// Số văn bản (báo giá, hợp đồng) theo mẫu do người dùng đặt.
// Biến trong mẫu: {n} số thứ tự (viết {n2}, {n3}... để thêm số 0 phía trước),
// {yyyy} {yy} năm, {mm} tháng, {dd} ngày, {id} 4 ký tự cuối mã công trình.
// Ví dụ "{n2}/{yyyy}/BG-TK" cho ra 01/2026/BG-TK, 02/2026/BG-TK...
// Số thứ tự không cần bộ đếm riêng: lấy số lớn nhất đã dùng trong các công trình rồi cộng 1.
// Mẫu có năm hoặc tháng thì số thứ tự tự bắt đầu lại từ 1 khi sang năm hoặc tháng mới.

// main.dart gán hàm này để dò các số đã dùng. Mặc định rỗng (khi chạy test).
List<Project> Function() allProjects = () => const [];

const noKinds = ['bgtk', 'bgtc', 'hdtk', 'hdtc'];

const noTemplateKeys = {
  'bgtk': 'Mẫu số báo giá thiết kế',
  'bgtc': 'Mẫu số báo giá thi công',
  'hdtk': 'Mẫu số hợp đồng thiết kế',
  'hdtc': 'Mẫu số hợp đồng thi công',
};

// Mẫu mặc định giữ đúng dạng số của bản cũ
const noTemplateDefaults = {
  'bgtk': 'TK-{yy}{mm}{dd}-{id}',
  'bgtc': 'TC-{yy}{mm}{dd}-{id}',
  'hdtk': 'HĐTK-{yy}{mm}{dd}-{id}',
  'hdtc': 'HĐTC-{yy}{mm}{dd}-{id}',
};

final _token = RegExp(r'\{(n[1-6]?|yyyy|yy|mm|dd|id)\}');

String _two(int v) => v.toString().padLeft(2, '0');

String shortId(String id) => id.length > 4 ? id.substring(id.length - 4) : id;

bool hasSeq(String tpl) => tpl.contains(RegExp(r'\{n[1-6]?\}'));

String renderNo(String tpl,
    {required int n, required DateTime now, required String id}) {
  return tpl.replaceAllMapped(_token, (m) {
    final t = m[1]!;
    if (t.startsWith('n')) {
      final w = t.length > 1 ? int.parse(t.substring(1)) : 0;
      return n.toString().padLeft(w, '0');
    }
    switch (t) {
      case 'yyyy':
        return '${now.year}';
      case 'yy':
        return _two(now.year % 100);
      case 'mm':
        return _two(now.month);
      case 'dd':
        return _two(now.day);
      default:
        return id;
    }
  });
}

// Biểu thức đọc lại số thứ tự từ một số văn bản theo mẫu (null nếu mẫu không có {n})
RegExp? seqPattern(String tpl, DateTime now) {
  if (!hasSeq(tpl)) return null;
  final b = StringBuffer('^');
  var last = 0, captured = false;
  for (final m in _token.allMatches(tpl)) {
    b.write(RegExp.escape(tpl.substring(last, m.start)));
    last = m.end;
    final t = m[1]!;
    if (t.startsWith('n')) {
      b.write(captured ? r'\d+' : r'(\d+)');
      captured = true;
    } else {
      switch (t) {
        case 'yyyy':
          b.write('${now.year}');
        case 'yy':
          b.write(_two(now.year % 100));
        case 'mm':
          b.write(_two(now.month));
        case 'dd':
          b.write(_two(now.day));
        default:
          b.write('.+?');
      }
    }
  }
  b.write(RegExp.escape(tpl.substring(last)));
  b.write(r'$');
  return RegExp(b.toString());
}

int nextSeq(String tpl, DateTime now, Iterable<String> existing) {
  final re = seqPattern(tpl, now);
  if (re == null) return 1;
  var mx = 0;
  for (final no in existing) {
    final m = re.firstMatch(no);
    final v = m == null ? null : int.tryParse(m.group(1) ?? '');
    if (v != null && v > mx) mx = v;
  }
  return mx + 1;
}

Iterable<String> _usedNos(String kind) sync* {
  for (final p in allProjects()) {
    final m = switch (kind) {
      'bgtk' => p.dsnap,
      'bgtc' => p.bsnap,
      'hdtk' => p.dcon,
      _ => p.bcon,
    };
    final no = m['no'];
    if (no != null && no.isNotEmpty) yield no;
  }
}

// Số văn bản kế tiếp của một loại. [tpl] rỗng thì dùng mẫu mặc định (dạng cũ).
String newNo(String kind, String tpl, Project pr, DateTime now) {
  final t = tpl.trim().isEmpty ? noTemplateDefaults[kind]! : tpl.trim();
  final n = hasSeq(t) ? nextSeq(t, now, _usedNos(kind)) : 1;
  return renderNo(t, n: n, now: now, id: shortId(pr.id));
}
