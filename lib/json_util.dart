
Map<String, String> jStrMap(Object? v) =>
    v is Map ? {for (final e in v.entries) '${e.key}': '${e.value}'} : {};

// Đọc JSON an toàn: thiếu hoặc sai kiểu thì dùng giá trị mặc định
double jNum(dynamic v, [double d = 0]) => v is num ? v.toDouble() : d;

int jInt(dynamic v, [int d = 0]) => v is num ? v.toInt() : d;

String jStr(dynamic v, [String d = '']) => v is String ? v : d;

List<T> jMaps<T>(dynamic l, T Function(Map) f) => [
      if (l is List)
        for (final e in l)
          if (e is Map) f(e)
    ];
