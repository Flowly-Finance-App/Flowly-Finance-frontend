import 'package:flowly_finance_app/providers/session_expired_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/storage/secure_session_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/error_success_widget.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/payments/data/services/stripe_payment_service.dart';
import 'features/splash/presentation/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Stripe must know its publishable key before any card payment starts,
  // but must never stall app launch if platform initialization hangs.
  await StripePaymentService.initialize().timeout(
    const Duration(seconds: 4),
    onTimeout: () {},
  );
  runApp(const AppRoot());
}

/// Holds the app's [ProviderScope]. Restarting it throws away every cached
/// provider (dashboard, loans, payments...), so nothing of an old session is
/// left behind when the customer signs in again.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  static AppRootState of(BuildContext context) =>
      context.findAncestorStateOfType<AppRootState>()!;

  @override
  State<AppRoot> createState() => AppRootState();
}

class AppRootState extends State<AppRoot> {
  Key _scopeKey = UniqueKey();
  String? _notice;

  /// Start the app over (new providers). With a [notice] it opens directly on
  /// the sign-in page and shows that message.
  void restart({String? notice}) {
    setState(() {
      _scopeKey = UniqueKey();
      _notice = notice;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      key: _scopeKey,
      child: MyApp(startNotice: _notice),
    );
  }
}

class MyApp extends ConsumerWidget {
  /// Shown on the sign-in page when the app was restarted because the saved
  /// login was rejected by the server.
  final String? startNotice;

  const MyApp({super.key, this.startNotice});

  static bool _handlingExpiry = false;

  /// The server rejected the saved token (401): sign out cleanly and go to the
  /// sign-in page instead of leaving the customer on a page that cannot load.
  Future<void> _onSessionExpired(BuildContext context, WidgetRef ref) async {
    if (_handlingExpiry) return;
    _handlingExpiry = true;
    try {
      final storage = ref.read(secureSessionStorageProvider); 
      final token = await storage.readToken();
      if (token == null || token.isEmpty) return; // already signed out

      await storage.clearAll();
      await storage.markLoggedOut();

      if (!context.mounted) return;
      AppRoot.of(context).restart(
        notice: 'Your session has expired. Please sign in again.',
      );
    } catch (e) {
      debugPrint('[AppRoot] Failed handling session expiry: $e');
      if (context.mounted) {
        AppRoot.of(context).restart(
          notice: 'Your session has expired. Please sign in again.',
        );
      }
    } finally {
      // Other requests that were in flight can still report their own 401;
      // give the restart time to finish before anything else may act.
      Future.delayed(const Duration(seconds: 1), () => _handlingExpiry = false);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<int>(
      sessionExpiredProvider,
      (previous, next) => _onSessionExpired(context, ref),
    );

    return MaterialApp(
      title: 'Small Finance App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: startNotice == null
          ? const SplashScreen()
          : _LoginWithNotice(message: startNotice!),
    );
  }
}

/// The sign-in page with a message shown once when it opens.
class _LoginWithNotice extends StatefulWidget {
  final String message;
  const _LoginWithNotice({required this.message});

  @override
  State<_LoginWithNotice> createState() => _LoginWithNoticeState();
}

class _LoginWithNoticeState extends State<_LoginWithNotice> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showAppSnackBar(context, message: widget.message, type: MessageType.warning);
    });
  }

  @override
  Widget build(BuildContext context) => const LoginScreen();
}