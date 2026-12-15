import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_colors.dart';
import '../widgets/app_logo.dart';
import 'home_page_screens.dart';
import 'user_session_screen.dart'; // جلسة المستخدم (بتغذّي شاشة حسابي)

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const int _idLength = 12;
  static const int _passLength = 6;
  static const double _curveDepth = 44;

  final _formKey = GlobalKey<FormState>();
  final _idCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _idFocus = FocusNode();
  final _passFocus = FocusNode();

  bool _hidePass = true;
  bool _loading = false;

  late final AnimationController _ctrl;
  late final Animation<double> _reveal;
  late final Animation<double> _titleAnim;
  late final Animation<double> _fieldsAnim;
  late final Animation<double> _buttonAnim;
  late final Animation<double> _bottomAnim;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _pageColor => _isDark ? AppColors.cyberTeal : AppColors.aquaFoam;
  Color get _onPage => _isDark ? AppColors.aquaFoam : AppColors.cyberTeal;
  Color get _headerColor => _isDark ? AppColors.aquaFoam : AppColors.cyberTeal;
  Color get _onHeader => _isDark ? AppColors.cyberTeal : AppColors.aquaFoam;

  void _hideSystemKeyboard() {
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  @override
  void initState() {
    super.initState();
    for (final node in [_idFocus, _passFocus]) {
      node.addListener(() {
        if (node.hasFocus) _hideSystemKeyboard();
      });
    }

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    CurvedAnimation interval(double begin, double end, Curve curve) =>
        CurvedAnimation(
          parent: _ctrl,
          curve: Interval(begin, end, curve: curve),
        );

    _reveal = interval(0.00, 0.50, Curves.easeOutCubic);
    _titleAnim = interval(0.30, 0.55, Curves.easeOut);
    _fieldsAnim = interval(0.45, 0.72, Curves.easeOut);
    _buttonAnim = interval(0.60, 0.85, Curves.easeOut);
    _bottomAnim = interval(0.75, 1.00, Curves.easeOutCubic);

    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _idCtrl.dispose();
    _passCtrl.dispose();
    _idFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  /// ⚠️ بيانات مؤقتة. TODO: بدّلها بطلب حقيقي من قاعدة بيانات الجامعة
  Future<UserProfile> _fetchProfile(String studentId, String password) async {
    await Future.delayed(const Duration(seconds: 1));
    return UserProfile(
      name: 'طالب مؤتة',
      studentId: studentId,
      college: 'غير محدد',
      major: 'غير محدد',
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    try {
      final profile =
          await _fetchProfile(_idCtrl.text.trim(), _passCtrl.text);
      if (!mounted) return;
      signIn(profile);
      setState(() => _loading = false);
      _openHome();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تعذّر تسجيل الدخول'),
          content: const Text(
              'تأكد من الرقم الجامعي وكلمة المرور وحاول مرة ثانية.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('حسناً'),
            ),
          ],
        ),
      );
    }
  }

  void _openHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const HomePageScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: _pageColor,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(topPad),
                  Expanded(child: _buildBottom()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(double topPad) {
    return AnimatedBuilder(
      animation: _reveal,
      builder: (context, child) => ClipPath(
        clipper: _CurvedHeaderClipper(
          progress: _reveal.value,
          startHeight: topPad + 70,
          curveDepth: _curveDepth,
        ),
        child: child,
      ),
      child: Container(
        color: _headerColor,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  24, topPad + 20, 24, _curveDepth + 28),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // اللوجو
                    Center(
                      child: _stagger(
                        _titleAnim,
                        Hero(
                          tag: logoHeroTag,
                          child: Image.asset(
                            'image/app_logo.png',
                            width: 104,
                            height: 104,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _stagger(
                      _titleAnim,
                      Column(
                        children: [
                          Text(
                            'MUTAH-NAV',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _onHeader,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'سجّل الدخول للمتابعة\nPlease login to continue',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _onHeader.withValues(alpha: 0.7),
                              fontSize: 12.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    _stagger(
                      _fieldsAnim,
                      _field(
                        controller: _idCtrl,
                        focusNode: _idFocus,
                        label: 'الرقم الجامعي / Student ID',
                        icon: Icons.badge_outlined,
                        length: _idLength,
                        action: TextInputAction.next,
                        onSubmitted: (_) => _passFocus.requestFocus(),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return 'أدخل الرقم الجامعي';
                          if (v.length != _idLength) {
                            return 'الرقم الجامعي يتكوّن من $_idLength رقم';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    _stagger(
                      _fieldsAnim,
                      _field(
                        controller: _passCtrl,
                        focusNode: _passFocus,
                        label: 'كلمة المرور / Password',
                        icon: Icons.lock_outline,
                        length: _passLength,
                        obscure: _hidePass,
                        action: TextInputAction.done,
                        onSubmitted: (_) => _loading ? null : _submit(),
                        suffix: IconButton(
                          icon: Icon(
                            _hidePass
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: _onHeader.withValues(alpha: 0.6),
                            size: 20,
                          ),
                          onPressed: () =>
                              setState(() => _hidePass = !_hidePass),
                        ),
                        validator: (value) {
                          final v = value ?? '';
                          if (v.isEmpty) return 'أدخل كلمة المرور';
                          if (v.length != _passLength) {
                            return 'كلمة المرور تتكوّن من $_passLength أرقام';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                    _stagger(
                      _buttonAnim,
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _pill(
                            onPressed: _loading ? null : _submit,
                            background: _onHeader,
                            foreground: _headerColor,
                            child: _loading
                                ? SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: _headerColor,
                                    ),
                                  )
                                : _pillText('تسجيل الدخول  |  LOGIN', 14),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton(
                              // TODO: اربطها بصفحة استعادة كلمة المرور
                              onPressed: () {},
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    _onHeader.withValues(alpha: 0.75),
                                padding: const EdgeInsets.all(4),
                              ),
                              child: const Text(
                                'نسيت كلمة المرور؟  |  Forgot password?',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: topPad + 4,
              left: 4,
              child: IconButton(
                icon: Icon(Icons.arrow_back_ios_new,
                    color: _onHeader, size: 20),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottom() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 20),
        child: Center(
          child: _stagger(
            _bottomAnim,
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'أو  |  OR',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _onPage,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 16),
                _pill(
                  onPressed: _loading ? null : _openHome,
                  background: _onPage,
                  foreground: _pageColor,
                  child: _pillText('المتابعة كزائر  |  CONTINUE AS GUEST', 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill({
    required VoidCallback? onPressed,
    required Color background,
    required Color foreground,
    required Widget child,
  }) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 0,
        ),
        child: child,
      ),
    );
  }

  Widget _pillText(String text, double size) => Text(
        text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      );

  Widget _stagger(Animation<double> anim, Widget child) {
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
            .animate(anim),
        child: child,
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required IconData icon,
    required int length,
    bool obscure = false,
    Widget? suffix,
    TextInputAction? action,
    ValueChanged<String>? onSubmitted,
    String? Function(String?)? validator,
  }) {
    OutlineInputBorder border(Color color, {double width = 1.0}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );

    final faded = _onHeader.withValues(alpha: 0.6);

    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      keyboardType: TextInputType.none,
      textInputAction: action,
      onFieldSubmitted: onSubmitted,
      onTap: _hideSystemKeyboard,
      enableSuggestions: false,
      autocorrect: false,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(length),
      ],
      validator: validator,
      style: TextStyle(color: _onHeader),
      cursorColor: _onHeader,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: faded, fontSize: 13),
        floatingLabelStyle: TextStyle(color: _onHeader),
        prefixIcon: Icon(icon, color: faded, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: Color.alphaBlend(
            _onHeader.withValues(alpha: 0.10), _headerColor),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(_onHeader, width: 1.5),
        errorBorder: border(Colors.redAccent),
        focusedErrorBorder: border(Colors.redAccent, width: 1.5),
        errorStyle: const TextStyle(color: Colors.redAccent),
      ),
    );
  }
}

/// قصّ الهيدر بحافة سفلية منحنية وبتنزل مع الأنيميشن
class _CurvedHeaderClipper extends CustomClipper<Path> {
  _CurvedHeaderClipper({
    required this.progress,
    required this.startHeight,
    required this.curveDepth,
  });

  final double progress;
  final double startHeight;
  final double curveDepth;

  @override
  Path getClip(Size size) {
    final fullBottom = size.height - curveDepth;
    final start = startHeight < fullBottom ? startHeight : fullBottom;
    final y = lerpDouble(start, fullBottom, progress)!;

    return Path()
      ..lineTo(0, y)
      ..quadraticBezierTo(size.width / 2, y + curveDepth * 2, size.width, y)
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _CurvedHeaderClipper old) =>
      old.progress != progress ||
      old.startHeight != startHeight ||
      old.curveDepth != curveDepth;
}