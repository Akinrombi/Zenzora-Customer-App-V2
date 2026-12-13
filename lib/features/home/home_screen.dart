import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    final greeting = userEmail == null ? 'Hello 👋' : 'Hello, ' + userEmail.split('@').first + ' 👋';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Zenzora', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [IconButton(tooltip: 'Sign out', onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout_rounded))],
      ),
      body: RefreshIndicator(
        onRefresh: refreshStores,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(greeting, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('What would you like today?', style: TextStyle(color: Color(0xFF68766F))),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: const Color(0xFF087F5B), borderRadius: BorderRadius.circular(22)),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your day, delivered.', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('Food, groceries and everyday essentials in one place.', style: TextStyle(color: Colors.white70)),
              ]),
            ),
            const SizedBox(height: 26),
            const Text('Stores accepting orders', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: stores,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) return const _InfoPanel(message: 'We could not load stores. Pull down to retry.');
                final data = snapshot.data ?? [];
                if (data.isEmpty) return const _InfoPanel(message: 'No stores are accepting orders right now. Please check again soon.');
                return Column(children: data.map((store) {
                  final title = (store['store_name'] ?? 'Zenzora store').toString();
                  final address = (store['address'] ?? 'Address not available').toString();
                  final imageUrl = store['store_logo_url']?.toString();
                  final isOpen = store['is_open'] == true;
                  return Card(
                    color: Colors.white,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE8EEEA))),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFFE2F3EC),
                        backgroundImage: imageUrl == null || imageUrl.isEmpty ? null : NetworkImage(imageUrl),
                        child: imageUrl == null || imageUrl.isEmpty ? const Icon(Icons.storefront_rounded, color: Color(0xFF087F5B)) : null,
                      ),
                      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(address + '\n' + (isOpen ? 'Open' : 'Currently closed'), maxLines: 2, overflow: TextOverflow.ellipsis),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  );
                }).toList());
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
    child: Text(message, style: const TextStyle(color: Color(0xFF68766F))),
  );
}
