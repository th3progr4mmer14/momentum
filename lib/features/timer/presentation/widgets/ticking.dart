import 'dart:async';

import 'package:flutter/widgets.dart';

/// Repinta varias veces por segundo mientras [active]. Solo refresca lo que
/// se ve: el tiempo sale de la hora actual, no de contar estos repintados.
class Ticking extends StatefulWidget {
  final bool active;
  final WidgetBuilder builder;

  const Ticking({super.key, required this.active, required this.builder});

  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> {
  Timer? _timer;

  void _sync() {
    _timer?.cancel();
    _timer = widget.active
        ? Timer.periodic(
            const Duration(milliseconds: 250),
            (_) => setState(() {}),
          )
        : null;
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(Ticking old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
