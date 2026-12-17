import 'package:injectable/injectable.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive_ce/hive.dart';

@module
abstract class RegisterModule {
  // serverClientId is the Web client ID from Firebase Console > Authentication > Google > Web SDK configuration
  @lazySingleton
  GoogleSignIn get googleSignIn => GoogleSignIn(
        serverClientId: '918753050625-am13t6b18bqb6i20evaff8s7d7unfjtf.apps.googleusercontent.com',
        scopes: ['email', 'profile'],
      );

  // Registers the Hive Box
  // Note: Replace 'expenses_box' with the actual string name you used when opening this Hive box in your main.dart
  @lazySingleton
  Box<dynamic> get expenseBox => Hive.box('expenses_box'); 

  @Named('settingsBox')
  @lazySingleton
  Box<dynamic> get settingsBox => Hive.box('settings_box'); 
}