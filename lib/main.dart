import 'dart:async';
import 'dart:ui';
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
 try{await Supabase.initialize(url:supabaseUrl,publishableKey:supabaseKey);backendReady=true;}
 catch(error,stack){_recordZenzoraError('Supabase startup: $error',stack);}
 runApp(ZenzoraApp(backendReady:backendReady,errorState:zenzoraError));
 // Do not hold the first Flutter frame while optional local preferences or
 // push-notification services initialize. Authentication remains available.
 unawaited(PaymentMethodPreference.load().catchError((Object error) {
  debugPrint('Payment preference load failed: $error');
 }));
 unawaited(AppThemePreference.load().catchError((Object error) {
  debugPrint('Theme preference load failed: $error');
 }));
 unawaited(CustomerPushNotifications.initialize());
}
