import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:my_app/Presentation/home_screen.dart';
import 'package:my_app/Presentation/payment_screen.dart';
import 'package:my_app/Providers/user_provider.dart';
import 'package:provider/provider.dart';

class KYCScreen extends StatefulWidget {
  const KYCScreen({
    super.key,
    this.isSilverScheme = false,
    this.schemeId = '',
    this.name = '',
    this.maturityDate,
  });

  final bool isSilverScheme;
  // Empty when KYC is opened standalone (home popup / profile) — there is
  // no scheme payment to continue to, so Confirm just pops back.
  final String schemeId;
  final String name;
  final DateTime? maturityDate;

  @override
  State<KYCScreen> createState() => _KYCScreenState();
}

class _KYCScreenState extends State<KYCScreen> {
  TextStyle _poppins(double size, FontWeight weight, Color color) {
    return GoogleFonts.poppins(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.2,
    );
  }

  bool isEditingAddress = false;
  bool isEditingBasicDetails = false;
  bool _isConfirming = false;
  bool _isSavingDetails = false;

  // Address controllers
  final door = TextEditingController();
  final pin = TextEditingController();
  final street = TextEditingController();
  final area = TextEditingController();
  final city = TextEditingController();
  final state = TextEditingController();

  // Basic details controllers
  final fullNameController = TextEditingController();
  final mobileController = TextEditingController();
  final emailController = TextEditingController();

  final nomineeName = TextEditingController(text: "Alagu");
  final nomineeMobile = TextEditingController(text: "+91 98765 12345");
  final nomineeEmail = TextEditingController(text: "priya.sharma@email.com");

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      // Fetch fresh data then fill all fields once API responds
      userProvider.fetchUser().then((_) {
        final user = userProvider.user;
        if (user != null) {
          setAddressFromUser(user);
          setBasicDetailsFromUser(user);
          // KYC is mobile verification — open the editor when the
          // profile has no phone number so it can be entered directly.
          if ((user.mobile).trim().isEmpty) {
            isEditingBasicDetails = true;
          }
        }
      });
    });

    pin.addListener(() {
      if (pin.text.length == 6) {
        fetchPincode(pin.text);
      }
    });
  }

  Future<void> fetchPincode(String pincode) async {
    try {
      final response = await http.get(
        Uri.parse("https://api.postalpincode.in/pincode/$pincode"),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data[0]["Status"] == "Success") {
          final postOffice = data[0]["PostOffice"][0];
          if (!mounted) return;
          setState(() {
            city.text = postOffice["District"] ?? "";
            state.text = postOffice["State"] ?? "";
          });
        }
      }
    } catch (e) {
      debugPrint("Pincode error: $e");
    }
  }

  void setAddressFromUser(user) {
    if (user == null) return;
    final addr = user.address;
    if (addr != null) {
      setState(() {
        door.text = addr['door'] ?? '';
        street.text = addr['street'] ?? '';
        area.text = addr['area'] ?? '';
        city.text = addr['city'] ?? '';
        state.text = addr['state'] ?? '';
        pin.text = addr['pincode'] ?? '';
      });
    }
  }

  void setBasicDetailsFromUser(user) {
    if (user == null) return;
    setState(() {
      fullNameController.text = user.fullName ?? '';
      mobileController.text = user.mobile ?? '';
      emailController.text = user.email ?? '';
    });
  }

  Future<void> saveAddress(UserProvider userProvider) async {
    if (_isSavingDetails) return;
    setState(() => _isSavingDetails = true);

    final user = userProvider.user;
    final success = await userProvider.updateUser(
      fullName: user?.fullName ?? '',
      email: user?.email ?? '',
      mobile: user?.mobile ?? '',
      address: {
        "door": door.text.trim(),
        "street": street.text.trim(),
        "area": area.text.trim(),
        "city": city.text.trim(),
        "state": state.text.trim(),
        "pincode": pin.text.trim(),
        "country": "India",
      },
    );

    if (!mounted) return;
    setState(() => _isSavingDetails = false);

    if (success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Address Updated")));
      setState(() => isEditingAddress = false);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Update Failed")));
    }
  }

  Future<void> saveBasicDetails(UserProvider userProvider) async {
    final fullName = fullNameController.text.trim();
    final mobile = mobileController.text.trim();
    final email = emailController.text.trim();

    if (fullName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please enter full name")));
      return;
    }

    if (mobile.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter mobile number")),
      );
      return;
    }

    if (email.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please enter email")));
      return;
    }

    if (_isSavingDetails) return;
    setState(() => _isSavingDetails = true);

    final user = userProvider.user;
    final success = await userProvider.updateUser(
      fullName: fullName,
      email: email,
      mobile: mobile,
      address: user?.address,
      panNumber: user?.panNumber,
      aadharNumber: user?.aadharNumber,
    );

    if (!mounted) return;
    setState(() => _isSavingDetails = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Basic details updated"),
          backgroundColor: Colors.green,
        ),
      );
      setState(() => isEditingBasicDetails = false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to update basic details"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    door.dispose();
    pin.dispose();
    street.dispose();
    area.dispose();
    city.dispose();
    state.dispose();
    fullNameController.dispose();
    mobileController.dispose();
    emailController.dispose();
    nomineeName.dispose();
    nomineeMobile.dispose();
    nomineeEmail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<UserProvider>(
      builder: (context, userProvider, child) {
        // Show loader only on very first load when no user data yet
        if (userProvider.isLoading && userProvider.user == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = userProvider.user;

        return Scaffold(
          backgroundColor: const Color(0xFFF8F6F6),
          body: Column(
            children: [
              // HEADER
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 50, 16, 20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF2A0912), Color(0xFFE1094A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        height: 46,
                        width: 46,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white24,
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      "KYC Verification",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              // BODY
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: Column(
                    children: [
                      // BASIC DETAILS
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: Color(0xFFD4A93A),
                                  child: Icon(
                                    Icons.person,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    "Basic Details",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: _isSavingDetails
                                      ? null
                                      : () async {
                                          if (isEditingBasicDetails) {
                                            await saveBasicDetails(
                                                userProvider);
                                          } else {
                                            setState(
                                              () =>
                                                  isEditingBasicDetails =
                                                      true,
                                            );
                                          }
                                        },
                                  child: _isSavingDetails
                                      ? const SizedBox(
                                          height: 16,
                                          width: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          isEditingBasicDetails
                                              ? Icons.check
                                              : Icons.edit,
                                          size: 18,
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              "Full Name",
                              style: TextStyle(fontSize: 12),
                            ),
                            isEditingBasicDetails
                                ? TextField(
                                    controller: fullNameController,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  )
                                : Text(user?.fullName ?? "N/A"),
                            const SizedBox(height: 10),
                            const Text(
                              "Mobile Number",
                              style: TextStyle(fontSize: 12),
                            ),
                            isEditingBasicDetails
                                ? Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: mobileController,
                                          keyboardType: TextInputType.phone,
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            border: OutlineInputBorder(),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE8F6EC),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.verified_rounded,
                                              size: 12,
                                              color: Color(0xFF13A64A),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Verified',
                                              style: _poppins(
                                                11,
                                                FontWeight.w500,
                                                const Color(0xFF13A64A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                : Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(user?.mobile ?? "N/A"),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE8F6EC),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.verified_rounded,
                                              size: 12,
                                              color: Color(0xFF13A64A),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Verified',
                                              style: _poppins(
                                                11,
                                                FontWeight.w500,
                                                const Color(0xFF13A64A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                            const SizedBox(height: 10),
                            const Text("Email", style: TextStyle(fontSize: 12)),
                            isEditingBasicDetails
                                ? TextField(
                                    controller: emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  )
                                : Text(user?.email ?? "N/A"),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // ADDRESS SECTION
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: Color(0xFFD4A93A),
                                  child: Icon(
                                    Icons.location_on,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    "Address Details",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: _isSavingDetails
                                      ? null
                                      : () async {
                                          if (isEditingAddress) {
                                            await saveAddress(userProvider);
                                          } else {
                                            setState(
                                                () => isEditingAddress =
                                                    true);
                                          }
                                        },
                                  child: _isSavingDetails
                                      ? const SizedBox(
                                          height: 16,
                                          width: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          isEditingAddress
                                              ? Icons.check
                                              : Icons.edit,
                                          size: 18,
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "Address Line",
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  isEditingAddress
                                      ? TextField(
                                          controller: street,
                                          decoration: const InputDecoration(
                                            isDense: true,
                                          ),
                                        )
                                      : Text(street.text),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "PIN Code",
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    isEditingAddress
                                        ? SizedBox(
                                            width: 80,
                                            child: TextField(
                                              controller: pin,
                                              keyboardType:
                                                  TextInputType.number,
                                              decoration: const InputDecoration(
                                                isDense: true,
                                              ),
                                            ),
                                          )
                                        : Text(pin.text),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "City",
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    isEditingAddress
                                        ? SizedBox(
                                            width: 100,
                                            child: TextField(
                                              controller: city,
                                              readOnly: true,
                                              decoration: const InputDecoration(
                                                isDense: true,
                                              ),
                                            ),
                                          )
                                        : Text(city.text),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "State",
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    isEditingAddress
                                        ? SizedBox(
                                            width: 100,
                                            child: TextField(
                                              controller: state,
                                              readOnly: true,
                                              decoration: const InputDecoration(
                                                isDense: true,
                                              ),
                                            ),
                                          )
                                        : Text(state.text),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // CONFIRM BUTTON
                      GestureDetector(
                        onTap: _isConfirming
                            ? null
                            : () async {
                          if (mobileController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Please enter your mobile number",
                                ),
                              ),
                            );
                            return;
                          }

                           if (street.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Please enter your Address Line",
                                ),
                              ),
                            );
                            return;
                          }

                          // Save basic details + address in ONE call.
                          // Capture the messenger before the async gap —
                          // this route's element may be deactivated once we
                          // navigate away, so context lookups after the
                          // await can crash.
                          final messenger = ScaffoldMessenger.of(context);
                          setState(() => _isConfirming = true);

                          final success = await userProvider.updateUser(
                            fullName: fullNameController.text.trim(),
                            email: emailController.text.trim(),
                            mobile: mobileController.text.trim(),
                            address: {
                              "door": door.text.trim(),
                              "street": street.text.trim(),
                              "area": area.text.trim(),
                              "city": city.text.trim(),
                              "state": state.text.trim(),
                              "pincode": pin.text.trim(),
                              "country": "India",
                            },
                          );

                          if (!mounted) return;
                          setState(() => _isConfirming = false);

                          if (!success) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Failed to save details. Please try again.",
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          // Standalone KYC (home popup / profile) has no
                          // scheme to pay for — go back to home.
                          if (widget.schemeId.isEmpty) {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const HomeScreen(),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => DidigoldScreen(
                                  isSilverScheme: widget.isSilverScheme,
                                  schemeId: widget.schemeId,
                                  name: widget.name,
                                  maturityDate: widget.maturityDate,
                                ),
                              ),
                            );
                          }

                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text("Details saved successfully"),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                        child: Container(
                          width: double.infinity,
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF5A0015), Color(0xFFE6003A)],
                            ),
                          ),
                          child: Center(
                            child: _isConfirming
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    "Confirm",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 50),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
