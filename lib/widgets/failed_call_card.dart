import 'package:flutter/material.dart';

/// 결과를 만들지 못한 통화와 그 이유.
class FailedCallCard extends StatelessWidget {
  const FailedCallCard({
    super.key,
    required this.partner,
    required this.message,
  });

  final String partner;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        leading: Icon(
          Icons.error_outline,
          color: Theme.of(context).colorScheme.error,
        ),
        title: Text(
          partner,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(message),
      ),
    );
  }
}
