import 'config.dart';
import 'models.dart';

// Điều khoản của một báo giá: số, ngày lập, hiệu lực, đợt thanh toán, nội dung gói.
// Chốt (chụp lại) khi xuất lần đầu, để sửa cấu hình sau này không đổi báo giá cũ.
Map<String, String> currentTerms(Project pr, bool design, DateTime now) {
  final id = pr.id.length > 4 ? pr.id.substring(pr.id.length - 4) : pr.id;
  final pack = design ? pr.dtype : pr.pack;
  return {
    'no': '${design ? 'TK' : 'TC'}-${two(now.year % 100)}${two(now.month)}${two(now.day)}-$id',
    'date': '${now.year}-${two(now.month)}-${two(now.day)}',
    'days': cfg.text['Hiệu lực báo giá (ngày)'] ?? '',
    'pay': cfg.text[design ? 'Đợt thanh toán thiết kế' : 'Đợt thanh toán'] ?? '',
    'pack': pack,
    'in': design
        ? (cfg.text['$pack - nội dung'] ?? '')
        : (cfg.text[pack] ?? ''),
    'out': cfg.text['Không bao gồm'] ?? '',
  };
}

bool isFrozen(Project pr, bool design) =>
    (design ? pr.dsnap : pr.bsnap).isNotEmpty;

// Điều khoản dùng để in: đã chốt thì dùng bản chốt, chưa thì lấy theo hiện tại
Map<String, String> termsOf(Project pr, bool design, [DateTime? now]) {
  final cur = currentTerms(pr, design, now ?? DateTime.now());
  final f = design ? pr.dsnap : pr.bsnap;
  if (f.isEmpty) return cur;
  final t = {...cur, ...f};
  if (f['pack'] != cur['pack']) {
    t['pack'] = cur['pack']!;
    t['in'] = cur['in']!;
  }
  return t;
}

// Chốt lần đầu khi xuất. Đã chốt rồi thì chỉ cập nhật nội dung gói nếu đổi gói/loại.
void freezeQuote(Project pr, bool design, [DateTime? now]) {
  final f = design ? pr.dsnap : pr.bsnap;
  final t = termsOf(pr, design, now);
  if (f.isEmpty) {
    if (design) {
      pr.dsnap = t;
    } else {
      pr.bsnap = t;
    }
  } else {
    f['pack'] = t['pack']!;
    f['in'] = t['in']!;
  }
}

// Lập lại báo giá: bỏ bản chốt, lần xuất sau lấy ngày và điều khoản hiện tại
void reissueQuote(Project pr, bool design) {
  if (design) {
    pr.dsnap = {};
  } else {
    pr.bsnap = {};
  }
}
