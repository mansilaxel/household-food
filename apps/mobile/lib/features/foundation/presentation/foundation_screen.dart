import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';

class FoundationScreen extends ConsumerWidget {
  const FoundationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Household Food')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Phase 0 foundation', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(
              'The API, database, migrations, health checks, and mobile shell '
              'are ready for Phase 1.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('API base URL'),
                subtitle: Text(config.apiBaseUrl.toString()),
              ),
            ),
            const SizedBox(height: 12),
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('No domain data yet'),
                subtitle: Text(
                  'Authentication, households, recipes, and inventory start in '
                  'later phases.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
