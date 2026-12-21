import 'contract.dart';
import 'format.dart';
import 'models.dart';
import 'quote_terms.dart';

// Nội dung báo giá để xuất Word (dùng chung bộ dựng .docx với hợp đồng)
ContractDoc buildQuoteDoc(Project pr, Company co, bool design) {
  final t = termsOf(pr, design);
  final q = design ? pr.designTotals : pr.buildTotals;
  final list = design ? pr.designItems : pr.items;
  final area = design ? pr.designArea : pr.totalArea;
  List<String> lines(String? s) =>
      (s ?? '').split('\n').where((l) => l.trim().isNotEmpty).toList();
  final rows = <List<String>>[
    for (var i = 0; i < list.length; i++)
      ['${i + 1}', list[i].name, '${list[i].area.toStringAsFixed(2)} m²'],
    ['', 'Tổng diện tích', '${area.toStringAsFixed(2)} m²'],
    if (!design)
      for (final e in pr.extras) ['', e.name, money(e.amount)],
    ['', 'Cộng', money(q.subtotal)],
    if (q.discount > 0) ['', 'Chiết khấu', '-${money(q.discount)}'],
    if (q.vat > 0) ['', 'VAT', money(q.vat)],
    if (q.rounded) ['', 'Tổng cộng', money(q.sum)],
    ['', q.rounded ? 'GIÁ TRỊ HỢP ĐỒNG (LÀM TRÒN)' : 'TỔNG CỘNG', money(q.total)],
  ];
  return ContractDoc(
    plain: true,
    table: rows,
    title: design ? 'BÁO GIÁ THIẾT KẾ' : 'BÁO GIÁ THI CÔNG',
    no: t['no'] ?? '',
    dateLine: 'Công trình: ${pr.title}. Ngày lập: ${dmyDate(DateTime.tryParse(t['date'] ?? '') ?? DateTime.now())}.',
    basis: const [],
    partyATitle: 'KHÁCH HÀNG',
    partyA: [
      MapEntry('Họ tên', pr.customer),
      MapEntry('Địa chỉ', pr.address),
      MapEntry('Số điện thoại', pr.phone),
    ],
    partyBTitle: 'ĐƠN VỊ BÁO GIÁ',
    partyB: [
      MapEntry('Công ty', co.name),
      MapEntry('Địa chỉ', co.address),
      MapEntry('Số điện thoại', co.phone),
    ],
    clauses: [
      Clause('Nội dung công việc', lines(t['in'])),
      Clause('Không bao gồm', lines(t['out'])),
      Clause('Các đợt thanh toán', lines(t['pay'])),
      Clause('Hiệu lực và ghi chú', [
        'Báo giá có hiệu lực ${t['days']} ngày.',
        ...lines(pr.note),
      ]),
    ],
    signA: 'KHÁCH HÀNG',
    signB: 'ĐẠI DIỆN CÔNG TY',
    signNameA: pr.customer,
    signNameB: co.rep,
  );
}
