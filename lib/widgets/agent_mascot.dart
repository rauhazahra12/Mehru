import 'package:flutter/material.dart';

import '../core/theme/mehru_colors.dart';

class AgentMascot extends StatefulWidget {
  const AgentMascot({
    super.key,
    required this.thinking,
    required this.name,
    required this.asset,
  });
  final bool thinking;
  final String name, asset;
  @override
  State<AgentMascot> createState() => AgentMascotState();
}

class AgentMascotState extends State<AgentMascot>
    with TickerProviderStateMixin {
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  )..repeat(reverse: true);
  late final _greeting = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  )..forward();

  @override
  void dispose() {
    _float.dispose();
    _greeting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.thinking
        ? '${widget.name} is thinking'
        : '${widget.name}, the flower mascot',
    child: AnimatedBuilder(
      animation: Listenable.merge([_float, _greeting]),
      child: ClipOval(
        child: Image.asset(
          widget.asset,
          width: 146,
          height: 152,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(
            Icons.local_florist,
            color: MehruColors.rose,
            size: 120,
          ),
        ),
      ),
      builder: (context, child) {
        final reduce = MediaQuery.disableAnimationsOf(context);
        final lift = reduce
            ? 0.0
            : Curves.easeInOut.transform(_float.value) * 7;
        final scale = reduce
            ? 1.0
            : 0.88 + 0.12 * Curves.easeOutBack.transform(_greeting.value);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 19),
          child: Column(
            children: [
              Transform.translate(
                offset: Offset(0, -lift),
                child: Transform.scale(
                  scale: widget.thinking && !reduce
                      ? scale + _float.value * 0.035
                      : scale,
                  child: child,
                ),
              ),
              if (widget.thinking) Text('${widget.name} is thinking…'),
            ],
          ),
        );
      },
    ),
  );
}
