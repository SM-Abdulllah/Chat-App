import 'features/common.dart';
import 'features/organizer.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:chat_app/screens/splash.dart';
import 'package:chat_app/screens/chat.dart';
import 'firebase_options.dart';
import 'package:chat_app/screens/auth.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  try {
    await prepareAlerts();
  } catch (error) {
    debugPrint('Reminder initialization failed: $error');
  }
  language.value = Locale(
    (await SharedPreferences.getInstance()).getString("language") ?? "en",
  );
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  static final _session = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF12695F),
          brightness: Brightness.light,
        ).copyWith(
          primary: const Color(0xFF12695F),
          onPrimary: Colors.white,
          secondary: const Color(0xFFEF8354),
          onSecondary: Colors.white,
          tertiary: const Color(0xFF2D6A4F),
          surface: Colors.white,
          primaryContainer: const Color(0xFFDDF5F2),
          secondaryContainer: const Color(0xFFFFE0D0),
        );

    return ValueListenableBuilder<Locale>(
      valueListenable: language,
      builder: (context, locale, _) => MaterialApp(
        locale: locale,
        supportedLocales: const [Locale("en"), Locale("ur"), Locale("hi")],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        title: 'FlutterChat',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: colorScheme,
          scaffoldBackgroundColor: Colors.white,
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Colors.white,
            elevation: 2,
            height: 70,
            indicatorColor: Color(0xFFB6F4DC),
          ),
          floatingActionButtonTheme: FloatingActionButtonThemeData(
            backgroundColor: colorScheme.primary,
            foregroundColor: Colors.white,
            elevation: 3,
          ),
          appBarTheme: AppBarTheme(
            elevation: 0,
            centerTitle: false,
            backgroundColor: colorScheme.primary,
            foregroundColor: colorScheme.onPrimary,
            titleTextStyle: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          cardTheme: CardThemeData(
            elevation: 4,
            color: colorScheme.surface,
            shadowColor: Colors.black.withAlpha(45),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFFF7FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          snackBarTheme: SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF17202A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        home: StreamBuilder(
          stream: _session,
          builder: (ctx, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SplashScreen();
            }

            return ValueListenableBuilder<bool>(
              valueListenable: registering,
              builder: (_, busy, __) => !busy && snapshot.hasData
                  ? ChatScreen(key: ValueKey(snapshot.data!.uid))
                  : const AuthScreen(),
            );
          },
        ),
      ),
    );
  }
}
