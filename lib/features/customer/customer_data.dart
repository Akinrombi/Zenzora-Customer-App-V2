import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

final supabase = Supabase.instance.client;

class CustomerStore {
  CustomerStore(this.data, this.items);
  final Map<String, dynamic> data;
  final List<Map<String, dynamic>> items;
  String get id => data['id'].toString();
  String get name => (data['store_name'] ?? 'Zenzora store').toString();
  String get address => (data['address'] ?? 'Address not available').toString();
  String get type => (data['store_type'] ?? 'restaurant').toString();
  bool get open => data['is_open'] == true && data['accepting_orders'] == true;
  String? get image {
    for (final item in items) {
      final url = item['image_url']?.toString();
      if (url != null && url.startsWith('http')) return url;
    }
    final logo = data['store_logo_url']?.toString();
    if (logo != null && logo.startsWith('http')) return logo;
    return null;
  }
  double? get rating => double.tryParse(data['rating']?.toString() ?? '');
  int get ratingCount => int.tryParse(data['rating_count']?.toString() ?? '') ?? 0;
}

class CustomerData {
  // Home and Food tabs share one in-flight store request instead of issuing
  // duplicate vendor/menu/review queries during the same app launch.
  static final Map<String, Future<List<CustomerStore>>> _storeRequests = {};

  static String get userId => supabase.auth.currentUser!.id;

  static void invalidateStoresCache() => _storeRequests.clear();

  static Future<String?> customerName() async {
    final user = supabase.auth.currentUser;
    if (user == null) return null;
    try {
      final row = await supabase.from('customer_profiles')
          .select('full_name').eq('id', user.id).maybeSingle();
      final name = (row?['full_name'] ?? user.userMetadata?['full_name'] ?? '').toString().trim();
      if (name.isEmpty) return null;
      return name.split(RegExp(r'\s+')).first;
    } catch (_) {
      final name = (user.userMetadata?['full_name'] ?? '').toString().trim();
      return name.isEmpty ? null : name.split(RegExp(r'\s+')).first;
    }
  }

  static Future<List<CustomerStore>> stores({String? type}) async {
    final key = type ?? 'all';
    final existing = _storeRequests[key];
    if (existing != null) return existing;
    final request = _loadStores(type: type);
    _storeRequests[key] = request;
    try {
      return await request;
    } catch (_) {
      _storeRequests.remove(key);
      rethrow;
    }
  }

  static Future<List<CustomerStore>> _loadStores({String? type}) async {
    final rows = await supabase.from('customer_vendors')
        .select('id,store_name,address,is_open,accepting_orders,store_logo_url,store_type')
        .eq('accepting_orders', true)
        .order('store_name');
    final ids = (rows as List).map((r) => r['id'].toString()).toList();
    if (ids.isEmpty) return [];
    final rawItems = await supabase.from('menu_items')
        .select('id,vendor_id,name,description,price,image_url,category,in_stock,product_type,department')
        .inFilter('vendor_id', ids)
        .eq('in_stock', true)
        .order('name');
    final items = List<Map<String, dynamic>>.from(rawItems);
    final byVendor = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      byVendor.putIfAbsent(item['vendor_id'].toString(), () => []).add(item);
    }
    final unique = <String, CustomerStore>{};
    for (final raw in rows) {
      final data = Map<String, dynamic>.from(raw);
      final key = '${data['store_name']}'.trim().toLowerCase() + '|' +
          '${data['address']}'.trim().toLowerCase();
      final candidate = CustomerStore(data, byVendor[data['id'].toString()] ?? []);
      final existing = unique[key];
      final score = (candidate.image != null ? 1000 : 0) + candidate.items.length;
      final oldScore = existing == null ? -1 :
          (existing.image != null ? 1000 : 0) + existing.items.length;
      if (existing == null || score > oldScore) unique[key] = candidate;
    }
    try {
      final reviews = await supabase.from('customer_reviews')
          .select('vendor_id,rating').inFilter('vendor_id', ids);
      final sums = <String, double>{};
      final counts = <String, int>{};
      for (final row in reviews) {
        final id = row['vendor_id'].toString();
        sums[id] = (sums[id] ?? 0) + (double.tryParse(row['rating'].toString()) ?? 0);
        counts[id] = (counts[id] ?? 0) + 1;
      }
      for (final store in unique.values) {
        final id = store.id;
        if ((counts[id] ?? 0) > 0) {
          store.data['rating'] = (sums[id]! / counts[id]!).toStringAsFixed(1);
          store.data['rating_count'] = counts[id];
        }
      }
    } catch (_) {}
    final result = unique.values.toList();
    if (type != null && type != 'all') {
      result.removeWhere((s) => type == 'food'
          ? !['restaurant'].contains(s.type)
          : !['supermarket','grocery','convenience','drinks','household'].contains(s.type));
    }
    return result;
  }

  static Future<List<Map<String, dynamic>>> addresses() async {
    if (supabase.auth.currentUser == null) return [];
    final rows = await supabase.from('customer_addresses').select()
        .eq('customer_id', userId).order('is_default', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<Map<String, dynamic>?> profile() async {
    if (supabase.auth.currentUser == null) return null;
    return supabase.from('customer_profiles').select()
        .eq('id', userId).maybeSingle();
  }

  static Future<Map<String, dynamic>?> wallet() async {
    if (supabase.auth.currentUser == null) return null;
    return supabase.from('customer_wallets').select('balance')
        .eq('user_id', userId).maybeSingle();
  }

  static Future<List<Map<String, dynamic>>> activity() async {
    if (supabase.auth.currentUser == null) return [];
    final rows = await supabase.from('orders')
        .select('id,order_number,vendor_id,customer_name,items,total,delivery_fee,discount_amount,refunded_amount,is_partially_refunded,status,payment_status,created_at,delivered_at,delivery_address')
        .eq('customer_id', userId).order('created_at', ascending: false).limit(50);
    return List<Map<String, dynamic>>.from(rows);
  }
}

class CartLine {
  CartLine({required this.item, this.quantity = 1});
  final Map<String, dynamic> item;
  int quantity;
  double get price => double.tryParse(item['price'].toString()) ?? 0;
  double get total => price * quantity;
}

class CustomerCart {
  static final CustomerCart instance = CustomerCart._();
  CustomerCart._();
  final List<CartLine> lines = [];
  String? vendorId;
  String? vendorName;
  int get count => lines.fold(0, (sum, line) => sum + line.quantity);
  double get subtotal => lines.fold(0, (sum, line) => sum + line.total);
  void add(Map<String, dynamic> item, String storeId, String storeName) {
    if (vendorId != null && vendorId != storeId) {
      throw StateError('Your basket already contains items from another store. Clear it before switching stores.');
    }
    vendorId = storeId;
    vendorName = storeName;
    final id = item['id'].toString();
    final existing = lines.where((line) => line.item['id'].toString() == id);
    if (existing.isNotEmpty) {
      existing.first.quantity++;
    } else {
      lines.add(CartLine(item: item));
    }
  }
  void change(CartLine line, int delta) {
    line.quantity += delta;
    if (line.quantity <= 0) lines.remove(line);
    if (lines.isEmpty) { vendorId = null; vendorName = null; }
  }
  void clear() { lines.clear(); vendorId = null; vendorName = null; }
}

class PaymentMethodPreference {
 static const _key='zenzora_customer_payment_method';
 static String selected='paystack';
 static Future<void> load() async {
  final prefs=await SharedPreferences.getInstance();
  final value=prefs.getString(_key);
  if(value!=null&&['paystack','wallet','pay_on_delivery'].contains(value))selected=value;
 }
 static Future<void> save(String value) async {
  if(!['paystack','wallet','pay_on_delivery'].contains(value))return;
  selected=value;
  final prefs=await SharedPreferences.getInstance();
  await prefs.setString(_key,value);
 }
}

class AppThemePreference {
 static const _key='zenzora_customer_theme_mode';
 static final ValueNotifier<ThemeMode> notifier=ValueNotifier<ThemeMode>(ThemeMode.light);
 static Future<void> load() async {
  final prefs=await SharedPreferences.getInstance();
  notifier.value=prefs.getString(_key)=='dark'?ThemeMode.dark:ThemeMode.light;
 }
 static Future<void> setMode(ThemeMode mode) async {
  notifier.value=mode;
  final prefs=await SharedPreferences.getInstance();
  await prefs.setString(_key,mode==ThemeMode.dark?'dark':'light');
 }
}
