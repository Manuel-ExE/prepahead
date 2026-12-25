import 'package:flutter/material.dart';

/// Makes the unresolved status of a quarantined question explicit wherever a
/// historical answer is reviewed. It does not endorse the stored answer key.
class AcademicReviewNotice extends StatelessWidget {
  const AcademicReviewNotice({
    super.key,
    required this.message,
    this.compact = false,
  });

  final String message;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(compact ? 10 : 14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4DB),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE8C97B)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 18,
          color: Color(0xFF805A13),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Academic review pending',
                style: TextStyle(
                  color: Color(0xFF60450F),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                message,
                style: const TextStyle(
                  color: Color(0xFF60450F),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
