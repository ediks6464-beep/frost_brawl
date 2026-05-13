import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/frost_brawl_game.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FrostBrawlApp());
}

class FrostBrawlApp extends StatelessWidget {
  const FrostBrawlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2B8CFF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const GameShell(),
    );
  }
}

class GameShell extends StatefulWidget {
  const GameShell({super.key});

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell> {
  late final FrostBrawlGame game;
  final FocusNode focusNode = FocusNode(debugLabel: 'game_keyboard');
  final Set<LogicalKeyboardKey> pressedKeys = <LogicalKeyboardKey>{};

  @override
  void initState() {
    super.initState();
    game = FrostBrawlGame();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    focusNode.dispose();
    super.dispose();
  }

  void updateKeyboardMovement() {
    final left = pressedKeys.contains(LogicalKeyboardKey.arrowLeft) ||
        pressedKeys.contains(LogicalKeyboardKey.keyA);
    final right = pressedKeys.contains(LogicalKeyboardKey.arrowRight) ||
        pressedKeys.contains(LogicalKeyboardKey.keyD);
    final up = pressedKeys.contains(LogicalKeyboardKey.arrowUp) ||
        pressedKeys.contains(LogicalKeyboardKey.keyW);
    final down = pressedKeys.contains(LogicalKeyboardKey.arrowDown) ||
        pressedKeys.contains(LogicalKeyboardKey.keyS);

    final dx = (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0);
    final dy = (down ? 1.0 : 0.0) - (up ? 1.0 : 0.0);

    if (dx == 0 && dy == 0) {
      game.stopButtonMovement();
    } else {
      game.setMoveDirection(dx, dy);
    }
  }

  void handleKeyEvent(KeyEvent event) {
    focusNode.requestFocus();
    final key = event.logicalKey;
    final isThrowKey = key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.keyJ;
    final isGuardKey = key == LogicalKeyboardKey.keyQ ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight;

    if (event is KeyDownEvent) {
      pressedKeys.add(key);
      if (isThrowKey) {
        game.beginButtonThrow();
      }
      if (isGuardKey) {
        game.startGuard();
      }
      if (key == LogicalKeyboardKey.shiftLeft ||
          key == LogicalKeyboardKey.shiftRight ||
          key == LogicalKeyboardKey.keyE) {
        game.useAbility();
      }
      updateKeyboardMovement();
    }

    if (event is KeyUpEvent) {
      pressedKeys.remove(key);
      if (isThrowKey) {
        game.releaseButtonThrow();
      }
      if (isGuardKey) {
        game.stopGuard();
      }
      updateKeyboardMovement();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => focusNode.requestFocus(),
        child: KeyboardListener(
          focusNode: focusNode,
          autofocus: true,
          onKeyEvent: handleKeyEvent,
          child: GameWidget<FrostBrawlGame>(
            game: game,
            overlayBuilderMap: {
              'start': (context, game) => StartOverlay(
                    game: game,
                    onFocusGame: focusNode.requestFocus,
                  ),
              'hud': (context, game) => HudOverlay(game: game),
              'upgrade': (context, game) => UpgradeOverlay(
                    game: game,
                    onFocusGame: focusNode.requestFocus,
                  ),
              'gameOver': (context, game) => GameOverOverlay(
                    game: game,
                    onFocusGame: focusNode.requestFocus,
                  ),
            },
            initialActiveOverlays: const ['start'],
          ),
        ),
      ),
    );
  }
}

class StartOverlay extends StatelessWidget {
  const StartOverlay({
    super.key,
    required this.game,
    required this.onFocusGame,
  });

  final FrostBrawlGame game;
  final VoidCallback onFocusGame;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.35),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 430),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xEE112233),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'FROST BRAWL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 31,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ValueListenableBuilder<int>(
                        valueListenable: game.bestScoreNotifier,
                        builder: (context, value, _) {
                          return _MenuStat(title: 'Рекорд', value: '$value');
                        },
                      ),
                      const SizedBox(width: 10),
                      ValueListenableBuilder<int>(
                        valueListenable: game.coinsNotifier,
                        builder: (context, value, _) {
                          return _MenuStat(title: 'Монеты', value: '$value');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Мобильная снежковая арена с разными бойцами и бросками с замахом.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Монеты позже пойдут на новые шапки, шарфы и бойцов.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<int>(
                    valueListenable: game.fighterIndexNotifier,
                    builder: (context, selected, _) {
                      return Column(
                        children: [
                          for (var i = 0; i < fighters.length; i++)
                            _FighterButton(
                              spec: fighters[i],
                              selected: selected == i,
                              onTap: () => game.selectFighter(i),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Левая часть экрана: движение.\nПравая часть: замах и бросок.\nКнопка СПЕЦ включает прием бойца. Волны становятся опаснее.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        onFocusGame();
                        game.startGame();
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Играть',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuStat extends StatelessWidget {
  const _MenuStat({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white60, fontSize: 11),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _FighterButton extends StatelessWidget {
  const _FighterButton({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final FighterSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? Colors.white.withOpacity(0.16) : Colors.white10,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: spec.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white70, width: 2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        spec.description,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle, color: Color(0xFF8FE7FF)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game});

  final FrostBrawlGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: game.scoreNotifier,
                    builder: (context, value, _) {
                      return _HudPill(title: 'Очки', value: '$value');
                    },
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<int>(
                    valueListenable: game.comboNotifier,
                    builder: (context, value, _) {
                      return _HudPill(title: 'Комбо', value: 'x$value');
                    },
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                  ValueListenableBuilder<int>(
                    valueListenable: game.hpNotifier,
                    builder: (context, value, _) {
                      return _HudPill(title: 'HP', value: '$value');
                    },
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<int>(
                    valueListenable: game.waveNotifier,
                    builder: (context, value, _) {
                      return _HudPill(title: 'Волна', value: '$value');
                    },
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<int>(
                    valueListenable: game.enemiesLeftNotifier,
                    builder: (context, value, _) {
                      return _HudPill(title: 'Враги', value: '$value');
                    },
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<String>(
                    valueListenable: game.fighterNameNotifier,
                    builder: (context, value, _) {
                          return _HudPill(title: 'Боец', value: value);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 18,
            bottom: 20,
            child: _MovePad(game: game),
          ),
          Positioned(
            right: 106,
            bottom: 28,
            child: ValueListenableBuilder<int>(
              valueListenable: game.scoreNotifier,
              builder: (context, _, __) {
                return _ThrowButton(game: game);
              },
            ),
          ),
          Positioned(
            right: 106,
            bottom: 106,
            child: _GuardButton(game: game),
          ),
          Positioned(
            right: 18,
            bottom: 20,
            child: ValueListenableBuilder<int>(
              valueListenable: game.abilitySecondsNotifier,
              builder: (context, seconds, _) {
                final ready = seconds == 0;
                return _RoundActionButton(
                  label: ready ? 'СПЕЦ' : '$seconds',
                  color: ready
                      ? const Color(0xFF8FE7FF).withOpacity(0.92)
                      : Colors.black.withOpacity(0.38),
                  textColor: ready ? const Color(0xFF102030) : Colors.white,
                  onTap: ready ? game.useAbility : null,
                  size: 76,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MovePad extends StatelessWidget {
  const _MovePad({required this.game});

  final FrostBrawlGame game;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 132,
      height: 132,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _MoveButton(
            icon: Icons.keyboard_arrow_up,
            alignment: Alignment.topCenter,
            onDown: () => game.setMoveDirection(0, -1),
            onUp: game.stopButtonMovement,
          ),
          _MoveButton(
            icon: Icons.keyboard_arrow_down,
            alignment: Alignment.bottomCenter,
            onDown: () => game.setMoveDirection(0, 1),
            onUp: game.stopButtonMovement,
          ),
          _MoveButton(
            icon: Icons.keyboard_arrow_left,
            alignment: Alignment.centerLeft,
            onDown: () => game.setMoveDirection(-1, 0),
            onUp: game.stopButtonMovement,
          ),
          _MoveButton(
            icon: Icons.keyboard_arrow_right,
            alignment: Alignment.centerRight,
            onDown: () => game.setMoveDirection(1, 0),
            onUp: game.stopButtonMovement,
          ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.22),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoveButton extends StatelessWidget {
  const _MoveButton({
    required this.icon,
    required this.alignment,
    required this.onDown,
    required this.onUp,
  });

  final IconData icon;
  final Alignment alignment;
  final VoidCallback onDown;
  final VoidCallback onUp;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: GestureDetector(
        onTapDown: (_) => onDown(),
        onTapUp: (_) => onUp(),
        onTapCancel: onUp,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.42),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white30, width: 2),
          ),
          child: Icon(icon, color: Colors.white, size: 32),
        ),
      ),
    );
  }
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
    required this.size,
  });

  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: onTap == null
              ? null
              : [
                  BoxShadow(
                    color: color.withOpacity(0.32),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
        ),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w900,
              fontSize: label.length > 4 ? 12 : 22,
            ),
          ),
        ),
      ),
    );
  }
}

class UpgradeOverlay extends StatelessWidget {
  const UpgradeOverlay({
    super.key,
    required this.game,
    required this.onFocusGame,
  });

  final FrostBrawlGame game;
  final VoidCallback onFocusGame;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.58),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 430),
          margin: const EdgeInsets.all(18),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xEE112233),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Волна пройдена',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Выбери усиление перед следующей волной.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 14),
              ),
              const SizedBox(height: 16),
              _UpgradeCard(
                title: '+1 максимум HP',
                subtitle: 'Сразу лечит на 2 HP, но не выше нового максимума.',
                color: const Color(0xFFFF7A90),
                onTap: () {
                  onFocusGame();
                  game.applyUpgrade(UpgradeType.maxHp);
                },
              ),
              _UpgradeCard(
                title: 'Сильнее бросок',
                subtitle: 'Снежки летят мощнее и чаще пробивают броню.',
                color: const Color(0xFF8FE7FF),
                onTap: () {
                  onFocusGame();
                  game.applyUpgrade(UpgradeType.throwPower);
                },
              ),
              _UpgradeCard(
                title: 'Быстрее перезарядка',
                subtitle: 'Меньше пауза между бросками.',
                color: const Color(0xFFFFD166),
                onTap: () {
                  onFocusGame();
                  game.applyUpgrade(UpgradeType.cooldown);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpgradeCard extends StatelessWidget {
  const _UpgradeCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white70, width: 2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThrowButton extends StatefulWidget {
  const _ThrowButton({required this.game});

  final FrostBrawlGame game;

  @override
  State<_ThrowButton> createState() => _ThrowButtonState();
}

class _ThrowButtonState extends State<_ThrowButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ticker,
      builder: (context, _) {
        final charge = widget.game.throwButtonCharge;
        return GestureDetector(
          onTapDown: (_) => widget.game.beginButtonThrow(),
          onTapUp: (_) => widget.game.releaseButtonThrow(),
          onTapCancel: widget.game.releaseButtonThrow,
          child: CustomPaint(
            painter: _ChargeRingPainter(charge: charge),
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withOpacity(0.28 + charge * 0.30),
                    blurRadius: 16 + charge * 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  charge > 0.85 ? 'СИЛЬНО' : 'БРОСОК',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF102030),
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GuardButton extends StatelessWidget {
  const _GuardButton({required this.game});

  final FrostBrawlGame game;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => game.startGuard(),
      onTapUp: (_) => game.stopGuard(),
      onTapCancel: game.stopGuard,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: const Color(0xFF102030).withOpacity(0.78),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFEAF9FF), width: 3),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8FE7FF).withOpacity(0.22),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Center(
          child: Text(
            'ЗАЩ',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChargeRingPainter extends CustomPainter {
  const _ChargeRingPainter({required this.charge});

  final double charge;

  @override
  void paint(Canvas canvas, Size size) {
    if (charge <= 0) return;

    final rect = Offset.zero & size;
    canvas.drawArc(
      rect.deflate(3),
      -math.pi / 2,
      math.pi * 2 * charge,
      false,
      Paint()
        ..color = const Color(0xFFFFD166)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ChargeRingPainter oldDelegate) {
    return oldDelegate.charge != charge;
  }
}

class _HudPill extends StatelessWidget {
  const _HudPill({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.34),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({
    super.key,
    required this.game,
    required this.onFocusGame,
  });

  final FrostBrawlGame game;
  final VoidCallback onFocusGame;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.55),
      child: Center(
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xEE271A1A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Поражение',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(
                valueListenable: game.scoreNotifier,
                builder: (context, value, _) {
                  return Text(
                    'Твой счет: $value',
                    style: const TextStyle(color: Colors.white70, fontSize: 18),
                  );
                },
              ),
              const SizedBox(height: 10),
              ValueListenableBuilder<int>(
                valueListenable: game.bestScoreNotifier,
                builder: (context, value, _) {
                  return Text(
                    'Рекорд: $value',
                    style: const TextStyle(color: Colors.white60, fontSize: 15),
                  );
                },
              ),
              const SizedBox(height: 6),
              ValueListenableBuilder<int>(
                valueListenable: game.earnedCoinsNotifier,
                builder: (context, value, _) {
                  return Text(
                    '+$value монет',
                    style: const TextStyle(
                      color: Color(0xFFFFD166),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
              ValueListenableBuilder<int>(
                valueListenable: game.coinsNotifier,
                builder: (context, value, _) {
                  return Text(
                    'Всего монет: $value',
                    style: const TextStyle(color: Colors.white60, fontSize: 14),
                  );
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    onFocusGame();
                    game.restartGame();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Сыграть снова'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
