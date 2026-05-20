import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'web_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // --- Aesthetic Theme Colors ---
  static const Color _bgOffWhite   = Color(0xFFFAF8F5);
  static const Color _primaryBrown = Color(0xFF8D6E63);
  static const Color _darkBrown    = Color(0xFF4E342E);
  static const Color _accentTan    = Color(0xFFD1B0A0);

  bool _isLoginMode = true;
  bool _isLoading = false;
  bool _rememberMe = true;
  String? _errorMessage;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // ── 1. GOOGLE SIGN-IN LOGIC ──
  // ── 1. GOOGLE SIGN-IN LOGIC ──
  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      // 🔴 YAHAN HUMNE WEB CLIENT ID PASS KAR DI HAI:
      GoogleSignInAccount? googleUser = await GoogleSignIn(
        clientId: "206644250202-c339i5kj17058t4cqc4atnrh66f23fr0.apps.googleusercontent.com",
      ).signIn();

      GoogleSignInAuthentication? googleAuth = await googleUser?.authentication;
      AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth?.accessToken,
        idToken: googleAuth?.idToken,
      );

      UserCredential userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
      
      // Save User to Firestore if new
      await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
        'email': userCredential.user!.email,
        'name': userCredential.user!.displayName,
        'role': 'Professor',
        'last_login': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _navigateToDashboard();
    } catch (e) {
      setState(() => _errorMessage = "Google Sign-In failed.");
    } finally {
      setState(() => _isLoading = false);
    }
  }
  // ── 2. EMAIL/PASSWORD + VERIFICATION LOGIC ──
  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = "Please fill in all fields.");
      return;
    }

    setState(() { _isLoading = true; _errorMessage = null; });

    try {
      if (_isLoginMode) {
        // LOGIN
        UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email, password: password,
        );

        // CHECK IF EMAIL IS VERIFIED
        if (!userCredential.user!.emailVerified) {
          await userCredential.user!.sendEmailVerification();
          setState(() => _errorMessage = "Verification link sent! Please check your inbox (and spam) to verify your account.");
          await FirebaseAuth.instance.signOut();
          return;
        }
        _navigateToDashboard();
      } else {
        // SIGNUP
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email, password: password,
        );

        // SEND VERIFICATION LINK
        await userCredential.user!.sendEmailVerification();
        
        await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
          'email': email,
          'role': 'Professor',
          'created_at': FieldValue.serverTimestamp(),
        });

        setState(() {
          _isLoginMode = true;
          _errorMessage = "Account created! Please check your email to verify before login.";
        });
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _navigateToDashboard() {
    Navigator.pushAndRemoveUntil(
      context, MaterialPageRoute(builder: (_) => const WebDashboardScreen()), (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgOffWhite,
      body: Stack(
        children: [
          // Background Aesthetic Decoration
          Positioned(
            top: -100, right: -100,
            child: CircleAvatar(radius: 200, backgroundColor: _accentTan.withOpacity(0.2)),
          ),
          
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20), 
              child: Container(
                width: 1000, 
                height: 720, // Height thori si aur barhai taake footer fit aa jaye
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 40)],
                ),
                child: Row(
                  children: [
                    // --- Left Side: Branding & Visuals ---
                    Expanded(
                      flex: 1,
                      child: Container(
                        color: _darkBrown,
                        padding: const EdgeInsets.all(50),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const FaIcon(FontAwesomeIcons.graduationCap, color: Colors.white, size: 50),
                            const SizedBox(height: 30),
                            const Text("FANI'S OMR\nLAB", style: TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold, letterSpacing: 2, height: 1.1)),
                            const SizedBox(height: 20),
                            Text("The ultimate professional gateway for academic evaluation and smart grading analytics.", style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 16, height: 1.6)),
                          ],
                        ),
                      ),
                    ),
                    
                    // --- Right Side: The Premium Form ---
                    Expanded(
                      flex: 1,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(60),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center, 
                          children: [
                            Text(_isLoginMode ? "Welcome Back" : "Create Account", style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: _darkBrown)),
                            const SizedBox(height: 8),
                            Text(_isLoginMode ? "Login to access your dashboard" : "Register to start scanning sheets", style: const TextStyle(color: Colors.grey)),
                            const SizedBox(height: 35),
                            
                            // Input Fields
                            _buildTextField(_emailController, "Email Address", Icons.email_outlined),
                            const SizedBox(height: 20),
                            _buildTextField(_passwordController, "Password", Icons.lock_outline, isObscure: true),
                            
                            const SizedBox(height: 15),
                            
                            // Remember Me & Forgot Password
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Checkbox(value: _rememberMe, activeColor: _primaryBrown, onChanged: (v) => setState(() => _rememberMe = v!)),
                                    const Text("Remember Me", style: TextStyle(fontSize: 13)),
                                  ],
                                ),
                                TextButton(onPressed: () {}, child: const Text("Forgot Password?", style: TextStyle(color: _primaryBrown, fontSize: 13))),
                              ],
                            ),
                            
                            const SizedBox(height: 25),
                            
                            if (_errorMessage != null) 
                              Padding(padding: const EdgeInsets.only(bottom: 15), child: Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold))),

                            // Main Action Button
                            _buildButton(_isLoginMode ? "SIGN IN" : "SIGN UP", _submitAuth, isPrimary: true),
                            
                            const SizedBox(height: 20),
                            const Center(child: Text("OR", style: TextStyle(color: Colors.grey, fontSize: 12))),
                            const SizedBox(height: 20),

                            // Google Sign In
                            _buildButton("Continue with Google", _signInWithGoogle, isGoogle: true),

                            const SizedBox(height: 20),
                            Center(
                              child: TextButton(
                                onPressed: () => setState(() { _isLoginMode = !_isLoginMode; _errorMessage = null; }),
                                child: Text(_isLoginMode ? "New here? Create an account" : "Already have an account? Login", style: const TextStyle(color: _darkBrown, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            
                            const SizedBox(height: 30),
                            
                            // ── PREMIUM FOOTER BRANDING ──
                            Center(
                              child: Column(
                                children: const [
                                  Text("Engineered with precision for seamless evaluations.", style: TextStyle(color: Colors.grey, fontSize: 11)),
                                  SizedBox(height: 4),
                                  Text("Designed & Developed by Afnan Hassan Yousafzai", style: TextStyle(color: _primaryBrown, fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isObscure = false}) {
    return TextField(
      controller: controller,
      obscureText: isObscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _primaryBrown, size: 20),
        filled: true,
        fillColor: _bgOffWhite.withOpacity(0.1),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildButton(String text, VoidCallback onPressed, {bool isPrimary = false, bool isGoogle = false}) {
    return SizedBox(
      width: double.infinity, height: 55,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isPrimary ? _primaryBrown : (isGoogle ? Colors.white : _bgOffWhite),
          foregroundColor: isPrimary ? Colors.white : _darkBrown,
          elevation: isGoogle ? 2 : 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: isGoogle ? BorderSide(color: Colors.grey.shade300) : BorderSide.none),
        ),
        onPressed: _isLoading ? null : onPressed,
        child: _isLoading && isPrimary
            ? const CircularProgressIndicator(color: Colors.white)
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isGoogle) const Padding(padding: EdgeInsets.only(right: 12), child: FaIcon(FontAwesomeIcons.google, size: 18, color: Colors.red)),
                  Text(text, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                ],
              ),
      ),
    );
  }
}