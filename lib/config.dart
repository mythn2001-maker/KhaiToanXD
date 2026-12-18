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
    'Đợt thanh toán':
        'Ký hợp đồng;20\nXong móng;20\nXong phần thô;30\nXong hoàn thiện;25\nBàn giao;5',
    'Hiệu lực báo giá (ngày)': '30',
    'Đợt thanh toán thiết kế': 'Ký hợp đồng;50\nBàn giao hồ sơ;50',
    'Loại 1 - đơn giá': '80000',
    'Loại 1 - nội dung':
        'Phối cảnh 3D ngoại thất\nBản vẽ thi công (kiến trúc, kết cấu, điện nước)',
    'Loại 2 - đơn giá': '120000',
    'Loại 2 - nội dung':
        'Phối cảnh 3D ngoại thất\nBản vẽ thi công (kiến trúc, kết cấu, điện nước)\nPhối cảnh 3D nội thất',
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
  Map<String, dynamic> toJson() => _all;
  void load(Map j) {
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
