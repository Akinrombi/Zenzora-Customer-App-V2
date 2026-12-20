import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/auth_gate.dart';
import 'theme/zenzora_theme.dart';
import 'features/customer/customer_data.dart';
import 'services/customer_push_notifications.dart';

final zenzoraMessengerKey=GlobalKey<ScaffoldMessengerState>();

class ZenzoraApp extends StatefulWidget{
 const ZenzoraApp({super.key,required this.backendReady,required this.errorState});
 final bool backendReady;final ValueListenable<String?> errorState;
 @override State<ZenzoraApp> createState()=>_ZenzoraAppState();
}
class _ZenzoraAppState extends State<ZenzoraApp>{
 late final AppLinks _links;
 StreamSubscription<Uri>? _subscription;
 @override void initState(){
  super.initState();
  _links=AppLinks();
  if(widget.backendReady){
   _subscription=_links.uriLinkStream.listen(_handlePaymentLink,onError:(Object e)=>debugPrint('Deep link error: $e'));
   _links.getInitialLink().then((uri){if(uri!=null)_handlePaymentLink(uri);}).catchError((Object e){debugPrint('Initial link error: $e');return null;});
  }
 }
 Future<void> _handlePaymentLink(Uri uri)async{
  if(!widget.backendReady||uri.scheme!='zenzora'||uri.host!='payment'||uri.path!='/callback')return;
  final reference=uri.queryParameters['reference']??uri.queryParameters['trxref'];
  final type=uri.queryParameters['type'];
  if(reference==null||reference.isEmpty)return;
  try{
   final client=Supabase.instance.client;
   late final FunctionResponse response;
   if(type=='order'){
    response=await client.functions.invoke('paystack-verify',body:{'reference':reference});
   }else if(type=='wallet'){
    response=await client.functions.invoke('wallet-paystack',body:{'action':'verify','reference':reference});
   }else if(type=='ride'){
    final rideId=uri.queryParameters['ride_id'];
    if(rideId==null)return;
    response=await client.functions.invoke('ride-payment',body:{'action':'verify','ride_request_id':rideId,'reference':reference});
   }else{return;}
   final data=response.data;
   final success=response.status<400&&(data is Map?data['success']==true:true);
   if(success&&type=='order')CustomerCart.instance.clear();
   zenzoraMessengerKey.currentState?.showSnackBar(SnackBar(
    backgroundColor:success?ZenzoraTheme.green:ZenzoraTheme.danger,
    content:Text(success?'Payment confirmed successfully.':(data is Map?(data['error']??'Payment verification is pending.').toString():'Payment verification is pending.')),
   ));
  }catch(e){
   zenzoraMessengerKey.currentState?.showSnackBar(SnackBar(backgroundColor:ZenzoraTheme.danger,content:Text('Payment verification could not complete: $e')));
  }
 }
 @override void dispose(){_subscription?.cancel();super.dispose();}
 @override Widget build(BuildContext context)=>ValueListenableBuilder<ThemeMode>(valueListenable:AppThemePreference.notifier,builder:(context,mode,_)=>MaterialApp(
  title:'Zenzora',debugShowCheckedModeBanner:false,scaffoldMessengerKey:customerScaffoldMessengerKey,theme:ZenzoraTheme.light,darkTheme:ZenzoraTheme.dark,themeMode:mode,
  scaffoldMessengerKey:zenzoraMessengerKey,
  home:AuthGate(backendReady:widget.backendReady),
  builder:(context,child)=>Stack(fit:StackFit.expand,children:[
   child??const SizedBox.shrink(),
   ValueListenableBuilder<String?>(valueListenable:widget.errorState,builder:(context,error,_)=>error==null?const SizedBox.shrink():_DiagnosticOverlay(error:error,onClose:(){if(widget.errorState is ValueNotifier<String?>){(widget.errorState as ValueNotifier<String?>).value=null;}})),
  ]),
  ));
}
class _DiagnosticOverlay extends StatelessWidget{
 const _DiagnosticOverlay({required this.error,required this.onClose});
 final String error;final VoidCallback onClose;
 @override Widget build(BuildContext context)=>Material(color:const Color(0xFF8E1010),child:SafeArea(child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  const Icon(Icons.error_outline,color:Colors.white,size:48),const SizedBox(height:14),
  const Text('Zenzora needs attention',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w900)),
  const SizedBox(height:8),const Text('A diagnostic error was captured. Copy it and share it with support.',style:TextStyle(color:Colors.white)),
  const SizedBox(height:16),Expanded(child:SingleChildScrollView(child:SelectableText(error,style:const TextStyle(color:Colors.white,fontSize:12)))),
  Row(children:[Expanded(child:OutlinedButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:error)),icon:const Icon(Icons.copy),label:const Text('Copy diagnostic'),style:OutlinedButton.styleFrom(foregroundColor:Colors.white,side:const BorderSide(color:Colors.white)))),const SizedBox(width:10),TextButton(onPressed:onClose,child:const Text('Close',style:TextStyle(color:Colors.white)))])
 ]))));
}
