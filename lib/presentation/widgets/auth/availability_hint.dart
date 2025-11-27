import 'package:flutter/material.dart';

enum AvailabilityStatus { ok, error, pending }

class AvailabilityHint extends StatelessWidget {
  final String text;
  final AvailabilityStatus status;

  const AvailabilityHint({
    super.key,
    required this.text,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      AvailabilityStatus.ok => Colors.green,
      AvailabilityStatus.error => Colors.redAccent,
      AvailabilityStatus.pending =>
        Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.8) ??
            Colors.grey,
    };

    return Padding(
      padding: const EdgeInsets.only(top: 6.0),
      child: Row(
        children: [
          if (status == AvailabilityStatus.pending)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          else
            Icon(
              status == AvailabilityStatus.ok
                  ? Icons.check_circle
                  : Icons.error_outline,
              size: 16,
              color: color,
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

