import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/routes/app_routes.dart';
import 'core/services/api_service.dart';
import 'features/account/domain/services/user_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mengatur warna status bar bawaan HP agar transparan dan icon berwarna gelap
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  // Muat token sesi & cache profil sebelum render awal agar tidak flash Login -> Home
  await ApiService.instance.loadSavedToken();
  if (ApiService.instance.hasToken) {
    await UserService.instance.loadCachedProfile();
  }

  runApp(
    BreakFreeApp(
      initialRoute:
          ApiService.instance.hasToken ? AppRoutes.home : AppRoutes.login,
    ),
  );
}
