import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'features/auth/auth_gate.dart';
import 'theme/zenzora_theme.dart';

class ZenzoraApp extends StatelessWidget{
 const ZenzoraApp({super.key,required this.backendReady,required this.errorState});
 final bool backendReady;final ValueListenable<String?> errorState;
 @override Widget build(BuildContext context)=>MaterialApp(
  title:'Zenzora',debugShowCheckedModeBanner:false,theme:ZenzoraTheme.light,
  home:AuthGate(backendReady:backendReady),
  builder:(context,child)=>Stack(fit:StackFit.expand,children:[
   child??const SizedBox.shrink(),
   ValueListenableBuilder<String?>(valueListenable:errorState,builder:(context,error,_)=>error==null?const SizedBox.shrink():_DiagnosticOverlay(error:error,onClose:(){if(errorState is ValueNotifier<String?>){(errorState as ValueNotifier<String?>).value=null;}})),
  ]),
 );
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
