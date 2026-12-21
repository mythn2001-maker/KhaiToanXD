import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'cloud.dart';
import 'ui.dart';

// Biểu tượng và chữ tóm tắt trạng thái đồng bộ (dùng ở danh sách công trình)
IconData cloudIcon(Cloud c) {
  switch (c.state) {
    case CloudState.off:
      return Icons.cloud_off;
    case CloudState.ready:
      switch (c.status) {
        case SyncStatus.synced:
          return Icons.cloud_done;
        case SyncStatus.pending:
          return Icons.cloud_upload;
        case SyncStatus.offline:
          return Icons.cloud_off;
        case SyncStatus.error:
          return Icons.error_outline;
      }
    case CloudState.loading:
      return Icons.cloud_sync;
    default:
      return Icons.account_circle_outlined;
  }
}

// Nút Tài khoản ở thanh trên: hình người dùng, kèm chấm nhỏ báo trạng thái đồng bộ
Widget cloudAccountIcon(BuildContext context, Cloud c) {
  final signedIn = c.state == CloudState.ready;
  Color? dot;
  if (signedIn) {
    dot = switch (c.status) {
      SyncStatus.synced => Colors.green.shade600,
      SyncStatus.pending => Colors.orange,
      SyncStatus.offline => Colors.grey,
      SyncStatus.error => Colors.red,
    };
  } else if (c.state == CloudState.loading) {
    dot = Colors.orange;
  }
  return Stack(clipBehavior: Clip.none, children: [
    Icon(signedIn ? Icons.account_circle : Icons.account_circle_outlined),
    if (dot != null)
      Positioned(
        right: -1,
        bottom: -1,
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5)),
        ),
      ),
  ]);
}

String cloudTip(Cloud c) {
  switch (c.state) {
    case CloudState.off:
      return 'Chỉ lưu trên máy này';
    case CloudState.signedOut:
      return 'Đăng nhập để đồng bộ';
    case CloudState.ready:
      switch (c.status) {
        case SyncStatus.synced:
          return 'Đã đồng bộ';
        case SyncStatus.pending:
          return 'Đang gửi thay đổi lên máy chủ';
        case SyncStatus.offline:
          return 'Không có mạng, sẽ đồng bộ khi có mạng';
        case SyncStatus.error:
          return 'Đồng bộ gặp lỗi';
      }
    default:
      return 'Tài khoản';
  }
}

const _webUrl = 'https://khai-toan-xd.web.app';

class CloudScreen extends StatefulWidget {
  const CloudScreen({super.key});
  @override
  State<CloudScreen> createState() => _CloudScreenState();
}

class _CloudScreenState extends State<CloudScreen> {
  final mail = TextEditingController();
  final pass = TextEditingController();
  bool busy = false;
  bool hide = true;
  String? msg;

  Cloud get c => Cloud.I;

  Future<void> _rename() async {
    var name = c.displayName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Tên người dùng'),
        content: TextFormField(
            initialValue: name, autofocus: true, onChanged: (v) => name = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (ok == true && mounted) await _run(() => c.rename(name), ok: 'Đã lưu tên');
  }

  Future<void> _run(Future<String?> Function() f, {String? ok}) async {
    setState(() {
      busy = true;
      msg = null;
    });
    final e = await f();
    if (!mounted) return;
    setState(() {
      busy = false;
      msg = e ?? ok;
    });
  }

  bool _validForm() {
    if (mail.text.trim().isEmpty || pass.text.isEmpty) {
      setState(() => msg = 'Nhập email và mật khẩu.');
      return false;
    }
    return true;
  }

  Widget _info(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t, style: const TextStyle(fontSize: 14, height: 1.4)),
      );

  Widget _msgBox() => msg == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(msg!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        );

  Widget _signedOut() => ListView(padding: const EdgeInsets.all(16), children: [
        _info('Đăng nhập để dữ liệu công trình của bạn tự đồng bộ giữa điện thoại và máy tính. '
            'Mỗi tài khoản có dữ liệu riêng. App vẫn dùng được khi không có mạng. '
            'Máy đang có dữ liệu chưa đăng nhập thì dữ liệu đó sẽ thuộc về tài khoản đầu tiên đăng nhập.'),
        TextField(
            controller: mail,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email')),
        const SizedBox(height: 10),
        TextField(
            controller: pass,
            obscureText: hide,
            decoration: InputDecoration(
                labelText: 'Mật khẩu',
                suffixIcon: IconButton(
                    icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => hide = !hide)))),
        const SizedBox(height: 14),
        FilledButton(
            onPressed: busy
                ? null
                : () {
                    if (_validForm()) _run(() => c.signInEmail(mail.text, pass.text));
                  },
            child: const Text('Đăng nhập')),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: busy
                ? null
                : () {
                    if (_validForm()) {
                      _run(() => c.register(mail.text, pass.text));
                    }
                  },
            child: const Text('Tạo tài khoản mới')),
        const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Tạo tài khoản bằng email sẽ có email xác nhận gửi đến (không bắt buộc bấm). '
                'Nhớ nhập đúng email để còn lấy lại mật khẩu khi quên.',
                style: TextStyle(fontSize: 12, color: Colors.black54))),
        TextButton(
            onPressed: busy
                ? null
                : () {
                    if (mail.text.trim().isEmpty) {
                      setState(() => msg = 'Nhập email trước, rồi bấm Quên mật khẩu.');
                      return;
                    }
                    _run(() => c.resetPassword(mail.text),
                        ok: 'Đã gửi email đặt lại mật khẩu. Kiểm tra hộp thư (cả thư rác).');
                  },
            child: const Text('Quên mật khẩu')),
        const Divider(height: 28),
        OutlinedButton.icon(
            icon: const Icon(Icons.login),
            onPressed: busy ? null : () => _run(c.signInGoogle),
            label: const Text('Đăng nhập bằng Google')),
        _msgBox(),
        if (busy)
          const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Center(child: CircularProgressIndicator())),
      ]);

  Widget _ready() {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: ListTile(
          leading: Icon(cloudIcon(c), color: brand),
          title: Text(c.displayName.isEmpty ? 'Chưa đặt tên' : c.displayName),
          subtitle: Text('${c.email}\n${cloudTip(c)}'),
          trailing: IconButton(
              tooltip: 'Sửa tên',
              icon: const Icon(Icons.edit),
              onPressed: _rename),
        ),
      ),
      if (c.photosPending > 0)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Ảnh đang chờ đồng bộ: ${c.photosPending}',
                style: const TextStyle(fontSize: 13, color: Colors.black54))),
      if (c.status == SyncStatus.error && c.lastError != null)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(c.lastError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 8),
      _info('Dữ liệu của tài khoản này (công trình, hệ số/đơn giá, thông tin công ty, '
          'danh bạ thợ) tự đồng bộ giữa các thiết bị đăng nhập cùng tài khoản. '
          'Mỗi tài khoản có dữ liệu riêng, không liên quan đến tài khoản khác.\n\n'
          'Ảnh biên lai và ảnh nhật ký chỉ lưu trên điện thoại đã chụp, không đồng bộ. '
          'Nhớ xuất file sao lưu định kỳ để không mất ảnh.'),
      Card(
        child: ListTile(
          leading: const Icon(Icons.computer, color: brand),
          title: const Text('Dùng trên máy tính'),
          subtitle: const Text(_webUrl),
          trailing: Wrap(children: [
            IconButton(
                tooltip: 'Sao chép link',
                icon: const Icon(Icons.copy),
                onPressed: () async {
                  await Clipboard.setData(const ClipboardData(text: _webUrl));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã sao chép link')));
                  }
                }),
            IconButton(
                tooltip: 'Chia sẻ (Zalo...)',
                icon: const Icon(Icons.share),
                onPressed: () =>
                    SharePlus.instance.share(ShareParams(text: _webUrl))),
          ]),
        ),
      ),
      OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (d) => AlertDialog(
                title: const Text('Đăng xuất?'),
                content: const Text('Dữ liệu trong máy vẫn giữ nguyên, nhưng sẽ ngừng '
                    'đồng bộ cho đến khi đăng nhập lại. Nếu đăng nhập bằng tài khoản khác '
                    'trên máy này, dữ liệu trong máy sẽ được lưu thành một bản tự lưu rồi '
                    'thay bằng dữ liệu của tài khoản đó.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(d, false),
                      child: const Text('Huỷ')),
                  FilledButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: const Text('Đăng xuất')),
                ],
              ),
            );
            if (ok == true) await c.signOut();
          },
          label: const Text('Đăng xuất')),
    ]);
  }

  Widget _off() => ListView(padding: const EdgeInsets.all(16), children: [
        _info(c.initError != null
            ? 'Không khởi tạo được Firebase. Kiểm tra lại thông tin trong lib/firebase_config.dart.\n\n${c.initError}'
            : 'App chưa được nối với Firebase nên chỉ lưu dữ liệu trên máy này. '
                'Làm theo HUONG_DAN_FIREBASE.md, điền thông tin vào lib/firebase_config.dart '
                'rồi build lại để bật đăng nhập và đồng bộ.'),
      ]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final Widget body;
          switch (c.state) {
            case CloudState.off:
              body = _off();
            case CloudState.loading:
              body = const Center(child: CircularProgressIndicator());
            case CloudState.signedOut:
              body = _signedOut();
            case CloudState.ready:
              body = _ready();
          }
          return Scaffold(
            appBar: AppBar(
                title: Text(c.state == CloudState.ready ? 'Tài khoản' : 'Đăng nhập')),
            body: body,
          );
        },
      );
}
