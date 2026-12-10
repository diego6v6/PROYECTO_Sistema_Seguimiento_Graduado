import 'package:flutter/foundation.dart';

class AuthRedirects {
  AuthRedirects._();

  static const androidScheme = 'bo.edu.uajms.proyectofinal360';
  static const androidHost = 'auth-callback';

  static String get passwordRecovery => kIsWeb
      ? Uri.base.resolve('/password-recovery').toString()
      : '$androidScheme://$androidHost/password-recovery';
}
