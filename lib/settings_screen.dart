import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'models.dart';
import 'ui.dart';

class SettingsScreen extends StatefulWidget {
  final Company company;
  final VoidCallback onSave;
  const SettingsScreen({super.key, required this.company, required this.onSave});
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsScreen> {
  Company get co => widget.company;
  late final name = TextEditingController(text: co.name);
  late final address = TextEditingController(text: co.address);
  late final phone = TextEditingController(text: co.phone);
  late final tax = TextEditingController(text: co.taxId);
  late final email = TextEditingController(text: co.email);
  late final web = TextEditingController(text: co.website);
  late final rep = TextEditingController(text: co.rep);
  late final repTitle = TextEditingController(text: co.repTitle);
  late final bank = TextEditingController(text: co.bank);
  late final account = TextEditingController(text: co.account);

  void _changed() {
    co.name = name.text.trim();
    co.address = address.text.trim();
    co.phone = phone.text.trim();
    co.taxId = tax.text.trim();
    co.email = email.text.trim();
    co.website = web.text.trim();
    co.rep = rep.text.trim();
    co.repTitle = repTitle.text.trim();
    co.bank = bank.text.trim();
    co.account = account.text.trim();
    widget.onSave();
    setState(() {});
  }

  Future<void> _pickLogo() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 90);
    if (x == null) return;
    co.logo = base64Encode(await x.readAsBytes());
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thông tin công ty')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Hiển thị ở đầu file PDF báo giá.'),
        field(name, 'Tên công ty', onChanged: (_) => _changed()),
        field(address, 'Địa chỉ', onChanged: (_) => _changed()),
        field(phone, 'Số điện thoại', onChanged: (_) => _changed()),
        sectionTitle(context, 'Thông tin cho hợp đồng'),
        field(tax, 'Mã số thuế', onChanged: (_) => _changed()),
        field(email, 'Email', onChanged: (_) => _changed()),
        field(web, 'Website', onChanged: (_) => _changed()),
        field(rep, 'Người đại diện', onChanged: (_) => _changed()),
        field(repTitle, 'Chức vụ', onChanged: (_) => _changed()),
        field(bank, 'Ngân hàng', onChanged: (_) => _changed()),
        field(account, 'Số tài khoản', onChanged: (_) => _changed()),
        sectionTitle(context, 'Logo'),
        if (co.logo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Image.memory(base64Decode(co.logo), height: 100),
          ),
        Row(children: [
          FilledButton.icon(
              icon: const Icon(Icons.image),
              label: Text(co.logo.isEmpty ? 'Chọn ảnh logo' : 'Đổi logo'),
              onPressed: _pickLogo),
          const SizedBox(width: 12),
          if (co.logo.isNotEmpty)
            TextButton(
                onPressed: () {
                  co.logo = '';
                  _changed();
                },
                child: const Text('Xoá logo')),
        ]),
      ]),
    );
  }
}
