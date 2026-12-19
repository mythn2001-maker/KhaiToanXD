import 'json_util.dart';

class Company {
  String name, address, phone, logo; // logo: base64
  // Thông tin pháp lý dùng cho hợp đồng
  String taxId, email, website, rep, repTitle, bank, account;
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
  factory Company.fromJson(Map? j) => Company(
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
}
