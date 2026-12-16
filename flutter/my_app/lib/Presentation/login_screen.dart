
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_app/Presentation/mpin_screen.dart';
import 'package:my_app/Presentation/register_screen.dart';
import 'package:my_app/Utils/back_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool isEmailSelected = true;

  final TextEditingController inputController = TextEditingController();

  String? _errorMessage;

  @override
  void dispose() {
    inputController.dispose();
    super.dispose();
  }

  // Email validation
  String? validateEmail(String email) {
    if (email.isEmpty) {
      return "Email is required";
    }

    final emailRegex = RegExp(
      r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$',
    );

    if (!emailRegex.hasMatch(email)) {
      return "Please enter a valid email address";
    }

    return null;
  }

  // Mobile validation
  String? validateMobile(String mobile) {
    if (mobile.isEmpty) {
      return "Mobile number is required";
    }

    final cleanMobile = mobile.replaceAll(RegExp(r'[^0-9]'), '');

    if (cleanMobile.length != 10) {
      return "Mobile number must be exactly 10 digits";
    }

    if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(cleanMobile)) {
      return "Please enter a valid 10-digit mobile number";
    }

    return null;
  }

  // Validate input
  bool validateInput() {
    final input = inputController.text.trim();

    final error = isEmailSelected
        ? validateEmail(input)
        : validateMobile(input);

    setState(() {
      _errorMessage = error;
    });

    return error == null;
  }

  // Input change
  void onInputChanged(String value) {
    if (_errorMessage != null) {
      setState(() {
        _errorMessage = null;
      });
    }
  }

  // Toggle Email / Mobile
  void toggleSelection(bool isEmail) {
    if (isEmailSelected == isEmail) return;

    setState(() {
      isEmailSelected = isEmail;
      inputController.clear();
      _errorMessage = null;
    });
  }

  // Call support number
  Future<void> _callNumber() async {
    final phoneUri = Uri(
      scheme: 'tel',
      path: '8610676308',
    );

    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot open dialer'),
          ),
        );
      }
    } catch (e) {
      debugPrint('Phone launch error: $e');
    }
  }

  // Open WhatsApp
  Future<void> _openWhatsApp() async {
    final url = Uri.parse('https://wa.me/918610676308');

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open WhatsApp'),
          ),
        );
      }
    } catch (e) {
      debugPrint('WhatsApp launch error: $e');
    }
  }

  // Help popup
  void _showHelpPopup() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 30),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Popup heading
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFFCDD2),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Color(0xFF2A0912),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Need Help?',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            '24/7 customer support available',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Close button
                    IconButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                      },
                      icon: const Icon(
                        Icons.close,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Contact and WhatsApp
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          _callNumber();
                        },
                        icon: const Icon(
                          Icons.call,
                          size: 18,
                        ),
                        label: const Text(
                          'Contact',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2A0912),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          _openWhatsApp();
                        },
                        icon: const Icon(
                          Icons.chat,
                          size: 18,
                        ),
                        label: const Text(
                          'WhatsApp',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF25D366),
                          side: const BorderSide(
                            color: Color(0xFF25D366),
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Login navigation
  void _handleLogin() {
    FocusScope.of(context).unfocus();

    if (!validateInput()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errorMessage!),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final input = inputController.text.trim();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MpinScreen(
          mobile: isEmailSelected ? "" : input,
          email: isEmailSelected ? input : "",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () => ExitDialog.show(context),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            // Background image
            Positioned.fill(
              child: Image.asset(
                "assets/images/img4.png",
                fit: BoxFit.cover,
              ),
            ),

            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [

                    // Top right Help icon
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: IconButton(
                          onPressed: _showHelpPopup,
                          tooltip: 'Need Help?',
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            color: Color(0xFF2A0912),
                            size: 27,
                          ),
                        ),
                      ),
                    ),

                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.only(
                          bottom:
                              MediaQuery.of(context).viewInsets.bottom + 20,
                        ),
                        child: Column(
                          children: [

                            const SizedBox(height: 60),

                            // Logo
                            Image.asset(
                              "assets/images/img5.png",
                              width: 200,
                              height: 80,
                              fit: BoxFit.contain,
                            ),

                            const SizedBox(height: 50),

                            // Title
                            const Text(
                              "Get Started now",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 5),

                            const Text(
                              "Create an account or log in to explore\nabout our app",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey,
                              ),
                            ),

                            const SizedBox(height: 25),

                            // Email / Mobile toggle
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [

                                  // Email button
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => toggleSelection(true),
                                      child: Container(
                                        padding:
                                            const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: isEmailSelected
                                              ? const LinearGradient(
                                                  colors: [
                                                    Color(0xFF2A0912),
                                                    Color(0xFFE1094A),
                                                  ],
                                                )
                                              : null,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Center(
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.email,
                                                color: isEmailSelected
                                                    ? Colors.white
                                                    : Colors.grey,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Email",
                                                style: TextStyle(
                                                  color: isEmailSelected
                                                      ? Colors.white
                                                      : Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Mobile button
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => toggleSelection(false),
                                      child: Container(
                                        padding:
                                            const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: !isEmailSelected
                                              ? const LinearGradient(
                                                  colors: [
                                                    Color(0xFF2A0912),
                                                    Color(0xFFE1094A),
                                                  ],
                                                )
                                              : null,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Center(
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.phone,
                                                color: !isEmailSelected
                                                    ? Colors.white
                                                    : Colors.grey,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Mobile",
                                                style: TextStyle(
                                                  color: !isEmailSelected
                                                      ? Colors.white
                                                      : Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Input field
                            TextField(
                              controller: inputController,
                              keyboardType: isEmailSelected
                                  ? TextInputType.emailAddress
                                  : TextInputType.phone,
                              inputFormatters: isEmailSelected
                                  ? []
                                  : [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(10),
                                    ],
                              onChanged: onInputChanged,
                              decoration: InputDecoration(
                                prefixIcon: Icon(
                                  isEmailSelected
                                      ? Icons.email
                                      : Icons.phone,
                                  color: _errorMessage != null
                                      ? Colors.red
                                      : null,
                                ),
                                hintText: isEmailSelected
                                    ? "Enter your email"
                                    : "Enter 10-digit mobile number",
                                hintStyle: TextStyle(
                                  color: Colors.grey.shade400,
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade100,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: _errorMessage != null
                                        ? Colors.red
                                        : const Color(0xFFE1094A),
                                    width: 2,
                                  ),
                                ),
                                errorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Colors.red,
                                    width: 2,
                                  ),
                                ),
                                focusedErrorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Colors.red,
                                    width: 2,
                                  ),
                                ),
                                errorText: _errorMessage,
                                errorStyle: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.red,
                                ),
                              ),
                            ),

                            const SizedBox(height: 25),

                            // Login button
                            SizedBox(
                              width: double.infinity,
                              height: 55,
                              child: ElevatedButton(
                                onPressed: _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  padding: EdgeInsets.zero,
                                  elevation: 0,
                                ),
                                child: Ink(
                                  decoration: const BoxDecoration(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(30),
                                    ),
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF2A0912),
                                        Color(0xFFE1094A),
                                      ],
                                    ),
                                  ),
                                  child: const Center(
                                    child: Text(
                                      "Login",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),

                            // Register navigation
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text("Don't Have An Account? "),
                                GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            RegisterScreen(
                                          defaultLoginType:
                                              isEmailSelected
                                                  ? 'email'
                                                  : 'mobile',
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text(
                                    "Sign Up",
                                    style: TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
