import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config.dart';
import 'data/reward_repository.dart';
import 'services/proof_picker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // جلوگیری از اسکرین‌شات و ضبط صفحه در کل اپ (داده‌های حساب کاربر).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureLocalStorage(
        persistSessionKey: 'sb-jaizek-auth-token',
      ),
    ),
  );

  runApp(
    JaizekApp(
      repository: SupabaseRewardRepository(Supabase.instance.client),
      picker: GalleryProofPicker(),
    ),
  );
}
