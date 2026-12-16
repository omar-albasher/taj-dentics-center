import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import 'pin_lock_controller.dart';

/// Executive Taj Dentics frosted emerald & gold vault overlay for [PinLockScope].
class PinLockOverlay extends ConsumerStatefulWidget {
  const PinLockOverlay({super.key});

  @override
  ConsumerState<PinLockOverlay> createState() => _PinLockOverlayState();
}

class _PinLockOverlayState extends ConsumerState<PinLockOverlay>
    with SingleTickerProviderStateMixin {
  String _enteredPin = '';
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _shakeController;
  String? _lastError;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _triggerShake() {
    _shakeController.forward(from: 0);
  }

  void _onDigitPressed(String digit) {
    final pinState = ref.read(pinLockProvider);
    if (pinState.isCoolingDown || pinState.isVerifying) return;

    if (_enteredPin.length < 6) {
      final updatedPin = _enteredPin + digit;
      setState(() => _enteredPin = updatedPin);
      if (updatedPin.length == 6) {
        _attemptUnlock(updatedPin);
      }
    }
  }

  void _onBackspace() {
    final pinState = ref.read(pinLockProvider);
    if (pinState.isCoolingDown || pinState.isVerifying) return;

    if (_enteredPin.isNotEmpty) {
      setState(
        () => _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1),
      );
    }
  }

  void _onClear() {
    final pinState = ref.read(pinLockProvider);
    if (pinState.isCoolingDown || pinState.isVerifying) return;

    setState(() => _enteredPin = '');
  }

  Future<void> _attemptUnlock([String? pinToVerify]) async {
    final pin = pinToVerify ?? _enteredPin;
    final pinState = ref.read(pinLockProvider);
    if (pinState.isVerifying || pinState.isCoolingDown) return;
    if (pin.length < 4) return;

    final success =
        await ref.read(pinLockProvider.notifier).unlockWithPin(pin);
    if (!success && mounted) {
      setState(() => _enteredPin = '');
      _triggerShake();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinState = ref.watch(pinLockProvider);
    if (pinState.errorMessage != null && pinState.errorMessage != _lastError) {
      _lastError = pinState.errorMessage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerShake();
      });
    } else if (pinState.errorMessage == null) {
      _lastError = null;
    }

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          final currentState = ref.read(pinLockProvider);
          if (currentState.isCoolingDown || currentState.isVerifying) return;

          final label = event.logicalKey.keyLabel;
          String? digit;
          if (RegExp(r'^[0-9]$').hasMatch(label)) {
            digit = label;
          } else if (event.character != null &&
              RegExp(r'^[0-9]$').hasMatch(event.character!)) {
            digit = event.character;
          }

          if (digit != null) {
            _onDigitPressed(digit);
          } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
            _onBackspace();
          } else if (event.logicalKey == LogicalKeyboardKey.escape) {
            _onClear();
          } else if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            if (_enteredPin.length >= 4) {
              _attemptUnlock();
            }
          }
        }
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.15),
                  radius: 1.05,
                  colors: [
                    AppColors.darkGreen.withValues(alpha: 0.72),
                    const Color(0xFF07100C).withValues(alpha: 0.90),
                    const Color(0xFF050907).withValues(alpha: 0.96),
                  ],
                  stops: const [0.0, 0.62, 1.0],
                ),
              ),
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 660;

                    return Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(isWide ? 24 : 16),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 760 : 410,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              gradient: const LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [
                                  Color(0xF5102F21),
                                  Color(0xFA0A1A13),
                                  Color(0xFC070E0A),
                                ],
                                stops: [0.0, 0.58, 1.0],
                              ),
                              border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.42),
                                width: 1.3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.7),
                                  blurRadius: 48,
                                  spreadRadius: 2,
                                  offset: const Offset(0, 20),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(23),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Top shimmer accent bar
                                  Container(
                                    height: 3.5,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFFE6C86E),
                                          AppColors.success,
                                          AppColors.gold,
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (isWide)
                                    IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                            flex: 5,
                                            child: _BrandSanctuaryPane(
                                              isWide: true,
                                              onSignOut: _signOut,
                                            ),
                                          ),
                                          Expanded(
                                            flex: 7,
                                            child: _buildVaultInputPane(
                                              pinState,
                                              isWide: true,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _BrandSanctuaryPane(
                                          isWide: false,
                                          onSignOut: _signOut,
                                        ),
                                        _buildVaultInputPane(
                                          pinState,
                                          isWide: false,
                                        ),
                                      ],
                                    ),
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
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  Widget _buildVaultInputPane(PinLockState pinState, {required bool isWide}) {
    final disabled = pinState.isCoolingDown || pinState.isVerifying;
    final canSubmit = _enteredPin.length >= 4 && !disabled;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 28 : 20,
        vertical: isWide ? 26 : 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 6 Luxury PIN Vault Slots with shake animation
          AnimatedBuilder(
            animation: _shakeController,
            builder: (context, child) {
              final dx = math.sin(_shakeController.value * math.pi * 4) * 7;
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (index) {
                  final filled = index < _enteredPin.length;
                  final active = index == _enteredPin.length && !disabled;
                  final hasError = pinState.errorMessage != null;

                  final bgColor = hasError
                      ? AppColors.error.withValues(alpha: 0.14)
                      : filled
                          ? AppColors.gold.withValues(alpha: 0.2)
                          : active
                              ? const Color(0xFF123626)
                              : const Color(0xFF0B2016);
                  final borderColor = hasError
                      ? AppColors.error.withValues(alpha: 0.72)
                      : filled
                          ? const Color(0xFFE6C86E)
                          : active
                              ? AppColors.gold.withValues(alpha: 0.68)
                              : AppColors.gold.withValues(alpha: 0.26);

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    margin: const EdgeInsets.symmetric(horizontal: 4.5),
                    width: 36,
                    height: 42,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: borderColor, width: 1.2),
                      boxShadow: filled && !hasError
                          ? [
                              BoxShadow(
                                color: AppColors.gold.withValues(alpha: 0.22),
                                blurRadius: 10,
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: filled
                        ? Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFE6C86E),
                            ),
                          )
                        : null,
                  );
                }),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Status or error indicator
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 22),
            child: Center(
              child: pinState.errorMessage != null
                  ? Text(
                      pinState.errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFF6B5B),
                        fontSize: 12,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : pinState.isVerifying
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 15,
                              width: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFE6C86E),
                              ),
                            ),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'جاري التحقق من الرمز...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Color(0xFFE6C86E),
                                  fontSize: 12,
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Text(
                          'أدخل رمز الـ PIN المكوّن من 4 إلى 6 أرقام (أو Enter)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: const Color(0xFFC8D8CF)
                                .withValues(alpha: 0.85),
                            fontSize: 11.5,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
            ),
          ),

          const SizedBox(height: 14),

          // Numeric Keypad (always LTR so 1-2-3 stays left-to-right)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 288),
            child: _buildKeypad(),
          ),

          const SizedBox(height: 14),

          // Metallic Gold Submit / Unlock button
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 288),
            child: SizedBox(
              width: double.infinity,
              height: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: canSubmit
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFE6C86E),
                            Color(0xFFC8A239),
                            Color(0xFFA88422),
                          ],
                        )
                      : null,
                  color: canSubmit ? null : const Color(0xFF112C20),
                  border: Border.all(
                    color: canSubmit
                        ? const Color(0xFFE6C86E)
                        : AppColors.gold.withValues(alpha: 0.22),
                  ),
                  boxShadow: canSubmit
                      ? [
                          BoxShadow(
                            color: AppColors.gold.withValues(alpha: 0.26),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: ElevatedButton.icon(
                  onPressed: canSubmit ? () => _attemptUnlock() : null,
                  icon: pinState.isVerifying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF08130D),
                          ),
                        )
                      : const Icon(Icons.lock_open_rounded, size: 18),
                  label: Text(
                    pinState.isVerifying ? 'جاري التحقق...' : 'تأكيد وفتح القفل',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: const Color(0xFF08130D),
                    disabledBackgroundColor: Colors.transparent,
                    disabledForegroundColor:
                        const Color(0xFFCBB472).withValues(alpha: 0.42),
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ),

          if (!isWide) ...[
            const SizedBox(height: 12),
            _SignOutFooterButton(onPressed: _signOut),
          ],
        ],
      ),
    );
  }

  Widget _buildKeypad() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: _keypadBtn('1')),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('2')),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('3')),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(child: _keypadBtn('4')),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('5')),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('6')),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(child: _keypadBtn('7')),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('8')),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('9')),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  icon: Icons.close_rounded,
                  tooltip: 'مسح الكل',
                  onPressed: _onClear,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: _keypadBtn('0')),
              const SizedBox(width: 9),
              Expanded(
                child: _actionBtn(
                  icon: Icons.backspace_outlined,
                  tooltip: 'حذف رقم',
                  onPressed: _onBackspace,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _keypadBtn(String digit) {
    final pinState = ref.watch(pinLockProvider);
    final disabled = pinState.isCoolingDown || pinState.isVerifying;

    return _KeyTile(
      disabled: disabled,
      onTap: () => _onDigitPressed(digit),
      child: Text(
        digit,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: disabled
              ? const Color(0xFFFAF6EC).withValues(alpha: 0.4)
              : const Color(0xFFFAF6EC),
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    final pinState = ref.watch(pinLockProvider);
    final disabled = pinState.isCoolingDown || pinState.isVerifying;

    return Semantics(
      label: tooltip,
      button: true,
      child: _KeyTile(
        disabled: disabled,
        onTap: onPressed,
        child: Icon(
          icon,
          color: disabled
              ? const Color(0xFFE0C67A).withValues(alpha: 0.35)
              : const Color(0xFFE0C67A),
          size: 19,
        ),
      ),
    );
  }
}

class _BrandSanctuaryPane extends StatelessWidget {
  final bool isWide;
  final VoidCallback onSignOut;

  const _BrandSanctuaryPane({
    required this.isWide,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(0xC7184832),
            Color(0xEB0C2218),
            Color(0xFA08140E),
          ],
          stops: [0.0, 0.58, 1.0],
        ),
        border: Border(
          bottom: isWide
              ? BorderSide.none
              : BorderSide(color: AppColors.gold.withValues(alpha: 0.24)),
          left: isWide
              ? BorderSide(color: AppColors.gold.withValues(alpha: 0.24))
              : BorderSide.none,
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            bottom: -14,
            end: -10,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.06,
                child: Image.asset(
                  'assets/images/Untitled-1.png',
                  height: isWide ? 118 : 88,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 24 : 20,
              vertical: isWide ? 24 : 18,
            ),
            child: Column(
              mainAxisAlignment:
                  isWide ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Top Shield Pill
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF103223),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          size: 14,
                          color: AppColors.success,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'حماية الجلسة النشطة',
                          style: TextStyle(
                            color: Color(0xFFE6C86E),
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SizedBox(height: isWide ? 18 : 14),

                // Crest with Golden Halo + Title
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xE01C543B),
                            Color(0xF50A1A12),
                          ],
                        ),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withValues(alpha: 0.22),
                            blurRadius: 24,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/images/Untitled-1.png',
                        height: isWide ? 56 : 46,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'مركز تاج للتعويضات السنية',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFAF6EC),
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'الشاشة مقفلة مؤقتاً لحماية خصوصية بيانات المركز ومتدربيه',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: const Color(0xFFCBB472).withValues(alpha: 0.9),
                        fontFamily: 'Cairo',
                        height: 1.4,
                      ),
                    ),
                  ],
                ),

                if (isWide) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: AppColors.gold.withValues(alpha: 0.16),
                        ),
                      ),
                    ),
                    child: _SignOutFooterButton(onPressed: onSignOut),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SignOutFooterButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _SignOutFooterButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(
          Icons.logout_rounded,
          size: 14,
          color: const Color(0xFFCBB472).withValues(alpha: 0.85),
        ),
        label: Text(
          'نسيت رمز PIN؟ تسجيل الخروج',
          style: TextStyle(
            color: const Color(0xFFCBB472).withValues(alpha: 0.85),
            fontSize: 11.5,
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _KeyTile extends StatelessWidget {
  final bool disabled;
  final VoidCallback onTap;
  final Widget child;

  const _KeyTile({
    required this.disabled,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: disabled
              ? [
                  const Color(0xFF102A1E).withValues(alpha: 0.45),
                  const Color(0xFF0A1812).withValues(alpha: 0.6),
                ]
              : const [
                  Color(0x8C184832),
                  Color(0xE00C1F17),
                ],
        ),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: disabled ? 0.14 : 0.34),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          splashColor: AppColors.gold.withValues(alpha: 0.2),
          hoverColor: AppColors.gold.withValues(alpha: 0.1),
          onTap: disabled ? null : onTap,
          child: Center(child: child),
        ),
      ),
    );
  }
}
