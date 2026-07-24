import 'package:flutter/material.dart';

class RepeatCountStepper extends StatelessWidget {
  const RepeatCountStepper({
    super.key,
    required this.count,
    required this.onChanged,
  });

  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _btn(context, Icons.remove, () {
          if (count > 1) onChanged(count - 1);
        }),
        Container(
          constraints: const BoxConstraints(minWidth: 34),
          alignment: Alignment.center,
          child: Text(
            '×$count',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: count > 1 ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
        _btn(context, Icons.add, () {
          if (count < 99) onChanged(count + 1);
        }),
      ],
    );
  }

  Widget _btn(BuildContext context, IconData icon, VoidCallback onTap) {
    return InkResponse(
      onTap: onTap,
      radius: 20,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 20),
      ),
    );
  }
}
