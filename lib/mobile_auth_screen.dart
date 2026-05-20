import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'home_dashboard_screen.dart'; // Yahan apne dashboard file ka sahi naam check kar lein

class MobileAuthScreen extends StatefulWidget {
  const MobileAuthScreen({super.key});

  @override
  State<MobileAuthScreen> createState() => _MobileAuthScreenState();
}

class _MobileAuthScreenState extends State<MobileAuthScreen> {
  static const Color _bgOffWhite = Color(0xFFFAF8F5);
  static const Color _primaryBrown = Color(0xFF8D6E63);
  static const Color _darkBrown = Color(0xFF4E342E);

  bool _isLoginMode = true;
  bool _isObscure = true;
  bool _isLoading = false; // Loading spinner ke liye

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // 🔴 ASLI FIREBASE AUTHENTICATION LOGIC 🔴
  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showError("Please fill in all fields.");
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_isLoginMode) {
        // --- LOGIN FLOW ---
        UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email, 
          password: password,
        );

        // Check agar email verify nahi hai
        if (!userCredential.user!.emailVerified) {
          await userCredential.user!.sendEmailVerification();
          await FirebaseAuth.instance.signOut(); // Wapis bahar nikal do
          _showSuccess("Verification link sent again! Please check your email to verify before login.");
          setState(() => _isLoading = false);
          return;
        }

        // Agar verify hai toh Dashboard par jao
        if (mounted) {
          Navigator.pushReplacement(
            context, 
            MaterialPageRoute(builder: (context) => const OMRDashboardScreen()) // Dashboard screen call
          );
        }

      } else {
        // --- SIGNUP FLOW ---
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email, 
          password: password,
        );

        // Verification email send karo
        await userCredential.user!.sendEmailVerification();
        
        // Firestore mein nayi entry banao
        await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
          'email': email,
          'role': 'Professor',
          'created_at': FieldValue.serverTimestamp(),
        });

        // Wapis Login mode par le aao aur message dikhao
        setState(() {
          _isLoginMode = true;
          _isLoading = false;
        });
        _showSuccess("Account created successfully! Please check your email inbox (and spam) to verify your account.");
      }
    } on FirebaseAuthException catch (e) {
      _showError(e.message ?? "An authentication error occurred.");
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Error aur Success Messages dikhane ke liye SnackBar
  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.redAccent));
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.green, duration: const Duration(seconds: 5)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgOffWhite,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              
              // Header Icon
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _darkBrown,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: _darkBrown.withOpacity(0.2), blurRadius: 15, offset: const Offset(0, 8))
                  ],
                ),
                child: const Icon(Icons.fact_check_outlined, color: Colors.white, size: 40),
              ),
              const SizedBox(height: 30),
              
              // Stylish Catchy Welcome Text
              Text(
                _isLoginMode ? "Welcome Back to\nFani's Lab!" : "Gateway to\nFani's Lab",
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: _darkBrown, height: 1.2),
              ),
              const SizedBox(height: 10),
              Text(
                _isLoginMode 
                  ? "Sign in to sync your web quizzes & scan sheets." 
                  : "Join the ultimate academic evaluation engine.",
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
              const SizedBox(height: 40),

              // Form
              _buildTextField(_emailController, "Email Address", Icons.email_outlined),
              const SizedBox(height: 20),
              _buildTextField(_passwordController, "Password", Icons.lock_outline, isPassword: true),
              
              const SizedBox(height: 40),
              
              // Action Button (Loading state handle ki hai)
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBrown,
                    foregroundColor: Colors.white,
                    elevation: 5,
                    shadowColor: _primaryBrown.withOpacity(0.4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _isLoading ? null : _submitAuth,
                  child: _isLoading 
                      ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(_isLoginMode ? "ENTER THE LAB" : "CREATE ACCOUNT", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                ),
              ),

              const SizedBox(height: 20),
              
              // Toggle Button
              Center(
                child: TextButton(
                  onPressed: _isLoading ? null : () => setState(() => _isLoginMode = !_isLoginMode),
                  child: Text(
                    _isLoginMode ? "New here? Create an account" : "Already have an account? Sign in",
                    style: const TextStyle(color: _darkBrown, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isPassword = false}) {
    return TextField(
      controller: controller,
      obscureText: isPassword ? _isObscure : false,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey.shade600),
        prefixIcon: Icon(icon, color: _primaryBrown),
        suffixIcon: isPassword 
            ? IconButton(
                icon: Icon(_isObscure ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                onPressed: () => setState(() => _isObscure = !_isObscure),
              ) 
            : null,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: _primaryBrown, width: 2)),
      ),
    );
  }
}