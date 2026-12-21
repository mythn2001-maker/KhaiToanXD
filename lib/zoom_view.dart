import 'dart:math';
import 'package:flutter/material.dart';

// Thanh thu phóng 50–200% cho màn xem PDF
class ZoomView extends StatefulWidget {
  final Widget Function(double pageWidth) builder;
  const ZoomView({super.key, required this.builder});
  @override
  State<ZoomView> createState() => _ZoomViewState();
}

class _ZoomViewState extends State<ZoomView> {
  double zoom = 1;
  void _set(double z) => setState(() => zoom = z.clamp(0.25, 2.0).toDouble());

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth * zoom;
        final fitPage = (box.maxHeight - 48) / 1.414 / box.maxWidth;
        return Column(children: [
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            IconButton(
                tooltip: 'Thu nhỏ',
                icon: const Icon(Icons.remove),
                onPressed: () => _set(max(0.5, zoom - 0.25))),
            Text('${(zoom * 100).round()}%'),
            IconButton(
                tooltip: 'Phóng to',
                icon: const Icon(Icons.add),
                onPressed: () => _set(zoom + 0.25)),
            TextButton(onPressed: () => _set(1), child: const Text('Vừa rộng')),
            TextButton(
                onPressed: () => _set(fitPage), child: const Text('Vừa trang')),
          ]),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: max(w, box.maxWidth),
                child: Center(child: SizedBox(width: w, child: widget.builder(w))),
              ),
            ),
          ),
        ]);
      });
}
