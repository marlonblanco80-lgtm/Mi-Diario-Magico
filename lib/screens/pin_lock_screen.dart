import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/diary_provider.dart';

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen>
    with TickerProviderStateMixin {
  String _enteredPin = '';
  String _setupPin = '';
  bool _isSetupMode = false;
  bool _showError = false;
  String _errorMessage = '';
  Timer? _lockoutTimer;
  Duration _remainingLockout = Duration.zero;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  bool _biometricAttempted = false;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 4).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );
    _checkLockout();
  }

  void _checkLockout() {
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    if (provider.isLockedOut) {
      _remainingLockout = provider.lockTimeRemaining ?? Duration.zero;
      _startLockoutTimer();
    }
  }

  void _startLockoutTimer() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _remainingLockout = _remainingLockout - const Duration(seconds: 1);
        if (_remainingLockout.inSeconds <= 0) {
          _remainingLockout = Duration.zero;
          timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _shakeController.dispose();
    super.dispose();
  }

  void _onDigitPressed(String digit) {
    if (_isSetupMode) {
      if (_setupPin.length < 6) {
        setState(() {
          _setupPin += digit;
          _showError = false;
        });
      }
      return;
    }
    if (_enteredPin.length < 6) {
      setState(() {
        _enteredPin += digit;
        _showError = false;
      });
      if (_enteredPin.length >= 4) {
        _verifyPin();
      }
    }
  }

  void _onDeletePressed() {
    if (_isSetupMode) {
      if (_setupPin.isNotEmpty) {
        setState(() => _setupPin = _setupPin.substring(0, _setupPin.length - 1));
      }
      return;
    }
    if (_enteredPin.isNotEmpty) {
      setState(() => _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1));
    }
  }

  void _verifyPin() {
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    if (provider.isLockedOut) return;

    if (provider.verifyPin(_enteredPin)) {
      HapticFeedback.lightImpact();
      setState(() => _enteredPin = '');
    } else {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0);
      setState(() {
        _showError = true;
        _errorMessage = provider.isLockedOut
            ? 'Demasiados intentos. Espera 5 minutos.'
            : 'PIN incorrecto';
        _enteredPin = '';
      });
    }
  }

  Future<void> _tryBiometric() async {
    if (_biometricAttempted) return;
    _biometricAttempted = true;
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    final error = await provider.authenticateBiometrically();
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
    if (mounted) {
      setState(() => _biometricAttempted = false);
    }
  }

  void _startSetup() {
    setState(() {
      _isSetupMode = true;
      _setupPin = '';
      _showError = false;
    });
  }

  void _confirmSetupStep() {
    if (_setupPin.length < 4) {
      setState(() {
        _showError = true;
        _errorMessage = 'El PIN debe tener al menos 4 dígitos';
      });
      return;
    }
    setState(() {
      _showError = false;
      _isSetupMode = false;
    });
    _showConfirmDialog();
  }

  void _showConfirmDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PinConfirmDialog(
        expectedPin: _setupPin,
        onConfirmed: () async {
          final provider = Provider.of<DiaryProvider>(context, listen: false);
          await provider.setPin(_setupPin);
          if (context.mounted) Navigator.pop(context);
        },
        onCancel: () {
          Navigator.pop(context);
          setState(() {
            _isSetupMode = false;
            _setupPin = '';
            _showError = false;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DiaryProvider>(context);
    final theme = Theme.of(context);
    final isLockedOut = provider.isLockedOut;

    if (!provider.hasPin && !_isSetupMode) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('🔒', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 24),
                Text(
                  'Protege tu diario',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Configura un PIN para mantener tus entradas seguras',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withAlpha(150),
                  ),
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: _startSetup,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Configurar PIN'),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    final p = Provider.of<DiaryProvider>(context, listen: false);
                    p.setPin('');
                  },
                  child: const Text('Quizás después'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Text(
              'Mi Diario Mágico',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFamily: 'Oswald',
              ),
            ),
            const SizedBox(height: 8),
            if (_isSetupMode) ...[
              Text(
                'Configura tu PIN',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Ingresa un PIN de 4 a 6 dígitos',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withAlpha(150),
                ),
              ),
            ] else ...[
              Text(
                isLockedOut ? 'Bloqueado temporalmente' : 'Ingresa tu PIN',
                style: theme.textTheme.titleMedium,
              ),
            ],
            const SizedBox(height: 32),
            AnimatedBuilder(
              animation: _shakeAnimation,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(_shakeAnimation.value, 0),
                  child: child,
                );
              },
              child: _PinDots(
                length: _isSetupMode ? _setupPin.length : _enteredPin.length,
                maxLength: 6,
                hasError: _showError,
              ),
            ),
            if (_showError) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            if (isLockedOut) ...[
              const SizedBox(height: 12),
              Text(
                'Espera ${_remainingLockout.inMinutes}:${(_remainingLockout.inSeconds % 60).toString().padLeft(2, '0')}',
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
            const SizedBox(height: 32),
            if (_isSetupMode && _setupPin.length >= 4)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: FilledButton(
                  onPressed: _confirmSetupStep,
                  child: const Text('Confirmar PIN'),
                ),
              ),
            if (!_isSetupMode && !isLockedOut)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: IconButton(
                  icon: const Icon(Icons.fingerprint, size: 36),
                  onPressed: _tryBiometric,
                  tooltip: 'Huella digital / Face ID',
                  style: IconButton.styleFrom(
                    backgroundColor:
                        theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    padding: const EdgeInsets.all(16),
                  ),
                ),
              ),
            const Spacer(),
            _Numpad(
              onDigitPressed: _onDigitPressed,
              onDeletePressed: _onDeletePressed,
              isLockedOut: isLockedOut,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  final int length;
  final int maxLength;
  final bool hasError;

  const _PinDots({
    required this.length,
    required this.maxLength,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(maxLength, (index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 6),
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hasError
                ? Theme.of(context).colorScheme.error
                : index < length
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withAlpha(50),
          ),
        );
      }),
    );
  }
}

class _Numpad extends StatelessWidget {
  final void Function(String digit) onDigitPressed;
  final VoidCallback onDeletePressed;
  final bool isLockedOut;

  const _Numpad({
    required this.onDigitPressed,
    required this.onDeletePressed,
    required this.isLockedOut,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          _NumpadRow(
            digits: ['1', '2', '3'],
            onDigitPressed: onDigitPressed,
            isLockedOut: isLockedOut,
          ),
          _NumpadRow(
            digits: ['4', '5', '6'],
            onDigitPressed: onDigitPressed,
            isLockedOut: isLockedOut,
          ),
          _NumpadRow(
            digits: ['7', '8', '9'],
            onDigitPressed: onDigitPressed,
            isLockedOut: isLockedOut,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 72),
              _NumpadButton(
                label: '0',
                onPressed:
                    isLockedOut ? null : () => onDigitPressed('0'),
              ),
              SizedBox(
                width: 72,
                height: 72,
                child: IconButton(
                  icon: const Icon(Icons.backspace_outlined),
                  onPressed: isLockedOut ? null : onDeletePressed,
                  iconSize: 28,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NumpadRow extends StatelessWidget {
  final List<String> digits;
  final void Function(String digit) onDigitPressed;
  final bool isLockedOut;

  const _NumpadRow({
    required this.digits,
    required this.onDigitPressed,
    required this.isLockedOut,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: digits.map((d) {
        return _NumpadButton(
          label: d,
          onPressed: isLockedOut ? null : () => onDigitPressed(d),
        );
      }).toList(),
    );
  }
}

class _NumpadButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const _NumpadButton({
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          shape: const CircleBorder(),
          textStyle: const TextStyle(fontSize: 28),
        ),
        child: Text(label),
      ),
    );
  }
}

class _PinConfirmDialog extends StatefulWidget {
  final String expectedPin;
  final VoidCallback onConfirmed;
  final VoidCallback onCancel;

  const _PinConfirmDialog({
    required this.expectedPin,
    required this.onConfirmed,
    required this.onCancel,
  });

  @override
  State<_PinConfirmDialog> createState() => _PinConfirmDialogState();
}

class _PinConfirmDialogState extends State<_PinConfirmDialog> {
  String _confirmPin = '';
  bool _showError = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Confirma tu PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Vuelve a ingresar tu PIN para confirmarlo'),
          const SizedBox(height: 24),
          _PinDots(
            length: _confirmPin.length,
            maxLength: 6,
            hasError: _showError,
          ),
          if (_showError) ...[
            const SizedBox(height: 8),
            Text(
              'Los PIN no coinciden',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          _Numpad(
            onDigitPressed: (digit) {
              if (_confirmPin.length < 6) {
                setState(() {
                  _confirmPin += digit;
                  _showError = false;
                });
                if (_confirmPin.length >= 4) {
                  if (_confirmPin == widget.expectedPin) {
                    widget.onConfirmed();
                  } else {
                    HapticFeedback.heavyImpact();
                    setState(() {
                      _showError = true;
                      _confirmPin = '';
                    });
                  }
                }
              }
            },
            onDeletePressed: () {
              if (_confirmPin.isNotEmpty) {
                setState(() =>
                    _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1));
              }
            },
            isLockedOut: false,
          ),
        ],
      ),
    );
  }
}
