import 'package:flutter/material.dart';
import 'auth_service.dart';
import 'landing_page/GlobeOfLogos.dart';
import 'models/chat_users_list_page.dart';
import 'signup_page.dart';

class SignInPage extends StatefulWidget {
  @override
  _SignInPageState createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  bool _obscurePassword = true;
  bool _isLoading = false;

  void _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final user = await _authService.signIn(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );
      if (user != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ChatUsersPage(currentUserEmail: user.email),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Sign in failed: $e")),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _signInWithGoogle() async {
    try {
      final user = await _authService.signInWithGoogle();
      if (user != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ChatUsersPage(currentUserEmail: user.email),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Google sign in failed: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: Stack(
        children: [
          // 🌍 Background Globe
          Positioned.fill(
            child: Opacity(
              opacity: 0.90, // faint background
              child: Center(
                child: GlobeOfLogos(
                  icons: const [
                    Icons.chat,
                    Icons.people,
                    Icons.message,
                    Icons.group,
                    Icons.video_call,
                    Icons.photo,
                    Icons.emoji_emotions,
                    Icons.chat_bubble_outline_rounded,
                    Icons.call,
                    Icons.mail_outline,
                    Icons.notifications,
                    Icons.favorite,
                    Icons.share,
                    Icons.settings,
                    Icons.security,
                    Icons.public,
                    Icons.wifi,
                    Icons.send,
                    Icons.person,
                    Icons.language,
                    Icons.link,
                    Icons.cloud,
                    Icons.insert_emoticon,
                    Icons.camera_alt,
                    Icons.thumb_up,
                    Icons.mic,
                    Icons.gif,
                    Icons.stars,
                    Icons.event,
                    Icons.group_add,
                    Icons.headset_mic,
                    Icons.lightbulb,
                    Icons.attach_file,
                  ],
                  radius: 110,
                  defaultIconColor: Colors.white70,
                ),
              ),
            ),
          ),

          // 📄 Foreground scrollable content
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
              child: Column(
                children: [
                  const SizedBox(height: 50), // spacing from top
                  _buildFormContainer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormContainer() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const Text(
              'SIGN-IN',
              style: TextStyle(
                fontSize: 28,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            _buildInput('Email', _emailController, isEmail: true),
            const SizedBox(height: 12),
            _buildInput(
              'Password',
              _passwordController,
              obscure: _obscurePassword,
              onToggle: () => setState(() {
                _obscurePassword = !_obscurePassword;
              }),
            ),
            const SizedBox(height: 24),
            _buildButton('Sign-In', _signIn),
            const SizedBox(height: 16),
            _buildDivider(),
            const SizedBox(height: 16),
            _buildGoogleButton(),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SignUpPage()),
              ),
              child: const Text(
                "New User Sign-Up",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildInput(
      String label,
      TextEditingController controller, {
        bool obscure = false,
        bool isEmail = false,
        VoidCallback? onToggle,
      }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return '$label is required';
        }
        if (isEmail && !RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
          return 'Enter a valid email';
        }
        if (label == 'Password' && value.length < 6) {
          return 'Password must be at least 6 characters';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: Colors.white.withOpacity(0.2),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        suffixIcon: onToggle != null
            ? IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off : Icons.visibility,
            color: Colors.white70,
          ),
          onPressed: onToggle,
        )
            : null,
      ),
    );
  }

  Widget _buildButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 45,
      child: ElevatedButton(
        onPressed: _isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            color: Colors.black,
            strokeWidth: 2,
          ),
        )
            : Text(text),
      ),
    );
  }

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height: 45,
      child: OutlinedButton.icon(
        onPressed: _signInWithGoogle,
        icon: Image.asset(
          'assets/images/google.png',
          height: 18,
          width: 18,
        ),
        label: const Text(
          'Continue with Google',
          style: TextStyle(color: Colors.white),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.white70),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: const [
        Expanded(child: Divider(color: Colors.white70, thickness: 1)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'OR',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: Colors.white70, thickness: 1)),
      ],
    );
  }
}
