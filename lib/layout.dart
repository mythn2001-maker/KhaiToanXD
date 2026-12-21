import 'package:flutter/material.dart';

// Bố cục theo bề rộng: điện thoại giữ một cột, máy tính chia hai cột
bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 1000;

// Đánh dấu khối nằm ở cột phải trên máy tính
class Side extends StatelessWidget {
  final Widget child;
  const Side(this.child, {super.key});
  @override
  Widget build(BuildContext context) => child;
}

Widget adaptiveList(BuildContext c, EdgeInsets padding, List<Widget> items) {
  if (!isWide(c)) return ListView(padding: padding, children: items);
  Widget col(Iterable<Widget> w) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: w.toList());
  return SingleChildScrollView(
    padding: padding,
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: 3, child: col(items.where((w) => w is! Side))),
      const SizedBox(width: 16),
      Expanded(flex: 2, child: col(items.whereType<Side>())),
    ]),
  );
}
