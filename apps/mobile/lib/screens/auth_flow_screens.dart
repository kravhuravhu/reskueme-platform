import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/reskue_theme.dart';
import '../widgets/reskue_mark.dart';
import '../widgets/reskue_wordmark.dart';

class SessionAccount {
  final String fullName;
  final String phoneE164;
  final String? organizationName;
  final bool hasLiveProtection;

  const SessionAccount({
    required this.fullName,
    required this.phoneE164,
    this.organizationName,
    required this.hasLiveProtection,
  });

  bool get isOrganizationUser =>
      organizationName != null && organizationName!.isNotEmpty;

  bool get hasLiveSos => hasLiveProtection;
}

class SplashAndLandingScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleDark;
  final ValueChanged<SessionAccount> onAuthenticated;

  const SplashAndLandingScreen({
    super.key,
    required this.isDark,
    required this.onToggleDark,
    required this.onAuthenticated,
  });

  @override
  State<SplashAndLandingScreen> createState() => _SplashAndLandingScreenState();
}

class _SplashAndLandingScreenState extends State<SplashAndLandingScreen> {
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 1200), () {
      if (mounted) {
        setState(() => _showSplash = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const <Widget>[
              ReskueMark(size: 96),
              SizedBox(height: 16),
              ReskueWordmark(fontSize: 30),
              SizedBox(height: 6),
              Text(
                'Help, one hold away.',
                style: TextStyle(color: ReskueColors.textSecondaryLight),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const ReskueWordmark(),
        actions: <Widget>[
          IconButton(
            tooltip: 'Toggle night mode',
            icon: Icon(
              widget.isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: widget.onToggleDark,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: <Widget>[
              const Spacer(),
              const ReskueMark(size: 88),
              const SizedBox(height: 16),
              const ReskueWordmark(fontSize: 32),
              const SizedBox(height: 8),
              const Text(
                'Help, one hold away.',
                style: TextStyle(
                  fontSize: 15,
                  color: ReskueColors.textSecondaryLight,
                ),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () async {
                  final acc = await Navigator.of(context).push<SessionAccount>(
                    MaterialPageRoute<SessionAccount>(
                      builder: (_) => const IndividualRegisterScreen(),
                    ),
                  );
                  if (acc != null) widget.onAuthenticated(acc);
                },
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Join myself (Individual)'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final acc = await Navigator.of(context).push<SessionAccount>(
                    MaterialPageRoute<SessionAccount>(
                      builder: (_) => const OrganizationLoginScreen(),
                    ),
                  );
                  if (acc != null) widget.onAuthenticated(acc);
                },
                icon: const Icon(Icons.business_outlined),
                label: const Text('Company / Organization login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IndividualRegisterScreen extends StatefulWidget {
  const IndividualRegisterScreen({super.key});

  @override
  State<IndividualRegisterScreen> createState() =>
      _IndividualRegisterScreenState();
}

class _IndividualRegisterScreenState extends State<IndividualRegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController(
    text: '+27 ',
  );
  final TextEditingController _trustedContactController =
      TextEditingController();
  bool _acceptedConsent = true;
  bool _activatePlan = true;
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _trustedContactController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Please enter your full name.');
      return;
    }
    if (phone.length < 8) {
      setState(() => _errorText = 'Please enter a valid mobile number.');
      return;
    }
    if (!_acceptedConsent) {
      setState(
        () => _errorText =
            'Please accept location & emergency terms to continue.',
      );
      return;
    }

    Navigator.of(context).pop(
      SessionAccount(
        fullName: name,
        phoneE164: phone,
        hasLiveProtection: _activatePlan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Individual registration')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            const Text(
              'Create your personal account',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Set up your details for emergency location sharing and verification.',
              style: TextStyle(color: ReskueColors.textSecondaryLight),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile number (E.164)',
                prefixIcon: Icon(Icons.phone_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _trustedContactController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Trusted contact phone (optional)',
                prefixIcon: Icon(Icons.contacts_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Enable live response protection',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Unlocks live SOS dispatch; turn off for Free (1 Test SOS/month).',
              ),
              value: _activatePlan,
              onChanged: (bool v) => setState(() => _activatePlan = v),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                'I consent to sharing my location and details during an SOS alert.',
                style: TextStyle(fontSize: 13),
              ),
              value: _acceptedConsent,
              onChanged: (bool? v) =>
                  setState(() => _acceptedConsent = v ?? false),
            ),
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(
                  color: ReskueColors.alertMaroon,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Complete registration'),
            ),
          ],
        ),
      ),
    );
  }
}

class OrganizationLoginScreen extends StatefulWidget {
  const OrganizationLoginScreen({super.key});

  @override
  State<OrganizationLoginScreen> createState() =>
      _OrganizationLoginScreenState();
}

class _OrganizationLoginScreenState extends State<OrganizationLoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _orgCodeController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _emailController.dispose();
    _orgCodeController.dispose();
    super.dispose();
  }

  void _login() {
    final email = _emailController.text.trim();
    final code = _orgCodeController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorText = 'Enter a valid work or organization email.');
      return;
    }

    final orgLabel = code.isNotEmpty
        ? 'Organization ($code)'
        : email.split('@').last;

    Navigator.of(context).pop(
      SessionAccount(
        fullName: email.split('@').first,
        phoneE164: '+27 82 000 0000',
        organizationName: orgLabel,
        hasLiveProtection: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company / Organization login')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            const Text(
              'Sign in with your organization',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Use your work email or company code to activate employer-funded SOS coverage.',
              style: TextStyle(color: ReskueColors.textSecondaryLight),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Work email',
                prefixIcon: Icon(Icons.alternate_email),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _orgCodeController,
              decoration: const InputDecoration(
                labelText: 'Company / Organization code (optional)',
                prefixIcon: Icon(Icons.badge_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(
                  color: ReskueColors.alertMaroon,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _login,
              icon: const Icon(Icons.login),
              label: const Text('Sign in to organization'),
            ),
          ],
        ),
      ),
    );
  }
}
