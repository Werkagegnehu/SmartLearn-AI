import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/widgets/animated_pressable.dart';
import 'package:smartlearn_ai/features/auth/data/auth_repository.dart';
import 'package:smartlearn_ai/features/auth/data/google_auth_service.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_modals.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/login_screen.dart';
import 'package:smartlearn_ai/features/auth/presentation/register_screen.dart';

/// SMARTLEARN AI — FUTURISTIC WELCOME / ONBOARDING SCREEN
/// Recreates the exact premium aesthetic from the reference image:
/// - Deep navy cosmic background with animated neon electric-blue curves and twinkling particles
/// - Top-left SmartLearn AI branding with golden star emblem
/// - Top-right glassmorphic language switcher (English, አማርኛ, Afaan Oromo, Tigrinya - NO flags)
/// - Hero typography ("Welcome Back! to SmartLearn AI") with gold swoosh underline
/// - Central AI robot tutor scene with floating holographic badges
/// - 4-item Learning Features Bar (AI Tutor 24/7, Video Lessons, Practice Quizzes, Track Progress)
/// - Glassmorphism Authentication Card (Create Account, Login, Continue with Google)
/// - Elegant gold-accented educational footer
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _bgAnimController;
  late AnimationController _entranceController;
  late AnimationController _floatController;

  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  late Animation<double> _scaleAnim;

  bool _isLanguageMenuOpen = false;
  bool _isGoogleLoading = false;

  @override
  void initState() {
    super.initState();

    // 1. Background particle & wave animation (continuous loop)
    _bgAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    // 2. Gentle vertical breathing float for the robot hero illustration
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    // 3. Staggered entrance animation
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _fadeAnim = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    ));

    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.easeOutCubic,
      ),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _bgAnimController.dispose();
    _floatController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _toggleLanguageMenu() {
    setState(() {
      _isLanguageMenuOpen = !_isLanguageMenuOpen;
    });
  }

  void _selectLanguage(String code) {
    ref.read(languageProvider.notifier).setLanguage(code);
    setState(() {
      _isLanguageMenuOpen = false;
    });
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    try {
      final outcome = await ref.read(authFlowRepositoryProvider).signInWithGoogle(role: 'student');
      if (!mounted) return;

      if (outcome.user != null) {
        await ref.read(authStateProvider.notifier).updateUser(outcome.user!);
        if (!mounted) return;
        navigateToRoleDashboard(context, outcome.user!.role);
        return;
      }

      if (outcome.linkingRequired &&
          outcome.email != null &&
          outcome.linkingToken != null) {
        setState(() => _isGoogleLoading = false);
        final linked = await showGoogleAccountLinkDialog(
          context,
          ref,
          email: outcome.email!,
          linkingToken: outcome.linkingToken!,
          message: outcome.message ?? 'Authenticate your existing account to link Google.',
        );
        if (linked != null && mounted) {
          await ref.read(authStateProvider.notifier).updateUser(linked);
          if (!mounted) return;
          navigateToRoleDashboard(context, linked.role);
        }
        return;
      }
    } on EmailNotVerifiedException catch (e) {
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);
      final verified = await showVerifyEmailSheet(
        context,
        ref,
        email: e.email,
        initialMessage: e.message,
      );
      if (verified != null && mounted) {
        await ref.read(authStateProvider.notifier).updateUser(verified);
        if (!mounted) return;
        navigateToRoleDashboard(context, verified.role);
      }
      return;
    } on GoogleSignInUserCanceledException catch (e) {
      if (mounted) _showAuthError(e.message, isWarning: true);
    } on GoogleSignInConfigException catch (e) {
      if (mounted) _showAuthError(e.message);
    } catch (e) {
      if (mounted) _showAuthError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  void _showAuthError(String message, {bool isWarning = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isWarning ? const Color(0xFF0F1E36) : AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isWarning ? const Color(0xFF00E5FF) : Colors.redAccent,
            width: 1.2,
          ),
        ),
        content: Row(
          children: [
            Icon(
              isWarning ? Icons.info_outline : Icons.error_outline,
              color: isWarning ? const Color(0xFF00E5FF) : Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(languageProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF040814),
      body: Stack(
        children: [
          // 1. Futuristic Animated Neon Waves & Cosmic Stars Background
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgAnimController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _FuturisticNeonBackgroundPainter(
                    animationProgress: _bgAnimController.value,
                  ),
                );
              },
            ),
          ),

          // 2. Ambient Gradient Light Cones
          Positioned(
            top: -120,
            left: -80,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF0052D4).withValues(alpha: 0.35),
                    const Color(0xFF4364F7).withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 200,
            right: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF00E5FF).withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 3. Scrollable Main Content Area
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: SlideTransition(
                        position: _slideAnim,
                        child: ScaleTransition(
                          scale: _scaleAnim,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // TOP BAR: App Branding + Language Dropdown
                              _buildTopBar(currentLocale),
                              const SizedBox(height: 18),

                              // HERO SECTION: Headings + Subtitle
                              _buildHeroHeadings(),
                              const SizedBox(height: 16),

                              // CENTRAL HERO: AI Robot Tutor Illustration Scene
                              _buildHeroRobotScene(),
                              const SizedBox(height: 18),

                              // LEARNING FEATURES BAR (AI Tutor, Videos, Quizzes, Progress)
                              _buildLearningFeaturesBar(),
                              const SizedBox(height: 20),

                              // AUTHENTICATION GLASS CARD
                              _buildAuthenticationCard(),
                              const SizedBox(height: 22),

                              // FOOTER: "✦ Dream Big • Learn More • Achieve More ✦"
                              _buildFooter(),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // 4. Floating Interactive Glassmorphism Language Dropdown Overlay
          if (_isLanguageMenuOpen)
            Positioned(
              top: MediaQuery.of(context).padding.top + 52,
              right: 20,
              child: _buildFloatingLanguageMenu(currentLocale.languageCode),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // TOP BAR: BRANDING & LANGUAGE SELECTOR
  // ==========================================
  Widget _buildTopBar(Locale currentLocale) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Brand Logo & Subtitle
        Expanded(
          child: Row(
            children: [
              // Custom glowing logo emblem
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.45),
                      blurRadius: 14,
                      offset: const Offset(0, 3),
                    ),
                    BoxShadow(
                      color: const Color(0xFFFFB800).withValues(alpha: 0.3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/icons/smartlearn_logo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0052D4), Color(0xFF00D2FF)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF00E5FF), width: 1.2),
                      ),
                      child: const Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(Icons.menu_book_rounded, color: Colors.white, size: 24),
                          Positioned(
                            top: 4,
                            right: 6,
                            child: Icon(Icons.star, color: Color(0xFFFFB800), size: 10),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Text: SmartLearn AI \n Learn • Practice • Excel
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RichText(
                      overflow: TextOverflow.ellipsis,
                      text: const TextSpan(
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                        children: [
                          TextSpan(
                            text: 'SmartLearn ',
                            style: TextStyle(color: Colors.white),
                          ),
                          TextSpan(
                            text: 'AI',
                            style: TextStyle(
                              color: Color(0xFFFFB800),
                              shadows: [
                                Shadow(
                                  color: Color(0xFFFFB800),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('app_tagline'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFB0BEC5),
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // Language Selector Pill Button (NO Country flags)
        AnimatedPressable(
          onTap: _toggleLanguageMenu,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF0B172E).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _isLanguageMenuOpen
                    ? const Color(0xFFFFB800)
                    : const Color(0xFF00E5FF).withValues(alpha: 0.6),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.25),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.language_rounded,
                  color: Color(0xFF00E5FF),
                  size: 15,
                ),
                const SizedBox(width: 5),
                Text(
                  context.tr('language'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(width: 3),
                AnimatedRotation(
                  turns: _isLanguageMenuOpen ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.white70,
                    size: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // HERO HEADINGS & SUBTITLE
  // ==========================================
  Widget _buildHeroHeadings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // "Welcome Back!" with gold italic and brush underline
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.tr('welcome_prefix'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 27,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Text(
                  context.tr('welcome_back_word'),
                  style: const TextStyle(
                    color: Color(0xFFFFC107),
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    letterSpacing: -0.5,
                    shadows: [
                      Shadow(
                        color: Color(0xFFFFC107),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: -6,
                  left: 0,
                  right: 0,
                  height: 6,
                  child: CustomPaint(
                    painter: _GoldBrushSwooshPainter(),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 2),

        // "to SmartLearn AI"
        RichText(
          text: TextSpan(
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
            children: [
              TextSpan(
                text: context.tr('welcome_to_prefix'),
                style: const TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: context.tr('app_title'),
                style: const TextStyle(
                  color: Color(0xFFFFB800),
                  shadows: [
                    Shadow(
                      color: Color(0xFFFFB800),
                      blurRadius: 14,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // Subtitle: "Your Smart Study Companion \n for a Brighter Future"
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('welcome_companion_1'),
              style: const TextStyle(
                color: Color(0xFFCFD8DC),
                fontSize: 13,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.3,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Text(
                        context.tr('welcome_companion_2'),
                        style: const TextStyle(
                          color: Color(0xFFCFD8DC),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                        ),
                      ),
                      Positioned(
                        bottom: -4,
                        left: 0,
                        right: 10,
                        height: 4,
                        child: CustomPaint(
                          painter: _GoldBrushSwooshPainter(taperLeft: true),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // CENTRAL HERO: AI ROBOT TUTOR SCENE
  // ==========================================
  Widget _buildHeroRobotScene() {
    return AnimatedBuilder(
      animation: _floatController,
      builder: (context, child) {
        // Subtle vertical floating bobbing (±4px)
        final floatOffset = math.sin(_floatController.value * 2 * math.pi) * 4.0;
        return Transform.translate(
          offset: Offset(0, floatOffset),
          child: child,
        );
      },
      child: Container(
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E5FF).withValues(alpha: 0.22),
              blurRadius: 26,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: const Color(0xFF0052D4).withValues(alpha: 0.35),
              blurRadius: 36,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Main High-Res Robot Scene artwork
              Image.asset(
                'assets/images/welcome_robot_hero.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      colors: [Color(0xFF0D2550), Color(0xFF050C1C)],
                    ),
                  ),
                  child: const Center(
                    child: Icon(Icons.smart_toy_rounded, size: 90, color: Color(0xFF00E5FF)),
                  ),
                ),
              ),

              // Soft Cyan Neon Vignette
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.transparent,
                      const Color(0xFF040814).withValues(alpha: 0.45),
                      const Color(0xFF040814).withValues(alpha: 0.85),
                    ],
                    stops: const [0.0, 0.65, 0.85, 1.0],
                  ),
                ),
              ),

              // Subtle glowing cyan frame highlight
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LEARNING FEATURES BAR (4-Section Glass Bar)
  // ==========================================
  Widget _buildLearningFeaturesBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF09162E).withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF00E5FF).withValues(alpha: 0.55),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // 1. AI Tutor 24/7
          Expanded(
            child: _buildFeatureItem(
              icon: Icons.psychology_rounded,
              title: context.tr('feature_ai_tutor'),
              subtitle: context.tr('feature_24_7'),
            ),
          ),
          _buildFeatureDivider(),

          // 2. Video Lessons & Resources
          Expanded(
            child: _buildFeatureItem(
              icon: Icons.play_circle_fill_rounded,
              title: context.tr('feature_video_lessons'),
              subtitle: context.tr('feature_and_resources'),
            ),
          ),
          _buildFeatureDivider(),

          // 3. Practice Quizzes
          Expanded(
            child: _buildFeatureItem(
              icon: Icons.assignment_turned_in_rounded,
              title: context.tr('feature_practice'),
              subtitle: context.tr('feature_quizzes'),
            ),
          ),
          _buildFeatureDivider(),

          // 4. Track Progress
          Expanded(
            child: _buildFeatureItem(
              icon: Icons.trending_up_rounded,
              title: context.tr('feature_track'),
              subtitle: context.tr('feature_progress'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Glowing Neon Blue Icon
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                blurRadius: 10,
              ),
            ],
          ),
          child: Icon(icon, color: const Color(0xFF00E5FF), size: 20),
        ),
        const SizedBox(height: 5),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF80D8FF),
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureDivider() {
    return Container(
      width: 1,
      height: 32,
      color: Colors.white.withValues(alpha: 0.15),
    );
  }

  // ==========================================
  // AUTHENTICATION CARD (Create Account, Login, Google)
  // ==========================================
  Widget _buildAuthenticationCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0C1B38).withValues(alpha: 0.88),
            const Color(0xFF081226).withValues(alpha: 0.96),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF00D2FF).withValues(alpha: 0.7),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00D2FF).withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Floating Graduation Cap Badge
          Center(
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFB800).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFFB800).withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFB800).withValues(alpha: 0.35),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: const Icon(
                Icons.school_rounded,
                color: Color(0xFFFFC107),
                size: 26,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Heading: "Let's Get Started!"
          Center(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
                children: [
                  TextSpan(
                    text: context.tr('lets_get_prefix'),
                    style: const TextStyle(color: Colors.white),
                  ),
                  TextSpan(
                    text: context.tr('started_word'),
                    style: const TextStyle(
                      color: Color(0xFFFFC107),
                      shadows: [
                        Shadow(
                          color: Color(0xFFFFC107),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),

          // Subtitle
          Center(
            child: Text(
              context.tr('welcome_auth_desc'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFB0BEC5),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 18),

          // PRIMARY BUTTON: Create Account (Gold Pill)
          AnimatedPressable(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RegisterScreen()),
              );
            },
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFFC107),
                    Color(0xFFFFB300),
                    Color(0xFFFFA000),
                  ],
                ),
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFB800).withValues(alpha: 0.6),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: Color(0xFF040814),
                      size: 22,
                    ),
                    Expanded(
                      child: Text(
                        context.tr('create_account'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF040814),
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF040814),
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // SECONDARY BUTTON: Login (Navy Neon Pill)
          AnimatedPressable(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF0A1832).withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF00A2FF),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00A2FF).withValues(alpha: 0.35),
                    blurRadius: 14,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    const Icon(
                      Icons.login_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    Expanded(
                      child: Text(
                        context.tr('login'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Divider: "or"
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.15),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  context.tr('or_lower'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // GOOGLE BUTTON: Continue with Google (Clean White Pill)
          AnimatedPressable(
            onTap: _isGoogleLoading ? () {} : _handleGoogleSignIn,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isGoogleLoading) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      context.tr('signing_in_google'),
                      style: const TextStyle(
                        color: Color(0xFF1E293B),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ] else ...[
                    Image.asset(
                      'assets/icons/google.png',
                      width: 20,
                      height: 20,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.g_mobiledata_rounded,
                        color: Color(0xFF4285F4),
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      context.tr('continue_with_google'),
                      style: const TextStyle(
                        color: Color(0xFF1E293B),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // FOOTER: "✦ Dream Big • Learn More • Achieve More ✦"
  // ==========================================
  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 24,
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                const Color(0xFFFFC107).withValues(alpha: 0.7),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          '✦',
          style: TextStyle(color: Color(0xFFFFC107), fontSize: 11),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            context.tr('welcome_footer_motto'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFFFD54F),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontStyle: FontStyle.italic,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const SizedBox(width: 6),
        const Text(
          '✦',
          style: TextStyle(color: Color(0xFFFFC107), fontSize: 11),
        ),
        const SizedBox(width: 8),
        Container(
          width: 24,
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFFFFC107).withValues(alpha: 0.7),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // FLOATING GLASSMORPHIC LANGUAGE MENU OVERLAY
  // ==========================================
  Widget _buildFloatingLanguageMenu(String activeCode) {
    final languages = [
      {'code': 'en', 'label': 'English', 'icon': '✦'},
      {'code': 'am', 'label': 'አማርኛ', 'icon': '💬'},
      {'code': 'om', 'label': 'Afaan Oromo', 'icon': '🧭'},
      {'code': 'ti', 'label': 'ትግርኛ', 'icon': '🅰️'},
    ];

    return Material(
      color: Colors.transparent,
      elevation: 16,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 210,
          maxHeight: MediaQuery.of(context).size.height * 0.45,
        ),
        child: Container(
          width: 185,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF08142C).withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF00E5FF).withValues(alpha: 0.8),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: languages.map((lang) {
            final isSelected = lang['code'] == activeCode;
            return AnimatedPressable(
              onTap: () => _selectLanguage(lang['code']!),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [Color(0xFF0052D4), Color(0xFF0072FF)],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Text(
                      lang['icon']!,
                      style: TextStyle(
                        fontSize: 13,
                        color: isSelected ? Colors.white : const Color(0xFFFFC107),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lang['label']!,
                        style: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFFCFD8DC),
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                  ],
                ),
              ),
            );
          }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// CUSTOM PAINTER: FUTURISTIC NEON WAVES & STARS
// ==========================================
class _FuturisticNeonBackgroundPainter extends CustomPainter {
  final double animationProgress;

  _FuturisticNeonBackgroundPainter({required this.animationProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Deep Cosmic Base Gradient
    const bgGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF040814),
        Color(0xFF061026),
        Color(0xFF040814),
      ],
      stops: [0.0, 0.45, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = bgGradient.createShader(rect));

    // 2. Neon Electric Blue Curved Sweep Beams (Top-Left & Top-Right)
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Top Right Neon Curve
    final pathRight = Path();
    pathRight.moveTo(size.width * 0.45, 0);
    pathRight.cubicTo(
      size.width * 0.75,
      size.height * 0.12,
      size.width * 1.05,
      size.height * 0.22,
      size.width,
      size.height * 0.45,
    );
    wavePaint.shader = LinearGradient(
      colors: [
        const Color(0xFF00E5FF).withValues(alpha: 0.75),
        const Color(0xFF0072FF).withValues(alpha: 0.35),
        Colors.transparent,
      ],
    ).createShader(rect);
    canvas.drawPath(pathRight, wavePaint);

    // Subtle Gold Accenting Curve
    final goldPath = Path();
    goldPath.moveTo(size.width * 0.48, 0);
    goldPath.cubicTo(
      size.width * 0.8,
      size.height * 0.14,
      size.width * 0.98,
      size.height * 0.26,
      size.width,
      size.height * 0.38,
    );
    final goldPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFFC107).withValues(alpha: 0.5),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawPath(goldPath, goldPaint);

    // Top Left Neon Wave
    final pathLeft = Path();
    pathLeft.moveTo(0, size.height * 0.05);
    pathLeft.cubicTo(
      size.width * 0.3,
      size.height * 0.08,
      size.width * 0.15,
      size.height * 0.35,
      0,
      size.height * 0.42,
    );
    wavePaint.shader = LinearGradient(
      colors: [
        const Color(0xFF00E5FF).withValues(alpha: 0.5),
        const Color(0xFF0052D4).withValues(alpha: 0.2),
        Colors.transparent,
      ],
    ).createShader(rect);
    canvas.drawPath(pathLeft, wavePaint);

    // 3. Twinkling Cosmic Particle Stars
    final starPaint = Paint()..style = PaintingStyle.fill;
    final starLocations = [
      const Offset(0.12, 0.08),
      const Offset(0.28, 0.04),
      const Offset(0.85, 0.06),
      const Offset(0.92, 0.18),
      const Offset(0.08, 0.22),
      const Offset(0.22, 0.28),
      const Offset(0.88, 0.32),
      const Offset(0.15, 0.65),
      const Offset(0.82, 0.68),
      const Offset(0.06, 0.82),
      const Offset(0.92, 0.86),
      const Offset(0.35, 0.94),
      const Offset(0.72, 0.95),
    ];

    for (int i = 0; i < starLocations.length; i++) {
      final loc = starLocations[i];
      final pos = Offset(loc.dx * size.width, loc.dy * size.height);
      final twinkle = (math.sin(animationProgress * 2 * math.pi + i * 1.3) + 1.0) / 2.0;
      final radius = 1.2 + (twinkle * 1.5);
      final alpha = 0.25 + (twinkle * 0.65);

      starPaint.color = (i % 3 == 0 ? const Color(0xFFFFD54F) : const Color(0xFF00E5FF))
          .withValues(alpha: alpha);
      canvas.drawCircle(pos, radius, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FuturisticNeonBackgroundPainter oldDelegate) {
    return oldDelegate.animationProgress != animationProgress;
  }
}

// ==========================================
// CUSTOM PAINTER: GOLD BRUSH SWOOSH UNDERLINE
// ==========================================
class _GoldBrushSwooshPainter extends CustomPainter {
  final bool taperLeft;

  const _GoldBrushSwooshPainter({this.taperLeft = false});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFC107)
      ..style = PaintingStyle.fill;

    final path = Path();
    if (!taperLeft) {
      path.moveTo(0, size.height * 0.7);
      path.quadraticBezierTo(size.width * 0.5, size.height * 1.2, size.width, size.height * 0.2);
      path.quadraticBezierTo(size.width * 0.5, size.height * 0.7, 0, size.height * 0.7);
    } else {
      path.moveTo(0, size.height * 0.2);
      path.quadraticBezierTo(size.width * 0.5, size.height * 1.2, size.width, size.height * 0.6);
      path.quadraticBezierTo(size.width * 0.5, size.height * 0.65, 0, size.height * 0.2);
    }
    path.close();

    canvas.drawPath(path, paint);

    // Glowing blur highlight
    final glowPaint = Paint()
      ..color = const Color(0xFFFFC107).withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawPath(path, glowPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
