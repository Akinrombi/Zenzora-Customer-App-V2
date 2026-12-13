import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../customer/customer_data.dart';
import '../../shared/widgets/premium_motion.dart';
import '../../theme/zenzora_theme.dart';

const foodFallback='https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=1000&q=85';
String ngn(dynamic v)=>'₦${(double.tryParse('$v')??0).toStringAsFixed(0)}';

class HomeScreen extends StatefulWidget {
 const HomeScreen({super.key});
 @override State<HomeScreen> createState()=>_HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen>{
 int tab=0;
 @override Widget build(BuildContext context)=>Scaffold(
 body:SafeArea(child:IndexedStack(index:tab,children:[
  HomeTab(onFood:()=>setState(()=>tab=1)),
  FoodTab(),
  const RideTab(),
  const ProfileTab(),
 ])),
 bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),indicatorColor:ZenzoraTheme.green.withValues(alpha:.12),destinations:const[
  NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Home'),
  NavigationDestination(icon:Icon(Icons.restaurant_outlined),selectedIcon:Icon(Icons.restaurant),label:'Food'),
  NavigationDestination(icon:Icon(Icons.directions_car_outlined),selectedIcon:Icon(Icons.directions_car),label:'Rides'),
  NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profile'),
 ]));
}

class HomeTab extends StatefulWidget{
 const HomeTab({super.key,required this.onFood});final VoidCallback onFood;
 @override State<HomeTab> createState()=>_HomeTabState();
}
class _HomeTabState extends State<HomeTab>{
 late Future<List<CustomerStore>> stores;late Future<String?> name;
 @override void initState(){super.initState();stores=CustomerData.stores();name=CustomerData.customerName();}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:()async{setState(()=>stores=CustomerData.stores());await stores;},child:ListView(padding:const EdgeInsets.all(18),children:[
  Row(children:[const Text('Zenzora',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900)),const Spacer(),const Icon(Icons.location_on,color:ZenzoraTheme.green),const Text('Lagos'),_CartButton(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CartScreen())))]),
  const SizedBox(height:20),
  FutureBuilder<String?>(future:name,builder:(c,s)=>Text(s.data==null?'Hello there 👋':'Hello, ${s.data} 👋',style:const TextStyle(fontSize:27,fontWeight:FontWeight.w900))),
  const Text('What would you like today?',style:TextStyle(color:ZenzoraTheme.muted)),
  const SizedBox(height:18),
  InkWell(onTap:widget.onFood,child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:ZenzoraTheme.border)),child:const Row(children:[Icon(Icons.search,color:ZenzoraTheme.green),SizedBox(width:10),Text('Search food, stores...'),Spacer(),Icon(Icons.tune)]))),
  const SizedBox(height:15),
  SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,children:['All','Rice','Shawarma','Burgers','Pizza','Local','Drinks','Groceries','Pharmacy'].map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ActionChip(label:Text(x),onPressed:widget.onFood))).toList())),
  const SizedBox(height:18),
  Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[ZenzoraTheme.green,ZenzoraTheme.greenDark]),borderRadius:BorderRadius.circular(22)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Your day, delivered.',style:TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w900)),const SizedBox(height:7),const Text('Food, groceries and everyday essentials in one place.',style:TextStyle(color:Colors.white)),const SizedBox(height:12),FilledButton.tonal(onPressed:widget.onFood,child:const Text('Order Now'))])),
  const SizedBox(height:22),const Text('Stores accepting orders',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
  FutureBuilder<List<CustomerStore>>(future:stores,builder:(c,s){
   if(s.connectionState==ConnectionState.waiting)return const Column(children:[StoreCardSkeleton(),StoreCardSkeleton(),StoreCardSkeleton()]);
   if(s.hasError)return const Padding(padding:EdgeInsets.all(20),child:Text('Could not load stores. Pull down to retry.'));
   final rows=s.data??[];if(rows.isEmpty)return const Text('No stores are accepting orders right now.');
   return Column(children:rows.map((v)=>StoreTile(store:v)).toList());
  }),
 ]));
}

class FoodTab extends StatefulWidget{const FoodTab({super.key});@override State<FoodTab> createState()=>_FoodTabState();}
class _FoodTabState extends State<FoodTab>{
 final search=TextEditingController();String category='All';late Future<List<CustomerStore>> stores;
 @override void initState(){super.initState();stores=CustomerData.stores();}
 @override void dispose(){search.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
  Row(children:[const Expanded(child:Text('Food & shops',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900))),IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CartScreen())),icon:const Icon(Icons.shopping_bag_outlined))]),
  TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search food, stores...')),
  const SizedBox(height:12),
  Wrap(spacing:8,children:['All','Restaurants','Rice','Shawarma','Burgers','Pizza','Local','Drinks','Groceries','Household'].map((x)=>ChoiceChip(label:Text(x),selected:category==x,onSelected:(_)=>setState(()=>category=x))).toList()),
  const SizedBox(height:12),
  FutureBuilder<List<CustomerStore>>(future:stores,builder:(c,s){
   if(s.connectionState==ConnectionState.waiting)return const Column(children:[StoreCardSkeleton(),StoreCardSkeleton()]);
   if(s.hasError)return TextButton(onPressed:()=>setState(()=>stores=CustomerData.stores()),child:const Text('Retry loading stores'));
   var rows=s.data??[];
   if(category=='Restaurants')rows=rows.where((x)=>x.type=='restaurant').toList();
   if(category=='Groceries'||category=='Drinks'||category=='Household')rows=rows.where((x)=>x.type!='restaurant').toList();
   if(['Rice','Shawarma','Burgers','Pizza','Local'].contains(category)){final q=category.toLowerCase();rows=rows.where((x)=>x.items.any((i)=>(i['category']??'').toString().toLowerCase().contains(q)||(i['name']??'').toString().toLowerCase().contains(q))).toList();}
   final q=search.text.trim().toLowerCase();
   if(q.isNotEmpty)rows=rows.where((x)=>x.name.toLowerCase().contains(q)||x.address.toLowerCase().contains(q)||x.items.any((i)=>i['name'].toString().toLowerCase().contains(q))).toList();
   if(rows.isEmpty)return const Text('No matching stores found.');
   return Column(children:rows.map((x)=>StoreTile(store:x)).toList());
  }),
 ]);
}

class StoreTile extends StatelessWidget{
 const StoreTile({super.key,required this.store});final CustomerStore store;
 @override Widget build(BuildContext context){
  final url=store.image??foodFallback;
  return PremiumTiltCard(child:Card(elevation:0,margin:const EdgeInsets.only(bottom:14),clipBehavior:Clip.antiAlias,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(19),side:const BorderSide(color:ZenzoraTheme.border)),child:InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>VendorScreen(store:store))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Stack(children:[Image.network(url,height:165,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,height:165,width:double.infinity,fit:BoxFit.cover)),if(store.rating!=null)Positioned(left:12,top:12,child:Chip(avatar:const Icon(Icons.star,color:Color(0xFFFFB020),size:16),label:Text(store.rating!.toStringAsFixed(1))))]),
   Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(store.name,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),const SizedBox(height:4),Text('${store.address} • ${store.open?'Open now':'Closed'}',style:const TextStyle(color:ZenzoraTheme.muted)),Text('${store.items.length} available menu items • Delivery fee at checkout',style:const TextStyle(color:ZenzoraTheme.muted,fontSize:12))]))
  ]))));
 }
}

class VendorScreen extends StatelessWidget{
 const VendorScreen({super.key,required this.store});final CustomerStore store;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(store.name),actions:[IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CartScreen())),icon:const Icon(Icons.shopping_bag_outlined))]),body:ListView(padding:const EdgeInsets.only(bottom:24),children:[
  Image.network(store.image??foodFallback,height:210,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,height:210,fit:BoxFit.cover)),
  Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(store.name,style:const TextStyle(fontSize:24,fontWeight:FontWeight.w900)),Text(store.address,style:const TextStyle(color:ZenzoraTheme.muted)),const SizedBox(height:18),const Text('Menu',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
    for(final item in store.items)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            (item['image_url'] ?? foodFallback).toString(),
            width: 72, height: 72, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Image.network(foodFallback, width: 72, height: 72, fit: BoxFit.cover),
          ),
        ),
        title: Text(item['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(ngn(item['price'])),
        trailing: FilledButton(
          onPressed: store.open ? () {
            try {
              CustomerCart.instance.add(item, store.id, store.name);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to basket')));
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
            }
          } : null,
          child: const Text('ADD'),
        ),
      ),
  ]))
 ]));
}

class CartScreen extends StatefulWidget{const CartScreen({super.key});@override State<CartScreen> createState()=>_CartScreenState();}
class _CartScreenState extends State<CartScreen>{
 @override Widget build(BuildContext context){final cart=CustomerCart.instance;return Scaffold(appBar:AppBar(title:const Text('Your basket')),body:cart.lines.isEmpty?const Center(child:Text('Your basket is empty')):Column(children:[
  Expanded(child:ListView(padding:const EdgeInsets.all(16),children:[Text(cart.vendorName??'Order',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),for(final line in cart.lines)ListTile(title:Text(line.item['name'].toString()),subtitle:Text(ngn(line.price)),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:()=>setState(()=>cart.change(line,-1)),icon:const Icon(Icons.remove_circle_outline)),Text('${line.quantity}'),IconButton(onPressed:()=>setState(()=>cart.change(line,1)),icon:const Icon(Icons.add_circle_outline))])),const Divider(),Text('Subtotal: ${ngn(cart.subtotal)}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900))])),
  SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CheckoutScreen())),child:const Text('Continue to Checkout'))))
 ]));}
}

class CheckoutScreen extends StatefulWidget{const CheckoutScreen({super.key});@override State<CheckoutScreen> createState()=>_CheckoutScreenState();}
class _CheckoutScreenState extends State<CheckoutScreen>{
 late Future<List<Map<String,dynamic>>> addresses;String? selected;String method='paystack';bool busy=false;
 @override void initState(){super.initState();addresses=CustomerData.addresses();}
 Future<void> submit() async {
    final rows = await addresses;
    if (!mounted) return;
    final a = rows.firstWhere((x) => x['id'].toString() == selected, orElse: () => {});
    if (a.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add and select a saved delivery address first.')));
      return;
    }
    if (a['lat'] == null || a['lng'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This saved address needs a map pin.')));
      return;
    }
    setState(() => busy = true);
    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('Sign in before placing an order.');
      final profile = await CustomerData.profile();
      final customerName = (profile?['full_name'] ?? user.userMetadata?['full_name'] ?? '').toString();
      final customerPhone = (profile?['phone'] ?? '').toString();
      if (customerName.isEmpty || customerPhone.isEmpty) throw Exception('Complete your name and phone in Profile first.');
      final cart = CustomerCart.instance;
      final response = await supabase.functions.invoke('create-customer-order', body: {
        'vendor_id': cart.vendorId,
        'items': cart.lines.map((line) => {'menu_item_id': line.item['id'], 'quantity': line.quantity}).toList(),
        'delivery_address': a['address'],
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'payment_method': method,
        'delivery_lat': a['lat'],
        'delivery_lng': a['lng'],
      });
      final data = Map<String, dynamic>.from(response.data);
      if (response.status >= 400 || data['error'] != null) throw Exception(data['error'] ?? 'Order could not be created.');
      final orderId = data['order_id'].toString();
      if (method == 'paystack') {
        final init = await supabase.functions.invoke('paystack-initialize', body: {'order_id': orderId, 'platform': 'native'});
        final payment = Map<String, dynamic>.from(init.data);
        if (init.status >= 400) throw Exception(payment['error'] ?? 'Paystack could not start.');
        await launchUrl(Uri.parse(payment['authorization_url']), mode: LaunchMode.externalApplication);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Complete payment in your browser. Zenzora will verify it when you return.')));
        return;
      }
      cart.clear();
      if (mounted) {
        await showDialog(context: context, builder: (_) => AlertDialog(
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const AnimatedSuccessCheck(size: 86),
            const SizedBox(height: 12),
            const Text('Your food don land soon!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text('Order: $orderId'),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
        ));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: ZenzoraTheme.danger, content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Checkout')),body:ListView(padding:const EdgeInsets.all(18),children:[
  const Text('Delivery address',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
  FutureBuilder<List<Map<String,dynamic>>>(
    future: addresses,
    builder: (c, s) {
      final rows = s.data ?? [];
      if (s.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
      if (rows.isEmpty) return const Text('No saved address. Add one with a map pin in your customer account first.');
      selected ??= rows.first['id'].toString();
      return Column(children: rows.map((a) => RadioListTile<String>(
        value: a['id'].toString(),
        groupValue: selected,
        title: Text(a['label'] ?? 'Address'),
        subtitle: Text(a['address']),
        onChanged: (v) => setState(() => selected = v),
      )).toList());
    },
  ),
  const SizedBox(height:16),const Text('Payment method',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
  for(final x in {'paystack':'Paystack','wallet':'Zenzora Wallet','pay_on_delivery':'Cash on delivery'}.entries)RadioListTile<String>(value:x.key,groupValue:method,title:Text(x.value),onChanged:(v)=>setState(()=>method=v!)),
  FilledButton(onPressed:busy?null:submit,child:busy?const CircularProgressIndicator(color:Colors.white):const Text('Place Order')),
 ]));
}

class RideTab extends StatefulWidget{const RideTab({super.key});@override State<RideTab> createState()=>_RideTabState();}
class _RideTabState extends State<RideTab>{
 final from=TextEditingController(),to=TextEditingController();Map<String,dynamic>? quote;bool busy=false;String method='cash';
 @override void dispose(){from.dispose();to.dispose();super.dispose();}
 Future<void> request(String action)async{setState(()=>busy=true);try{final p=await CustomerData.profile();final r=await supabase.functions.invoke('ride-booking',body:{'action':action,'pickup_address':from.text,'destination_address':to.text,'customer_phone':p?['phone']??'','payment_method':method});final d=Map<String,dynamic>.from(r.data);if(r.status>=400)throw Exception(d['error']??'Ride request failed');if(action=='quote'){setState(()=>quote=d);}else{final rideId=d['ride_request_id'].toString();if(method=='paystack'){final init=await supabase.functions.invoke('ride-payment',body:{'action':'initialize','ride_request_id':rideId,'platform':'native'});final pay=Map<String,dynamic>.from(init.data);if(init.status>=400)throw Exception(pay['error']??'Could not start ride payment');await launchUrl(Uri.parse(pay['authorization_url']),mode:LaunchMode.externalApplication);}if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(method=='paystack'?'Complete ride payment in your browser and return to Zenzora.':'Ride requested: $rideId')));}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(20),children:[const Text('Book a ride',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900)),const SizedBox(height:18),TextField(controller:from,decoration:const InputDecoration(labelText:'Pickup location')),const SizedBox(height:12),TextField(controller:to,decoration:const InputDecoration(labelText:'Destination')),const SizedBox(height:15),for(final x in {'cash':'Cash','paystack':'Paystack','wallet':'Wallet'}.entries)RadioListTile<String>(value:x.key,groupValue:method,title:Text(x.value),onChanged:(v)=>setState(()=>method=v!)),FilledButton(onPressed:busy?null:()=>request('quote'),child:const Text('Calculate Fare')),if(quote!=null)...[const SizedBox(height:16),Text(ngn(quote!['estimated_fare']),style:const TextStyle(fontSize:28,fontWeight:FontWeight.w900)),Text('${quote!['distance_km']} km • ${quote!['estimated_duration_minutes']} min'),FilledButton(onPressed:busy?null:()=>request('create'),child:const Text('Book Ride'))]]);
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});
  @override
  Widget build(BuildContext context) {
    if (supabase.auth.currentUser == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Browsing as guest', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
          const Text('Sign in to save addresses, use your wallet and place orders.'),
          FilledButton(
            onPressed: () => supabase.auth.signOut(),
            child: const Text('Return to sign in'),
          ),
        ],
      );
    }
    return FutureBuilder<Map<String, dynamic>?>(
      future: CustomerData.profile(),
      builder: (context, snapshot) {
        final profile = snapshot.data ?? {};
        final name = (profile['full_name'] ??
            supabase.auth.currentUser?.userMetadata?['full_name'] ??
            'Zenzora customer').toString();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Profile', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text(supabase.auth.currentUser?.email ?? ''),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline, color: ZenzoraTheme.green),
              title: const Text('My Profile'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.location_on_outlined, color: ZenzoraTheme.green),
              title: const Text('My Addresses'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined, color: ZenzoraTheme.green),
              title: const Text('Wallet'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined, color: ZenzoraTheme.green),
              title: const Text('Activity & Orders'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () => supabase.auth.signOut(),
            ),
          ],
        );
      },
    );
  }
}

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}
class _WalletScreenState extends State<WalletScreen> {
  final amount = TextEditingController();
  late Future<Map<String, dynamic>?> balance;
  @override
  void initState() {
    super.initState();
    balance = CustomerData.wallet();
  }
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }
  Future<void> topUp() async {
    try {
      final value = int.tryParse(amount.text);
      if (value == null || value < 500) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter an amount of at least ₦500.')),
          );
        }
        return;
      }
      final response = await supabase.functions.invoke(
        'wallet-paystack',
        body: {'action': 'initialize', 'amount': value, 'platform': 'native'},
      );
      final data = Map<String, dynamic>.from(response.data);
      if (response.status >= 400) throw Exception(data['error'] ?? 'Could not start wallet top-up.');
      await launchUrl(
        Uri.parse(data['authorization_url'].toString()),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complete payment in your browser, then return to Zenzora.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Wallet')),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: balance,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Available balance'),
          Text(
            ngn(snapshot.data?['balance'] ?? 0),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
          ),
          TextField(
            controller: amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Top-up amount (₦)'),
          ),
          FilledButton(
            onPressed: topUp,
            child: const Text('Add Money with Paystack'),
          ),
        ],
      ),
    ),
  );
}

class ActivityScreen extends StatelessWidget{const ActivityScreen({super.key});@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Activity')),body:FutureBuilder<List<Map<String,dynamic>>>(future:CustomerData.activity(),builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('Your orders will appear here.'));return ListView(children:rows.map((r)=>ListTile(title:Text(r['order_number']??'Order'),subtitle:Text('${r['status']} • ${r['created_at']}'),trailing:Text(ngn(r['total']),style:const TextStyle(fontWeight:FontWeight.w900)))).toList());}));}

class EditProfileScreen extends StatefulWidget{const EditProfileScreen({super.key});@override State<EditProfileScreen> createState()=>_EditProfileScreenState();}
class _EditProfileScreenState extends State<EditProfileScreen>{final n=TextEditingController(),p=TextEditingController();@override void initState(){super.initState();CustomerData.profile().then((x){n.text=x?['full_name']??'';p.text=x?['phone']??'';});}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('My Profile')),body:ListView(padding:const EdgeInsets.all(20),children:[TextField(controller:n,decoration:const InputDecoration(labelText:'Full name')),TextField(controller:p,decoration:const InputDecoration(labelText:'Phone')),FilledButton(onPressed:()async{await supabase.from('customer_profiles').upsert({'id':CustomerData.userId,'full_name':n.text.trim(),'phone':p.text.trim(),'email':supabase.auth.currentUser?.email},onConflict:'id');if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profile saved')));},child:const Text('Save'))]));}


class AddressScreen extends StatefulWidget{const AddressScreen({super.key});@override State<AddressScreen> createState()=>_AddressScreenState();}
class _AddressScreenState extends State<AddressScreen>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=CustomerData.addresses();}
 Future<void> reload()async{setState(()=>future=CustomerData.addresses());await future;}
 Future<void> editor({Map<String,dynamic>? row})async{
  final label=TextEditingController(text:row?['label']?.toString()??'Home');
  final address=TextEditingController(text:row?['address']?.toString()??'');
  final lat=TextEditingController(text:row?['lat']?.toString()??'');
  final lng=TextEditingController(text:row?['lng']?.toString()??'');
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(row==null?'Add address':'Edit address'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:label,decoration:const InputDecoration(labelText:'Label (Home, Work...)')),
   TextField(controller:address,decoration:const InputDecoration(labelText:'Full delivery address')),
   TextField(controller:lat,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Map latitude')),
   TextField(controller:lng,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Map longitude')),
   const SizedBox(height:8),const Text('Add the map coordinates for accurate delivery pricing.',style:TextStyle(color:ZenzoraTheme.muted,fontSize:12)),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))]));
  if (!mounted) return;
  if(ok==true){
   final x=double.tryParse(lat.text),y=double.tryParse(lng.text);
   if(label.text.trim().isEmpty||address.text.trim().isEmpty||x==null||y==null||x.abs()>90||y.abs()>180){
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter a label, address and valid map coordinates.')));
   }else{
    final values={'label':label.text.trim(),'address':address.text.trim(),'lat':x,'lng':y,'customer_id':CustomerData.userId,'updated_at':DateTime.now().toIso8601String()};
    if(row==null){final existing=await CustomerData.addresses();values['is_default']=existing.isEmpty;await supabase.from('customer_addresses').insert(values);}
    else{await supabase.from('customer_addresses').update(values).eq('id',row['id']).eq('customer_id',CustomerData.userId);}
    await reload();
   }
  }
  label.dispose();address.dispose();lat.dispose();lng.dispose();
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('My Addresses')),floatingActionButton:FloatingActionButton.extended(onPressed:()=>editor(),backgroundColor:ZenzoraTheme.green,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('Add address')),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(ctx,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return const Center(child:Text('Could not load saved addresses.'));
  final rows=s.data??[];
  if(rows.isEmpty)return const Center(child:Text('Add your first delivery address and map coordinates.'));
  return ListView(children:rows.map((a)=>ListTile(leading:const Icon(Icons.location_on,color:ZenzoraTheme.green),title:Text(a['label']??'Address'),subtitle:Text(a['address']),onTap:()=>editor(row:a),trailing:PopupMenuButton<String>(onSelected:(v)async{
   if(v=='edit'){await editor(row:a);}
   if(v=='delete'){await supabase.from('customer_addresses').delete().eq('id',a['id']).eq('customer_id',CustomerData.userId);await reload();}
   if(v=='default'){await supabase.from('customer_addresses').update({'is_default':false}).eq('customer_id',CustomerData.userId);await supabase.from('customer_addresses').update({'is_default':true}).eq('id',a['id']).eq('customer_id',CustomerData.userId);await reload();}
  },itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'default',child:Text('Make default')),PopupMenuItem(value:'delete',child:Text('Delete'))]))).toList());
 }));
}


class _CartButton extends StatelessWidget {
  const _CartButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
    IconButton(onPressed: onTap, icon: const Icon(Icons.shopping_bag_outlined)),
    if (CustomerCart.instance.count > 0)
      Positioned(right: 0, top: 0, child: PopInBadge(count: CustomerCart.instance.count)),
  ]);
}
