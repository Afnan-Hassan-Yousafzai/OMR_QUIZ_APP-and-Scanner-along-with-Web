import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:omr_app/splash_screen.dart';

// Screens
import 'landing_page_screen.dart'; 
import 'web_dashboard_screen.dart';
import 'home_dashboard_screen.dart'; // Mobile Dashboard (jahan humne StreamBuilder lagaya tha)
import 'mobile_auth_screen.dart';    // Mobile Login Screen

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 🚨 SMART INITIALIZATION 🚨
  if (kIsWeb) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyA69mqtVrbF2pHzWfL0DoxXopVZayDpaCA",
        authDomain: "omr-metric-saas.firebaseapp.com",
        projectId: "omr-metric-saas",
        storageBucket: "omr-metric-saas.appspot.com",
        messagingSenderId: "206644250202",
        appId: "1:206644250202:web:94a49b0a9b70a3eb77ba63",
      ),
    );
  } else {
    await Firebase.initializeApp(); 
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OMR Lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF4E342E), 
        scaffoldBackgroundColor: const Color(0xFFFAF8F5),
      ),
      home: kIsWeb 
          // 💻 WEB LOGIC
          ? StreamBuilder<User?>(
              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (context, snapshot) {
                if (snapshot.hasData) return const WebDashboardScreen();
                return const LandingPageScreen();
              },
            )
          // 📱 MOBILE LOGIC: Pehle Splash, phir Login/Dashboard check
          : const AuthWrapper(),
    );
  }
}

// 🛡️ MOBILE AUTH WRAPPER: Splash ke baad check karega login hai ya nahi
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Agar user wait kar raha hai (loading)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        // Agar user login hai
        if (snapshot.hasData) {
          return const OMRDashboardScreen();
        }
        // Agar login nahi hai
        return const MobileAuthScreen();
      },
    );
  }
}