import 'dart:async';
import 'dart:math' as math;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

const List<FighterSpec> fighters = [
  FighterSpec(
    name: 'Лиса',
    description: 'Быстрая, часто бросает. Спецприем: рывок.',
    color: Color(0xFF2B8CFF),
    scarfColor: Color(0xFFFFD166),
    speed: 420,
    hp: 4,
    cooldown: 0.42,
    throwSpeed: 850,
    throwRadius: 15,
  ),
  FighterSpec(
    name: 'Медведь',
    description: 'Крепкий и тяжелый. Спецприем: снежный щит.',
    color: Color(0xFF7157D9),
    scarfColor: Color(0xFFFF7A90),
    speed: 310,
    hp: 7,
    cooldown: 0.72,
    throwSpeed: 760,
    throwRadius: 21,
  ),
  FighterSpec(
    name: 'Сокол',
    description: 'Точный дальний бросок. Спецприем: усиленный снежок.',
    color: Color(0xFF00A884),
    scarfColor: Color(0xFFEAF9FF),
    speed: 370,
    hp: 5,
    cooldown: 0.58,
    throwSpeed: 980,
    throwRadius: 14,
  ),
];

class FighterSpec {
  const FighterSpec({
    required this.name,
    required this.description,
    required this.color,
    required this.scarfColor,
    required this.speed,
    required this.hp,
    required this.cooldown,
    required this.throwSpeed,
    required this.throwRadius,
  });

  final String name;
  final String description;
  final Color color;
  final Color scarfColor;
  final double speed;
  final int hp;
  final double cooldown;
  final double throwSpeed;
  final double throwRadius;
}

enum EnemyType {
  runner,
  thrower,
  bruiser,
  boss,
}

enum PickupType {
  cocoa,
  boots,
  iceCore,
}

enum YardPropType {
  pine,
  lantern,
}

enum BarricadeType {
  cabin,
  fence,
  crate,
}

enum UpgradeType {
  maxHp,
  throwPower,
  cooldown,
}

class FrostBrawlGame extends FlameGame
    with HasCollisionDetection, TapCallbacks, DragCallbacks {
  final ValueNotifier<int> scoreNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> hpNotifier = ValueNotifier<int>(fighters.first.hp);
  final ValueNotifier<int> fighterIndexNotifier = ValueNotifier<int>(0);
  final ValueNotifier<String> fighterNameNotifier =
      ValueNotifier<String>(fighters.first.name);
  final ValueNotifier<int> abilitySecondsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> waveNotifier = ValueNotifier<int>(1);
  final ValueNotifier<int> comboNotifier = ValueNotifier<int>(1);
  final ValueNotifier<int> enemiesLeftNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> bestScoreNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> coinsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> earnedCoinsNotifier = ValueNotifier<int>(0);

  final math.Random random = math.Random();

  late Player player;
  late RectangleComponent iceField;
  late RectangleComponent arenaMarking;

  bool started = false;
  bool gameOver = false;

  double enemySpawnTimer = 0;
  double enemySpawnInterval = 1.25;
  double waveBreakTimer = 0;
  double roundTime = 0;
  int wave = 1;
  int enemiesToSpawn = 0;
  int enemiesAlive = 0;
  bool bossActive = false;
  double bossTimer = 0;
  double pickupTimer = 0;
  double stormTimer = 0;
  double stormCooldown = 18;
  double abilityCooldown = 0;
  double shieldTimer = 0;
  double focusShotTimer = 0;
  double speedBoostTimer = 0;
  double powerBoostTimer = 0;
  double comboTimer = 0;
  double buttonThrowCharge = 0;
  double playerInvulnerabilityTimer = 0;
  bool buttonThrowCharging = false;
  bool guarding = false;
  int combo = 1;
  int bestScore = 0;
  int coins = 0;
  int earnedCoins = 0;
  int maxHpBonus = 0;
  double throwPowerBonus = 0;
  double cooldownMultiplier = 1.0;
  bool choosingUpgrade = false;

  Vector2 worldSize = Vector2(390, 780);
  Vector2 moveVector = Vector2.zero();
  Vector2? aimStart;
  Vector2? aimCurrent;
  bool movementDragActive = false;
  bool aimDragActive = false;

  FighterSpec get selectedFighter => fighters[fighterIndexNotifier.value];

  double get aimCharge {
    final start = aimStart;
    final current = aimCurrent;
    if (start == null || current == null) return 0;
    return ((current - start).length / 115).clamp(0.0, 1.0).toDouble();
  }

  double get throwButtonCharge => buttonThrowCharging ? buttonThrowCharge : 0;

  @override
  Color backgroundColor() => const Color(0xFFBDEBFF);

  @override
  FutureOr<void> onLoad() {
    camera.viewfinder.anchor = Anchor.topLeft;

    iceField = RectangleComponent(
      position: Vector2.zero(),
      size: worldSize,
      paint: Paint()..color = const Color(0xFFBDEBFF),
    );
    add(iceField);

    arenaMarking = RectangleComponent(
      position: Vector2.all(18),
      size: Vector2(worldSize.x - 36, worldSize.y - 36),
      paint: Paint()..color = const Color(0x22FFFFFF),
    );
    add(arenaMarking);
    addWinterYard();
    add(ControlHint());
    add(StormOverlay());
    addArenaCover();

    for (var i = 0; i < 90; i++) {
      add(
        SnowParticle(
          position: Vector2(
            random.nextDouble() * worldSize.x,
            random.nextDouble() * worldSize.y,
          ),
          radius: random.nextDouble() * 2.5 + 0.8,
          speed: random.nextDouble() * 45 + 18,
          sway: random.nextDouble() * 18 + 6,
        ),
      );
    }

    player = Player(
      spec: selectedFighter,
      position: Vector2(worldSize.x / 2, worldSize.y - 120),
    );
    add(player);
  }

  void addArenaCover() {
    final coverSpecs = [
      (Vector2(worldSize.x * 0.22, worldSize.y * 0.34), Vector2(88, 34)),
      (Vector2(worldSize.x * 0.72, worldSize.y * 0.42), Vector2(96, 36)),
      (Vector2(worldSize.x * 0.48, worldSize.y * 0.60), Vector2(112, 38)),
    ];

    for (final cover in coverSpecs) {
      add(SnowMound(position: cover.$1, size: cover.$2));
    }

    add(
      Barricade(
        position: Vector2(worldSize.x * 0.25, worldSize.y * 0.50),
        size: Vector2(76, 64),
        type: BarricadeType.cabin,
      ),
    );
    add(
      Barricade(
        position: Vector2(worldSize.x * 0.76, worldSize.y * 0.62),
        size: Vector2(86, 58),
        type: BarricadeType.cabin,
      ),
    );
    add(
      Barricade(
        position: Vector2(worldSize.x * 0.50, worldSize.y * 0.26),
        size: Vector2(118, 28),
        type: BarricadeType.fence,
      ),
    );
    add(
      Barricade(
        position: Vector2(worldSize.x * 0.30, worldSize.y * 0.73),
        size: Vector2(68, 36),
        type: BarricadeType.crate,
      ),
    );
  }

  void addWinterYard() {
    add(YardProp(position: Vector2(worldSize.x * 0.13, 92), type: YardPropType.pine));
    add(YardProp(position: Vector2(worldSize.x * 0.87, 118), type: YardPropType.pine));
    add(YardProp(position: Vector2(worldSize.x * 0.18, worldSize.y - 78), type: YardPropType.lantern));
    add(YardProp(position: Vector2(worldSize.x * 0.82, worldSize.y - 72), type: YardPropType.lantern));
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x <= 0 || size.y <= 0) return;

    worldSize = size.clone();
    if (isLoaded) {
      iceField.size = worldSize;
      arenaMarking
        ..position = Vector2.all(18)
        ..size = Vector2(
          math.max(0.0, worldSize.x - 36),
          math.max(0.0, worldSize.y - 36),
        );
      player.position.x =
          player.position.x.clamp(44.0, worldSize.x - 44).toDouble();
      player.position.y =
          player.position.y.clamp(92.0, worldSize.y - 44).toDouble();
    }
  }

  void selectFighter(int index) {
    fighterIndexNotifier.value =
        math.max(0, math.min(index, fighters.length - 1));
    fighterNameNotifier.value = selectedFighter.name;
    if (isLoaded) {
      player.applySpec(selectedFighter);
      hpNotifier.value = selectedFighter.hp;
    }
  }

  void startGame() {
    overlays.remove('start');
    overlays.add('hud');

    clearRoundObjects();
    player
      ..applySpec(selectedFighter)
      ..position = Vector2(worldSize.x / 2, worldSize.y - 120)
      ..velocity = Vector2.zero();

    started = true;
    gameOver = false;
    roundTime = 0;
    wave = 1;
    waveBreakTimer = 2.0;
    enemiesToSpawn = enemiesForWave(wave);
    enemiesAlive = 0;
    bossActive = false;
    bossTimer = 0;
    pickupTimer = 0;
    stormTimer = 0;
    stormCooldown = 16;
    abilityCooldown = 0;
    shieldTimer = 0;
    focusShotTimer = 0;
    speedBoostTimer = 0;
    powerBoostTimer = 0;
    comboTimer = 0;
    playerInvulnerabilityTimer = 0;
    buttonThrowCharge = 0;
    buttonThrowCharging = false;
    guarding = false;
    combo = 1;
    enemySpawnTimer = 0;
    enemySpawnInterval = 2.35;
    scoreNotifier.value = 0;
    earnedCoins = 0;
    earnedCoinsNotifier.value = 0;
    maxHpBonus = 0;
    throwPowerBonus = 0;
    cooldownMultiplier = 1.0;
    choosingUpgrade = false;
    hpNotifier.value = maxPlayerHp;
    abilitySecondsNotifier.value = 0;
    waveNotifier.value = 1;
    enemiesLeftNotifier.value = enemiesToSpawn;
    comboNotifier.value = 1;
  }

  int get maxPlayerHp => selectedFighter.hp + maxHpBonus;

  void restartGame() {
    overlays.remove('gameOver');
    startGame();
  }

  void clearRoundObjects() {
    children.whereType<Enemy>().toList().forEach((e) => e.removeFromParent());
    children
        .whereType<Snowball>()
        .toList()
        .forEach((s) => s.removeFromParent());
    children
        .whereType<HitBurst>()
        .toList()
        .forEach((h) => h.removeFromParent());
    children
        .whereType<AimGuide>()
        .toList()
        .forEach((g) => g.removeFromParent());
    children
        .whereType<Pickup>()
        .toList()
        .forEach((p) => p.removeFromParent());
  }

  void endGame() {
    if (gameOver) return;
    gameOver = true;
    started = false;
    if (scoreNotifier.value > bestScore) {
      bestScore = scoreNotifier.value;
      bestScoreNotifier.value = bestScore;
    }
    earnedCoins = math.max(1, scoreNotifier.value ~/ 40 + wave);
    coins += earnedCoins;
    earnedCoinsNotifier.value = earnedCoins;
    coinsNotifier.value = coins;
    moveVector = Vector2.zero();
    aimStart = null;
    aimCurrent = null;
    movementDragActive = false;
    aimDragActive = false;
    overlays.remove('hud');
    overlays.add('gameOver');
  }

  @override
  void update(double dt) {
    super.update(dt);

    if (!started || gameOver) return;

    roundTime += dt;
    if (buttonThrowCharging) {
      buttonThrowCharge = math.min(1.0, buttonThrowCharge + dt * 1.35);
    }
    player.targetVelocity = moveVector * player.spec.speed;
    if (guarding) {
      player.targetVelocity *= 0.45;
    }
    if (speedBoostTimer > 0) {
      player.targetVelocity *= 1.32;
    }

    updateWaveSpawning(dt);

    pickupTimer += dt;
    if (pickupTimer > (stormTimer > 0 ? 6.0 : 9.5)) {
      pickupTimer = 0;
      spawnPickup();
    }

    if (stormTimer > 0) {
      stormTimer = math.max(0, stormTimer - dt);
    } else {
      stormCooldown -= dt;
      if (roundTime > 20 && stormCooldown <= 0) {
        stormTimer = 7.0;
        stormCooldown = 24 + random.nextDouble() * 8;
        add(
          HitBurst(
            position: Vector2(worldSize.x / 2, worldSize.y * 0.22),
            color: Colors.white.withOpacity(0.85),
            count: 30,
            spread: 260,
          ),
        );
      }
    }

    abilityCooldown = math.max(0, abilityCooldown - dt);
    shieldTimer = math.max(0, shieldTimer - dt);
    focusShotTimer = math.max(0, focusShotTimer - dt);
    speedBoostTimer = math.max(0, speedBoostTimer - dt);
    powerBoostTimer = math.max(0, powerBoostTimer - dt);
    comboTimer = math.max(0, comboTimer - dt);
    playerInvulnerabilityTimer = math.max(0, playerInvulnerabilityTimer - dt);
    if (comboTimer <= 0 && combo != 1) {
      combo = 1;
      comboNotifier.value = combo;
    }

    final seconds = abilityCooldown.ceil();
    if (abilitySecondsNotifier.value != seconds) {
      abilitySecondsNotifier.value = seconds;
    }
  }

  void useAbility() {
    if (!started || gameOver || abilityCooldown > 0) return;

    abilityCooldown = 8;
    abilitySecondsNotifier.value = abilityCooldown.ceil();

    if (fighterIndexNotifier.value == 0) {
      final direction = moveVector.length > 0 ? moveVector.normalized() : player.lastAim;
      player.position += direction * 96;
      add(
        HitBurst(
          position: player.position.clone(),
          color: selectedFighter.color.withOpacity(0.78),
          count: 12,
          spread: 180,
        ),
      );
      return;
    }

    if (fighterIndexNotifier.value == 1) {
      shieldTimer = 2.8;
      add(
        HitBurst(
          position: player.position.clone(),
          color: const Color(0xFFEAF9FF),
          count: 18,
          spread: 120,
        ),
      );
      return;
    }

    focusShotTimer = 4.2;
    add(
      HitBurst(
        position: player.position.clone(),
        color: const Color(0xFF8FE7FF),
        count: 10,
        spread: 150,
      ),
    );
  }

  void setMoveDirection(double dx, double dy) {
    if (!started || gameOver) return;
    moveVector = Vector2(dx, dy);
    if (moveVector.length > 1) {
      moveVector.normalize();
    }
  }

  void stopButtonMovement() {
    moveVector = Vector2.zero();
  }

  void startGuard() {
    if (!started || gameOver) return;
    guarding = true;
  }

  void stopGuard() {
    guarding = false;
  }

  void beginButtonThrow() {
    if (!started || gameOver) return;
    if (buttonThrowCharging) return;
    buttonThrowCharging = true;
    buttonThrowCharge = 0.28;
  }

  void releaseButtonThrow() {
    if (!buttonThrowCharging) return;
    final charge = buttonThrowCharge.clamp(0.32, 1.0).toDouble();
    buttonThrowCharging = false;
    buttonThrowCharge = 0;
    quickThrow(charge);
  }

  void quickThrow([double charge = 0.82]) {
    if (!started || gameOver) return;

    final enemies = children.whereType<Enemy>().toList();
    Enemy? nearest;
    var nearestDistance = double.infinity;

    for (final enemy in enemies) {
      final distance = enemy.position.distanceTo(player.position);
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = enemy;
      }
    }

    final target = nearest == null
        ? player.position + player.lastAim * 180
        : nearest.position.clone();
    throwPlayerSnowball(target, charge);
  }

  void spawnEnemy() {
    final spawnSide = random.nextInt(3);
    late Vector2 spawnPos;

    if (spawnSide == 0) {
      spawnPos = Vector2(random.nextDouble() * worldSize.x, -48);
    } else if (spawnSide == 1) {
      spawnPos = Vector2(-48, random.nextDouble() * worldSize.y * 0.58 + 70);
    } else {
      spawnPos = Vector2(
        worldSize.x + 48,
        random.nextDouble() * worldSize.y * 0.58 + 70,
      );
    }

    final roll = random.nextDouble();
    EnemyType type = EnemyType.thrower;
    if (wave >= 4 && enemiesToSpawn == 1 && !bossActive) {
      type = EnemyType.boss;
      bossActive = true;
    } else {
    if (wave >= 3 && roll < 0.18) {
      type = EnemyType.runner;
    }
    if (wave >= 5 && roll > 0.76) {
      type = EnemyType.bruiser;
    }
    }

    enemiesToSpawn = math.max(0, enemiesToSpawn - 1);
    enemiesAlive += 1;
    enemiesLeftNotifier.value = enemiesToSpawn + enemiesAlive;
    add(Enemy(position: spawnPos, type: type, wave: wave));
  }

  int enemiesForWave(int wave) {
    return math.min(2 + wave, 10);
  }

  int maxEnemiesOnScreenForWave(int wave) {
    if (wave <= 2) return 2;
    if (wave <= 5) return 3;
    return 4;
  }

  void updateWaveSpawning(double dt) {
    if (choosingUpgrade) return;

    if (waveBreakTimer > 0) {
      waveBreakTimer -= dt;
      return;
    }

    if (enemiesToSpawn <= 0 && enemiesAlive <= 0) {
      if (wave > 0 && wave % 3 == 0) {
        choosingUpgrade = true;
        started = false;
        moveVector = Vector2.zero();
        overlays.remove('hud');
        overlays.add('upgrade');
        return;
      }

      wave += 1;
      waveNotifier.value = wave;
      enemiesToSpawn = enemiesForWave(wave);
      enemiesAlive = 0;
      enemiesLeftNotifier.value = enemiesToSpawn;
      enemySpawnTimer = 0;
      enemySpawnInterval = math.max(1.15, 2.15 - wave * 0.08);
      waveBreakTimer = 3.0;

      add(
        HitBurst(
          position: Vector2(worldSize.x / 2, worldSize.y * 0.22),
          color: const Color(0xFF8FE7FF).withOpacity(0.85),
          count: 22,
          spread: 230,
        ),
      );
      return;
    }

    if (enemiesToSpawn <= 0) return;
    if (enemiesAlive >= maxEnemiesOnScreenForWave(wave)) return;

    enemySpawnTimer += dt;
    final interval = stormTimer > 0
        ? math.max(0.85, enemySpawnInterval * 0.82)
        : enemySpawnInterval;

    if (enemySpawnTimer >= interval) {
      enemySpawnTimer = 0;
      spawnEnemy();
    }
  }

  void applyUpgrade(UpgradeType type) {
    if (!choosingUpgrade) return;

    if (type == UpgradeType.maxHp) {
      maxHpBonus += 1;
      hpNotifier.value = math.min(maxPlayerHp, hpNotifier.value + 2);
    } else if (type == UpgradeType.throwPower) {
      throwPowerBonus += 0.16;
    } else {
      cooldownMultiplier = math.max(0.72, cooldownMultiplier - 0.08);
    }

    choosingUpgrade = false;
    wave += 1;
    waveNotifier.value = wave;
    enemiesToSpawn = enemiesForWave(wave);
    enemiesAlive = 0;
    enemiesLeftNotifier.value = enemiesToSpawn;
    enemySpawnTimer = 0;
    enemySpawnInterval = math.max(1.15, 2.15 - wave * 0.08);
    waveBreakTimer = 2.0;
    started = true;
    overlays.remove('upgrade');
    overlays.add('hud');
  }

  void spawnPickup() {
    final roll = random.nextDouble();
    final type = roll < 0.34
        ? PickupType.cocoa
        : roll < 0.67
            ? PickupType.boots
            : PickupType.iceCore;

    add(
      Pickup(
        type: type,
        position: Vector2(
          44 + random.nextDouble() * math.max(1.0, worldSize.x - 88),
          120 + random.nextDouble() * math.max(1.0, worldSize.y - 220),
        ),
      ),
    );
  }

  void collectPickup(Pickup pickup) {
    if (pickup.type == PickupType.cocoa) {
      hpNotifier.value = math.min(maxPlayerHp, hpNotifier.value + 1);
    } else if (pickup.type == PickupType.boots) {
      speedBoostTimer = 5.5;
    } else {
      powerBoostTimer = 6.0;
    }

    add(
      HitBurst(
        position: pickup.position.clone(),
        color: pickup.glowColor,
        count: 14,
        spread: 160,
      ),
    );
    pickup.removeFromParent();
  }

  void throwPlayerSnowball(Vector2 target, double charge) {
    if (!started || gameOver || player.fireCooldown > 0) return;

    final direction = target - player.position;
    if (direction.length < 6) return;

    final focusActive = focusShotTimer > 0 || powerBoostTimer > 0;
    final power = focusActive ? 1.0 : charge.clamp(0.35, 1.0).toDouble();
    if (focusShotTimer > 0) {
      focusShotTimer = 0;
    }
    direction.normalize();
    player.fireCooldown = player.spec.cooldown * cooldownMultiplier;
    player.lastAim = direction.clone();

    add(
      Snowball(
        position: player.position + direction * 32,
        velocity: direction *
            player.spec.throwSpeed *
            (0.72 + power * 0.38) *
            (focusActive ? 1.22 : 1.0) *
            (1.0 + throwPowerBonus * 0.35),
        radius: player.spec.throwRadius * (0.82 + power * 0.26) +
            (focusActive ? 4 : 0) +
            throwPowerBonus * 3,
        fromPlayer: true,
        damage: focusActive
            ? 3
            : power + throwPowerBonus > 0.82
                ? 2
                : 1,
        arcHeight: 22 + power * 42 + (focusActive ? 18 : 0),
      ),
    );

    add(
      HitBurst(
        position: player.position + direction * 24,
        color: Colors.white.withOpacity(0.9),
        count: 7,
        spread: 130,
      ),
    );
  }

  void throwEnemySnowball(Vector2 start, Vector2 target, bool heavy) {
    if (!started || gameOver) return;

    final direction = target - start;
    if (direction.length == 0) return;

    direction.normalize();
    add(
      Snowball(
        position: start + direction * 28,
        velocity: direction * (heavy ? 540 : 620),
        radius: heavy ? 18 : 13,
        fromPlayer: false,
        damage: 1,
        arcHeight: heavy ? 50 : 34,
      ),
    );
  }

  void onEnemyHit(Enemy enemy, int damage) {
    comboTimer = 3.2;
    combo = math.min(5, combo + 1);
    comboNotifier.value = combo;

    enemy.hp -= damage;
    enemy.hitFlash = 0.16;
    final knockback = enemy.position - player.position;
    if (knockback.length > 0) {
      enemy.position += knockback.normalized() * (enemy.type == EnemyType.boss ? 12 : 22);
    }

    scoreNotifier.value += damage * 4 * combo;
    add(
      HitBurst(
        position: enemy.position.clone(),
        color: enemy.type == EnemyType.boss
            ? const Color(0xFFFFD166)
            : const Color(0xFFEAF9FF),
        count: 8 + damage * 4,
        spread: 130 + damage * 35,
      ),
    );

    if (enemy.hp > 0) {
      return;
    }

    scoreNotifier.value += enemy.scoreValue * combo;

    add(
      HitBurst(
        position: enemy.position.clone(),
        color: const Color(0xFFEAF9FF),
        count: enemy.type == EnemyType.boss ? 26 : 13,
        spread: enemy.type == EnemyType.boss ? 260 : 170,
      ),
    );

    if (enemy.type == EnemyType.boss) {
      bossActive = false;
      hpNotifier.value = math.min(maxPlayerHp, hpNotifier.value + 1);
    }

    enemiesAlive = math.max(0, enemiesAlive - 1);
    enemiesLeftNotifier.value = enemiesToSpawn + enemiesAlive;
    enemy.removeFromParent();
  }

  void onEnemyRemovedWithoutScore(Enemy enemy) {
    enemiesAlive = math.max(0, enemiesAlive - 1);
    enemiesLeftNotifier.value = enemiesToSpawn + enemiesAlive;
    if (enemy.type == EnemyType.boss) {
      bossActive = false;
    }
  }

  void onPlayerHit() {
    if (gameOver) return;
    if (playerInvulnerabilityTimer > 0) return;

    if (shieldTimer > 0) {
      shieldTimer = 0;
      playerInvulnerabilityTimer = 0.55;
      add(
        HitBurst(
          position: player.position.clone(),
          color: const Color(0xFFEAF9FF),
          count: 18,
          spread: 190,
        ),
      );
      return;
    }

    hpNotifier.value -= 1;
    player.hitFlash = 0.16;
    playerInvulnerabilityTimer = 0.9;

    camera.viewfinder.add(
      MoveByEffect(
        Vector2(
          random.nextDouble() * 14 - 7,
          random.nextDouble() * 14 - 7,
        ),
        EffectController(duration: 0.05, reverseDuration: 0.05),
      ),
    );

    add(
      HitBurst(
        position: player.position.clone(),
        color: const Color(0xFFFFD6D6),
        count: 10,
        spread: 160,
      ),
    );

    if (hpNotifier.value <= 0) {
      endGame();
    }
  }

  void onPlayerGuardBlock(Vector2 impactPosition) {
    playerInvulnerabilityTimer = 0.2;
    add(
      HitBurst(
        position: impactPosition,
        color: const Color(0xFFEAF9FF),
        count: 12,
        spread: 120,
      ),
    );
  }

  void reflectEnemySnowball(Vector2 impactPosition, double radius) {
    final enemies = children.whereType<Enemy>().toList();
    if (enemies.isEmpty) {
      onPlayerGuardBlock(impactPosition);
      return;
    }

    Enemy? nearest;
    var nearestDistance = double.infinity;
    for (final enemy in enemies) {
      final distance = enemy.position.distanceTo(player.position);
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = enemy;
      }
    }

    final target = nearest?.position ?? (player.position + player.lastAim * 180);
    final direction = target - player.position;
    if (direction.length == 0) {
      onPlayerGuardBlock(impactPosition);
      return;
    }

    direction.normalize();
    scoreNotifier.value += 3;
    add(
      Snowball(
        position: player.position + direction * 34,
        velocity: direction * 760,
        radius: math.max(12, radius),
        fromPlayer: true,
        damage: 1,
        arcHeight: 34,
      ),
    );

    add(
      HitBurst(
        position: impactPosition,
        color: const Color(0xFF8FE7FF),
        count: 18,
        spread: 180,
      ),
    );
  }

  @override
  void onTapDown(TapDownEvent event) {
    super.onTapDown(event);
    if (!started || gameOver) return;

    final point = event.localPosition;
    if (point.x >= worldSize.x * 0.48) {
      aimStart = point.clone();
      aimCurrent = point.clone();
      add(AimGuide());
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    super.onTapUp(event);
    finishAim(event.localPosition);
  }

  @override
  void onTapCancel(TapCancelEvent event) {
    super.onTapCancel(event);
    aimStart = null;
    aimCurrent = null;
    children.whereType<AimGuide>().toList().forEach((g) => g.removeFromParent());
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    if (!started || gameOver) return;

    final point = event.localPosition;
    if (point.x < worldSize.x * 0.48) {
      moveVector = Vector2.zero();
      movementDragActive = true;
      aimDragActive = false;
    } else {
      movementDragActive = false;
      aimDragActive = true;
      aimStart = point.clone();
      aimCurrent = point.clone();
      add(AimGuide());
    }
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    if (!started || gameOver) return;

    if (aimStart != null) {
      aimCurrent = (aimCurrent ?? aimStart!) + event.localDelta;
      return;
    }

    if (movementDragActive) {
      moveVector += event.localDelta / 58;
      if (moveVector.length > 1) {
        moveVector.normalize();
      }
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (aimStart != null && aimCurrent != null) {
      finishAim(aimCurrent!);
    }
    moveVector = Vector2.zero();
    movementDragActive = false;
    aimDragActive = false;
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    moveVector = Vector2.zero();
    movementDragActive = false;
    aimDragActive = false;
    aimStart = null;
    aimCurrent = null;
    children.whereType<AimGuide>().toList().forEach((g) => g.removeFromParent());
  }

  void finishAim(Vector2 point) {
    if (aimStart == null) return;

    final pull = point - aimStart!;
    final fallback = point - player.position;
    final target = pull.length > 18 ? player.position + pull * 5 : point;
    final charge = pull.length > 18
        ? (pull.length / 115).clamp(0.35, 1.0).toDouble()
        : 0.45;

    throwPlayerSnowball(
      fallback.length < 8 ? player.position + player.lastAim * 120 : target,
      charge,
    );

    aimStart = null;
    aimCurrent = null;
    children.whereType<AimGuide>().toList().forEach((g) => g.removeFromParent());
  }
}

class Player extends CircleComponent
    with CollisionCallbacks, HasGameRef<FrostBrawlGame> {
  Player({required FighterSpec spec, required super.position})
      : spec = spec,
        velocity = Vector2.zero(),
        targetVelocity = Vector2.zero(),
        super(
          radius: 34,
          anchor: Anchor.center,
          paint: Paint()..color = spec.color,
        );

  FighterSpec spec;
  Vector2 velocity;
  Vector2 targetVelocity;
  Vector2 lastAim = Vector2(0, -1);
  double fireCooldown = 0;
  double hitFlash = 0;
  double stepSnowTimer = 0;

  void applySpec(FighterSpec next) {
    spec = next;
    paint.color = next.color;
  }

  @override
  Future<void> onLoad() async {
    add(CircleHitbox());
  }

  @override
  void onCollision(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollision(intersectionPoints, other);
    if ((other is SnowMound || other is Barricade) &&
        intersectionPoints.isNotEmpty) {
      final away = position - other.position;
      if (away.length > 0) {
        position += away.normalized() * 2.6;
      }
    }

    if (other is Pickup) {
      game.collectPickup(other);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);

    velocity.lerp(targetVelocity, 0.18);
    position += velocity * dt;
    if (velocity.length > 12) {
      lastAim = velocity.normalized();
      stepSnowTimer += dt;
      if (stepSnowTimer > 0.08) {
        stepSnowTimer = 0;
        game.add(
          MiniTrail(
            position: position - lastAim * 22,
            color: Colors.white.withOpacity(0.42),
          ),
        );
      }
    }

    position.x = position.x
        .clamp(radius + 12, game.worldSize.x - radius - 12)
        .toDouble();
    position.y =
        position.y.clamp(86.0, game.worldSize.y - radius - 12).toDouble();

    fireCooldown = math.max(0, fireCooldown - dt);
    hitFlash = math.max(0, hitFlash - dt);
  }

  @override
  void render(Canvas canvas) {
    final shadowPaint = Paint()..color = Colors.black.withOpacity(0.16);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 30),
        width: radius * 1.8,
        height: radius * 0.55,
      ),
      shadowPaint,
    );

    if (game.shieldTimer > 0) {
      canvas.drawCircle(
        Offset.zero,
        radius + 12,
        Paint()
          ..color = const Color(0xFFBDEBFF).withOpacity(0.28)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        Offset.zero,
        radius + 12,
        Paint()
          ..color = Colors.white.withOpacity(0.64)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (game.playerInvulnerabilityTimer > 0) {
      canvas.drawCircle(
        Offset.zero,
        radius + 15,
        Paint()
          ..color = Colors.white.withOpacity(0.18)
          ..style = PaintingStyle.fill,
      );
    }

    if (game.guarding) {
      final shieldCenter = Offset(lastAim.x * 30, lastAim.y * 24);
      canvas.drawCircle(
        shieldCenter,
        26,
        Paint()..color = const Color(0xFF8FE7FF).withOpacity(0.12),
      );
      canvas.drawArc(
        Rect.fromCenter(center: shieldCenter, width: 48, height: 58),
        -math.pi * 0.85,
        math.pi * 1.7,
        false,
        Paint()
          ..color = const Color(0xFFEAF9FF).withOpacity(0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        Rect.fromCenter(center: shieldCenter, width: 35, height: 43),
        -math.pi * 0.80,
        math.pi * 1.6,
        false,
        Paint()
          ..color = Colors.white.withOpacity(0.52)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        shieldCenter,
        21,
        Paint()..color = const Color(0xFF8FE7FF).withOpacity(0.18),
      );
    }

    if (game.focusShotTimer > 0) {
      canvas.drawCircle(
        Offset.zero,
        radius + 8,
        Paint()
          ..color = const Color(0xFF8FE7FF).withOpacity(0.52)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    if (game.speedBoostTimer > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius + 17),
        -0.9,
        1.8,
        false,
        Paint()
          ..color = const Color(0xFFFFD166).withOpacity(0.68)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }

    if (game.powerBoostTimer > 0) {
      canvas.drawCircle(
        Offset.zero,
        radius + 9,
        Paint()
          ..color = const Color(0xFF8FE7FF).withOpacity(0.30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    final charge = game.aimCharge;
    if (charge > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius + 22),
        -math.pi / 2,
        math.pi * 2 * charge,
        false,
        Paint()
          ..color = const Color(0xFFFFD166).withOpacity(0.82)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }

    final bodyPaint = Paint()..color = hitFlash > 0 ? Colors.white : spec.color;
    final pantsPaint = Paint()..color = const Color(0xFF22364D);
    final bootPaint = Paint()..color = const Color(0xFF162333);
    final mittenPaint = Paint()..color = spec.scarfColor;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(-11, 34), width: 12, height: 23),
        const Radius.circular(6),
      ),
      pantsPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(11, 34), width: 12, height: 23),
        const Radius.circular(6),
      ),
      pantsPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-13, 48), width: 18, height: 9),
      bootPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(13, 48), width: 18, height: 9),
      bootPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 10),
        width: radius * 1.35,
        height: radius * 1.55,
      ),
      bodyPaint,
    );
    canvas.drawCircle(const Offset(0, -22), radius * 0.72, bodyPaint);
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -35), width: 44, height: 30),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = spec.scarfColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(19, -45),
      6,
      Paint()..color = Colors.white.withOpacity(0.88),
    );
    canvas.drawCircle(
      const Offset(-8, -25),
      3.2,
      Paint()..color = const Color(0xFF102030),
    );
    canvas.drawCircle(
      const Offset(8, -25),
      3.2,
      Paint()..color = const Color(0xFF102030),
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -18), width: 18, height: 10),
      0.2,
      math.pi - 0.4,
      false,
      Paint()
        ..color = const Color(0xFF102030)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );

    final handOffset = Offset(lastAim.x * 24, lastAim.y * 16 + 2);
    canvas.drawLine(
      Offset(lastAim.x * 9, lastAim.y * 7 + 7),
      handOffset,
      Paint()
        ..color = bodyPaint.color.withOpacity(0.88)
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      handOffset,
      9,
      mittenPaint,
    );
    canvas.drawCircle(
      handOffset.translate(lastAim.x * 10, lastAim.y * 10),
      7 + charge * 5,
      Paint()..color = const Color(0xFFEAF9FF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 16), width: 48, height: 13),
        const Radius.circular(8),
      ),
      Paint()..color = spec.scarfColor,
    );
  }
}

class Enemy extends CircleComponent
    with CollisionCallbacks, HasGameRef<FrostBrawlGame> {
  Enemy({
    required super.position,
    required this.type,
    required this.wave,
  })  : shootCooldown = type == EnemyType.boss ? 0.9 : 1.18,
        super(
          radius: _radiusFor(type),
          anchor: Anchor.center,
          paint: Paint()..color = _colorFor(type),
        );

  final EnemyType type;
  final int wave;
  double shootCooldown;
  double strafePhase = 0;
  double stepSnowTimer = 0;
  double hitFlash = 0;
  double windupTimer = 0;
  Vector2? queuedShotTarget;
  bool queuedShotHeavy = false;
  bool countedAsGone = false;
  late final int maxHp = _hpFor(type);
  late int hp = maxHp;

  int get scoreValue {
    if (type == EnemyType.boss) return 60;
    if (type == EnemyType.bruiser) return 18;
    if (type == EnemyType.runner) return 12;
    return 10;
  }

  bool get throwsSnowballs => type != EnemyType.runner;

  static double _radiusFor(EnemyType type) {
    if (type == EnemyType.boss) return 48;
    if (type == EnemyType.bruiser) return 36;
    if (type == EnemyType.runner) return 24;
    return 28;
  }

  static Color _colorFor(EnemyType type) {
    if (type == EnemyType.boss) return const Color(0xFF4E245F);
    if (type == EnemyType.bruiser) return const Color(0xFF7B2438);
    if (type == EnemyType.runner) return const Color(0xFFFF8A3D);
    return const Color(0xFFD93636);
  }

  static int _hpFor(EnemyType type) {
    if (type == EnemyType.boss) return 8;
    if (type == EnemyType.bruiser) return 4;
    if (type == EnemyType.thrower) return 2;
    return 1;
  }

  @override
  FutureOr<void> onLoad() {
    add(CircleHitbox());
  }

  @override
  void onCollision(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollision(intersectionPoints, other);
    if ((other is SnowMound || other is Barricade) &&
        intersectionPoints.isNotEmpty) {
      final away = position - other.position;
      if (away.length > 0) {
        position += away.normalized() * 2.0;
      }
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (game.gameOver) return;
    hitFlash = math.max(0, hitFlash - dt);

    final toPlayer = game.player.position - position;
    final distance = toPlayer.length;

    final dir = distance > 0 ? toPlayer.normalized() : Vector2.zero();
    strafePhase += dt * (type == EnemyType.runner ? 7.5 : 3.4);

    final stopDistance = type == EnemyType.boss
        ? 240.0
        : type == EnemyType.bruiser
            ? 170.0
            : type == EnemyType.runner
                ? 42.0
                : 125.0;
    final moveSpeed = type == EnemyType.boss
        ? 72.0
        : type == EnemyType.bruiser
            ? 88.0
            : type == EnemyType.runner
                ? 138.0 + wave * 5
                : 104.0 + wave * 3;

    if (distance > stopDistance) {
      position += dir * moveSpeed * dt;
      stepSnowTimer += dt;
      if (stepSnowTimer > (type == EnemyType.runner ? 0.06 : 0.11)) {
        stepSnowTimer = 0;
        game.add(
          MiniTrail(
            position: position - dir * radius * 0.8,
            color: Colors.white.withOpacity(0.34),
          ),
        );
      }
    }

    if (type == EnemyType.thrower || type == EnemyType.boss) {
      final side = Vector2(-dir.y, dir.x);
      position += side * math.sin(strafePhase) * (type == EnemyType.boss ? 38 : 22) * dt;
    }

    if (type == EnemyType.runner && distance < radius + game.player.radius + 4) {
      game.onPlayerHit();
      countedAsGone = true;
      game.onEnemyRemovedWithoutScore(this);
      add(
        ScaleEffect.to(
          Vector2.all(0.2),
          EffectController(duration: 0.12),
          onComplete: removeFromParent,
        ),
      );
      return;
    }

    if (windupTimer > 0) {
      windupTimer -= dt;
      if (windupTimer <= 0 && queuedShotTarget != null) {
        final target = queuedShotTarget!;
        game.throwEnemySnowball(position, target, queuedShotHeavy);
        if (type == EnemyType.boss) {
          final side = Vector2(-(target - position).y, (target - position).x);
          if (side.length > 0) {
            side.normalize();
            game.throwEnemySnowball(position, target + side * 70, true);
            game.throwEnemySnowball(position, target - side * 70, true);
          }
        }
        queuedShotTarget = null;
      }
      return;
    }

    shootCooldown -= dt;
    if (throwsSnowballs && distance < (type == EnemyType.boss ? 660 : 470) && shootCooldown <= 0) {
      shootCooldown = (type == EnemyType.boss ? 1.35 : 1.75) +
          game.random.nextDouble() * 0.85;
      final lead = game.player.position + game.player.velocity * 0.16;
      queuedShotTarget = lead;
      queuedShotHeavy = type == EnemyType.bruiser || type == EnemyType.boss;
      windupTimer = type == EnemyType.boss ? 0.55 : 0.44;
    }

    if (position.y > game.worldSize.y + 90 ||
        position.x < -90 ||
        position.x > game.worldSize.x + 90) {
      if (!countedAsGone) {
        countedAsGone = true;
        game.onEnemyRemovedWithoutScore(this);
      }
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final enemyPaint = Paint()
      ..color = hitFlash > 0 ? Colors.white : paint.color;
    final pantsPaint = Paint()..color = const Color(0xFF2A2330);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-radius * 0.22, radius * 0.78), width: 9, height: 20),
        const Radius.circular(5),
      ),
      pantsPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(radius * 0.22, radius * 0.78), width: 9, height: 20),
        const Radius.circular(5),
      ),
      pantsPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, radius / 2),
        width: radius * 1.55,
        height: radius * 0.48,
      ),
      Paint()..color = Colors.black.withOpacity(0.15),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 8),
        width: radius * 1.32,
        height: radius * 1.5,
      ),
      enemyPaint,
    );
    canvas.drawCircle(
      const Offset(0, -9),
      type == EnemyType.boss
          ? 13
          : type == EnemyType.bruiser
              ? 10
              : 8,
      Paint()..color = const Color(0xFFFFF4F4),
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -20), width: 32, height: 23),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = type == EnemyType.runner
            ? const Color(0xFFBDEBFF)
            : const Color(0xFFFFD166)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(-6, -11),
      2.6,
      Paint()..color = const Color(0xFF241018),
    );
    canvas.drawCircle(
      const Offset(6, -11),
      2.6,
      Paint()..color = const Color(0xFF241018),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: const Offset(0, 15),
        width: radius * 1.35,
        height: 9,
      ),
      Paint()
        ..color = type == EnemyType.runner
            ? const Color(0xFFBDEBFF)
            : const Color(0xFFFFD166),
    );

    if (type == EnemyType.runner) {
      canvas.drawCircle(
        Offset(-radius * 0.45, 18),
        5,
        Paint()..color = const Color(0xFFEAF9FF),
      );
      canvas.drawCircle(
        Offset(radius * 0.45, 18),
        5,
        Paint()..color = const Color(0xFFEAF9FF),
      );
    }

    if (type == EnemyType.thrower || type == EnemyType.bruiser) {
      canvas.drawLine(
        const Offset(10, 3),
        Offset(radius * 0.42, 0),
        Paint()
          ..color = enemyPaint.color.withOpacity(0.82)
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(radius * 0.42, 0),
        type == EnemyType.bruiser ? 9 : 7,
        Paint()..color = const Color(0xFFEAF9FF),
      );
    }

    if (windupTimer > 0) {
      final pulse = 1 + math.sin(windupTimer * 34) * 0.08;
      canvas.drawCircle(
        Offset(radius * 0.44, -radius * 0.22),
        (type == EnemyType.boss ? 12 : 9) * pulse,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawCircle(
        Offset(radius * 0.44, -radius * 0.22),
        (type == EnemyType.boss ? 17 : 13) * pulse,
        Paint()
          ..color = const Color(0xFFFFFFFF).withOpacity(0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (type == EnemyType.boss) {
      canvas.drawCircle(
        Offset.zero,
        radius + 7,
        Paint()
          ..color = const Color(0xFFFFD166).withOpacity(0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (maxHp > 1) {
      final barWidth = type == EnemyType.boss ? 72.0 : 42.0;
      final y = -radius - 16;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, y), width: barWidth, height: 6),
          const Radius.circular(4),
        ),
        Paint()..color = Colors.black.withOpacity(0.38),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-barWidth / 2, y - 3, barWidth * (hp / maxHp), 6),
          const Radius.circular(4),
        ),
        Paint()
          ..color = type == EnemyType.boss
              ? const Color(0xFFFFD166)
              : const Color(0xFFEAF9FF),
      );
    }
  }
}

class Snowball extends CircleComponent
    with CollisionCallbacks, HasGameRef<FrostBrawlGame> {
  Snowball({
    required Vector2 position,
    required this.velocity,
    required double radius,
    required this.fromPlayer,
    required this.damage,
    required this.arcHeight,
  })  : groundPosition = position.clone(),
        super(
          position: position,
          radius: radius,
          anchor: Anchor.center,
          paint: Paint()..color = fromPlayer ? Colors.white : const Color(0xFFE0F0FF),
        );

  final Vector2 velocity;
  final bool fromPlayer;
  final int damage;
  final double arcHeight;
  final Vector2 groundPosition;

  double age = 0;
  double trailTimer = 0;
  bool resolvedHit = false;

  @override
  FutureOr<void> onLoad() {
    add(CircleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);

    age += dt;
    groundPosition.add(velocity * dt);

    final travel = (age * 1.8).clamp(0.0, 1.0).toDouble();
    final arc = math.sin(travel * math.pi) * arcHeight;
    position
      ..x = groundPosition.x
      ..y = groundPosition.y - arc;

    resolveManualHit();

    trailTimer += dt;
    if (trailTimer >= 0.035) {
      trailTimer = 0;
      game.add(
        MiniTrail(
          position: position.clone(),
          color: fromPlayer ? Colors.white.withOpacity(0.76) : const Color(0xFFCFEFFF),
        ),
      );
    }

    if (groundPosition.x < -70 ||
        groundPosition.x > game.worldSize.x + 70 ||
        groundPosition.y < -90 ||
        groundPosition.y > game.worldSize.y + 90) {
      removeFromParent();
    }
  }

  void resolveManualHit() {
    if (resolvedHit || !isMounted) return;

    if (fromPlayer) {
      for (final enemy in game.children.whereType<Enemy>()) {
        final distance = groundPosition.distanceTo(enemy.position);
        if (distance <= radius + enemy.radius + 12) {
          resolvedHit = true;
          game.onEnemyHit(enemy, damage);
          removeFromParent();
          return;
        }
      }
    } else {
      final distance = groundPosition.distanceTo(game.player.position);
      if (distance <= radius + game.player.radius + 10) {
        resolvedHit = true;
        if (game.guarding) {
          game.reflectEnemySnowball(position.clone(), radius);
        } else {
          game.onPlayerHit();
        }
        removeFromParent();
        return;
      }
    }

    for (final mound in game.children.whereType<SnowMound>()) {
      if (_circleHitsRect(groundPosition, radius, mound.position, mound.size)) {
        resolvedHit = true;
        game.add(
          HitBurst(
            position: position.clone(),
            color: Colors.white.withOpacity(0.88),
            count: 8,
            spread: 95,
          ),
        );
        removeFromParent();
        return;
      }
    }

    for (final barricade in game.children.whereType<Barricade>()) {
      if (_circleHitsRect(
        groundPosition,
        radius,
        barricade.position,
        barricade.size,
      )) {
        resolvedHit = true;
        barricade.takeHit(damage);
        game.add(
          HitBurst(
            position: position.clone(),
            color: Colors.white.withOpacity(0.88),
            count: 8,
            spread: 95,
          ),
        );
        removeFromParent();
        return;
      }
    }
  }

  bool _circleHitsRect(
    Vector2 circle,
    double circleRadius,
    Vector2 rectCenter,
    Vector2 rectSize,
  ) {
    final dx = math.max((circle.x - rectCenter.x).abs() - rectSize.x / 2, 0.0);
    final dy = math.max((circle.y - rectCenter.y).abs() - rectSize.y / 2, 0.0);
    return dx * dx + dy * dy <= circleRadius * circleRadius;
  }

  @override
  void render(Canvas canvas) {
    final shadowTravel = (age * 1.8).clamp(0.0, 1.0).toDouble();
    final shadowOffset =
        Offset(0, math.sin(shadowTravel * math.pi) * arcHeight);
    canvas.drawOval(
      Rect.fromCenter(center: shadowOffset, width: radius * 1.55, height: radius * 0.65),
      Paint()..color = Colors.black.withOpacity(0.16),
    );
    super.render(canvas);
    canvas.drawCircle(
      Offset(-radius * 0.25, -radius * 0.3),
      radius * 0.28,
      Paint()..color = Colors.white.withOpacity(0.72),
    );
  }

  @override
  void onCollisionStart(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (resolvedHit) return;

    if (fromPlayer && other is Enemy) {
      resolvedHit = true;
      game.onEnemyHit(other, damage);
      removeFromParent();
      return;
    }

    if (!fromPlayer && other is Player) {
      resolvedHit = true;
      if (game.guarding) {
        game.reflectEnemySnowball(position.clone(), radius);
      } else {
        game.onPlayerHit();
      }
      removeFromParent();
      return;
    }

    if (other is SnowMound || other is Barricade) {
      resolvedHit = true;
      game.add(
        HitBurst(
          position: position.clone(),
          color: Colors.white.withOpacity(0.88),
          count: 8,
          spread: 95,
        ),
      );
      if (other is Barricade) {
        other.takeHit(damage);
      }
      removeFromParent();
    }
  }
}

class SnowMound extends RectangleComponent
    with CollisionCallbacks, HasGameRef<FrostBrawlGame> {
  SnowMound({required super.position, required super.size})
      : super(anchor: Anchor.center);

  @override
  FutureOr<void> onLoad() {
    add(RectangleHitbox());
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.x,
      height: size.y,
    );
    final mound = RRect.fromRectAndRadius(rect, const Radius.circular(20));

    canvas.drawRRect(
      mound,
      Paint()..color = const Color(0xFFEAF9FF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(5),
        const Radius.circular(16),
      ),
      Paint()..color = const Color(0xFFFFFFFF).withOpacity(0.72),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, size.y * 0.35),
        width: size.x * 0.78,
        height: size.y * 0.22,
      ),
      Paint()..color = const Color(0xFF85BFEA).withOpacity(0.24),
    );
  }
}

class Barricade extends RectangleComponent
    with CollisionCallbacks, HasGameRef<FrostBrawlGame> {
  Barricade({
    required super.position,
    required super.size,
    required this.type,
  })  : hp = type == BarricadeType.cabin
            ? 5
            : type == BarricadeType.fence
                ? 3
                : 2,
        super(anchor: Anchor.center);

  final BarricadeType type;
  int hp;
  double hitFlash = 0;

  @override
  FutureOr<void> onLoad() {
    add(RectangleHitbox());
  }

  void takeHit(int damage) {
    hp -= damage;
    hitFlash = 0.14;
    if (hp <= 0) {
      game.add(
        HitBurst(
          position: position.clone(),
          color: const Color(0xFFFFD166),
          count: type == BarricadeType.cabin ? 22 : 14,
          spread: type == BarricadeType.cabin ? 220 : 150,
        ),
      );
      removeFromParent();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    hitFlash = math.max(0, hitFlash - dt);
  }

  @override
  void render(Canvas canvas) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, size.y * 0.48),
        width: size.x * 0.92,
        height: 12,
      ),
      Paint()..color = Colors.black.withOpacity(0.16),
    );

    if (type == BarricadeType.cabin) {
      _renderCabin(canvas);
    } else if (type == BarricadeType.fence) {
      _renderFence(canvas);
    } else {
      _renderCrate(canvas);
    }

    if (hitFlash > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: size.x, height: size.y),
          const Radius.circular(8),
        ),
        Paint()..color = Colors.white.withOpacity(0.30),
      );
    }

    final missing = _maxHp - hp;
    for (var i = 0; i < missing; i++) {
      final x = -size.x * 0.32 + i * 12;
      canvas.drawLine(
        Offset(x, -size.y * 0.18),
        Offset(x + 10, size.y * 0.18),
        Paint()
          ..color = const Color(0xFF4A2F25).withOpacity(0.72)
          ..strokeWidth = 2,
      );
    }
  }

  int get _maxHp {
    if (type == BarricadeType.cabin) return 5;
    if (type == BarricadeType.fence) return 3;
    return 2;
  }

  void _renderCabin(Canvas canvas) {
    final wall = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, 7), width: size.x, height: size.y * 0.70),
      const Radius.circular(7),
    );
    canvas.drawRRect(wall, Paint()..color = const Color(0xFF8B5D45));
    canvas.drawRRect(
      wall.deflate(5),
      Paint()..color = const Color(0xFFA87558),
    );

    final roof = Path()
      ..moveTo(-size.x * 0.56, -size.y * 0.16)
      ..lineTo(0, -size.y * 0.55)
      ..lineTo(size.x * 0.56, -size.y * 0.16)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF5D3A2F));
    canvas.drawPath(
      roof.shift(const Offset(0, -4)),
      Paint()
        ..color = Colors.white.withOpacity(0.74)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-size.x * 0.20, 10), width: 18, height: 22),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF24384A),
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(size.x * 0.23, 15), width: 18, height: 28),
      Paint()..color = const Color(0xFF5A382D),
    );
  }

  void _renderFence(Canvas canvas) {
    final woodPaint = Paint()..color = const Color(0xFF8B5D45);
    for (var i = -3; i <= 3; i++) {
      final x = i * size.x / 7;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 0), width: 10, height: size.y),
          const Radius.circular(3),
        ),
        woodPaint,
      );
      canvas.drawCircle(
        Offset(x, -size.y * 0.48),
        6,
        Paint()..color = Colors.white.withOpacity(0.82),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size.x, height: 9),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF6D4636),
    );
  }

  void _renderCrate(Canvas canvas) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: size.x, height: size.y),
      const Radius.circular(6),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFF9B6A45));
    canvas.drawLine(
      Offset(-size.x * 0.38, -size.y * 0.34),
      Offset(size.x * 0.38, size.y * 0.34),
      Paint()
        ..color = const Color(0xFF6D4636)
        ..strokeWidth = 5,
    );
    canvas.drawLine(
      Offset(size.x * 0.38, -size.y * 0.34),
      Offset(-size.x * 0.38, size.y * 0.34),
      Paint()
        ..color = const Color(0xFF6D4636)
        ..strokeWidth = 5,
    );
    canvas.drawRRect(
      rect.deflate(4),
      Paint()
        ..color = Colors.white.withOpacity(0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }
}

class YardProp extends PositionComponent {
  YardProp({required super.position, required this.type})
      : super(anchor: Anchor.center);

  final YardPropType type;

  @override
  void render(Canvas canvas) {
    if (type == YardPropType.pine) {
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 32), width: 48, height: 13),
        Paint()..color = Colors.black.withOpacity(0.13),
      );
      final trunk = Paint()..color = const Color(0xFF7A5038);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, 18), width: 12, height: 35),
          const Radius.circular(4),
        ),
        trunk,
      );
      _drawPineTier(canvas, const Offset(0, -28), 46);
      _drawPineTier(canvas, const Offset(0, -8), 58);
      _drawPineTier(canvas, const Offset(0, 14), 70);
      return;
    }

    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 34), width: 26, height: 9),
      Paint()..color = Colors.black.withOpacity(0.14),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 10), width: 8, height: 56),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF31526F),
    );
    canvas.drawCircle(
      const Offset(0, -24),
      13,
      Paint()..color = const Color(0xFFFFD166).withOpacity(0.42),
    );
    canvas.drawCircle(
      const Offset(0, -24),
      7,
      Paint()..color = const Color(0xFFFFF2B0),
    );
  }

  void _drawPineTier(Canvas canvas, Offset center, double width) {
    final path = Path()
      ..moveTo(center.dx, center.dy - width * 0.42)
      ..lineTo(center.dx + width * 0.48, center.dy + width * 0.30)
      ..lineTo(center.dx - width * 0.48, center.dy + width * 0.30)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF1E7C68));
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withOpacity(0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }
}

class Pickup extends CircleComponent
    with CollisionCallbacks, HasGameRef<FrostBrawlGame> {
  Pickup({required this.type, required super.position})
      : super(
          radius: 16,
          anchor: Anchor.center,
          paint: Paint()..color = _colorFor(type),
        );

  final PickupType type;
  double spin = 0;

  Color get glowColor => _colorFor(type);

  static Color _colorFor(PickupType type) {
    if (type == PickupType.cocoa) return const Color(0xFFFF7A90);
    if (type == PickupType.boots) return const Color(0xFFFFD166);
    return const Color(0xFF8FE7FF);
  }

  @override
  FutureOr<void> onLoad() {
    add(CircleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    spin += dt * 3.2;
  }

  @override
  void render(Canvas canvas) {
    canvas.drawCircle(
      Offset.zero,
      radius + 8 + math.sin(spin) * 2,
      Paint()..color = glowColor.withOpacity(0.18),
    );
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()..color = glowColor,
    );

    if (type == PickupType.cocoa) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 19, height: 18),
          const Radius.circular(5),
        ),
        Paint()..color = const Color(0xFF6E3A2E),
      );
      canvas.drawCircle(
        const Offset(0, -8),
        5,
        Paint()..color = Colors.white.withOpacity(0.78),
      );
    } else if (type == PickupType.boots) {
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-5, 2), width: 13, height: 19),
        Paint()..color = const Color(0xFF3856D6),
      );
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(7, 2), width: 13, height: 19),
        Paint()..color = const Color(0xFF3856D6),
      );
    } else {
      final path = Path()
        ..moveTo(0, -13)
        ..lineTo(12, 0)
        ..lineTo(0, 13)
        ..lineTo(-12, 0)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFFEAF9FF),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF2B8CFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }
}

class ControlHint extends PositionComponent with HasGameRef<FrostBrawlGame> {
  @override
  void render(Canvas canvas) {
    if (game.started) return;

    final leftCenter = Offset(
      game.worldSize.x * 0.23,
      game.worldSize.y - 96,
    );
    final rightCenter = Offset(
      game.worldSize.x * 0.78,
      game.worldSize.y - 96,
    );

    final ringPaint = Paint()
      ..color = Colors.white.withOpacity(0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final fillPaint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(leftCenter, 44, fillPaint);
    canvas.drawCircle(leftCenter, 44, ringPaint);
    canvas.drawCircle(leftCenter, 15, Paint()..color = Colors.white.withOpacity(0.18));

    canvas.drawCircle(rightCenter, 44, fillPaint);
    canvas.drawCircle(rightCenter, 44, ringPaint);
    canvas.drawLine(
      rightCenter.translate(-14, 12),
      rightCenter.translate(16, -16),
      Paint()
        ..color = Colors.white.withOpacity(0.34)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      rightCenter.translate(20, -20),
      8,
      Paint()..color = Colors.white.withOpacity(0.42),
    );
  }
}

class StormOverlay extends PositionComponent with HasGameRef<FrostBrawlGame> {
  double drift = 0;

  @override
  void update(double dt) {
    super.update(dt);
    if (game.stormTimer > 0) {
      drift += dt * 180;
    }
  }

  @override
  void render(Canvas canvas) {
    if (game.stormTimer <= 0) return;

    final intensity = (game.stormTimer / 7).clamp(0.0, 1.0).toDouble();
    canvas.drawRect(
      Rect.fromLTWH(0, 0, game.worldSize.x, game.worldSize.y),
      Paint()..color = const Color(0xFFBDEBFF).withOpacity(0.10 + intensity * 0.10),
    );

    final paint = Paint()
      ..color = Colors.white.withOpacity(0.34)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 34; i++) {
      final x = ((i * 47 + drift) % (game.worldSize.x + 90)) - 45;
      final y = (i * 83 + drift * 0.72) % game.worldSize.y;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 26, y + 10),
        paint,
      );
    }
  }
}

class AimGuide extends PositionComponent with HasGameRef<FrostBrawlGame> {
  @override
  void render(Canvas canvas) {
    final start = game.aimStart;
    final current = game.aimCurrent;
    if (start == null || current == null) return;

    final pull = current - start;
    final charge = (pull.length / 115).clamp(0.2, 1.0).toDouble();
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.35 + charge * 0.35)
      ..style = PaintingStyle.fill;

    final dir = pull.length > 0 ? pull.normalized() : game.player.lastAim;
    for (var i = 1; i <= 7; i++) {
      final t = i / 7;
      final distance = 36 + t * 170 * charge;
      final arc = math.sin(t * math.pi) * 26 * charge;
      final point = game.player.position + dir * distance + Vector2(0, -arc);
      canvas.drawCircle(
        Offset(point.x, point.y),
        3 + t * 3,
        paint..color = Colors.white.withOpacity((0.55 - t * 0.32) + charge * 0.2),
      );
    }
    canvas.drawCircle(
      Offset(current.x, current.y),
      18 + charge * 10,
      Paint()
        ..color = const Color(0xFF8FE7FF).withOpacity(0.18)
        ..style = PaintingStyle.fill,
    );
  }
}

class SnowParticle extends CircleComponent {
  SnowParticle({
    required super.position,
    required double radius,
    required this.speed,
    required this.sway,
  }) : super(
          radius: radius,
          anchor: Anchor.center,
          paint: Paint()..color = Colors.white.withOpacity(0.62),
        );

  final double speed;
  final double sway;
  double phase = 0;

  @override
  void update(double dt) {
    super.update(dt);

    phase += dt;
    position
      ..y += speed * dt
      ..x += math.sin(phase * 1.8) * sway * dt;

    final game = findGame() as FrostBrawlGame?;
    if (game == null) return;

    if (position.y > game.worldSize.y + 10) {
      position.y = -10;
      position.x = game.random.nextDouble() * game.worldSize.x;
    }
  }
}

class MiniTrail extends CircleComponent {
  MiniTrail({
    required super.position,
    required Color color,
  }) : super(
          radius: 5,
          anchor: Anchor.center,
          paint: Paint()..color = color,
        );

  @override
  FutureOr<void> onLoad() {
    add(
      OpacityEffect.to(
        0,
        EffectController(duration: 0.22),
        onComplete: removeFromParent,
      ),
    );

    add(
      ScaleEffect.to(
        Vector2.all(0.2),
        EffectController(duration: 0.22),
      ),
    );
  }
}

class HitBurst extends PositionComponent {
  HitBurst({
    required super.position,
    required this.color,
    required this.count,
    required this.spread,
  });

  final Color color;
  final int count;
  final double spread;

  @override
  FutureOr<void> onLoad() {
    final random = math.Random();

    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final speed = random.nextDouble() * spread + 50;

      final child = CircleComponent(
        radius: random.nextDouble() * 5 + 2,
        anchor: Anchor.center,
        paint: Paint()..color = color,
      );

      child.add(
        MoveByEffect(
          Vector2(math.cos(angle) * speed, math.sin(angle) * speed),
          EffectController(duration: 0.25),
        ),
      );

      child.add(
        OpacityEffect.to(
          0,
          EffectController(duration: 0.25),
        ),
      );

      add(child);
    }

    Future.delayed(const Duration(milliseconds: 270), removeFromParent);
  }
}
