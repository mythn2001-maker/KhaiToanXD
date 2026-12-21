import 'json_util.dart';

class Company {
  String name, address, phone, logo; // logo: base64
  // Thông tin pháp lý dùng cho hợp đồng
  String taxId, email, website, rep, repTitle, bank, account;
  String id = '';
  // Các công ty khác; bản thân đối tượng này là công ty mặc định
  List<Company> others = [];
  List<Company> get all => [this, ...others];
  Company byId(String v) => all.firstWhere((e) => e.id == v, orElse: () => this);

  // Đổi công ty mặc định bằng cách hoán đổi nội dung
  void makeDefault(Company o) {
    final old = Company.fromJson(toJson()..remove('others'));
    _take(o);
    others[others.indexOf(o)] = old;
  }

  void _take(Company o) {
    id = o.id; name = o.name; address = o.address; phone = o.phone; logo = o.logo;
    taxId = o.taxId; email = o.email; website = o.website; rep = o.rep;
    repTitle = o.repTitle; bank = o.bank; account = o.account;
  }

  Company({
    this.name = '',
    this.address = '',
    this.phone = '',
    this.logo = '',
    this.taxId = '',
    this.email = '',
    this.website = '',
    this.rep = '',
    this.repTitle = 'Giám đốc',
    this.bank = '',
    this.account = '',
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        if (others.isNotEmpty) 'others': [for (final o in others) o.toJson()],
        'name': name,
        'address': address,
        'phone': phone,
        'logo': logo,
        'tax': taxId,
        'email': email,
        'web': website,
        'rep': rep,
        'title': repTitle,
        'bank': bank,
        'acc': account,
      };
  factory Company.fromJson(Map? j) {
    final c = Company(
        name: jStr(j?['name']),
        address: jStr(j?['address']),
        phone: jStr(j?['phone']),
        logo: jStr(j?['logo']),
        taxId: jStr(j?['tax']),
        email: jStr(j?['email']),
        website: jStr(j?['web']),
        rep: jStr(j?['rep']),
        repTitle: jStr(j?['title'], 'Giám đốc'),
        bank: jStr(j?['bank']),
        account: jStr(j?['acc']),
      );
    c.id = jStr(j?['id']);
    final o = j?['others'];
    if (o is List) c.others = [for (final m in o) if (m is Map) Company.fromJson(m)];
    return c;
  }
}
