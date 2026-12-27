import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/customer_push_notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import '../customer/customer_data.dart';
import '../../shared/widgets/premium_motion.dart';
import '../../theme/zenzora_theme.dart';

final supabase = Supabase.instance.client;

const foodFallback='https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=1000&q=85';
String ngn(dynamic v)=>'₦${(double.tryParse('$v')??0).toStringAsFixed(0)}';

class HomeScreen extends StatefulWidget {
 const HomeScreen({super.key});
 @override State<HomeScreen> createState()=>_HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen>{
 int tab=0;String? foodCategory;
 RealtimeChannel? _orderChangeChannel;
 bool _changeSheetOpen=false;
 final Set<String> _handledChangeIds={};
 @override void initState(){super.initState();unawaited(CustomerPushNotifications.registerForUser());WidgetsBinding.instance.addPostFrameCallback((_) {_subscribeOrderChanges();_loadPendingOrderChanges();});}
 @override void dispose(){final channel=_orderChangeChannel;if(channel!=null){supabase.removeChannel(channel);}super.dispose();}
 void _subscribeOrderChanges(){
  final userId=supabase.auth.currentUser?.id;if(userId==null)return;
  final channel=supabase.channel('customer-order-changes-$userId');
  _orderChangeChannel=channel
   .onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'order_change_requests',filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'customer_id',value:userId),callback:(payload){final id=payload.newRecord['id']?.toString();if(id!=null)_showOrderChangeRequest(id);})
   .onPostgresChanges(event:PostgresChangeEvent.update,schema:'public',table:'order_change_requests',filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'customer_id',value:userId),callback:(payload){final id=payload.newRecord['id']?.toString();if(id!=null&&payload.newRecord['status']=='pending_customer'&&!_changeSheetOpen)_showOrderChangeRequest(id);})
   .subscribe();
 }
 Future<void> _loadPendingOrderChanges()async{
  final userId=supabase.auth.currentUser?.id;if(userId==null)return;
  try{final rows=await supabase.from('order_change_requests').select('id').eq('customer_id',userId).eq('status','pending_customer').order('created_at');if(rows.isNotEmpty&&mounted){final id=rows.first['id']?.toString();if(id!=null)await _showOrderChangeRequest(id);}}
  catch(error){debugPrint('Pending order change lookup failed: $error');}
 }
 Future<void> _showOrderChangeRequest(String requestId)async{
  if(!mounted||_changeSheetOpen||_handledChangeIds.contains(requestId))return;
  _changeSheetOpen=true;_handledChangeIds.add(requestId);
  try{
   final userId=supabase.auth.currentUser?.id;if(userId==null)return;
   final row=await supabase.from('order_change_requests').select().eq('id',requestId).eq('customer_id',userId).maybeSingle();
   if(!mounted||row==null||row['status']!='pending_customer')return;
   String vendorName='Your Zenzora store',orderNumber=requestId.substring(0,8).toUpperCase();
   try{final vendor=await supabase.from('customer_vendors').select('store_name').eq('id',row['vendor_id']).maybeSingle();vendorName=(vendor?['store_name']??vendorName).toString();}catch(_){}
   try{final order=await supabase.from('orders').select('order_number').eq('id',row['order_id']).eq('customer_id',userId).maybeSingle();orderNumber=(order?['order_number']??orderNumber).toString();}catch(_){}
   if(!mounted)return;
   final result=await showModalBottomSheet<Map<String,dynamic>>(context:context,isScrollControlled:true,isDismissible:false,enableDrag:false,backgroundColor:Colors.transparent,builder:(_)=>OrderChangeRequestSheet(request:Map<String,dynamic>.from(row),vendorName:vendorName,orderNumber:orderNumber));
   if(result!=null&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(result['message']?.toString()??'Your order has been updated.')));
  }catch(error){debugPrint('Could not open order change request: $error');if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('We could not load the item-change request. Please check Activity & Orders.')));}
  finally{_changeSheetOpen=false;if(mounted)Future<void>.delayed(const Duration(milliseconds:500),_loadPendingOrderChanges);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
 body:SafeArea(child:IndexedStack(index:tab,children:[HomeTab(onFood:(category)=>setState((){if(category=='Ride'){tab=2;}else if(category=='Profile'){tab=3;}else{tab=1;foodCategory=category;}})),FoodTab(key:ValueKey(foodCategory),initialCategory:foodCategory),const RideTab(),const ProfileTab()])),
 bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),indicatorColor:ZenzoraTheme.green.withValues(alpha:.12),destinations:const[
  NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Home'),
  NavigationDestination(icon:Icon(Icons.restaurant_outlined),selectedIcon:Icon(Icons.restaurant),label:'Food'),
  NavigationDestination(icon:Icon(Icons.directions_car_outlined),selectedIcon:Icon(Icons.directions_car),label:'Ride'),
  NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profile'),
 ]));
}

class HomeTab extends StatefulWidget {
 const HomeTab({super.key,required this.onFood}); final ValueChanged<String?> onFood;
 @override State<HomeTab> createState()=>_HomeTabState();
}
class _HomeTabState extends State<HomeTab>{
 late Future<List<CustomerStore>> stores;late Future<String?> name;late Future<Map<String,dynamic>?> profile;
 @override void initState(){super.initState();stores=CustomerData.stores(type:'food');name=CustomerData.customerName();profile=CustomerData.profile();}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:()async{setState(()=>stores=CustomerData.stores(type:'food'));await stores;},child:ListView(padding:const EdgeInsets.fromLTRB(16,12,16,24),children:[
  Row(children:[const Text('Zenzora',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink,letterSpacing:-.7)),const Spacer(),IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CartScreen())),icon:const Icon(Icons.shopping_bag_outlined,color:ZenzoraTheme.ink)),FutureBuilder<Map<String,dynamic>?>(future:profile,builder:(c,s){final url=(s.data?['avatar_url']??'').toString();final n=(s.data?['full_name']??supabase.auth.currentUser?.userMetadata?['full_name']??'Z').toString();return InkWell(onTap:()=>widget.onFood('Profile'),borderRadius:BorderRadius.circular(24),child:CircleAvatar(radius:20,backgroundColor:const Color(0xFFE8F5EF),backgroundImage:url.startsWith('http')?NetworkImage(url):null,child:url.startsWith('http')?null:Text(n.isEmpty?'Z':n[0].toUpperCase(),style:const TextStyle(color:ZenzoraTheme.green,fontWeight:FontWeight.w800))));})]),
  const SizedBox(height:18),
  FutureBuilder<String?>(future:name,builder:(c,s)=>Text(s.data==null?'Hello there':'Hello, ${s.data}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink,letterSpacing:-.7))),
  const SizedBox(height:3),const Text('Lagos, Nigeria',style:TextStyle(color:ZenzoraTheme.muted,fontSize:13)),
  const SizedBox(height:18),
  InkWell(onTap:()=>widget.onFood(null),borderRadius:BorderRadius.circular(15),child:Container(height:52,padding:const EdgeInsets.symmetric(horizontal:15),decoration:BoxDecoration(color:const Color(0xFFF7F8FA),borderRadius:BorderRadius.circular(15)),child:const Row(children:[Icon(Icons.search,color:ZenzoraTheme.muted),SizedBox(width:10),Text('Search restaurants or dishes',style:TextStyle(color:ZenzoraTheme.muted,fontSize:14))]))),
  const SizedBox(height:18),
  InkWell(onTap:()=>widget.onFood(null),borderRadius:BorderRadius.circular(20),child:ClipRRect(borderRadius:BorderRadius.circular(20),child:SizedBox(height:188,child:Stack(fit:StackFit.expand,children:[
   Image.network('https://images.unsplash.com/photo-1604329760661-e71dc83f8f26?w=1200&q=88',fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,fit:BoxFit.cover)),
   const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.centerLeft,end:Alignment.centerRight,colors:[Color(0xCC071B14),Color(0x00101813)]))),
   const Padding(padding:EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Text('Order Food',style:TextStyle(color:Colors.white,fontSize:26,fontWeight:FontWeight.w900,letterSpacing:-.5)),SizedBox(height:5),Text('Hot and fresh',style:TextStyle(color:Colors.white,fontSize:14,fontWeight:FontWeight.w500))]))
  ])))),
  const SizedBox(height:22),const Text('Explore food',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink)),const SizedBox(height:12),
  Row(children:[
   _FoodCategory(icon:Icons.rice_bowl_outlined,label:'Rice',tap:()=>widget.onFood('Rice')),
   _FoodCategory(icon:Icons.lunch_dining_outlined,label:'Shawarma',tap:()=>widget.onFood('Shawarma')),
   _FoodCategory(icon:Icons.fastfood_outlined,label:'Burgers',tap:()=>widget.onFood('Burgers')),
   _FoodCategory(icon:Icons.local_pizza_outlined,label:'Pizza',tap:()=>widget.onFood('Pizza')),
  ]),
  const SizedBox(height:23),const Text('Popular near you',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink)),const SizedBox(height:12),
  FutureBuilder<List<CustomerStore>>(future:stores,builder:(c,s){
   if(s.connectionState==ConnectionState.waiting)return const SizedBox(height:190,child:Center(child:CircularProgressIndicator()));
   if(s.hasError)return const Text('Could not load restaurants. Pull down to try again.',style:TextStyle(color:ZenzoraTheme.muted));
   final rows=(s.data??[]).take(2).toList();if(rows.isEmpty)return const Text('No restaurants are accepting orders right now.',style:TextStyle(color:ZenzoraTheme.muted));
   return SizedBox(height:202,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:rows.length,separatorBuilder:(_,__)=>const SizedBox(width:12),itemBuilder:(c,i)=>SizedBox(width:245,child:_PopularFoodCard(store:rows[i]))));
  }),
  const SizedBox(height:18),
  InkWell(onTap:()=>widget.onFood('Ride'),borderRadius:BorderRadius.circular(16),child:Container(height:76,decoration:BoxDecoration(color:const Color(0xFFF7F8FA),borderRadius:BorderRadius.circular(16)),clipBehavior:Clip.antiAlias,child:Row(children:[
   SizedBox(width:100,height:76,child:Image.network('https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=500&q=80',fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFE8F5EF),child:Icon(Icons.location_city,color:ZenzoraTheme.green,size:32)))),
   const SizedBox(width:14),const Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Book a Ride',style:TextStyle(fontSize:15,fontWeight:FontWeight.w800,color:ZenzoraTheme.ink)),SizedBox(height:3),Text('Get where you need to go',style:TextStyle(fontSize:12,color:ZenzoraTheme.muted))])),const Padding(padding:EdgeInsets.only(right:14),child:Icon(Icons.arrow_forward,color:ZenzoraTheme.green))
  ])))
 ]));
}
class _FoodCategory extends StatelessWidget{
 const _FoodCategory({required this.icon,required this.label,required this.tap});final IconData icon;final String label;final VoidCallback tap;
 @override Widget build(BuildContext context)=>Expanded(child:InkWell(onTap:tap,borderRadius:BorderRadius.circular(14),child:Column(children:[Container(width:54,height:54,decoration:BoxDecoration(color:const Color(0xFFF3F8F5),borderRadius:BorderRadius.circular(17)),child:Icon(icon,color:ZenzoraTheme.green,size:25)),const SizedBox(height:7),Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:ZenzoraTheme.ink))])));
}
class _PopularFoodCard extends StatelessWidget{
 const _PopularFoodCard({required this.store});final CustomerStore store;
 @override Widget build(BuildContext context)=>InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>VendorScreen(store:store))),borderRadius:BorderRadius.circular(18),child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:ZenzoraTheme.border),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.035),blurRadius:12,offset:const Offset(0,4))]),clipBehavior:Clip.antiAlias,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Image.network(store.image??foodFallback,height:120,width:245,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,height:120,width:245,fit:BoxFit.cover)),
  Padding(padding:const EdgeInsets.fromLTRB(12,9,12,8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(store.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:14,fontWeight:FontWeight.w800,color:ZenzoraTheme.ink)),const SizedBox(height:4),Row(children:[const Icon(Icons.star_rounded,color:Color(0xFFF5A623),size:15),Text(store.rating?.toStringAsFixed(1)??'New',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:ZenzoraTheme.ink)),const SizedBox(width:9),const Expanded(child:Text('Delivery estimate at checkout',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:10,color:ZenzoraTheme.muted)))])]))
 ])));
}
class FoodTab extends StatefulWidget{
 const FoodTab({super.key,this.initialCategory});final String? initialCategory;
 @override State<FoodTab> createState()=>_FoodTabState();
}
class _FoodTabState extends State<FoodTab>{
 final search=TextEditingController();late String category;late Future<List<CustomerStore>> stores;
 @override void initState(){super.initState();category=widget.initialCategory??'All';stores=CustomerData.stores(type:'food');}
 @override void dispose(){search.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Column(children:[
  Padding(padding:const EdgeInsets.fromLTRB(16,14,16,10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Food',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink)),const SizedBox(height:12),TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search restaurants or dishes',filled:true,fillColor:Color(0xFFF7F8FA),border:InputBorder.none,enabledBorder:InputBorder.none,focusedBorder:InputBorder.none))])),
  Expanded(child:FutureBuilder<List<CustomerStore>>(future:stores,builder:(context,snapshot){
   if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>stores=CustomerData.stores(type:'food')),child:const Text('Try again')));
   var rows=snapshot.data??[];
   if(category!='All'){final q=category.toLowerCase();rows=rows.where((x)=>x.items.any((i)=>(i['category']??'').toString().toLowerCase().contains(q)||(i['name']??'').toString().toLowerCase().contains(q))).toList();}
   final q=search.text.trim().toLowerCase();if(q.isNotEmpty)rows=rows.where((x)=>x.name.toLowerCase().contains(q)||x.address.toLowerCase().contains(q)||x.items.any((i)=>(i['name']??'').toString().toLowerCase().contains(q))).toList();
   if(rows.isEmpty)return const Center(child:Text('No restaurants found.',style:TextStyle(color:ZenzoraTheme.muted)));
   return ListView.separated(padding:const EdgeInsets.fromLTRB(16,4,16,24),itemCount:rows.length,separatorBuilder:(_,__)=>const SizedBox(height:14),itemBuilder:(context,index)=>StoreTile(store:rows[index]));
  }))
 ]);
}
class StoreTile extends StatelessWidget{
 const StoreTile({super.key,required this.store});final CustomerStore store;
 @override Widget build(BuildContext context)=>InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>VendorScreen(store:store))),borderRadius:BorderRadius.circular(20),child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(20),border:Border.all(color:ZenzoraTheme.border),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.035),blurRadius:12,offset:const Offset(0,4))]),clipBehavior:Clip.antiAlias,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Image.network(store.image??foodFallback,height:174,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,height:174,width:double.infinity,fit:BoxFit.cover)),
  Padding(padding:const EdgeInsets.fromLTRB(14,12,14,13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(store.name,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ZenzoraTheme.ink)),const SizedBox(height:5),Row(children:[const Icon(Icons.star_rounded,color:Color(0xFFF5A623),size:16),Text(store.rating?.toStringAsFixed(1)??'New',style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:ZenzoraTheme.ink)),const SizedBox(width:10),const Text('Delivery estimate at checkout',style:TextStyle(fontSize:11,color:ZenzoraTheme.muted))])]))
 ])));
}
class VendorScreen extends StatefulWidget {
 const VendorScreen({super.key,required this.store});
 final CustomerStore store;
 @override State<VendorScreen> createState()=>_VendorScreenState();
}
class _VendorScreenState extends State<VendorScreen> with SingleTickerProviderStateMixin {
 late final TabController tabs=TabController(length:3,vsync:this);
 @override void dispose(){tabs.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final store=widget.store;
  return Scaffold(appBar:AppBar(title:Text(store.name),actions:[_CartButton(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CartScreen())))]),
   body:Column(children:[
    Expanded(child:ListView(padding:const EdgeInsets.only(bottom:24),children:[
     Stack(children:[Image.network(store.image??foodFallback,height:220,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,height:220,width:double.infinity,fit:BoxFit.cover)),
      Positioned(left:14,bottom:12,child:Chip(label:Text(store.open?'Open now':'Closed')))]),
     Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(store.name,style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),
      Text(store.address,style:const TextStyle(color:ZenzoraTheme.muted)),
      if(store.rating!=null) Row(children:[const Icon(Icons.star,color:Color(0xFFFFB020),size:17),Text(' '+store.rating!.toStringAsFixed(1)+' ('+store.ratingCount.toString()+' reviews)')]),
     ])),
     TabBar(controller:tabs,labelColor:ZenzoraTheme.green,indicatorColor:ZenzoraTheme.green,
      tabs:const[Tab(text:'Menu'),Tab(text:'Reviews'),Tab(text:'Info')]),
     SizedBox(height:430,child:TabBarView(controller:tabs,children:[
      ListView(padding:const EdgeInsets.all(14),children:store.items.map((item)=>Card(elevation:0,color:const Color(0xFFF6F7F9),child:ListTile(
       contentPadding:const EdgeInsets.all(8),
       leading:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.network((item['image_url']??foodFallback).toString(),width:68,height:68,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,width:68,height:68,fit:BoxFit.cover))),
       title:Text(item['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800)),
       subtitle:Text(ngn(item['price'])+'\\n'+(item['description']??'').toString(),maxLines:2,overflow:TextOverflow.ellipsis),
       trailing:FilledButton(onPressed:store.open?(){try{CustomerCart.instance.add(item,store.id,store.name);setState((){});ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(item['name'].toString()+' added to cart')));}catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}:null,child:const Text('ADD')),
      ))).toList()),
      FutureBuilder<List<Map<String,dynamic>>>(future:supabase.from('customer_reviews').select('rating,review_text,created_at').eq('vendor_id',store.id).order('created_at',ascending:false).limit(30),
       builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return const Center(child:Text('Reviews unavailable.'));final rows=s.data??[];if(rows.isEmpty)return const Center(child:Text('No customer reviews yet.'));return ListView(children:rows.map((r)=>ListTile(leading:const Icon(Icons.star,color:Color(0xFFFFB020)),title:Text(r['rating'].toString()+' / 5'),subtitle:Text((r['review_text']??'No written comment').toString()))).toList());}),
      ListView(children:[ListTile(leading:const Icon(Icons.location_on_outlined),title:const Text('Address'),subtitle:Text(store.address)),ListTile(leading:const Icon(Icons.storefront_outlined),title:const Text('Store status'),subtitle:Text(store.open?'Accepting orders':'Not accepting orders')),const ListTile(leading:Icon(Icons.delivery_dining_outlined),title:Text('Delivery fee'),subtitle:Text('Calculated at checkout from your delivery address.'))]),
     ])),
    ])),
    if (CustomerCart.instance.count > 0)
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CartScreen(),
              ));
            },
            child: Text('View Cart • ' + CustomerCart.instance.count.toString() +
              ' items • ' + ngn(CustomerCart.instance.subtotal)),
          ),
        ),
      ),
   ]));
 }
}

class CartScreen extends StatefulWidget{const CartScreen({super.key});@override State<CartScreen> createState()=>_CartScreenState();}
class _CartScreenState extends State<CartScreen>{
 @override Widget build(BuildContext context){final cart=CustomerCart.instance;return Scaffold(appBar:AppBar(title:const Text('Your Cart'),actions:[if(cart.lines.isNotEmpty)TextButton(onPressed:()=>setState(cart.clear),child:const Text('Clear'))]),
 body:cart.lines.isEmpty?const Center(child:Text('Your cart is empty. Browse Food to add a meal.')):Column(children:[
 Expanded(child:ListView(padding:const EdgeInsets.all(16),children:[
 Text(cart.vendorName??'Your order',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
 for(final line in [...cart.lines])Card(elevation:0,color:const Color(0xFFF6F7F9),child:ListTile(
 leading:ClipRRect(borderRadius:BorderRadius.circular(9),child:Image.network((line.item['image_url']??foodFallback).toString(),width:58,height:58,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.network(foodFallback,width:58,height:58,fit:BoxFit.cover))),
 title:Text(line.item['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(ngn(line.total)),
 trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:()=>setState(()=>cart.change(line,-1)),icon:const Icon(Icons.remove_circle_outline)),Text(line.quantity.toString()),IconButton(onPressed:()=>setState(()=>cart.change(line,1)),icon:const Icon(Icons.add_circle_outline,color:ZenzoraTheme.green))]))),
 const Divider(),ListTile(title:const Text('Subtotal'),trailing:Text(ngn(cart.subtotal),style:const TextStyle(fontWeight:FontWeight.w900))),const ListTile(title:Text('Delivery fee'),trailing:Text('At checkout')),
 ])),
 SafeArea(
   top: false,
   child: Padding(
     padding: const EdgeInsets.all(16),
     child: FilledButton(
       onPressed: () {
         Navigator.of(context).push(MaterialPageRoute(
           builder: (_) => const CheckoutScreen(),
         ));
       },
       child: const Text('Continue to Checkout'),
     ),
   ),
 ),
 ]));}
}

class CheckoutScreen extends StatefulWidget{const CheckoutScreen({super.key});@override State<CheckoutScreen> createState()=>_CheckoutScreenState();}
class _CheckoutScreenState extends State<CheckoutScreen>{
 late Future<List<Map<String,dynamic>>> addresses;
 String? selected;String method=PaymentMethodPreference.selected;bool busy=false,quoting=false;
 Map<String,dynamic>? quote;String? quoteError;int quoteRequestId=0;
 @override void initState(){
  super.initState();
  addresses=CustomerData.addresses();
  addresses.then((rows){if(rows.isNotEmpty&&mounted){selected=rows.first['id'].toString();calculateQuote(rows.first);}});
 }
 Future<void> refreshAddresses()async{
  setState(()=>addresses=CustomerData.addresses());
  final rows=await addresses;
  if(rows.isNotEmpty&&mounted){setState(()=>selected=rows.first['id'].toString());await calculateQuote(rows.first);}
 }
 Future<void> calculateQuote(Map<String,dynamic> address)async{
  final requestId=++quoteRequestId;
  if(!mounted)return;
  if(address['lat']==null||address['lng']==null){setState((){quote=null;quoting=false;quoteError='This saved address needs a map pin. Edit the address to choose one.';});return;}
  setState((){quoting=true;quote=null;quoteError=null;});
  try{
   final response=await supabase.functions.invoke('create-customer-order',body:{
    'action':'quote','vendor_id':CustomerCart.instance.vendorId,
    'delivery_lat':address['lat'],'delivery_lng':address['lng'],
   });
   final data=Map<String,dynamic>.from(response.data);
   if(response.status>=400||data['error']!=null)throw Exception(data['error']??'Could not calculate delivery fee.');
   if(mounted&&requestId==quoteRequestId)setState(()=>quote=data);
  }catch(e){if(mounted&&requestId==quoteRequestId)setState(()=>quoteError=e.toString().replaceFirst('Exception: ',''));}
  finally{if(mounted&&requestId==quoteRequestId)setState(()=>quoting=false);}
 }
 Future<void> retryQuote()async{
  final rows=await addresses;
  if(!mounted)return;
  final a=rows.firstWhere((x)=>x['id'].toString()==selected,orElse:()=>{});
  if(a.isNotEmpty)await calculateQuote(a);
 }
 Future<void> editAddresses()async{
  await Navigator.push(context,MaterialPageRoute(builder:(_)=>const AddressScreen()));
  if(mounted)await refreshAddresses();
 }
 Future<void> submit() async {
  if(supabase.auth.currentUser==null){
   final signIn=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(
    title:const Text('Sign in to place your order'),
    content:const Text('You can browse as a guest, but you need an account to save an address and place an order.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Not now')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Sign in'))],
   ));
   if(signIn==true&&mounted)Navigator.of(context).popUntil((route)=>route.isFirst);
   return;
  }
  final rows=await addresses;
  if(!mounted)return;
  final a=rows.firstWhere((x)=>x['id'].toString()==selected,orElse:()=>{});
  if(a.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Add and select a saved delivery address first.')));return;}
  if(quote==null){await calculateQuote(a);if(!mounted||quote==null)return;}
  setState(()=>busy=true);
  try{
   final user=supabase.auth.currentUser;
   if(user==null)throw Exception('Sign in before placing an order.');
   final profile=await CustomerData.profile();
   final customerName=(profile?['full_name']??user.userMetadata?['full_name']??'').toString();
   final customerPhone=(profile?['phone']??'').toString();
   if(customerName.isEmpty||customerPhone.isEmpty)throw Exception('Complete your name and phone in Profile first.');
   final cart=CustomerCart.instance;
   final response=await supabase.functions.invoke('create-customer-order',body:{
    'vendor_id':cart.vendorId,
    'items':cart.lines.map((line)=>{'menu_item_id':line.item['id'],'quantity':line.quantity}).toList(),
    'delivery_address':a['address'],'customer_name':customerName,'customer_phone':customerPhone,
    'payment_method':method,'delivery_lat':a['lat'],'delivery_lng':a['lng'],
   });
   final data=Map<String,dynamic>.from(response.data);
   if(response.status>=400||data['error']!=null)throw Exception(data['error']??'Order could not be created.');
   final orderId=data['order_id'].toString();
   if(method=='paystack'){
    final init=await supabase.functions.invoke('paystack-initialize',body:{'order_id':orderId,'platform':'native'});
    final payment=Map<String,dynamic>.from(init.data);
    if(init.status>=400||payment['authorization_url']==null)throw Exception(payment['error']??'Paystack could not start.');
    final opened=await launchUrl(Uri.parse(payment['authorization_url'].toString()),mode:LaunchMode.externalApplication);
    if(!opened)throw Exception('Could not open Paystack checkout. You can retry payment from Activity.');
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Complete payment in Paystack. Zenzora will verify it when you return.')));
    return;
   }
   cart.clear();
   if(mounted){await showDialog(context:context,builder:(_)=>AlertDialog(
    content:Column(mainAxisSize:MainAxisSize.min,children:[
     const AnimatedSuccessCheck(size:86),const SizedBox(height:12),
     const Text('Your food don land soon!',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
     Text('Order: $orderId'),
    ]),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Done'))],
   ));}
  }catch(error){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor:ZenzoraTheme.danger,content:Text(error.toString().replaceFirst('Exception: ',''))));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Checkout')),
  body:ListView(padding:const EdgeInsets.all(18),children:[
   const Text('Delivery address',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
   FutureBuilder<List<Map<String,dynamic>>>(future:addresses,builder:(context,snapshot){
    if(snapshot.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();
    if(snapshot.hasError)return Column(children:[const Text('Could not load your addresses.'),TextButton(onPressed:refreshAddresses,child:const Text('Retry'))]);
    final rows=snapshot.data??[];
    if(rows.isEmpty){return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('No saved address yet. Add one and place its map pin.'),
     OutlinedButton.icon(onPressed:editAddresses,icon:const Icon(Icons.add_location_alt_outlined),label:const Text('Add delivery address')),
    ]);}
    return Column(children:[
     ...rows.map((a)=>RadioListTile<String>(
      value:a['id'].toString(),groupValue:selected,title:Text(a['label']??'Address'),
      subtitle:Text(a['address']),onChanged:(v){setState(()=>selected=v);calculateQuote(a);},
     )),
     Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:editAddresses,icon:const Icon(Icons.edit_location_alt_outlined),label:const Text('Manage addresses'))),
    ]);
   }),
   const SizedBox(height:10),
   Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Delivery estimate',style:TextStyle(fontWeight:FontWeight.w900)),
    if(quoting)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:LinearProgressIndicator()),
    if(quoteError!=null)Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(quoteError!,style:const TextStyle(color:ZenzoraTheme.danger)),TextButton(onPressed:retryQuote,child:const Text('Retry delivery estimate'))]),
    if(quote!=null)...[
     ListTile(contentPadding:EdgeInsets.zero,title:const Text('Route distance'),trailing:Text('${quote!['distance_km']} km')),
     ListTile(contentPadding:EdgeInsets.zero,title:const Text('Delivery fee'),trailing:Text(ngn(quote!['delivery_fee']))),
     ListTile(contentPadding:EdgeInsets.zero,title:const Text('Items subtotal'),trailing:Text(ngn(CustomerCart.instance.subtotal))),
     const Divider(),
     ListTile(contentPadding:EdgeInsets.zero,title:const Text('Estimated total before eligible member discounts',style:TextStyle(fontWeight:FontWeight.w900)),trailing:Text(ngn(CustomerCart.instance.subtotal+(double.tryParse(quote!['delivery_fee'].toString())??0)),style:const TextStyle(fontWeight:FontWeight.w900))),
    ]else if(!quoting&&quoteError==null)const Text('Choose an address to calculate the delivery fee.'),
   ]))),
   const SizedBox(height:16),
   const Text('Payment method',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
   for(final x in {'paystack':'Paystack','wallet':'Zenzora Wallet','pay_on_delivery':'Cash on delivery'}.entries)
    RadioListTile<String>(value:x.key,groupValue:method,title:Text(x.value),onChanged:(v)=>setState(()=>method=PaymentMethodPreference.selected=v!)),
   FilledButton(onPressed:busy||quoting||quote==null?null:submit,child:busy?const CircularProgressIndicator(color:Colors.white):const Text('Place Order')),
  ]),
 );
}
class MapLocationSelection {
 const MapLocationSelection({required this.address,required this.point});
 final String address;
 final LatLng point;
}
class MapLocationPickerScreen extends StatefulWidget {
 const MapLocationPickerScreen({super.key,required this.title,this.initial});
 final String title;
 final MapLocationSelection? initial;
 @override State<MapLocationPickerScreen> createState()=>_MapLocationPickerScreenState();
}
class _MapLocationPickerScreenState extends State<MapLocationPickerScreen>{
 final address=TextEditingController();
 LatLng? point;
 bool locating=false;
 final MapController mapController=MapController();
 @override void initState(){super.initState();address.text=widget.initial?.address??'';point=widget.initial?.point;}
 @override void dispose(){address.dispose();super.dispose();}
 Future<void> useCurrentLocation()async{
  setState(()=>locating=true);
  try{
   if(!await Geolocator.isLocationServiceEnabled())throw Exception('Turn on Location Services and try again.');
   var permission=await Geolocator.checkPermission();
   if(permission==LocationPermission.denied)permission=await Geolocator.requestPermission();
   if(permission==LocationPermission.denied)throw Exception('Location permission was denied.');
   if(permission==LocationPermission.deniedForever)throw Exception('Allow location access in your phone settings.');
   final p=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:20)));
   if(mounted){final selected=LatLng(p.latitude,p.longitude);setState(()=>point=selected);mapController.move(selected,15);}
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
  finally{if(mounted)setState(()=>locating=false);}
 }
 void confirm(){
  if(point==null||address.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Choose a map pin and enter a clear location address.')));return;}
  Navigator.pop(context,MapLocationSelection(address:address.text.trim(),point:point!));
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:Text(widget.title)),
  body:Column(children:[
   Expanded(child:FlutterMap(
    mapController:mapController,
    options:MapOptions(initialCenter:point??const LatLng(6.5244,3.3792),initialZoom:point==null?11:15,onTap:(tap,p)=>setState(()=>point=p)),
    children:[
     TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'com.zenzora.customer'),
     if(point!=null)MarkerLayer(markers:[Marker(point:point!,width:48,height:48,child:const Icon(Icons.location_on,color:Colors.red,size:44))]),
     RichAttributionWidget(attributions:[TextSourceAttribution('OpenStreetMap contributors',onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')))]),
    ],
   )),
   SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
    Text(point==null?'Tap the map to drop a pin.':'Selected pin: ${point!.latitude.toStringAsFixed(5)}, ${point!.longitude.toStringAsFixed(5)}',style:const TextStyle(fontSize:12,color:ZenzoraTheme.muted)),
    const SizedBox(height:8),
    TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Location address or nearby landmark',prefixIcon:Icon(Icons.location_on_outlined))),
    Row(children:[
     Expanded(child:OutlinedButton.icon(onPressed:locating?null:useCurrentLocation,icon:locating?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.my_location),label:const Text('Current location'))),
     const SizedBox(width:10),
     Expanded(child:FilledButton(onPressed:confirm,child:const Text('Use this location'))),
    ]),
   ]))),
  ]),
 );
}
class RideTab extends StatefulWidget{const RideTab({super.key});@override State<RideTab> createState()=>_RideTabState();}
class _RideTabState extends State<RideTab>{
 final from=TextEditingController(),to=TextEditingController();LatLng? pickupPoint,destinationPoint;bool busy=false;Map<String,dynamic>? booking;
 @override void dispose(){from.dispose();to.dispose();super.dispose();}
 Future<void> selectLocation(bool pickup)async{
  final current=pickup?(pickupPoint==null?null:MapLocationSelection(address:from.text,point:pickupPoint!)):(destinationPoint==null?null:MapLocationSelection(address:to.text,point:destinationPoint!));
  final result=await Navigator.push<MapLocationSelection>(context,MaterialPageRoute(builder:(_)=>MapLocationPickerScreen(title:pickup?'Choose pickup location':'Choose destination',initial:current)));
  if(result!=null&&mounted)setState((){if(pickup){pickupPoint=result.point;from.text=result.address;}else{destinationPoint=result.point;to.text=result.address;}booking=null;});
 }
 Future<void> bookRide()async{
  if(pickupPoint==null||destinationPoint==null||from.text.trim().isEmpty||to.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Choose your pickup and destination on the map first.')));return;}
  setState(()=>busy=true);
  try{
   final p=await CustomerData.profile();
   final r=await supabase.functions.invoke('ride-booking',body:{'action':'create','pickup_address':from.text.trim(),'destination_address':to.text.trim(),'pickup_lat':pickupPoint!.latitude,'pickup_lng':pickupPoint!.longitude,'destination_lat':destinationPoint!.latitude,'destination_lng':destinationPoint!.longitude,'customer_phone':p?['phone']??'','payment_method':'cash','passenger_count':1});
   final d=Map<String,dynamic>.from(r.data);if(r.status>=400||d['error']!=null)throw Exception(d['error']??'Ride request failed.');
   if(mounted)setState(()=>booking=d);
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context){
  final center=pickupPoint??destinationPoint??const LatLng(6.5244,3.3792);
  return LayoutBuilder(builder:(context,_)=>Column(children:[
   Expanded(flex:65,child:FlutterMap(key:ValueKey('${pickupPoint?.latitude}-${pickupPoint?.longitude}-${destinationPoint?.latitude}-${destinationPoint?.longitude}'),options:MapOptions(initialCenter:center,initialZoom:13),children:[
    TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'com.zenzora.customer'),
    if(pickupPoint!=null&&destinationPoint!=null)PolylineLayer(polylines:[Polyline(points:[pickupPoint!,destinationPoint!],strokeWidth:5,color:ZenzoraTheme.green)]),
    MarkerLayer(markers:[if(pickupPoint!=null)Marker(point:pickupPoint!,width:42,height:42,child:const Icon(Icons.location_pin,color:ZenzoraTheme.green,size:40)),if(destinationPoint!=null)Marker(point:destinationPoint!,width:42,height:42,child:const Icon(Icons.location_pin,color:Color(0xFFE04444),size:40))]),
    RichAttributionWidget(attributions:[TextSourceAttribution('© OpenStreetMap contributors',onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')))])
   ])),
   Expanded(flex:35,child:Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(18,18,18,12),decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(26)),boxShadow:[BoxShadow(color:Color(0x18000000),blurRadius:18,offset:Offset(0,-5))]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Where to?',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink)),const SizedBox(height:12),
    Expanded(child:Column(children:[_RideLocationRow(icon:Icons.my_location,color:ZenzoraTheme.green,label:'Pickup',value:from.text.isEmpty?'Choose pickup':from.text,onTap:()=>selectLocation(true)),const SizedBox(height:8),_RideLocationRow(icon:Icons.location_on,color:const Color(0xFFE04444),label:'Destination',value:to.text.isEmpty?'Choose destination':to.text,onTap:()=>selectLocation(false))])),
    if(booking!=null)const Padding(padding:EdgeInsets.only(bottom:7),child:Text('Ride request sent. Waiting for a driver.',style:TextStyle(color:ZenzoraTheme.green,fontSize:12,fontWeight:FontWeight.w700))),
    SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:bookRide,child:busy?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Text('Book Ride')))
   ])))
  ]));
 }
}
class _RideLocationRow extends StatelessWidget{
 const _RideLocationRow({required this.icon,required this.color,required this.label,required this.value,required this.onTap});
 final IconData icon;final Color color;final String label,value;final VoidCallback onTap;
 @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(13),child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),decoration:BoxDecoration(color:const Color(0xFFF7F8FA),borderRadius:BorderRadius.circular(13)),child:Row(children:[Icon(icon,color:color,size:20),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:10,color:ZenzoraTheme.muted)),Text(value,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w700,color:ZenzoraTheme.ink))])),const Icon(Icons.map_outlined,color:ZenzoraTheme.muted,size:18)])));
}
class ProfileTab extends StatefulWidget{const ProfileTab({super.key});@override State<ProfileTab> createState()=>_ProfileTabState();}
class _ProfileTabState extends State<ProfileTab>{
 late Future<Map<String,dynamic>?> future;
 @override void initState(){super.initState();future=CustomerData.profile();}
 @override Widget build(BuildContext context){
  final user=supabase.auth.currentUser;
  if(user==null)return Theme(data:ZenzoraTheme.light,child:const ColoredBox(color:Colors.white,child:Center(child:Text('Sign in to manage your Zenzora account.',style:TextStyle(color:ZenzoraTheme.ink)))));
  return Theme(data:ZenzoraTheme.light,child:ColoredBox(color:Colors.white,child:FutureBuilder<Map<String,dynamic>?>(future:future,builder:(context,snapshot){
   final p=snapshot.data??{};final name=(p['full_name']??user.userMetadata?['full_name']??'Zenzora customer').toString();final avatar=(p['avatar_url']??'').toString();
   return ListView(padding:const EdgeInsets.fromLTRB(16,18,16,28),children:[
    const Text('Profile',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink,letterSpacing:-.6)),const SizedBox(height:16),
    Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFFF7F8FA),borderRadius:BorderRadius.circular(20)),child:Row(children:[
     CircleAvatar(radius:27,backgroundColor:const Color(0xFFE4F4EC),backgroundImage:avatar.startsWith('http')?NetworkImage(avatar):null,child:avatar.startsWith('http')?null:Text(name.isEmpty?'Z':name[0].toUpperCase(),style:const TextStyle(color:ZenzoraTheme.green,fontSize:20,fontWeight:FontWeight.w900))),
     const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(name,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w900,color:ZenzoraTheme.ink)),const SizedBox(height:3),Text(user.email??'',style:const TextStyle(fontSize:12,color:ZenzoraTheme.muted))]))
    ])),
    const SizedBox(height:12),
    _ProfileRow(icon:Icons.person_outline,title:'Edit Profile',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const EditProfileScreen()))),
    _ProfileRow(icon:Icons.location_on_outlined,title:'My Addresses',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AddressScreen()))),
    _ProfileRow(icon:Icons.account_balance_wallet_outlined,title:'Wallet',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const WalletScreen()))),
    _ProfileRow(icon:Icons.receipt_long_outlined,title:'Activity and Orders',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ActivityScreen()))),
    _ProfileRow(icon:Icons.directions_car_outlined,title:'Ride History',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RideHistoryScreen()))),
    _ProfileRow(icon:Icons.notifications_none,title:'Notifications',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const NotificationsScreen()))),
    _ProfileRow(icon:Icons.credit_card_outlined,title:'Payment Methods',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const PaymentMethodsScreen()))),
    _ProfileRow(icon:Icons.support_agent_outlined,title:'Support',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const SupportScreen()))),
    _ProfileRow(icon:Icons.settings_outlined,title:'Settings',tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const SettingsScreen()))),
    _ProfileRow(icon:Icons.privacy_tip_outlined,title:'Privacy Policy',tap:()=>launchUrl(Uri.parse('https://zenzora-company.onrender.com/privacy.html'),mode:LaunchMode.externalApplication)),
    const SizedBox(height:8),
    _ProfileRow(icon:Icons.delete_outline,title:'Delete Account',danger:true,tap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DeleteAccountScreen()))),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.logout,color:ZenzoraTheme.danger),title:const Text('Sign Out',style:TextStyle(color:ZenzoraTheme.danger,fontWeight:FontWeight.w700)),onTap:()async{await CustomerPushNotifications.unregisterForUser();await supabase.auth.signOut();})
   ]);
  })));
 }
}
class _ProfileRow extends StatelessWidget{const _ProfileRow({required this.icon,required this.title,required this.tap,this.danger=false});final IconData icon;final String title;final VoidCallback tap;final bool danger;@override Widget build(BuildContext context)=>ListTile(contentPadding:EdgeInsets.zero,leading:Icon(icon,color:danger?ZenzoraTheme.danger:ZenzoraTheme.green),title:Text(title,style:TextStyle(fontWeight:FontWeight.w700,color:danger?ZenzoraTheme.danger:ZenzoraTheme.ink)),trailing:const Icon(Icons.chevron_right),onTap:tap);}
class NotificationsScreen extends StatefulWidget {
 const NotificationsScreen({super.key});
 @override State<NotificationsScreen> createState()=>_NotificationsScreenState();
}
class _NotificationsScreenState extends State<NotificationsScreen>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=load();}
 Future<List<Map<String,dynamic>>> load()async{
  final user=supabase.auth.currentUser;
  if(user==null)return [];
  final rows=await supabase.from('customer_notifications').select('id,title,message,notification_type,related_order_id,is_read,created_at').eq('customer_id',user.id).order('created_at',ascending:false).limit(50);
  return List<Map<String,dynamic>>.from(rows);
 }
 Future<void> refresh()async{setState(()=>future=load());await future;}
 Future<void> open(Map<String,dynamic> row)async{
  if(row['is_read']!=true){
   try{await supabase.from('customer_notifications').update({'is_read':true}).eq('id',row['id']).eq('customer_id',supabase.auth.currentUser!.id);}
   catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not mark notification as read.')));}
   if(mounted)setState(()=>future=load());
  }
  if(!mounted)return;
  final orderId=row['related_order_id'];
  if(orderId!=null){
   Navigator.push(context,MaterialPageRoute(builder:(_)=>const ActivityScreen()));
  }else{
   showDialog<void>(context:context,builder:(_)=>AlertDialog(title:Text((row['title']??'Zenzora notification').toString()),content:Text((row['message']??'').toString()),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))]));
  }
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Notifications')),
  body:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snapshot){
   if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(snapshot.hasError)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Could not load notifications.'),TextButton(onPressed:refresh,child:const Text('Retry'))]));
   final rows=snapshot.data??[];
   if(rows.isEmpty)return ListView(children:[const SizedBox(height:100),const Icon(Icons.notifications_none,size:52,color:ZenzoraTheme.muted),const Center(child:Text('You’re all caught up.'))]);
   return ListView.separated(itemCount:rows.length,separatorBuilder:(_,__)=>const Divider(height:1),itemBuilder:(context,index){
    final row=rows[index],unread=row['is_read']!=true;
    return ListTile(
     leading:CircleAvatar(backgroundColor:unread?const Color(0xFFE8F5EF):const Color(0xFFF4F5F6),child:Icon(Icons.notifications_outlined,color:unread?ZenzoraTheme.green:ZenzoraTheme.muted)),
     title:Text((row['title']??'Zenzora update').toString(),style:TextStyle(fontWeight:unread?FontWeight.w900:FontWeight.w600)),
     subtitle:Text('${row['message']??''}\n${row['created_at']??''}'),
     isThreeLine:true,
     trailing:unread?const Icon(Icons.circle,size:9,color:ZenzoraTheme.green):null,
     onTap:()=>open(row),
    );
   });
  })),
 );
}
class PaymentMethodsScreen extends StatefulWidget{
 const PaymentMethodsScreen({super.key});
 @override State<PaymentMethodsScreen> createState()=>_PaymentMethodsScreenState();
}
class _PaymentMethodsScreenState extends State<PaymentMethodsScreen>{
 late String selected;
 @override void initState(){super.initState();selected=PaymentMethodPreference.selected;}
 void choose(String value){
  setState(()=>selected=value);
  PaymentMethodPreference.save(value);
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Payment preference selected. Confirm it again at checkout.')));
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Payment Methods')),
  body:ListView(children:[
   RadioListTile<String>(value:'wallet',groupValue:selected,onChanged:(v)=>choose(v!),secondary:const Icon(Icons.account_balance_wallet_outlined),title:const Text('Zenzora Wallet'),subtitle:const Text('Pay from your available balance')),
   RadioListTile<String>(value:'paystack',groupValue:selected,onChanged:(v)=>choose(v!),secondary:const Icon(Icons.credit_card_outlined),title:const Text('Paystack'),subtitle:const Text('Secure card and bank payment')),
   RadioListTile<String>(value:'pay_on_delivery',groupValue:selected,onChanged:(v)=>choose(v!),secondary:const Icon(Icons.payments_outlined),title:const Text('Cash on delivery')),
   Padding(padding:const EdgeInsets.all(16),child:FilledButton(onPressed:()=>Navigator.pop(context),child:const Text('Done'))),
  ]));
}
class SupportScreen extends StatefulWidget{
 const SupportScreen({super.key});
 @override State<SupportScreen> createState()=>_SupportScreenState();
}
class _SupportScreenState extends State<SupportScreen>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=load();}
 Future<List<Map<String,dynamic>>> load()async{
  final user=supabase.auth.currentUser;if(user==null)return [];
  final rows=await supabase.from('customer_support_conversations').select('id,subject,status,updated_at,created_at').eq('customer_id',user.id).order('updated_at',ascending:false).limit(50);
  return List<Map<String,dynamic>>.from(rows);
 }
 Future<void> refresh()async{setState(()=>future=load());await future;}
 Future<void> createTicket()async{
  final subjectOptions=['Order issue','Payment / wallet','Ride issue','Account / privacy','Other'];
  String subject=subjectOptions.first;final message=TextEditingController();
  final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialogState)=>AlertDialog(
   title:const Text('Contact Zenzora Support'),
   content:Column(mainAxisSize:MainAxisSize.min,children:[
    DropdownButtonFormField<String>(value:subject,items:subjectOptions.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setDialogState(()=>subject=v??subject),decoration:const InputDecoration(labelText:'What do you need help with?')),
    const SizedBox(height:12),
    TextField(controller:message,maxLines:4,maxLength:1500,decoration:const InputDecoration(labelText:'Describe the issue',hintText:'Include your order or ride reference if relevant.')),
   ]),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Send message'))],
  )));
  if(result!=true){message.dispose();return;}
  if(message.text.trim().length<5){message.dispose();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please describe your issue in at least 5 characters.')));return;}
  try{
   final user=supabase.auth.currentUser;if(user==null)throw Exception('Sign in to contact support.');
   final conversation=await supabase.from('customer_support_conversations').insert({'customer_id':user.id,'subject':subject}).select('id').single();
   await supabase.from('customer_support_messages').insert({'conversation_id':conversation['id'],'sender_id':user.id,'message':message.text.trim()});
   if(mounted){await refresh();if(!mounted)return;await Navigator.push(context,MaterialPageRoute(builder:(_)=>SupportConversationScreen(conversationId:conversation['id'].toString(),subject:subject,status:'open')));if(mounted)await refresh();}
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not send your support message: ${e.toString().replaceFirst('Exception: ','')}')));}
  finally{message.dispose();}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Support')),
  floatingActionButton:FloatingActionButton.extended(onPressed:createTicket,backgroundColor:ZenzoraTheme.green,foregroundColor:Colors.white,icon:const Icon(Icons.support_agent),label:const Text('New message')),
  body:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snapshot){
   if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(snapshot.hasError)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Could not load your support messages.'),TextButton(onPressed:refresh,child:const Text('Retry'))]));
   final rows=snapshot.data??[];
   if(rows.isEmpty)return ListView(children:[const SizedBox(height:110),const Center(child:Icon(Icons.support_agent_outlined,size:54,color:ZenzoraTheme.muted)),const Center(child:Text('No support conversations yet.')),const Center(child:Text('Tap New message and our team can help.',style:TextStyle(color:ZenzoraTheme.muted)))]);
   return ListView.separated(padding:const EdgeInsets.fromLTRB(12,12,12,100),itemCount:rows.length,separatorBuilder:(_,__)=>const Divider(height:1),itemBuilder:(context,index){
    final row=rows[index];
    return ListTile(
     leading:const CircleAvatar(child:Icon(Icons.support_agent_outlined)),
     title:Text((row['subject']??'Customer support').toString(),style:const TextStyle(fontWeight:FontWeight.w800)),
     subtitle:Text('Updated ${row['updated_at']??row['created_at']??''}'),
     trailing:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:row['status']=='closed'?Colors.grey.shade200:const Color(0xFFE8F5EF),borderRadius:BorderRadius.circular(20)),child:Text((row['status']??'open').toString(),style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800))),
     onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>SupportConversationScreen(conversationId:row['id'].toString(),subject:(row['subject']??'Support').toString(),status:(row['status']??'open').toString()))).then((_)=>refresh()),
    );
   });
  })),
 );
}
class SupportConversationScreen extends StatefulWidget{
 const SupportConversationScreen({super.key,required this.conversationId,required this.subject,required this.status});
 final String conversationId,subject,status;
 @override State<SupportConversationScreen> createState()=>_SupportConversationScreenState();
}
class _SupportConversationScreenState extends State<SupportConversationScreen>{
 final message=TextEditingController();late Future<List<Map<String,dynamic>>> future;bool sending=false;
 bool get closed=>widget.status.toLowerCase()=='closed';
 @override void initState(){super.initState();future=load();}
 @override void dispose(){message.dispose();super.dispose();}
 Future<List<Map<String,dynamic>>> load()async{
  final rows=await supabase.from('customer_support_messages').select('id,sender_id,message,created_at').eq('conversation_id',widget.conversationId).order('created_at',ascending:true);
  return List<Map<String,dynamic>>.from(rows);
 }
 Future<void> refresh()async{setState(()=>future=load());await future;}
 Future<void> send()async{
  final textValue=message.text.trim();final user=supabase.auth.currentUser;
  if(textValue.length<2||user==null||sending)return;
  setState(()=>sending=true);
  try{
   await supabase.from('customer_support_messages').insert({'conversation_id':widget.conversationId,'sender_id':user.id,'message':textValue});
   await supabase.from('customer_support_conversations').update({'updated_at':DateTime.now().toIso8601String()}).eq('id',widget.conversationId).eq('customer_id',user.id);
   if(!mounted)return;
   message.clear();await refresh();
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Message could not be sent: $e')));}
  finally{if(mounted)setState(()=>sending=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:Text(widget.subject),actions:[IconButton(onPressed:refresh,icon:const Icon(Icons.refresh))]),
  body:Column(children:[
   Expanded(child:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snapshot){
    if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(snapshot.hasError)return const Center(child:Text('Could not load messages. Tap refresh to try again.'));
    final rows=snapshot.data??[];
    if(rows.isEmpty)return const Center(child:Text('Send a message to start this conversation.'));
    return ListView(padding:const EdgeInsets.all(14),children:rows.map((row){
     final mine=row['sender_id']==supabase.auth.currentUser?.id;
     return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
      constraints:BoxConstraints(maxWidth:MediaQuery.of(context).size.width*0.78),
      margin:const EdgeInsets.symmetric(vertical:5),
      padding:const EdgeInsets.all(12),
      decoration:BoxDecoration(color:mine?const Color(0xFFE8F5EF):Theme.of(context).cardColor,borderRadius:BorderRadius.circular(14)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(mine?'You':'Zenzora Support',style:TextStyle(fontSize:11,fontWeight:FontWeight.w900,color:mine?ZenzoraTheme.green:ZenzoraTheme.muted)),
       const SizedBox(height:4),Text(row['message'].toString()),
       const SizedBox(height:4),Text(row['created_at'].toString(),style:const TextStyle(fontSize:10,color:ZenzoraTheme.muted)),
      ]),
     ));
    }).toList());
   }))),
   if(closed)const Padding(padding:EdgeInsets.all(12),child:Text('This conversation is closed. Start a new support message if you need more help.')),
   SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
    Expanded(child:TextField(controller:message,enabled:!closed,minLines:1,maxLines:4,maxLength:1500,decoration:const InputDecoration(hintText:'Write a message',counterText:''))),
    const SizedBox(width:8),
    IconButton.filled(onPressed:sending||closed?null:send,icon:sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.send),color:ZenzoraTheme.green),
   ]))),
  ]),
 );
}

class SettingsScreen extends StatelessWidget{
 const SettingsScreen({super.key});
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Settings')),
  body:ListView(children:[
   const Padding(padding:EdgeInsets.fromLTRB(16,16,16,4),child:Text('Appearance',style:TextStyle(fontWeight:FontWeight.w900))),
   ValueListenableBuilder<ThemeMode>(valueListenable:AppThemePreference.notifier,builder:(context,mode,_)=>Column(children:[
    RadioListTile<ThemeMode>(value:ThemeMode.light,groupValue:mode,onChanged:(value){if(value!=null)AppThemePreference.setMode(value);},secondary:const Icon(Icons.light_mode_outlined),title:const Text('Light'),subtitle:const Text('Clean Apple White')),
    RadioListTile<ThemeMode>(value:ThemeMode.dark,groupValue:mode,onChanged:(value){if(value!=null)AppThemePreference.setMode(value);},secondary:const Icon(Icons.dark_mode_outlined),title:const Text('Dark'),subtitle:const Text('Low-light appearance')),
   ])),
   const Divider(),
   const ListTile(leading:Icon(Icons.language_outlined),title:Text('Language'),subtitle:Text('English — currently the only supported language')),
   const ListTile(leading:Icon(Icons.info_outline),title:Text('App version'),subtitle:Text('2.0.0')),
  ]));
}
class DeleteAccountScreen extends StatefulWidget {
 const DeleteAccountScreen({super.key});
 @override State<DeleteAccountScreen> createState()=>_DeleteAccountScreenState();
}
class _DeleteAccountScreenState extends State<DeleteAccountScreen>{
 bool confirmed=false,busy=false;String? reference,error;
 Future<void> submit()async{
  final user=supabase.auth.currentUser;
  if(user==null||user.email==null){setState(()=>error='Sign in again before requesting account deletion.');return;}
  if(!confirmed){setState(()=>error='Confirm that you want to request account deletion.');return;}
  setState((){busy=true;error=null;});
  try{
   final response=await supabase.functions.invoke('request-privacy-action-authenticated',body:{
    'email':user.email,
    'request_type':'account_deletion',
    'service':'customer',
    'message':'Account deletion requested from the signed-in Zenzora customer app.',
    'website':'',
   });
   final data=response.data is Map?Map<String,dynamic>.from(response.data):<String,dynamic>{};
   if(response.status>=400||data['accepted']!=true)throw Exception(data['error']??'We could not submit your request.');
   if(mounted)setState(()=>reference=(data['reference']??'Submitted').toString());
  }catch(e){if(mounted)setState(()=>error=e.toString().replaceFirst('Exception: ',''));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Delete Account')),
  body:ListView(padding:const EdgeInsets.all(20),children:[
   const Icon(Icons.delete_forever_outlined,color:ZenzoraTheme.danger,size:52),
   const SizedBox(height:14),
   const Text('Request account deletion',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
   const SizedBox(height:10),
   const Text('Submit a request to delete your Zenzora customer account. Our team must verify and process the request. Your account is not deleted immediately when you submit this form.'),
   const SizedBox(height:12),
   const Text('Some order, payment, refund and fraud-prevention records may need to be retained where required by law or for legitimate financial records. Personal data not required for those purposes should be deleted or de-identified.'),
   TextButton.icon(onPressed:()=>launchUrl(Uri.parse('https://zenzora-company.onrender.com/delete-account.html?service=customer'),mode:LaunchMode.externalApplication),icon:const Icon(Icons.open_in_new),label:const Text('Submit a request without signing in')),
   if(reference!=null)...[
    const SizedBox(height:18),
    const Text('Your request has been received.',style:TextStyle(fontWeight:FontWeight.w900,color:ZenzoraTheme.green)),
    SelectableText('Reference: $reference'),
    const Text('Keep this reference for follow-up. Sign out after you have saved it.'),
   ]else...[
    const SizedBox(height:16),
    CheckboxListTile(value:confirmed,onChanged:busy?(v){}:(v)=>setState(()=>confirmed=v==true),contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,title:const Text('I understand this submits an account deletion request.')),
    if(error!=null)Text(error!,style:const TextStyle(color:ZenzoraTheme.danger)),
    FilledButton(onPressed:busy?null:submit,child:busy?const CircularProgressIndicator(color:Colors.white):const Text('Submit deletion request')),
   ],
  ]),
 ); 
}


class WalletScreen extends StatefulWidget {
 const WalletScreen({super.key});
 @override State<WalletScreen> createState()=>_WalletScreenState();
}
class _WalletScreenState extends State<WalletScreen> with WidgetsBindingObserver {
 final amount=TextEditingController();
 late Future<Map<String,dynamic>?> balance;
 late Future<List<Map<String,dynamic>>> transactions;
 @override void initState(){
  super.initState();
  WidgetsBinding.instance.addObserver(this);
  _reload();
 }
 void _reload(){
  balance=CustomerData.wallet();
  transactions=supabase.from('customer_wallet_transactions').select('transaction_type,amount,description,reference,created_at').eq('user_id',CustomerData.userId).order('created_at',ascending:false).limit(30).then((rows)=>List<Map<String,dynamic>>.from(rows));
 }
 @override void didChangeAppLifecycleState(AppLifecycleState state){
  if(state==AppLifecycleState.resumed&&mounted)setState(_reload);
 }
 Future<void> refresh()async{setState(_reload);await Future.wait([balance,transactions]);}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);amount.dispose();super.dispose();}
 Future<void> topUp()async{
  final value=int.tryParse(amount.text.trim());
  if(value==null||value<500){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter an amount of at least ₦500.')));return;}
  try{
   final response=await supabase.functions.invoke('wallet-paystack',body:{'action':'initialize','amount':value,'platform':'native'});
   final data=Map<String,dynamic>.from(response.data);
   if(response.status>=400||data['authorization_url']==null)throw Exception(data['error']??'Could not start wallet top-up.');
   final launched=await launchUrl(Uri.parse(data['authorization_url'].toString()),mode:LaunchMode.externalApplication);
   if(!launched)throw Exception('Could not open the secure Paystack checkout page.');
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Complete payment with Paystack. Your wallet will refresh when you return.')));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Wallet')),
  body:RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(20),children:[
   const Text('Available balance'),
   FutureBuilder<Map<String,dynamic>?>(future:balance,builder:(context,snapshot){
    if(snapshot.connectionState==ConnectionState.waiting)return const Padding(padding:EdgeInsets.symmetric(vertical:14),child:LinearProgressIndicator());
    if(snapshot.hasError)return Row(children:[const Expanded(child:Text('Could not load your wallet balance.')),TextButton(onPressed:refresh,child:const Text('Retry'))]);
    return Text(ngn(snapshot.data?['balance']??0),style:const TextStyle(fontSize:30,fontWeight:FontWeight.w900));
   }),
   const SizedBox(height:16),
   TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Top-up amount (₦)',prefixText:'₦')),
   const SizedBox(height:8),
   FilledButton(onPressed:topUp,child:const Text('Add Money with Paystack')),
   const SizedBox(height:24),
   const Text('Recent transactions',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
   FutureBuilder<List<Map<String,dynamic>>>(future:transactions,builder:(context,snapshot){
    if(snapshot.connectionState==ConnectionState.waiting)return const Padding(padding:EdgeInsets.all(14),child:Center(child:CircularProgressIndicator()));
    if(snapshot.hasError)return const Padding(padding:EdgeInsets.all(12),child:Text('Transaction history is temporarily unavailable.'));
    final rows=snapshot.data??[];
    if(rows.isEmpty)return const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('No wallet transactions yet.'));
    return Column(children:rows.map((row)=>ListTile(
     contentPadding:EdgeInsets.zero,
     leading:const CircleAvatar(child:Icon(Icons.account_balance_wallet_outlined)),
     title:Text((row['description']??row['transaction_type']??'Wallet transaction').toString(),maxLines:2,overflow:TextOverflow.ellipsis),
     subtitle:Text((row['created_at']??'').toString()),
     trailing:Text(ngn(row['amount']),style:const TextStyle(fontWeight:FontWeight.w900)),
    )).toList());
   }),
   const SizedBox(height:18),
   const Text('Pull down to refresh your balance and transaction history.',style:TextStyle(fontSize:11,color:ZenzoraTheme.muted)),
  ])),
 );
}


Future<void> showCustomerOrderChat(BuildContext context,Map<String,dynamic> order)async{
 final orderId=(order['id']??'').toString(),vendorId=(order['vendor_id']??'').toString(),customerId=supabase.auth.currentUser?.id??'';
 if(orderId.isEmpty||vendorId.isEmpty||customerId.isEmpty)return;
 final controller=TextEditingController();
 await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(ctx){
  bool sending=false;
  return StatefulBuilder(builder:(ctx,setSheet)=>Padding(padding:EdgeInsets.only(bottom:MediaQuery.of(ctx).viewInsets.bottom),child:Container(height:MediaQuery.of(ctx).size.height*.72,decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(24))),child:Column(children:[
   Padding(padding:const EdgeInsets.all(16),child:Row(children:[const Icon(Icons.chat_bubble_outline,color:ZenzoraTheme.green),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Store chat',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)),Text('Order #${order['order_number']??orderId.substring(0,8)} · Private conversation',style:const TextStyle(fontSize:11,color:Colors.black54))]))])),
   const Divider(height:1),
   Expanded(child:StreamBuilder<List<Map<String,dynamic>>>(stream:supabase.from('order_chat_messages').stream(primaryKey:['id']).eq('order_id',orderId).order('created_at'),builder:(ctx,snapshot){
    if(snapshot.hasError)return Center(child:Text('Chat error: ${snapshot.error}'));
    if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
    final rows=snapshot.data!;
    if(rows.isEmpty)return const Center(child:Text('No messages yet. Send a message to the store.'));
    return ListView.builder(padding:const EdgeInsets.all(14),itemCount:rows.length,itemBuilder:(ctx,i){final m=rows[i];final mine=m['sender_role']=='customer';return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(constraints:const BoxConstraints(maxWidth:290),margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:mine?ZenzoraTheme.green.withValues(alpha:.10):const Color(0xFFF1F3F2),borderRadius:BorderRadius.circular(14)),child:Text(m['message']?.toString()??'',style:const TextStyle(fontSize:13))));});
   })),
   SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[Expanded(child:TextField(controller:controller,maxLines:3,minLines:1,decoration:const InputDecoration(hintText:'Message the store...',border:OutlineInputBorder(),contentPadding:EdgeInsets.symmetric(horizontal:13,vertical:11)))),const SizedBox(width:8),IconButton.filled(onPressed:sending?null:()async{final msg=controller.text.trim();if(msg.isEmpty)return;setSheet(()=>sending=true);try{await supabase.from('order_chat_messages').insert({'order_id':orderId,'vendor_id':vendorId,'customer_id':customerId,'sender_id':customerId,'sender_role':'customer','message':msg});controller.clear();}catch(e){if(ctx.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Message not sent: $e')));}finally{if(ctx.mounted)setSheet(()=>sending=false);}},icon:sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send),style:IconButton.styleFrom(backgroundColor:ZenzoraTheme.green,foregroundColor:Colors.white))]))),
  ]))));
 });
 controller.dispose();
}

class ActivityScreen extends StatefulWidget{
 const ActivityScreen({super.key});
 @override State<ActivityScreen> createState()=>_ActivityScreenState();
}
class _ActivityScreenState extends State<ActivityScreen>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=CustomerData.activity();}
 Future<void> refresh()async{setState(()=>future=CustomerData.activity());await future;}
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Activity'),actions:[IconButton(onPressed:refresh,icon:const Icon(Icons.refresh))]),
  body:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(
   future:future,
   builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError)return const Center(child:Text('Could not load your orders.'));
    final rows=s.data??[];
    if(rows.isEmpty)return const Center(child:Text('Your orders will appear here.'));
    return ListView(padding:const EdgeInsets.all(12),children:rows.map((r){
     final deliveredAt=DateTime.tryParse(r['delivered_at']?.toString()??'');
     final eligible=r['status']=='delivered'&&r['payment_status']=='paid'&&deliveredAt!=null&&!DateTime.now().isBefore(deliveredAt)&&DateTime.now().difference(deliveredAt)<=const Duration(minutes:30);
     return Card(child:Padding(padding:const EdgeInsets.symmetric(vertical:8,horizontal:10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      ListTile(contentPadding:EdgeInsets.zero,title:Text(r['order_number']??'Order',style:const TextStyle(fontWeight:FontWeight.w900)),
       subtitle:Text('${r['status']} • ${r['created_at']}'),trailing:Text(ngn(r['total']),style:const TextStyle(fontWeight:FontWeight.w900))),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>showCustomerOrderChat(context,r),icon:const Icon(Icons.chat_bubble_outline,color:ZenzoraTheme.green),label:const Text('Chat with store',style:TextStyle(color:ZenzoraTheme.green,fontWeight:FontWeight.w800)))),
      if(eligible)Align(alignment:Alignment.centerRight,child:TextButton.icon(
       onPressed:()=>_reportMissing(context,r),icon:const Icon(Icons.report_gmailerrorred_outlined,color:Colors.red),
       label:const Text('Report Missing Item',style:TextStyle(color:Colors.red,fontWeight:FontWeight.w800)),
      )),
      if(r['status']=='awaiting_payment'&&r['payment_status']=='pending')Align(alignment:Alignment.centerRight,child:TextButton.icon(
       onPressed:()=>_payOrder(context,r),icon:const Icon(Icons.payment,color:ZenzoraTheme.green),
       label:const Text('Pay now',style:TextStyle(color:ZenzoraTheme.green,fontWeight:FontWeight.w800)),
      )),
      if(r['status']=='delivered')Align(alignment:Alignment.centerRight,child:TextButton.icon(
       onPressed:()=>_rateOrder(context,r),icon:const Icon(Icons.star_outline,color:ZenzoraTheme.green),
       label:const Text('Rate this order',style:TextStyle(color:ZenzoraTheme.green,fontWeight:FontWeight.w800)),
      )),
     ])));
    }).toList());
   },
  )),
 );
  Future<void> _payOrder(BuildContext context,Map<String,dynamic> order)async{
  try{
   final response=await supabase.functions.invoke('paystack-initialize',body:{'order_id':order['id'],'platform':'native'});
   final data=Map<String,dynamic>.from(response.data);
   if(response.status>=400||data['authorization_url']==null)throw Exception(data['error']??'Could not restart Paystack payment.');
   final opened=await launchUrl(Uri.parse(data['authorization_url'].toString()),mode:LaunchMode.externalApplication);
   if(!opened)throw Exception('Could not open Paystack checkout.');
   if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Complete payment in Paystack. Pull down to refresh your orders when you return.')));
  }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
 }
 Future<void> _rateOrder(BuildContext context,Map<String,dynamic> order)async{
  try{
   final existing=await supabase.from('customer_reviews').select('id').eq('order_id',order['id']).eq('customer_id',CustomerData.userId).maybeSingle();
   if(!context.mounted)return;
   if(existing!=null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You have already rated this order.')));return;}
   final review=await showModalBottomSheet<Map<String,dynamic>>(context:context,isScrollControlled:true,builder:(_)=>const ReviewOrderSheet());
   if(review==null||!context.mounted)return;
   await supabase.from('customer_reviews').insert({
    'customer_id':CustomerData.userId,'order_id':order['id'],'vendor_id':order['vendor_id'],
    'rating':review['rating'],'review_text':review['review_text']??'',
   });
   if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Thank you. Your review has been submitted.')));
  }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not submit review: $e')));}
 }
 Future<void> _reportMissing(BuildContext context,Map<String,dynamic> order)async{
  final result=await showModalBottomSheet<Map<String,dynamic>>(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(_)=>ReportMissingItemSheet(order:order));
  if(result!=null&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(result['message']?.toString()??'Your report was sent.')));
 }
}

class ReviewOrderSheet extends StatefulWidget{
 const ReviewOrderSheet({super.key});
 @override State<ReviewOrderSheet> createState()=>_ReviewOrderSheetState();
}
class _ReviewOrderSheetState extends State<ReviewOrderSheet>{
 int rating=5;
 @override Widget build(BuildContext context)=>Padding(
  padding:EdgeInsets.only(left:20,right:20,top:24,bottom:MediaQuery.of(context).viewInsets.bottom+24),
  child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Text('Rate your order',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
   const SizedBox(height:8),
   const Text('How was your experience with this vendor?'),
   const SizedBox(height:10),
   Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(5,(index)=>IconButton(onPressed:()=>setState(()=>rating=index+1),icon:Icon(index<rating?Icons.star:Icons.star_border,color:const Color(0xFFF5A623),size:34)))),
   const SizedBox(height:12),
   FilledButton(onPressed:()=>Navigator.pop(context,{'rating':rating,'review_text':''}),child:const Text('Submit review')),
  ]),
 );
}

class RideHistoryScreen extends StatefulWidget{
 const RideHistoryScreen({super.key});
 @override State<RideHistoryScreen> createState()=>_RideHistoryScreenState();
}
class _RideHistoryScreenState extends State<RideHistoryScreen>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=load();}
 Future<List<Map<String,dynamic>>> load()async{
  final user=supabase.auth.currentUser;if(user==null)return [];
  final rows=await supabase.from('ride_requests').select('id,pickup_address,destination_address,status,estimated_fare,payment_method,payment_status,created_at,distance_km,estimated_duration_minutes').eq('customer_user_id',user.id).order('created_at',ascending:false).limit(50);
  return List<Map<String,dynamic>>.from(rows);
 }
 Future<void> refresh()async{setState(()=>future=load());await future;}
 Future<void> _payRide(Map<String,dynamic> ride)async{
  try{
   final response=await supabase.functions.invoke('ride-payment',body:{'action':'initialize','ride_request_id':ride['id'],'platform':'native'});
   final data=Map<String,dynamic>.from(response.data);
   if(response.status>=400||data['authorization_url']==null)throw Exception(data['error']??'Could not restart ride payment.');
   final opened=await launchUrl(Uri.parse(data['authorization_url'].toString()),mode:LaunchMode.externalApplication);
   if(!opened)throw Exception('Could not open Paystack checkout.');
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Complete payment in Paystack, then refresh ride history.')));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Ride History')),
  body:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snapshot){
   if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(snapshot.hasError)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Could not load your ride history.'),TextButton(onPressed:refresh,child:const Text('Retry'))]));
   final rows=snapshot.data??[];
   if(rows.isEmpty)return ListView(children:[const SizedBox(height:100),const Center(child:Text('Your Zenzora rides will appear here.'))]);
   return ListView.separated(padding:const EdgeInsets.all(14),itemCount:rows.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(context,index){
    final ride=rows[index];
    return Card(child:Column(children:[
     ListTile(
      leading:const CircleAvatar(child:Icon(Icons.directions_car_outlined)),
      title:Text((ride['status']??'Ride').toString(),style:const TextStyle(fontWeight:FontWeight.w900)),
      subtitle:Text('${ride['pickup_address']??''} → ${ride['destination_address']??''}\n${ride['created_at']??''}'),
      isThreeLine:true,
      trailing:Text(ngn(ride['estimated_fare'])),
     ),
     if(ride['payment_method']=='paystack'&&['pending','failed'].contains(ride['payment_status']))Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_payRide(ride),icon:const Icon(Icons.payment),label:const Text('Pay / Retry payment'))),
    ]));
   });
  })),
 );
}
class EditProfileScreen extends StatefulWidget{
 const EditProfileScreen({super.key});
 @override State<EditProfileScreen> createState()=>_EditProfileScreenState();
}
class _EditProfileScreenState extends State<EditProfileScreen>{
 final n=TextEditingController(),p=TextEditingController();
 bool loading=true,saving=false;
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{
  try{final profile=await CustomerData.profile();final user=supabase.auth.currentUser;n.text=(profile?['full_name']??user?.userMetadata?['full_name']??'').toString();p.text=(profile?['phone']??user?.userMetadata?['phone']??'').toString();}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not load your profile. You can still enter your details.')));}
  finally{if(mounted)setState(()=>loading=false);}
 }
 @override void dispose(){n.dispose();p.dispose();super.dispose();}
 Future<void> save()async{
  if(n.text.trim().length<2||p.text.trim().length<7){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter your full name and a valid phone number.')));return;}
  setState(()=>saving=true);
  try{
   await supabase.from('customer_profiles').upsert({'id':CustomerData.userId,'full_name':n.text.trim(),'phone':p.text.trim(),'email':supabase.auth.currentUser?.email},onConflict:'id');
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profile saved successfully.')));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not save profile: $e')));}
  finally{if(mounted)setState(()=>saving=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('My Profile')),
  body:loading?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(20),children:[
   TextField(controller:n,textCapitalization:TextCapitalization.words,decoration:const InputDecoration(labelText:'Full name')),
   const SizedBox(height:12),
   TextField(controller:p,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number')),
   const SizedBox(height:18),
   FilledButton(onPressed:saving?null:save,child:saving?const CircularProgressIndicator(color:Colors.white):const Text('Save profile')),
  ]),
 );}


class AddressScreen extends StatefulWidget{const AddressScreen({super.key});@override State<AddressScreen> createState()=>_AddressScreenState();}
class _AddressScreenState extends State<AddressScreen>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=CustomerData.addresses();}
 Future<void> reload()async{setState(()=>future=CustomerData.addresses());await future;}
 Future<Position> _currentPosition()async{
  if(!await Geolocator.isLocationServiceEnabled())throw Exception('Turn on Location Services and try again.');
  var permission=await Geolocator.checkPermission();
  if(permission==LocationPermission.denied)permission=await Geolocator.requestPermission();
  if(permission==LocationPermission.denied)throw Exception('Location permission was denied.');
  if(permission==LocationPermission.deniedForever)throw Exception('Allow location access in your phone settings.');
  return Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:20)));
 }
 Future<void> editor({Map<String,dynamic>? row})async{
  final label=TextEditingController(text:row?['label']?.toString()??'Home');
  final address=TextEditingController(text:row?['address']?.toString()??'');
  LatLng? pin;
  final oldLat=double.tryParse(row?['lat']?.toString()??'');
  final oldLng=double.tryParse(row?['lng']?.toString()??'');
  if(oldLat!=null&&oldLng!=null)pin=LatLng(oldLat,oldLng);
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialogState)=>AlertDialog(
   title:Text(row==null?'Add delivery address':'Edit delivery address'),
   content:SizedBox(width:double.maxFinite,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    SizedBox(height:245,child:FlutterMap(
     options:MapOptions(initialCenter:pin??const LatLng(6.5244,3.3792),initialZoom:pin==null?11:15,onTap:(tap,point)=>setDialogState(()=>pin=point)),
     children:[
      TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'com.zenzora.customer'),
      if(pin!=null)MarkerLayer(markers:[Marker(point:pin!,width:46,height:46,child:const Icon(Icons.location_on,color:Colors.red,size:42))]),
      RichAttributionWidget(attributions:[TextSourceAttribution('OpenStreetMap contributors',onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')))]),
     ],
    )),
    const SizedBox(height:6),
    Text(pin==null?'Tap the map to place your delivery pin.':'Pin: ${pin!.latitude.toStringAsFixed(5)}, ${pin!.longitude.toStringAsFixed(5)}',style:const TextStyle(fontSize:11,color:ZenzoraTheme.muted)),
    Align(alignment:Alignment.centerLeft,child:TextButton.icon(
     onPressed:()=>_currentPosition().then((position){setDialogState(()=>pin=LatLng(position.latitude,position.longitude));}).catchError((error){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text(error.toString().replaceFirst('Exception: ',''))));}),
     icon:const Icon(Icons.my_location),label:const Text('Use my current location'),
    )),
    TextField(controller:label,decoration:const InputDecoration(labelText:'Label (Home, Work...)')),
    const SizedBox(height:10),
    TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Full delivery address')),
   ]))),
   actions:[
    TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save address')),
   ],
  )));
  if(!mounted)return;
  if(ok==true){
   if(label.text.trim().isEmpty||address.text.trim().isEmpty||pin==null){
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter an address and tap the map to choose its exact pin.')));
   }else{
    final values={'label':label.text.trim(),'address':address.text.trim(),'lat':pin!.latitude,'lng':pin!.longitude,'customer_id':CustomerData.userId,'updated_at':DateTime.now().toIso8601String()};
    if(row==null){final existing=await CustomerData.addresses();values['is_default']=existing.isEmpty;await supabase.from('customer_addresses').insert(values);}
    else{await supabase.from('customer_addresses').update(values).eq('id',row['id']).eq('customer_id',CustomerData.userId);}
    await reload();
   }
  }
  label.dispose();address.dispose();
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('My Addresses')),
  floatingActionButton:FloatingActionButton.extended(onPressed:()=>editor(),backgroundColor:ZenzoraTheme.green,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('Add address')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(ctx,s){
   if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(s.hasError)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Could not load saved addresses.'),TextButton(onPressed:reload,child:const Text('Retry'))]));
   final rows=s.data??[];
   if(rows.isEmpty)return const Center(child:Text('Add your first delivery address and choose its pin on the map.'));
   return ListView(children:rows.map((a)=>ListTile(
    leading:const Icon(Icons.location_on,color:ZenzoraTheme.green),
    title:Text(a['label']??'Address'),
    subtitle:Text(a['address']),
    onTap:()=>editor(row:a),
    trailing:PopupMenuButton<String>(onSelected:(v)async{
     if(v=='edit')await editor(row:a);
     if(v=='delete'){await supabase.from('customer_addresses').delete().eq('id',a['id']).eq('customer_id',CustomerData.userId);await reload();}
     if(v=='default'){await supabase.from('customer_addresses').update({'is_default':false}).eq('customer_id',CustomerData.userId);await supabase.from('customer_addresses').update({'is_default':true}).eq('id',a['id']).eq('customer_id',CustomerData.userId);await reload();}
    },itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'default',child:Text('Make default')),PopupMenuItem(value:'delete',child:Text('Delete'))]),
   )).toList());
  }),
 );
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


class OrderChangeRequestSheet extends StatefulWidget{
 const OrderChangeRequestSheet({super.key,required this.request,required this.vendorName,required this.orderNumber});
 final Map<String,dynamic> request;final String vendorName;final String orderNumber;
 @override State<OrderChangeRequestSheet> createState()=>_OrderChangeRequestSheetState();
}
class _OrderChangeRequestSheetState extends State<OrderChangeRequestSheet>{
 Timer? _timer;late DateTime _expiresAt;Duration _remaining=Duration.zero;bool _busy=false;String? _error;
 List<Map<String,dynamic>> get _missing=>(widget.request['missing_items'] as List? ?? const []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
 List<Map<String,dynamic>> get _remainingItems=>(widget.request['remaining_items'] as List? ?? const []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
 List<Map<String,dynamic>> get _replacements=>(widget.request['replacement_options'] as List? ?? const []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
 bool get _canReplace=>_missing.isNotEmpty&&_replacements.length==_missing.length;
 bool get _isFullCancel=>widget.request['change_type']=='full_cancel';
 double get _refund=>double.tryParse('${widget.request['refund_amount']??0}')??0;
 double get _remainingTotal=>double.tryParse('${widget.request['remaining_total']??0}')??0;
 @override void initState(){super.initState();_expiresAt=DateTime.tryParse(widget.request['expires_at']?.toString()??'')??DateTime.now();_tick();_timer=Timer.periodic(const Duration(seconds:1),(_)=>_tick());}
 void _tick(){if(!mounted)return;final value=_expiresAt.difference(DateTime.now());setState(()=>_remaining=value.isNegative?Duration.zero:value);}
 @override void dispose(){_timer?.cancel();super.dispose();}
 String _money(double value)=>'₦${value.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'),(m)=>'${m[1]},')}';
 String _clock(Duration value)=>'${value.inMinutes.remainder(60).toString().padLeft(2,'0')}:${value.inSeconds.remainder(60).toString().padLeft(2,'0')}';
 Future<void> _respond(String action)async{
  if(_busy||_remaining==Duration.zero)return;setState(()=>_busy=true);
  try{
   final result=await supabase.rpc('customer_respond_order_change_request_v2',params:{'p_request_id':widget.request['id'],'p_action':action});
   final data=result is Map?Map<String,dynamic>.from(result):<String,dynamic>{};
   if(data['success']!=true){if(data['status']=='expired')setState(()=>_remaining=Duration.zero);throw Exception(data['message']??'We could not update your order.');}
   if(!mounted)return;Navigator.of(context).pop(data);
  }catch(error){if(mounted)setState(()=>_error=error.toString().replaceFirst('Exception: ',''));}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 @override Widget build(BuildContext context){
  final bottom=MediaQuery.of(context).viewInsets.bottom;
  return SafeArea(child:Padding(padding:EdgeInsets.only(bottom:bottom),child:Container(
   constraints:BoxConstraints(maxHeight:MediaQuery.of(context).size.height*.9),
   decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
   child:Column(mainAxisSize:MainAxisSize.min,children:[
    Padding(padding:const EdgeInsets.only(top:10),child:Container(width:42,height:4,decoration:BoxDecoration(color:const Color(0xFFD8DDE2),borderRadius:BorderRadius.circular(10)))),
    Flexible(child:ListView(padding:const EdgeInsets.fromLTRB(20,18,20,22),shrinkWrap:true,children:[
     Row(children:[const Icon(Icons.info_outline,color:ZenzoraTheme.green,size:24),const SizedBox(width:9),Expanded(child:Text('${widget.vendorName} needs your decision',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w900)))]),
     const SizedBox(height:5),Text('Order #${widget.orderNumber} · An item is unavailable',style:const TextStyle(color:ZenzoraTheme.muted,fontSize:12)),
     const SizedBox(height:12),
     Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_remaining==Duration.zero?const Color(0xFFFFF2F0):const Color(0xFFFFF8E8),borderRadius:BorderRadius.circular(13)),child:Row(children:[
      Icon(Icons.timer_outlined,color:_remaining==Duration.zero?Colors.red:const Color(0xFF9A6700)),const SizedBox(width:8),
      Expanded(child:Text(_remaining==Duration.zero?'Response time ended. Your order is being cancelled and refunded automatically.':'Please choose within 5 minutes. Time remaining: ${_clock(_remaining)}',style:TextStyle(fontSize:12,fontWeight:FontWeight.w800,color:_remaining==Duration.zero?Colors.red:const Color(0xFF8A5A00)))),
     ])),
     const SizedBox(height:16),const Text('MISSING ITEMS',style:TextStyle(fontSize:11,fontWeight:FontWeight.w900,color:ZenzoraTheme.muted,letterSpacing:.6)),
     const SizedBox(height:6),
     ..._missing.map((item)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.remove_circle_outline,color:Colors.red),
      title:Text('${item['quantity']??1} × ${item['name']??'Item'}',style:const TextStyle(fontWeight:FontWeight.w800)),
      trailing:Text(_money(double.tryParse('${item['line_total']??0}')??0),style:const TextStyle(fontWeight:FontWeight.w800)))),
     const Divider(height:18),const Text('REMAINING ORDER',style:TextStyle(fontSize:11,fontWeight:FontWeight.w900,color:ZenzoraTheme.muted,letterSpacing:.6)),
     if(_remainingItems.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('No items remain in this order.',style:TextStyle(color:ZenzoraTheme.muted)))
     else ..._remainingItems.map((item)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.check_circle_outline,color:ZenzoraTheme.green),
      title:Text('${item['quantity']??item['qty']??1} × ${item['name']??item['item_name']??'Item'}',style:const TextStyle(fontWeight:FontWeight.w700)))),
     Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFFF2F8F4),borderRadius:BorderRadius.circular(13)),child:Column(children:[
      Row(children:[const Expanded(child:Text('Remaining order value')),Text(_money(_remainingTotal),style:const TextStyle(fontWeight:FontWeight.w800))]),
      const SizedBox(height:7),Row(children:[const Expanded(child:Text('Refund to Zenzora Wallet',style:TextStyle(fontWeight:FontWeight.w900))),Text(_refund>0?_money(_refund):'₦0',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900,color:ZenzoraTheme.green))]),
      if(_refund<=0)const Align(alignment:Alignment.centerLeft,child:Text('No payment was captured, so no refund is due.',style:TextStyle(fontSize:10,color:ZenzoraTheme.muted))),
     ])),
     if(_canReplace)...[
      const SizedBox(height:14),Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFF6F7F9),borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       const Text('REPLACEMENT OPTIONS',style:TextStyle(fontSize:11,fontWeight:FontWeight.w900,color:ZenzoraTheme.muted)),const SizedBox(height:5),
       ..._replacements.map((option){
        final replacement=Map<String,dynamic>.from(option['replacement_item'] as Map? ?? {});
        final original=_missing.firstWhere((m)=>m['item_id']==option['item_id'],orElse:()=>{'name':'Item'});
        final originalName=original['name']?.toString()??'Item';
        final replacementName=replacement['name']?.toString()??'Replacement';
        return Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Text('$originalName → $replacementName',style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700)));
       }),
      ])),
     ],
     if(_error!=null)Padding(padding:const EdgeInsets.only(top:10),child:Text(_error!,style:const TextStyle(color:Colors.red,fontSize:12))),
     const SizedBox(height:16),
     if(_remaining>Duration.zero&&_canReplace)Padding(padding:const EdgeInsets.only(top:9),child:SizedBox(width:double.infinity,height:50,child:OutlinedButton(onPressed:_busy?null:()=>_respond('replace'),child:const Text('Replace missing items instead',style:TextStyle(fontWeight:FontWeight.w900))))),
     if(_remaining>Duration.zero&&!_isFullCancel)SizedBox(width:double.infinity,height:52,child:FilledButton(onPressed:_busy?null:()=>_respond('continue'),style:FilledButton.styleFrom(backgroundColor:ZenzoraTheme.green),
      child:_busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):Text('Continue with remaining · Refund ${_money(_refund)}',style:const TextStyle(fontWeight:FontWeight.w900)))),
     if(_remaining>Duration.zero)Padding(padding:const EdgeInsets.only(top:9),child:SizedBox(width:double.infinity,height:50,child:OutlinedButton(onPressed:_busy?null:()=>_respond('cancel'),style:OutlinedButton.styleFrom(foregroundColor:Colors.red,side:const BorderSide(color:Colors.red)),child:Text('Cancel full order · Refund ${_money(_refund)}',style:const TextStyle(fontWeight:FontWeight.w900))))),
     if(_remaining==Duration.zero)Padding(padding:const EdgeInsets.only(top:9),child:SizedBox(width:double.infinity,height:48,child:OutlinedButton(onPressed:()=>Navigator.of(context).pop(),child:const Text('Close')))),
     const SizedBox(height:6),const Text('Your refund will be credited to your Zenzora Wallet. The vendor cannot move this order to pickup while a decision is pending.',textAlign:TextAlign.center,style:TextStyle(fontSize:10,color:ZenzoraTheme.muted)),
    ])),
   ]),
  )));
 }
}


class ReportMissingItemSheet extends StatefulWidget{
 const ReportMissingItemSheet({super.key,required this.order});
 final Map<String,dynamic> order;
 @override State<ReportMissingItemSheet> createState()=>_ReportMissingItemSheetState();
}
class _ReportMissingItemSheetState extends State<ReportMissingItemSheet>{
 final Set<String> _selected={};String _reason='Item missing from bag';bool _busy=false;String? _error;
 List<Map<String,dynamic>> get _items=>(widget.order['items'] as List? ?? const []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).where((e)=>(e['id']??e['menu_item_id'])!=null).toList();
 String _itemId(Map<String,dynamic> item)=>(item['id']??item['menu_item_id']).toString();
 int _qty(Map<String,dynamic> item)=>int.tryParse('${item['quantity']??item['qty']??1}')??1;
 double _price(Map<String,dynamic> item)=>double.tryParse('${item['unit_price']??item['price']??0}')??0;
 String _money(double value)=>'₦${value.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'),(m)=>'${m[1]},')}';

 Future<void> _submit()async{
  if(_selected.isEmpty){setState(()=>_error='Select at least one missing item.');return;}
  setState(()=>_busy=true);_error=null;
  try{
   final missing=_items.where((item)=>_selected.contains(_itemId(item))).map((item)=>{'item_id':_itemId(item),'quantity':_qty(item)}).toList();
   final result=await supabase.rpc('customer_report_missing_items',params:{'p_order_id':widget.order['id'],'p_missing_items':missing,'p_reason':_reason});
   final data=result is Map?Map<String,dynamic>.from(result):<String,dynamic>{};
   if(data['id']==null)throw Exception('Your report could not be submitted.');
   if(!mounted)return;
   Navigator.of(context).pop({'success':true,'message':'Report sent. The vendor has 10 minutes to respond; otherwise your refund is credited automatically.'});
  }catch(error){if(mounted)setState(()=>_error=error.toString().replaceFirst('Exception: ',''));}
  finally{if(mounted)setState(()=>_busy=false);}
 }

 @override Widget build(BuildContext context){
  final bottom=MediaQuery.of(context).viewInsets.bottom;
  return SafeArea(child:Padding(padding:EdgeInsets.only(bottom:bottom),child:Container(
   constraints:BoxConstraints(maxHeight:MediaQuery.of(context).size.height*.85),
   decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(22))),
   child:Column(mainAxisSize:MainAxisSize.min,children:[
    Padding(padding:const EdgeInsets.only(top:10),child:Container(width:42,height:4,decoration:BoxDecoration(color:const Color(0xFFD8DDE2),borderRadius:BorderRadius.circular(10)))),
    Flexible(child:ListView(padding:const EdgeInsets.fromLTRB(20,18,20,24),shrinkWrap:true,children:[
     const Text('Report a missing item',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
     const SizedBox(height:5),Text('Order ${widget.order['order_number']??''} · Report within 30 minutes of delivery.',style:const TextStyle(fontSize:12,color:ZenzoraTheme.muted)),
     const SizedBox(height:14),
     ..._items.map((item)=>CheckboxListTile(value:_selected.contains(_itemId(item)),
      onChanged:(value)=>setState(()=>value==true?_selected.add(_itemId(item)):_selected.remove(_itemId(item))),
      contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
      title:Text('${_qty(item)} × ${item['name']??item['item_name']??'Item'}',style:const TextStyle(fontWeight:FontWeight.w800)),
      subtitle:Text('${_money(_price(item))} each'))),
     const SizedBox(height:8),
     DropdownButtonFormField<String>(value:_reason,decoration:const InputDecoration(labelText:'Reason',border:OutlineInputBorder()),
      items:const [
       DropdownMenuItem(value:'Item missing from bag',child:Text('Item missing from bag')),
       DropdownMenuItem(value:'Wrong item delivered',child:Text('Wrong item delivered')),
       DropdownMenuItem(value:'Item quantity missing',child:Text('Item quantity missing')),
      ],onChanged:(value)=>setState(()=>_reason=value??_reason)),
     if(_error!=null)Padding(padding:const EdgeInsets.only(top:10),child:Text(_error!,style:const TextStyle(color:Colors.red,fontSize:12))),
     const SizedBox(height:16),
     SizedBox(width:double.infinity,height:52,child:FilledButton(onPressed:_busy?null:_submit,style:FilledButton.styleFrom(backgroundColor:ZenzoraTheme.green),
      child:_busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Text('Send Missing Item Report',style:TextStyle(fontWeight:FontWeight.w900)))),
     const SizedBox(height:8),
     const Text('The vendor has 10 minutes to approve or dispute this report. If there is no response, Zenzora automatically credits the refund to your wallet.',textAlign:TextAlign.center,style:TextStyle(fontSize:10,color:ZenzoraTheme.muted)),
    ])),
   ]),
  )));
 }
}
