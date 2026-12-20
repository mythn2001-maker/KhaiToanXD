import 'dart:convert';
// 7 đợt thanh toán thi công mặc định (từ v4.3): 15-15-30-15-15-7-3
const _payBuild = 'Ngay sau khi ký hợp đồng thi công;15\n'
    'Sau khi hoàn thành thi công phần móng;15\n'
    'Chia đều theo tiến độ đổ bê tông các sàn lầu & mái;30\n'
    'Hoàn thành xây tô tường bao, tường ngăn & đi ống điện nước âm tường, chống thấm;15\n'
    'Hoàn thành ốp lát, sơn nước, lắp đặt thiết bị hoàn thiện;15\n'
    'Nghiệm thu, bàn giao công trình đưa vào sử dụng;7\n'
    'Thanh lý hợp đồng sau khi hết thời hạn bảo hành 12 tháng;3';

// Mặc định của v3.5 đến v4.2 (6 đợt 15-15-25-25-15-5): gặp đúng chuỗi này thì đổi sang mặc định mới
const _payBuildV35 = 'Ngay sau khi ký hợp đồng thi công;15\n'
    'Sau khi hoàn thành thi công phần móng;15\n'
    'Chia đều theo tiến độ đổ bê tông các sàn lầu & mái;25\n'
    'Hoàn thành xây tô tường bao, tường ngăn & chống thấm;25\n'
    'Hoàn thành ốp lát, sơn nước, lắp đặt thiết bị hoàn thiện;15\n'
    'Nghiệm thu, bàn giao công trình đưa vào sử dụng;5';

// Mặc định của v3.0 đến v3.4: gặp đúng chuỗi này thì đổi sang mặc định mới
const _payBuildV34 = 'Ngay sau khi ký hợp đồng thi công;15\n'
    'Sau khi hoàn thành thi công phần móng;15\n'
    'Chia đều theo tiến độ đổ bê tông các sàn lầu và mái;25\n'
    'Hoàn thành xây tô tường bao, tường ngăn và chống thấm;25\n'
    'Hoàn thành ốp lát, sơn nước, lắp đặt thiết bị hoàn thiện;15\n'
    'Nghiệm thu, bàn giao công trình đưa vào sử dụng;5';

// Mặc định cũ (5 đợt) của bản v2.x
const _payBuildOld =
    'Ký hợp đồng;20\nXong móng;20\nXong phần thô;30\nXong hoàn thiện;25\nBàn giao;5';

// Bản 5 đợt của v2.x, hoặc bản 6 đợt 15-15-25-25-15-5 của v3.x (chỉ khác cách viết câu chữ)
bool _isOldPay(String? t) {
  if (t == null) return false;
  if (t == _payBuildOld || t == _payBuildV34 || t == _payBuildV35) return true;
  final pct = [for (final e in parsePayments(t)) e.value];
  return pct.length == 6 &&
      const [15, 15, 25, 25, 15, 5]
          .asMap()
          .entries
          .every((e) => pct[e.key] == e.value);
}

// Bảng vật tư cam kết: mỗi dòng "Hạng mục;Thương hiệu, quy cách"
const _matRough =
    'Kết cấu & Xây tô;Thép Việt Nhật / Hòa Phát; Xi măng Insee / Hà Tiên; Bê tông tươi M250-300; Gạch Tuynel Đồng Nai\n'
    'Điện, Nước & Chống thấm;Dây điện Cadivi; Ống nước Bình Minh; Chống thấm Sika Latex TH / Kova CT-11A\n'
    'Sơn nước & Trần;Bột trét Việt Mỹ / Dulux nội ngoại thất 2 lớp\n'
    'Cửa & Thiết bị vệ sinh;Khung bao cửa định hình, lắp đặt sẵn đế âm chờ';

const _matFinish =
    'Gạch lát nền;80x80cm Granite bóng kiếng (Đồng Tâm / Prime - định mức 320.000đ/m²)\n'
    'Thiết bị điện;Panasonic dòng Wide; Đèn LED âm trần Philips / Rạng Đông\n'
    'Sơn nước & Trần (hoàn thiện);Sơn Dulux EasyClean nội thất & Weathershield ngoại thất; Trần thạch cao Vĩnh Tường\n'
    'Cửa & Thiết bị vệ sinh (hoàn thiện);Cửa nhôm Xingfa; Thiết bị vệ sinh Inax / Toto cơ bản; Đá cầu thang Kim Sa Trung';

const _matFull = '$_matRough\n$_matFinish';

// Bảng vật tư mặc định của v3.4 trở về trước: gặp đúng chuỗi này thì đổi sang bảng mới
const _matRoughOld = 'Thép xây dựng;Theo thỏa thuận\n'
    'Xi măng;Theo thỏa thuận\n'
    'Cát, đá, gạch xây;Theo thỏa thuận\n'
    'Bê tông;Theo thỏa thuận\n'
    'Ống nước, dây điện âm tường;Theo thỏa thuận';

const _matFullOld = '$_matRoughOld\n'
    'Gạch ốp lát;Theo thỏa thuận\n'
    'Sơn nước;Theo thỏa thuận\n'
    'Thiết bị vệ sinh;Theo thỏa thuận\n'
    'Thiết bị điện (công tắc, ổ cắm, đèn);Theo thỏa thuận\n'
    'Cửa;Theo thỏa thuận';

const _basisDesign =
    'Bộ luật Dân sự số 91/2015/QH13 ngày 24/11/2015;\n'
    'Luật Xây dựng số 50/2014/QH13 ngày 18/06/2014 và Luật sửa đổi, bổ sung số 62/2020/QH14;\n'
    'nhu cầu và năng lực thực tế của hai bên.';

const _basisBuild =
    'Bộ luật Dân sự số 91/2015/QH13 ngày 24/11/2015;\n'
    'Luật Xây dựng số 50/2014/QH13 và Luật sửa đổi, bổ sung số 62/2020/QH14;\n'
    'Nghị định số 37/2015/NĐ-CP và Nghị định số 50/2021/NĐ-CP của Chính phủ quy định chi tiết về hợp đồng xây dựng;\n'
    'hồ sơ thiết kế bản vẽ thi công đã được Chủ đầu tư phê duyệt;\n'
    'nhu cầu và năng lực thực tế của hai bên.';

const _generalDesign =
    'Phạt vi phạm: Bên nào chậm tiến độ hoặc chậm thanh toán quá 05 ngày làm việc mà không có lý do chính đáng thì chịu phạt 0,2%/ngày trên giá trị phần nghĩa vụ bị vi phạm, tổng mức phạt tối đa không quá 8% giá trị phần hợp đồng bị vi phạm.\n'
    'Đơn phương chấm dứt: Nếu Bên A đơn phương chấm dứt hợp đồng giữa chừng, Bên A thanh toán cho Bên B khối lượng công việc thực tế đã hoàn thành. Nếu Bên B tự ý chấm dứt không do lỗi của Bên A, Bên B hoàn trả số tiền đã nhận của phần việc chưa thực hiện và chịu phạt 8% giá trị phần việc vi phạm.\n'
    'Bên B giữ quyền tác giả đối với tác phẩm kiến trúc, nội thất theo Luật Sở hữu trí tuệ; được sử dụng hình ảnh phối cảnh và công trình thực tế để giới thiệu năng lực, trừ khi Bên A có yêu cầu bảo mật bằng văn bản.\n'
    'Mọi tranh chấp ưu tiên giải quyết bằng thương lượng. Nếu không thỏa thuận được, tranh chấp được đưa ra Tòa án nhân dân có thẩm quyền.\n'
    'Hợp đồng có hiệu lực kể từ ngày ký, được lập thành 02 bản có giá trị pháp lý như nhau, mỗi bên giữ 01 bản.';

const _generalBuild =
    'Phạt vi phạm: Nếu Bên B chậm tiến độ (không thuộc trường hợp bất khả kháng hoặc lỗi của Bên A), Bên B chịu phạt 0,1% giá trị hợp đồng cho mỗi ngày chậm trễ. Nếu Bên A chậm thanh toán quá 05 ngày làm việc kể từ ngày nghiệm thu, Bên A chịu phạt 0,1% giá trị đợt chậm thanh toán cho mỗi ngày chậm. Tổng mức phạt của mỗi bên không vượt quá 8% giá trị phần nghĩa vụ bị vi phạm.\n'
    'Giải quyết tranh chấp: Hai bên ưu tiên thương lượng, hòa giải. Nếu không thỏa thuận được, một trong hai bên có quyền khởi kiện tại Tòa án nhân dân có thẩm quyền theo quy định pháp luật.\n'
    'Hợp đồng có hiệu lực kể từ ngày ký, được lập thành 02 bản có giá trị pháp lý như nhau, mỗi bên giữ 01 bản.';

class Config {
  // hệ số diện tích
  Map<String, double> coef = {
    'Móng đơn': 0.2, 'Móng cọc': 0.3, 'Móng băng': 0.4, 'Móng bè': 0.6,
    'Tầng hầm': 1.5, 'Tầng trệt': 1, 'Lầu': 1, 'Sân thượng': 0.5,
    'Mái tôn': 0.3, 'Mái BTCT': 0.5, 'Mái ngói': 0.7, 'Sân': 0.5, 'Ban công': 0.7,
  };
  // phụ phí (% đơn giá thi công)
  Map<String, double> sur = {
    'Hai mặt tiền': 2, 'Ba mặt tiền': 4, 'Hẻm 5-6m': 1, 'Hẻm 3-4m': 3,
    'Hẻm dưới 2m': 5, 'Diện tích 30-40 m²': 5, 'Diện tích 50-60 m²': 2.5,
    'Thi công khó khăn': 4, 'Nhà lệch tầng': 2,
  };
  Map<String, double> packs = {
    'Nhân công': 1950000, 'Phần thô': 4700000, 'Trọn gói': 8000000,
  };
  // cộng thêm vào giá trọn gói (đ/m²)
  Map<String, double> levels = {
    'Trung bình': 0, 'Khá': 500000, 'Tốt': 1000000, 'Tinh': 1500000,
  };
  Map<String, String> text = {
    'Nhân công': 'Nhân công xây dựng phần thô và hoàn thiện. Không gồm vật tư.',
    'Phần thô': 'Vật tư phần thô, nhân công phần thô và nhân công hoàn thiện.',
    'Trọn gói': 'Nhân công, vật tư phần thô và vật tư hoàn thiện.',
    'Không bao gồm': 'Ép cọc, thang máy, hồ bơi, nội thất rời, xin phép xây dựng.',
    'Đợt thanh toán': _payBuild,
    'Hiệu lực báo giá (ngày)': '30',
    'Đợt thanh toán thiết kế': 'Ký hợp đồng;50\nBàn giao hồ sơ;50',
    'Loại 1 - đơn giá': '80000',
    'Loại 1 - nội dung':
        'Phối cảnh 3D ngoại thất\nBản vẽ thi công (kiến trúc, kết cấu, điện nước)',
    'Loại 2 - đơn giá': '120000',
    'Loại 2 - nội dung':
        'Phối cảnh 3D ngoại thất\nBản vẽ thi công (kiến trúc, kết cấu, điện nước)\nPhối cảnh 3D nội thất',
    // Bảng vật tư cam kết theo gói: mỗi dòng "Hạng mục;Thương hiệu hoặc quy cách".
    // Đặt tên khoá "Vật tư - <tên gói>". Để trống thì báo giá và hợp đồng không in bảng.
    'Vật tư - Nhân công': '',
    'Vật tư - Phần thô': _matRough,
    'Vật tư - Trọn gói': _matFull,
    // Số văn bản theo mẫu. Biến: {n} {n2} {n3} (số thứ tự), {yyyy} {yy} {mm} {dd}, {id}.
    // Ví dụ {n2}/{yyyy}/BG-TK cho 01/2026/BG-TK. Có năm thì số thứ tự tự bắt đầu lại mỗi năm.
    'Mẫu số báo giá thiết kế': 'TK-{yy}{mm}{dd}-{id}',
    'Mẫu số báo giá thi công': 'TC-{yy}{mm}{dd}-{id}',
    'Mẫu số hợp đồng thiết kế': 'HĐTK-{yy}{mm}{dd}-{id}',
    'Mẫu số hợp đồng thi công': 'HĐTC-{yy}{mm}{dd}-{id}',
    // Hợp đồng: thời gian và bảo hành mặc định
    'Thời gian thiết kế (ngày)': '35',
    'Thời gian thi công (ngày)': '150',
    'Bảo hành kết cấu (tháng)': '60',
    'Bảo hành chống thấm, hoàn thiện (tháng)': '12',
    // Hợp đồng: mỗi dòng một mục. Sửa được trong "Nội dung PDF".
    'Căn cứ HĐ thiết kế': _basisDesign,
    'Căn cứ HĐ thi công': _basisBuild,
    'Điều khoản chung HĐ thiết kế': _generalDesign,
    'Điều khoản chung HĐ thi công': _generalBuild,
  };

  // Mỗi dòng "Nội dung;phần trăm"
  List<MapEntry<String, double>> get payments =>
      parsePayments(text['Đợt thanh toán']!);

  // Tổng tỷ lệ các đợt thanh toán (nên bằng 100)
  double paymentSum([String key = 'Đợt thanh toán']) =>
      parsePayments(text[key] ?? '').fold(0.0, (a, e) => a + e.value);

  // Đưa toàn bộ cấu hình về mặc định
  void reset() {
    final d = Config();
    coef = d.coef;
    sur = d.sur;
    packs = d.packs;
    levels = d.levels;
    text = d.text;
  }

  Map<String, Map> get _all => {
        'coef': coef, 'sur': sur, 'packs': packs, 'levels': levels, 'text': text
      };
  // Các bộ cấu hình đã lưu (tên → ảnh chụp hệ số, đơn giá, nội dung). Không bị reset() xoá.
  Map<String, Map<String, dynamic>> profiles = {};

  Map<String, dynamic> toJson() => {
        for (final e in _all.entries) e.key: e.value,
        if (profiles.isNotEmpty) 'profiles': profiles,
      };

  // Chụp cấu hình hiện tại (không kèm các bộ đã lưu), tách hẳn khỏi dữ liệu đang dùng
  Map<String, dynamic> snapshot() =>
      Map<String, dynamic>.from(jsonDecode(jsonEncode(_all)) as Map);

  void saveProfile(String name) => profiles[name.trim()] = snapshot();

  // Dùng một bộ: mục nào bộ không có thì lấy mặc định. false nếu không có bộ tên đó.
  bool applyProfile(String name) {
    final p = profiles[name];
    if (p == null) return false;
    reset();
    _loadAll(p);
    _upgradeDefaults();
    return true;
  }

  void load(Map j) {
    final pj = j['profiles'];
    if (pj is Map) {
      profiles = {
        for (final e in pj.entries)
          if (e.value is Map && '${e.key}'.trim().isNotEmpty)
            '${e.key}': Map<String, dynamic>.from(e.value as Map)
      };
    }
    _loadAll(j);
    _upgradeDefaults();
  }

  // Nội dung mặc định của bản cũ chuyển sang mặc định mới (đợt thanh toán, bảng vật tư).
  // Bản người dùng đã tự sửa thì giữ nguyên.
  void _upgradeDefaults() {
    if (_isOldPay(text['Đợt thanh toán'])) text['Đợt thanh toán'] = _payBuild;
    if (text['Vật tư - Phần thô'] == _matRoughOld) {
      text['Vật tư - Phần thô'] = _matRough;
    }
    if (text['Vật tư - Trọn gói'] == _matFullOld) {
      text['Vật tư - Trọn gói'] = _matFull;
    }
  }

  void _loadAll(Map j) {
    _all.forEach((key, map) {
      final s = j[key];
      if (s is! Map) return;
      if (key == 'coef' || key == 'sur') {
        // hai bảng này cho thêm/xoá mục riêng nên đọc đủ các mục đã lưu
        final n = {
          for (final e in s.entries)
            if (e.value is num) '${e.key}': (e.value as num).toDouble()
        };
        if (n.isNotEmpty) {
          map
            ..clear()
            ..addAll(n);
        }
        return;
      }
      for (final k in map.keys.toList()) {
        final v = s[k];
        if (v != null) map[k] = v is num ? v.toDouble() : v;
      }
    });
  }
}

final cfg = Config();

const designTypes = ['Loại 1', 'Loại 2'];
double typePrice(String t) =>
    double.tryParse(
        (cfg.text['$t - đơn giá'] ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ??
    0;

List<MapEntry<String, double>> parsePayments(String t) => [
      for (final l in t.split('\n'))
        if (l.contains(';'))
          MapEntry(l.split(';')[0].trim(),
              double.tryParse(l.split(';')[1].trim().replaceAll(',', '.')) ?? 0)
    ];
