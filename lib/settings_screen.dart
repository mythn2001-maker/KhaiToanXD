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

  void _changed() {
    co.name = name.text.trim();
    co.address = address.text.trim();
    co.phone = phone.text.trim();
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
