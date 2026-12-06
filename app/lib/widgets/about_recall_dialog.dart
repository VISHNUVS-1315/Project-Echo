import 'package:flutter/material.dart';
import 'package:project_echo/core/product_copy.dart';

Future<void> showAboutRecallDialog(BuildContext context, {VoidCallback? onOpenLibrary}) =>
  showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
    title: const Text('Why teams use Recall'),
    content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(ProductCopy.description),
        const SizedBox(height: 20),
        for (final benefit in ProductCopy.benefits) ...[
          Text(benefit.title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(benefit.description),
          const SizedBox(height: 16),
        ],
        const Divider(),
        const Text('For your next teammate', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('A new teammate can ask which design was chosen, then open the note that recorded the reason.'),
        const SizedBox(height: 16),
        const Text(ProductCopy.closing, style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text('Recall uses the records you save. Answer mode and source references show what supports each result.'),
      ],
    ))),
    actions: [
      if (onOpenLibrary != null) TextButton(onPressed: () {
        Navigator.of(dialogContext).pop();
        onOpenLibrary();
      }, child: const Text('Explore library')),
      FilledButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Got it')),
    ],
  ));
