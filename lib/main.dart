import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'features/customer/customer_data.dart';
import 'services/customer_push_notifications.dart';

const supabaseUrl=String.fromEnvironment('SUPABASE_URL',defaultValue:'https://glkutdkwbrjpiuqcmgwe.supabase.co');
const supabaseKey=String.fromEnvironment('SUPABASE_ANON_KEY',defaultValue:'sb_publishable_lQkN8HQP2Tm3tPiDYJbrNw_ydO7bqXU');
final zenzoraError=ValueNotifier<String?>(null);
void _recordZenzoraError(Object error,StackTrace? stack){
 zenzoraError.value='$error\n\n${stack??''}';
}
Future<void> main() async{
 WidgetsFlutterBinding.ensureInitialized();
 FlutterError.onError=(details){FlutterError.presentError(details);_recordZenzoraError(details.exception,details.stack);};
 PlatformDispatcher.instance.onError=(error,stack){_recordZenzoraError(error,stack);return true;};
 var backendReady=false;
 try{
  await Supabase.initialize(url:supabaseUrl,publishableKey:supabaseKey).timeout(const Duration(seconds:12));
  backendReady=true;
 }catch(error,stack){_recordZenzoraError('Supabase startup: $error',stack);}
 // Render the app before loading optional preferences or Firebase. These services
 // must never keep Android on the native launch logo if a plugin is slow/unavailable.
 runApp(ZenzoraApp(backendReady:backendReady,errorState:zenzoraError));
 unawaited(_initializeBackgroundServices());
}
Future<void> _initializeBackgroundServices() async{
 try{await PaymentMethodPreference.load();}catch(error,stack){_recordZenzoraError('Payment preferences: $error',stack);}
 try{await AppThemePreference.load();}catch(error,stack){_recordZenzoraError('Theme preferences: $error',stack);}
 try{await CustomerPushNotifications.initialize();}catch(error,stack){_recordZenzoraError('Push notifications: $error',stack);}
}
