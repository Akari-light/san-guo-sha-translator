import 'package:flutter/material.dart';

import 'package:sgs_sha/core/services/recently_viewed_service.dart';

class ScannerScreen extends StatelessWidget {
  const ScannerScreen({
    super.key,
    required void Function(String, RecordType) onCardTap,
    required VoidCallback onBack,
    required ValueChanged<bool> onNavBarVisibilityChanged,
    required ValueNotifier<bool> activeNotifier,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
