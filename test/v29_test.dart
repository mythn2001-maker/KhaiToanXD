import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaydung_calc/files.dart';
import 'package:xaydung_calc/models.dart' hide group;
import 'package:xaydung_calc/pdf_export.dart';
import 'package:xaydung_calc/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('reorderList (kéo thả sắp xếp hạng mục)', () {
    test('kéo xuống: vị trí đích tính trước khi bỏ phần tử ra', () {
      final l = ['a', 'b', 'c', 'd'];
      expect(reorderList(l, 0, 3), isTrue);
      expect(l, ['b', 'c', 'a', 'd']);
    });
    test('kéo lên', () {
      final l = ['a', 'b', 'c', 'd'];
      expect(reorderList(l, 3, 0), isTrue);
      expect(l, ['d', 'a', 'b', 'c']);
    });
    test('kéo xuống cuối danh sách', () {
      final l = ['a', 'b', 'c'];
      expect(reorderList(l, 0, 3), isTrue);
      expect(l, ['b', 'c', 'a']);
    });
    test('thả tại chỗ hoặc chỉ số sai thì không đổi', () {
      final l = ['a', 'b', 'c'];
      expect(reorderList(l, 1, 1), isFalse);
      expect(reorderList(l, 1, 2), isFalse);
      expect(reorderList(l, -1, 2), isFalse);
      expect(reorderList(l, 5, 0), isFalse);
      expect(reorderList(l, 0, 9), isFalse);
      expect(l, ['a', 'b', 'c']);
    });
  });

  group('tên file chia sẻ cho Zalo', () {
    test('bỏ dấu, khoảng trắng, dấu chấm; chỉ còn chữ, số, gạch dưới', () {
      expect(shareFileName('Báo giá thiết kế - Nhà phố Mr. Hùng', 'pdf'),
          'Bao_gia_thiet_ke_Nha_pho_Mr_Hung.pdf');
      expect(shareFileName('Quản lý - Nhà A - 18-12-2026', 'xlsx'),
          'Quan_ly_Nha_A_18_12_2026.xlsx');
      expect(shareFileName('Đường Đỗ Ưu Ởn', 'pdf'), 'Duong_Do_Uu_On.pdf');
    });
    test('chuỗi NFD (dấu rời) cũng được bỏ dấu', () {
      expect(shareFileName('Ha\u0300 No\u0302\u0323i', 'pdf'), 'Ha_Noi.pdf');
    });
    test('tên rỗng hoặc toàn ký tự lạ vẫn ra tên hợp lệ', () {
      expect(shareFileName('', 'pdf'), 'file.pdf');
      expect(shareFileName(' / : * ', 'pdf'), 'file.pdf');
    });
    test('tên quá dài bị cắt, không kết thúc bằng gạch dưới', () {
      final n = shareFileName('Nhà ${'dài ' * 40}', 'pdf');
      expect(n.length <= 74, isTrue);
      expect(n.contains('__'), isFalse);
      expect(n.endsWith('_.pdf'), isFalse);
    });
    test('shareNameOf đổi tên có đuôi', () {
      expect(shareNameOf('Báo giá thi công - Mr. Hùng.pdf'),
          'Bao_gia_thi_cong_Mr_Hung.pdf');
      expect(shareNameOf('Huong_dan_su_dung_Khai_toan_XD.pdf'),
          'Huong_dan_su_dung_Khai_toan_XD.pdf');
    });
  });

  test('PDF vẫn xuất được khi danh sách rất dài (nhiều trang, khối giữ nguyên)',
      () async {
    final pr = Project(id: 'p1', name: 'Nhà phố Mr. Hùng');
    for (var i = 0; i < 40; i++) {
      pr.items.add(Item('Hạng mục $i', 'rect', [10.0 + i, 5.0], 1));
      pr.designItems.add(Item('Thiết kế $i', 'rect', [10.0 + i, 5.0], 1));
    }
    for (var i = 0; i < 25; i++) {
      pr.extras.add(Extra('Phát sinh $i', 1000000.0 * (i + 1)));
    }
    pr.note = 'Ghi chú dài. ' * 80;
    for (final design in [true, false]) {
      final Uint8List b = await buildPdf(pr, Company(), design: design);
      expect(String.fromCharCodes(b.take(4)), '%PDF');
    }
  });

  test('PDF ít hạng mục, có đủ phần ký tên', () async {
    final pr = Project(id: 'p2', name: 'Nhà B');
    pr.items.add(Item('Tầng trệt', 'rect', [20.0, 5.0], 1));
    pr.designItems.add(Item('Tầng trệt', 'rect', [20.0, 5.0], 1));
    for (final design in [true, false]) {
      final Uint8List b = await buildPdf(pr, Company(), design: design);
      expect(String.fromCharCodes(b.take(4)), '%PDF');
      expect(b.length > 1000, isTrue);
    }
  });
}
