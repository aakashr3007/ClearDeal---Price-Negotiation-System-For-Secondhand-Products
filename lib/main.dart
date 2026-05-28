import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/favorites_service.dart';
import 'services/chat_service.dart';
import 'services/cloudinary_service.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/product_list_screen.dart';
import 'screens/create_listing_screen.dart';
import 'screens/my_listings_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/chats_list_screen.dart';
import 'screens/product_detail_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/notifications_screen.dart';
import 'providers/theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Try to load .env file, but don't crash if it doesn't exist
    try {
      await dotenv.load(fileName: ".env");
      print('✅ Environment variables loaded');
    } catch (e) {
      print('⚠️ Warning: Could not load .env file: $e');
      print('⚠️ Cloudinary will use fallback values');
    }

    // Initialize Firebase
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('✅ Firebase initialized successfully');

    // Run the app
    runApp(const MyApp());
  } catch (e, stackTrace) {
    print('❌ Fatal initialization error: $e');
    print('❌ Stack trace: $stackTrace');

    // Show error screen
    runApp(ErrorApp(error: e.toString()));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => FavoritesService()),
        ChangeNotifierProvider(create: (_) => ChatService()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        Provider<CloudinaryService>(
          create: (_) => CloudinaryService(
            // Provide fallback values to prevent crashes
            cloudName: dotenv.isInitialized
                ? (dotenv.env['doe8wrymc'] ?? 'doe8wrymc')
                : 'doe8wrymc',
            uploadPreset: dotenv.isInitialized
                ? (dotenv.env['cleardeal'] ?? 'cleardeal')
                : 'cleardeal',
          ),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'ClearDeal',
            debugShowCheckedModeBanner: false,
            themeMode: themeProvider.themeMode,
            theme: ThemeData(
              brightness: Brightness.light,
              primarySwatch: Colors.blue,
              fontFamily: 'Poppins',
              scaffoldBackgroundColor: Colors.grey[50],
              appBarTheme: const AppBarTheme(
                elevation: 0,
                centerTitle: false,
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
              ),
            ),
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              primarySwatch: Colors.blue,
              fontFamily: 'Poppins',
              appBarTheme: const AppBarTheme(
                elevation: 0,
                centerTitle: false,
              ),
            ),
        initialRoute: '/',
        routes: {
          '/': (context) => const SplashScreen(),
          '/login': (context) => const LoginScreen(),
          '/signup': (context) => const SignUpScreen(),
          '/home': (context) => const ProductListScreen(),
          '/create-listing': (context) => const CreateListingScreen(),
          '/my-listings': (context) => const MyListingsScreen(),
          '/favorites': (context) => const FavoritesScreen(),
          '/chats': (context) => const ChatsListScreen(),
          '/settings': (context) => const SettingsScreen(),
          '/notifications': (context) => const NotificationsScreen(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == '/product-detail') {
            final product = settings.arguments as Map<String, dynamic>;
            return MaterialPageRoute(
              builder: (context) => ProductDetailScreen(product: product),
            );
          }
            return null;
          },
        );
      },
    ),
  );
}
}

/// Error screen shown when initialization fails
class ErrorApp extends StatelessWidget {
  final String error;
  const ErrorApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 80),
                const SizedBox(height: 24),
                const Text(
                  'Failed to Initialize App',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Please check:\n• .env file exists in project root\n• Firebase configuration is correct',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    // Restart the app
                    main();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
