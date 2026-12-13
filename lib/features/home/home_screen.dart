import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/widgets/premium_motion.dart';
import '../../theme/zenzora_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Map<String, dynamic>>> stores;

  @override
  void initState() {
    super.initState();
    stores = loadStores();
  }

  Future<List<Map<String, dynamic>>> loadStores() async {
    final rows = await Supabase.instance.client
        .from('vendors')
        .select('id,store_name,address,is_open,store_logo_url,store_type,accepting_orders')
        .eq('accepting_orders', true)
        .order('store_name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> refreshStores() async {
    setState(() => stores = loadStores());
    await stores;
  }

  @override
  Widget build(BuildContext context) {
    final userEmail = Supabase.instance.client.auth.currentUser?.email;
    final greeting = userEmail == null
        ? 'Hello 👋'
        : 'Hello, ${userEmail.split('@').first} 👋';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Zenzora'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => Supabase.instance.client.auth.signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: ZenzoraTheme.green,
        onRefresh: refreshStores,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(greeting, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('What would you like today?'),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [ZenzoraTheme.green, ZenzoraTheme.greenDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: ZenzoraTheme.green.withValues(alpha: 0.16),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your day, delivered.',
                    style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
                  SizedBox(height: 7),
                  Text('Food, groceries and everyday essentials in one place.',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 26),
            const Text('Stores accepting orders',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: stores,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Column(
                    children: [
                      StoreCardSkeleton(),
                      StoreCardSkeleton(),
                      StoreCardSkeleton(),
                    ],
                  );
                }
                if (snapshot.hasError) {
                  return _InfoPanel(
                    message: 'We could not load stores. Pull down to try again.',
                    action: 'Retry',
                    onAction: refreshStores,
                  );
                }
                final data = snapshot.data ?? [];
                if (data.isEmpty) {
                  return const _InfoPanel(
                    message: 'No stores are accepting orders right now. Please check again soon.',
                  );
                }
                return Column(
                  children: data.map((store) {
                    final title = (store['store_name'] ?? 'Zenzora store').toString();
                    final address = (store['address'] ?? 'Address not available').toString();
                    final imageUrl = store['store_logo_url']?.toString();
                    final isOpen = store['is_open'] == true;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: ZenzoraTheme.border),
                        boxShadow: const [
                          BoxShadow(color: Color(0x080E2418), blurRadius: 14, offset: Offset(0, 5)),
                        ],
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: Container(
                            width: 58,
                            height: 58,
                            color: const Color(0xFFE6F5EE),
                            child: imageUrl == null || imageUrl.isEmpty
                                ? const Icon(Icons.storefront_rounded, color: ZenzoraTheme.green, size: 28)
                                : Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.storefront_rounded, color: ZenzoraTheme.green, size: 28,
                                    ),
                                  ),
                          ),
                        ),
                        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            '$address\n${isOpen ? 'Open now' : 'Currently closed'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right_rounded, color: ZenzoraTheme.green),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.message, this.action, this.onAction});
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: ZenzoraTheme.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: const TextStyle(color: ZenzoraTheme.muted, height: 1.4)),
        if (action != null) ...[
          const SizedBox(height: 10),
          TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}
