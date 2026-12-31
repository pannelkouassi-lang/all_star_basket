import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const AllStarArcadeApp());
}

class AllStarArcadeApp extends StatelessWidget {
  const AllStarArcadeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'All-Star Final Shot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D0D14),
      ),
      home: const GameScreen(),
    );
  }
}

// --- DONNÉES DES JOUEURS (AVEC SPRITES) ---

class PlayerData {
  final String name;
  final String shortName;
  final String number;
  final String team;
  final String assetPath;
  final Color jerseyColor;
  final Color accentColor;
  final double heightScale;
  final double speed;
  final String signatureMove;

  const PlayerData({
    required this.name,
    required this.shortName,
    required this.number,
    required this.team,
    required this.assetPath,
    required this.jerseyColor,
    required this.accentColor,
    this.heightScale = 1.0,
    this.speed = 250.0,
    required this.signatureMove,
  });
}

const List<PlayerData> oldSchoolRoster = [
  PlayerData(
    name: 'Michael Jordan',
    shortName: 'JORDAN',
    number: '23',
    team: 'OLD SCHOOL',
    assetPath: 'assets/images/jordan.png',
    jerseyColor: Color(0xFFCE1141),
    accentColor: Colors.black,
    heightScale: 1.03,
    speed: 270,
    signatureMove: 'FADEAWAY CLUTCH',
  ),
  PlayerData(
    name: 'Kobe Bryant',
    shortName: 'KOBE',
    number: '24',
    team: 'OLD SCHOOL',
    assetPath: 'assets/images/kobe.png',
    jerseyColor: Color(0xFFFDB927),
    accentColor: Color(0xFF552583),
    heightScale: 1.02,
    speed: 265,
    signatureMove: 'DUNK ENFLAMMÉ',
  ),
  PlayerData(
    name: "Shaquille O'Neal",
    shortName: 'SHAQ',
    number: '32',
    team: 'OLD SCHOOL',
    assetPath: 'assets/images/shaq.png',
    jerseyColor: Color(0xFF98002E),
    accentColor: Colors.black,
    heightScale: 1.15,
    speed: 220,
    signatureMove: 'POWER SLAM',
  ),
  PlayerData(
    name: 'LeBron James',
    shortName: 'LEBRON',
    number: '23',
    team: 'OLD SCHOOL',
    assetPath: 'assets/images/lebron.png',
    jerseyColor: Color(0xFFF5F5F5),
    accentColor: Color(0xFF860038),
    heightScale: 1.08,
    speed: 260,
    signatureMove: 'DRIVE EXPLOSIF',
  ),
];

const List<PlayerData> newSchoolRoster = [
  PlayerData(
    name: 'Ja Morant',
    shortName: 'MORANT',
    number: '13',
    team: 'NEW SCHOOL',
    assetPath: 'assets/images/morant.png',
    jerseyColor: Color(0xFF5D76A9),
    accentColor: Color(0xFF12173F),
    heightScale: 0.98,
    speed: 285,
    signatureMove: 'DUNK ÉCLAIR',
  ),
  PlayerData(
    name: 'Victor Wembanyama',
    shortName: 'WEMBY',
    number: '1',
    team: 'NEW SCHOOL',
    assetPath: 'assets/images/wemby.png',
    jerseyColor: Color(0xFF1F2421),
    accentColor: Color(0xFFC4CED4),
    heightScale: 1.25,
    speed: 235,
    signatureMove: 'CONTRE GÉANT',
  ),
  PlayerData(
    name: 'Stephen Curry',
    shortName: 'CURRY',
    number: '30',
    team: 'NEW SCHOOL',
    assetPath: 'assets/images/curry.png',
    jerseyColor: Color(0xFF1D428A),
    accentColor: Color(0xFFFFC72C),
    heightScale: 0.96,
    speed: 270,
    signatureMove: '3PT CLUTCH',
  ),
  PlayerData(
    name: 'Anthony Edwards',
    shortName: 'EDWARDS',
    number: '5',
    team: 'NEW SCHOOL',
    assetPath: 'assets/images/edwards.png',
    jerseyColor: Color(0xFF0C2340),
    accentColor: Color(0xFF78BE20),
    heightScale: 1.01,
    speed: 275,
    signatureMove: 'CROSSOVER ATOMIQUE',
  ),
];

// --- ENTITÉS DE JEU ---

class Particle {
  double x, y, vx, vy, life, maxLife, size;
  Color color;
  bool isSmoke;

  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.color,
    this.isSmoke = false,
  }) : maxLife = life;
}

class CalloutText {
  String text;
  double x, y, life;
  Color color;
  CalloutText(this.text, this.x, this.y, this.color) : life = 1.1;
}

enum GameState { menu, playing, gameover }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  final Random _rng = Random();

  // Sprites chargés en mémoire
  final Map<String, ui.Image> _sprites = {};

  // Sélection
  int _selectedOldIdx = 0;
  int _selectedNewIdx = 1;
  GameState _state = GameState.menu;

  // Scores & Chrono (Money Time : 105 - 103)
  int _scoreOld = 105;
  int _scoreNew = 103;
  double _timeLeft = 45.0;
  double _crowdPulse = 0.0;
  double _screenShake = 0.0;

  // Dimensions logiques du terrain
  static const double courtW = 1000.0;
  static const double courtH = 520.0;
  static const double floorTop = 185.0;
  static const double floorBottom = 490.0;
  static const double hoopLeftX = 105.0;
  static const double hoopRightX = 895.0;
  static const double hoopY = 195.0;

  // Joueur 1 (Utilisateur - Old School)
  double _p1X = 290, _p1Y = 340, _p1Z = 0, _p1Vz = 0;
  bool _p1FacingRight = true;
  bool _p1Moving = false;
  double _p1Stun = 0, _p1DribbleCd = 0, _p1AnimPhase = 0;
  double _p1Fire = 35.0;
  bool get _p1OnFire => _p1Fire >= 100.0;

  // Joueur 2 (IA - New School)
  double _p2X = 680, _p2Y = 340, _p2Z = 0, _p2Vz = 0;
  bool _p2FacingRight = false;
  bool _p2Moving = false;
  double _p2Stun = 0, _p2BlockCd = 0, _p2AnimPhase = 0;
  double _p2Fire = 20.0;
  bool get _p2OnFire => _p2Fire >= 100.0;

  // Ballon
  double _bX = 310, _bY = 300, _bZ = 20;
  double _bVx = 0, _bVy = 0, _bVz = 0;
  int _ballOwner = 1;
  bool _ballInShot = false;
  int _lastShooter = 0;
  double _shotValue = 2;

  // Contrôles tactiles
  Offset _joyDelta = Offset.zero;
  Offset? _joyStart;
  bool _isChargingShot = false;
  double _shotCharge = 0.0;

  // Effets visuels
  final List<Particle> _particles = [];
  final List<Offset> _ballTrail = [];
  final List<CalloutText> _callouts = [];

  @override
  void initState() {
    super.initState();
    _loadAllSprites();
    _ticker = createTicker(_onTick)..start();
  }

  Future<void> _loadAllSprites() async {
    final all = [...oldSchoolRoster, ...newSchoolRoster];
    for (final p in all) {
      final candidates = [
        p.assetPath,
        p.assetPath.replaceFirstMapped(
          RegExp(r'/([^/]+)$'),
          (m) => '/${m.group(1)![0].toUpperCase()}${m.group(1)!.substring(1)}',
        ),
        '${p.assetPath}.png',
      ];
      for (final path in candidates) {
        try {
          final data = await rootBundle.load(path);
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          final frame = await codec.getNextFrame();
          if (mounted) {
            setState(() {
              _sprites[p.assetPath] = frame.image;
            });
          }
          break;
        } catch (_) {
          // Essaie le nom alternatif suivant
        }
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _startGame() {
    HapticFeedback.mediumImpact();
    setState(() {
      _scoreOld = 105;
      _scoreNew = 103;
      _timeLeft = 45.0;
      _p1X = 280;
      _p1Y = 340;
      _p1Z = 0;
      _p1Vz = 0;
      _p1Stun = 0;
      _p1Fire = 40;
      _p1Moving = false;
      _p2X = 680;
      _p2Y = 340;
      _p2Z = 0;
      _p2Vz = 0;
      _p2Stun = 0;
      _p2Fire = 25;
      _p2Moving = false;
      _ballOwner = 1;
      _ballInShot = false;
      _isChargingShot = false;
      _shotCharge = 0;
      _particles.clear();
      _ballTrail.clear();
      _callouts.clear();
      _addCallout('FINAL SHOT!', courtW / 2, 160, const Color(0xFFFFB703));
      _state = GameState.playing;
    });
  }

  void _onTick(Duration elapsed) {
    final dtRaw = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    final dt = dtRaw.clamp(0.0, 0.05);

    if (_state != GameState.playing) return;

    setState(() {
      _crowdPulse += dt * 4.2;
      _screenShake = max(0, _screenShake - dt * 28);

      _timeLeft -= dt;
      if (_timeLeft <= 0) {
        _timeLeft = 0;
        _state = GameState.gameover;
        return;
      }

      _p1Stun = max(0, _p1Stun - dt);
      _p2Stun = max(0, _p2Stun - dt);
      _p1DribbleCd = max(0, _p1DribbleCd - dt);
      _p2BlockCd = max(0, _p2BlockCd - dt);

      // Mouvement Joueur 1
      final p1Data = oldSchoolRoster[_selectedOldIdx];
      _p1Moving = false;
      if (_p1Stun <= 0 && !_isChargingShot) {
        final boost = _p1OnFire ? 1.28 : 1.0;
        final vx = _joyDelta.dx * p1Data.speed * boost;
        final vy = _joyDelta.dy * p1Data.speed * 0.72 * boost;
        _p1X = (_p1X + vx * dt).clamp(115.0, courtW - 115.0);
        _p1Y = (_p1Y + vy * dt).clamp(floorTop, floorBottom);
        if (vx.abs() > 8) _p1FacingRight = vx > 0;
        if (vx.abs() > 8 || vy.abs() > 8) {
          _p1Moving = true;
          _p1AnimPhase += dt * (12.0 * boost);
          if (_p1Z == 0 && _rng.nextDouble() < 0.35) {
            _particles.add(Particle(
              x: _p1X + (_p1FacingRight ? -16 : 16),
              y: _p1Y + 4,
              vx: -vx * 0.15 + (_rng.nextDouble() - 0.5) * 30,
              vy: -12 - _rng.nextDouble() * 20,
              life: 0.25 + _rng.nextDouble() * 0.15,
              size: 7 + _rng.nextDouble() * 5,
              color: Colors.white,
              isSmoke: true,
            ));
          }
        }
      }

      // Charge de tir
      if (_isChargingShot && _ballOwner == 1) {
        _shotCharge = (_shotCharge + dt * 1.45).clamp(0.0, 1.0);
        _p1Z = sin(_shotCharge * pi) * 48.0;
        if (_shotCharge >= 1.0) _releaseShot();
      }

      // Gravité
      if (!_isChargingShot) {
        _p1Z += _p1Vz * dt;
        _p1Vz -= 980 * dt;
        if (_p1Z < 0) {
          _p1Z = 0;
          _p1Vz = 0;
        }
      }
      _p2Z += _p2Vz * dt;
      _p2Vz -= 980 * dt;
      if (_p2Z < 0) {
        _p2Z = 0;
        _p2Vz = 0;
      }

      _updateAI(dt);
      _updateBall(dt);
      _updateParticles(dt);
    });
  }

  void _updateAI(double dt) {
    final p2Data = newSchoolRoster[_selectedNewIdx];
    _p2Moving = false;
    if (_p2Stun > 0) return;

    double targetX = _p1X + 95;
    double targetY = _p1Y;

    if (_ballOwner == 2) {
      targetX = hoopLeftX + 185;
      targetY = 315;
      final distToHoop = (_p2X - hoopLeftX).abs();
      if (distToHoop < 290 && _rng.nextDouble() < dt * 1.6) {
        _shootBall(2, isThree: distToHoop > 250, quality: 0.72);
      }
    } else if (_ballOwner == 1) {
      targetX = _p1X + 85;
      targetY = _p1Y;
      final dist = sqrt(pow(_p1X - _p2X, 2) + pow(_p1Y - _p2Y, 2));
      if (dist < 105 && _isChargingShot && _p2BlockCd <= 0 && _p2Z == 0) {
        _p2Vz = 430;
        _p2BlockCd = 1.6;
        _addCallout('BLOCK?!', _p2X, _p2Y - 140, const Color(0xFF38BDF8));
      } else if (dist < 62 && !_p1OnFire && _p2BlockCd <= 0 && _rng.nextDouble() < dt * 0.55) {
        _ballOwner = 2;
        _p2BlockCd = 1.8;
        _spawnBurst(_p2X, _p2Y - 30, Colors.white, 8, smoke: true);
        _addCallout('STEAL!', _p2X, _p2Y - 115, const Color(0xFF60A5FA));
      }
    } else {
      targetX = _bX;
      targetY = _bY;
    }

    final dx = targetX - _p2X;
    final dy = targetY - _p2Y;
    final len = sqrt(dx * dx + dy * dy);
    if (len > 12) {
      final speed = p2Data.speed * 0.84 * (_p2OnFire ? 1.2 : 1.0);
      final vx = (dx / len) * speed;
      _p2X = (_p2X + vx * dt).clamp(115.0, courtW - 115.0);
      _p2Y = (_p2Y + (dy / len) * speed * 0.72 * dt).clamp(floorTop, floorBottom);
      _p2FacingRight = dx > 0;
      _p2Moving = true;
      _p2AnimPhase += dt * 10.5;
      if (_p2Z == 0 && _rng.nextDouble() < 0.25) {
        _particles.add(Particle(
          x: _p2X + (_p2FacingRight ? -16 : 16),
          y: _p2Y + 4,
          vx: -vx * 0.12 + (_rng.nextDouble() - 0.5) * 26,
          vy: -10 - _rng.nextDouble() * 18,
          life: 0.22 + _rng.nextDouble() * 0.14,
          size: 6 + _rng.nextDouble() * 5,
          color: Colors.white,
          isSmoke: true,
        ));
      }
    }
  }

  void _updateBall(double dt) {
    final anyFire = (_ballOwner == 1 && _p1OnFire) ||
        (_ballOwner == 2 && _p2OnFire) ||
        (_ballInShot &&
            ((_lastShooter == 1 && _p1OnFire) || (_lastShooter == 2 && _p2OnFire)));

    if (_ballOwner == 1) {
      _bX = _p1X + (_p1FacingRight ? 34 : -34);
      _bY = _p1Y + 4;
      _bZ = _p1Z + (_isChargingShot ? 88 : (sin(_p1AnimPhase * 2).abs() * 34 + 12));
    } else if (_ballOwner == 2) {
      _bX = _p2X + (_p2FacingRight ? 34 : -34);
      _bY = _p2Y + 4;
      _bZ = _p2Z + sin(_p2AnimPhase * 2).abs() * 34 + 12;
    } else {
      _bX += _bVx * dt;
      _bY += _bVy * dt;
      _bZ += _bVz * dt;
      _bVz -= 860 * dt;

      if (_bZ < 0) {
        _bZ = 0;
        _bVz = -_bVz * 0.58;
        _bVx *= 0.78;
        _bVy *= 0.78;
        if (_bVz.abs() < 40) _ballInShot = false;
      }

      if (_ballInShot && _lastShooter == 1) {
        if ((_bX - hoopRightX).abs() < 28 &&
            (_bY - 315).abs() < 55 &&
            (_bZ - 115).abs() < 38) {
          _scoreBasket(1, _shotValue.toInt());
        }
      }
      if (_ballInShot && _lastShooter == 2) {
        if ((_bX - hoopLeftX).abs() < 28 &&
            (_bY - 315).abs() < 55 &&
            (_bZ - 115).abs() < 38) {
          _scoreBasket(2, _shotValue.toInt());
        }
      }

      if (!_ballInShot && _bZ < 45) {
        final d1 = sqrt(pow(_p1X - _bX, 2) + pow(_p1Y - _bY, 2));
        final d2 = sqrt(pow(_p2X - _bX, 2) + pow(_p2Y - _bY, 2));
        if (d1 < 55) _ballOwner = 1;
        if (d2 < 55) _ballOwner = 2;
      }
    }

    _ballTrail.add(Offset(_bX, _bY - _bZ));
    if (_ballTrail.length > (anyFire ? 18 : 8)) _ballTrail.removeAt(0);

    if (anyFire && _rng.nextDouble() < 0.85) {
      _particles.add(Particle(
        x: _bX + (_rng.nextDouble() - 0.5) * 14,
        y: _bY - _bZ + (_rng.nextDouble() - 0.5) * 14,
        vx: (_rng.nextDouble() - 0.5) * 50,
        vy: -70 - _rng.nextDouble() * 80,
        life: 0.35 + _rng.nextDouble() * 0.25,
        size: 8 + _rng.nextDouble() * 10,
        color: _rng.nextBool() ? const Color(0xFFFF5E00) : const Color(0xFFFFC300),
      ));
    }
  }

  void _scoreBasket(int team, int pts) {
    HapticFeedback.heavyImpact();
    _ballInShot = false;
    _bVx = 0;
    _bVy = 0;
    _bVz = 0;
    _screenShake = 14.0;

    if (team == 1) {
      _scoreOld += pts;
      _p1Fire = (_p1Fire + 35).clamp(0, 100);
      _ballOwner = 2;
      _p2X = 640;
      _p2Y = 340;
      _spawnBurst(hoopRightX, hoopY, const Color(0xFFFF6D00), 26);
      _addCallout(
        pts == 3 ? 'ON FIRE +3!' : 'SWISH +2!',
        hoopRightX - 70,
        hoopY - 50,
        const Color(0xFFFFD166),
      );
    } else {
      _scoreNew += pts;
      _p2Fire = (_p2Fire + 30).clamp(0, 100);
      _ballOwner = 1;
      _p1X = 320;
      _p1Y = 340;
      _spawnBurst(hoopLeftX, hoopY, const Color(0xFF38BDF8), 20);
      _addCallout('NEW SCHOOL +$pts', hoopLeftX + 70, hoopY - 50, const Color(0xFF38BDF8));
    }
  }

  void _triggerDribbleOrSteal() {
    if (_state != GameState.playing) return;
    HapticFeedback.lightImpact();
    if (_ballOwner == 1 && _p1DribbleCd <= 0) {
      _p1DribbleCd = 0.75;
      _p1Fire = (_p1Fire + 15).clamp(0, 100);
      _p1X = (_p1X + (_p1FacingRight ? 64 : -64)).clamp(120.0, courtW - 120.0);
      _spawnBurst(_p1X, _p1Y + 10, Colors.white, 14, smoke: true);

      final dist = sqrt(pow(_p1X - _p2X, 2) + pow(_p1Y - _p2Y, 2));
      if (dist < 170) {
        _p2Stun = 1.4;
        _p1Fire = (_p1Fire + 25).clamp(0, 100);
        _screenShake = 9.0;
        _spawnBurst(_p2X, _p2Y + 8, Colors.white, 20, smoke: true);
        _addCallout('ANKLE BREAKER!', _p2X, _p2Y - 135, const Color(0xFFFF5E00));
      } else {
        _addCallout('CROSSOVER!', _p1X, _p1Y - 125, Colors.white);
      }
    } else if (_ballOwner == 2 && _p1DribbleCd <= 0) {
      _p1DribbleCd = 0.8;
      _p1Vz = 380;
      final dist = sqrt(pow(_p1X - _p2X, 2) + pow(_p1Y - _p2Y, 2));
      if (dist < 115) {
        _ballOwner = 1;
        _p1Fire = (_p1Fire + 20).clamp(0, 100);
        _screenShake = 7.0;
        _spawnBurst(_p1X, _p1Y - 25, const Color(0xFFFFC300), 16);
        _addCallout('STEAL!', _p1X, _p1Y - 125, const Color(0xFFFFD166));
      }
    }
  }

  void _releaseShot() {
    if (!_isChargingShot) return;
    _isChargingShot = false;
    if (_ballOwner != 1) return;

    final dist = (hoopRightX - _p1X).abs();
    final isDunk = dist < 180 && _p1Z > 15;
    final isThree = dist > 330;
    final sweetSpot = (1.0 - ((_shotCharge - 0.78).abs() * 2.2)).clamp(0.0, 1.0);

    _p1Vz = isDunk ? 250 : 420;
    _shootBall(1, isThree: isThree, quality: _p1OnFire ? 0.98 : sweetSpot, isDunk: isDunk);
    _shotCharge = 0;
  }

  void _shootBall(int shooter, {bool isThree = false, double quality = 0.75, bool isDunk = false}) {
    _ballOwner = 0;
    _ballInShot = true;
    _lastShooter = shooter;
    _shotValue = isThree ? 3 : 2;

    final targetX = shooter == 1 ? hoopRightX : hoopLeftX;
    final targetY = 315.0;
    final flightTime = isDunk ? 0.35 : 0.78;
    final missOffset = quality < 0.45 ? (_rng.nextBool() ? 55.0 : -55.0) : 0.0;

    _bVx = (targetX - _bX + missOffset) / flightTime;
    _bVy = (targetY - _bY) / flightTime;
    _bVz = (115.0 - _bZ + 0.5 * 860 * flightTime * flightTime) / flightTime;

    if (isDunk) {
      _addCallout(
        oldSchoolRoster[_selectedOldIdx].signatureMove,
        _p1X,
        _p1Y - 145,
        const Color(0xFFFF5E00),
      );
    } else if (quality > 0.72) {
      _addCallout(
        'PERFECT!',
        shooter == 1 ? _p1X : _p2X,
        (shooter == 1 ? _p1Y : _p2Y) - 135,
        const Color(0xFF4ADE80),
      );
    }
  }

  void _spawnBurst(double x, double y, Color color, int count, {bool smoke = false}) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = 40 + _rng.nextDouble() * 160;
      _particles.add(Particle(
        x: x,
        y: y,
        vx: cos(angle) * speed,
        vy: sin(angle) * speed - (smoke ? 20 : 40),
        life: 0.35 + _rng.nextDouble() * 0.45,
        size: smoke ? (14 + _rng.nextDouble() * 14) : (6 + _rng.nextDouble() * 7),
        color: color,
        isSmoke: smoke,
      ));
    }
  }

  void _addCallout(String text, double x, double y, Color color) {
    _callouts.add(CalloutText(text, x, y, color));
  }

  void _updateParticles(double dt) {
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
      if (p.life <= 0) _particles.removeAt(i);
    }
    for (int i = _callouts.length - 1; i >= 0; i--) {
      final c = _callouts[i];
      c.y -= 42 * dt;
      c.life -= dt;
      if (c.life <= 0) _callouts.removeAt(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: CourtPainter(
                p1: oldSchoolRoster[_selectedOldIdx],
                p2: newSchoolRoster[_selectedNewIdx],
                p1Sprite: _sprites[oldSchoolRoster[_selectedOldIdx].assetPath],
                p2Sprite: _sprites[newSchoolRoster[_selectedNewIdx].assetPath],
                p1X: _p1X,
                p1Y: _p1Y,
                p1Z: _p1Z,
                p1FacingRight: _p1FacingRight,
                p1Moving: _p1Moving,
                p1Stun: _p1Stun,
                p1Fire: _p1Fire,
                p1AnimPhase: _p1AnimPhase,
                p2X: _p2X,
                p2Y: _p2Y,
                p2Z: _p2Z,
                p2FacingRight: _p2FacingRight,
                p2Moving: _p2Moving,
                p2Stun: _p2Stun,
                p2Fire: _p2Fire,
                p2AnimPhase: _p2AnimPhase,
                bX: _bX,
                bY: _bY,
                bZ: _bZ,
                ballInAir: _ballOwner == 0,
                ballOnFire: (_p1OnFire && _ballOwner == 1) || (_p2OnFire && _ballOwner == 2),
                scoreOld: _scoreOld,
                scoreNew: _scoreNew,
                timeLeft: _timeLeft,
                crowdPulse: _crowdPulse,
                screenShake: _screenShake,
                particles: _particles,
                ballTrail: _ballTrail,
                callouts: _callouts,
                shotCharge: _isChargingShot ? _shotCharge : 0,
                showScoreboard: _state != GameState.menu,
              ),
            ),
          ),

          if (_state == GameState.playing) ...[
            Positioned(
              left: 16,
              top: 12,
              child: _buildFireBar('OLD SCHOOL', _p1Fire, const Color(0xFFFF5E00)),
            ),
            Positioned(
              right: 16,
              top: 12,
              child: _buildFireBar('NEW SCHOOL', _p2Fire, const Color(0xFF38BDF8)),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: GestureDetector(
                onPanStart: (d) => _joyStart = d.localPosition,
                onPanUpdate: (d) {
                  if (_joyStart == null) return;
                  final delta = d.localPosition - _joyStart!;
                  final dist = delta.distance;
                  const maxR = 46.0;
                  setState(() {
                    _joyDelta = dist > maxR ? delta / dist : delta / maxR;
                  });
                },
                onPanEnd: (_) => setState(() {
                  _joyDelta = Offset.zero;
                  _joyStart = null;
                }),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withOpacity(0.45),
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Center(
                    child: Transform.translate(
                      offset: _joyDelta * 30,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFF5E00),
                          border: Border.all(color: Colors.black, width: 3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 18,
              bottom: 18,
              child: Row(
                children: [
                  _buildActionButton(
                    label: _ballOwner == 1 ? 'CROSS' : 'STEAL',
                    color: const Color(0xFF38BDF8),
                    onTapDown: (_) => _triggerDribbleOrSteal(),
                  ),
                  const SizedBox(width: 14),
                  _buildActionButton(
                    label: _ballOwner == 1 ? 'SHOOT' : 'BLOCK',
                    color: const Color(0xFFFF5E00),
                    size: 84,
                    onTapDown: (_) {
                      if (_ballOwner == 1) {
                        setState(() {
                          _isChargingShot = true;
                          _shotCharge = 0.1;
                        });
                      } else if (_p1Z == 0) {
                        _p1Vz = 430;
                      }
                    },
                    onTapUp: (_) => _releaseShot(),
                  ),
                ],
              ),
            ),
          ],

          if (_state == GameState.menu) _buildMenuOverlay(),
          if (_state == GameState.gameover) _buildGameOverOverlay(),
        ],
      ),
    );
  }

  Widget _buildFireBar(String label, double value, Color color) {
    final isFull = value >= 100;
    return Container(
      width: 165,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isFull ? const Color(0xFFFFD166) : Colors.white, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isFull ? 'ON FIRE!' : label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
              color: isFull ? const Color(0xFFFFD166) : Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value / 100.0,
              minHeight: 8,
              backgroundColor: Colors.grey.shade800,
              valueColor: AlwaysStoppedAnimation<Color>(isFull ? const Color(0xFFFF5E00) : color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required Color color,
    double size = 72,
    required GestureTapDownCallback onTapDown,
    GestureTapUpCallback? onTapUp,
  }) {
    return GestureDetector(
      onTapDown: onTapDown,
      onTapUp: onTapUp,
      onTapCancel: () {
        if (_isChargingShot) _releaseShot();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: Colors.black, width: 4),
          boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(3, 4))],
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuOverlay() {
    final p1 = oldSchoolRoster[_selectedOldIdx];
    final p2 = newSchoolRoster[_selectedNewIdx];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.88),
            Colors.black.withOpacity(0.72),
            Colors.black.withOpacity(0.90),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            const Text(
              'ALL-STAR GAME : THE FINAL SHOT',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFD166),
                letterSpacing: 1.4,
                shadows: [Shadow(color: Color(0xFFFF5E00), offset: Offset(2, 2))],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _buildRosterColumn(
                      title: 'OLD SCHOOL (VOUS)',
                      roster: oldSchoolRoster,
                      selected: _selectedOldIdx,
                      accent: const Color(0xFFFF5E00),
                      onSelect: (i) => setState(() => _selectedOldIdx = i),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Image.asset(
                                  p1.assetPath,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.sports_basketball,
                                    size: 64,
                                    color: Color(0xFFFF5E00),
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  'VS',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    fontStyle: FontStyle.italic,
                                    shadows: [
                                      Shadow(color: Color(0xFFFF5E00), offset: Offset(2, 2)),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()..scale(-1.0, 1.0, 1.0),
                                  child: Image.asset(
                                    p2.assetPath,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.sports_basketball,
                                      size: 64,
                                      color: Color(0xFF38BDF8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        ElevatedButton(
                          onPressed: _startGame,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5E00),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Colors.white, width: 3),
                            ),
                          ),
                          child: const Text(
                            'JOUER (105 - 103)',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: _buildRosterColumn(
                      title: 'NEW SCHOOL (IA)',
                      roster: newSchoolRoster,
                      selected: _selectedNewIdx,
                      accent: const Color(0xFF38BDF8),
                      onSelect: (i) => setState(() => _selectedNewIdx = i),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRosterColumn({
    required String title,
    required List<PlayerData> roster,
    required int selected,
    required Color accent,
    required ValueChanged<int> onSelect,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 12),
          ),
          const SizedBox(height: 6),
          ...List.generate(roster.length, (i) {
            final p = roster[i];
            final isSel = i == selected;
            return GestureDetector(
              onTap: () => onSelect(i),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: isSel ? accent : Colors.black.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: isSel ? 2.5 : 1.2),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      height: 32,
                      child: Image.asset(
                        p.assetPath,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Text(
                          '#${p.number}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: isSel ? Colors.black : accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        p.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isSel ? Colors.black : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    final won = _scoreOld > _scoreNew;
    final draw = _scoreOld == _scoreNew;
    return Container(
      color: Colors.black.withOpacity(0.84),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              draw ? 'ÉGALITÉ !' : (won ? 'OLD SCHOOL VAINQUEUR !' : 'NEW SCHOOL VAINQUEUR !'),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: won ? const Color(0xFFFFD166) : const Color(0xFF38BDF8),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '$_scoreOld  -  $_scoreNew',
              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () => setState(() => _state = GameState.menu),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF5E00),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
              ),
              child: const Text('REJOUER', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
  }
}

// --- RENDU ANIME / COMICS AVEC ANIMATIONS DE COURSE ---

class CourtPainter extends CustomPainter {
  final PlayerData p1, p2;
  final ui.Image? p1Sprite, p2Sprite;
  final double p1X, p1Y, p1Z, p1Stun, p1Fire, p1AnimPhase;
  final double p2X, p2Y, p2Z, p2Stun, p2Fire, p2AnimPhase;
  final bool p1FacingRight, p2FacingRight, p1Moving, p2Moving;
  final double bX, bY, bZ;
  final bool ballInAir, ballOnFire, showScoreboard;
  final int scoreOld, scoreNew;
  final double timeLeft, crowdPulse, screenShake, shotCharge;
  final List<Particle> particles;
  final List<Offset> ballTrail;
  final List<CalloutText> callouts;

  CourtPainter({
    required this.p1,
    required this.p2,
    required this.p1Sprite,
    required this.p2Sprite,
    required this.p1X,
    required this.p1Y,
    required this.p1Z,
    required this.p1FacingRight,
    required this.p1Moving,
    required this.p1Stun,
    required this.p1Fire,
    required this.p1AnimPhase,
    required this.p2X,
    required this.p2Y,
    required this.p2Z,
    required this.p2FacingRight,
    required this.p2Moving,
    required this.p2Stun,
    required this.p2Fire,
    required this.p2AnimPhase,
    required this.bX,
    required this.bY,
    required this.bZ,
    required this.ballInAir,
    required this.ballOnFire,
    required this.showScoreboard,
    required this.scoreOld,
    required this.scoreNew,
    required this.timeLeft,
    required this.crowdPulse,
    required this.screenShake,
    required this.particles,
    required this.ballTrail,
    required this.callouts,
    required this.shotCharge,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _GameScreenState.courtW;
    final sy = size.height / _GameScreenState.courtH;

    canvas.save();
    if (screenShake > 0) {
      final r = Random();
      canvas.translate((r.nextDouble() - 0.5) * screenShake, (r.nextDouble() - 0.5) * screenShake);
    }
    canvas.scale(sx, sy);

    // 1. Tribunes & foule animée
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1000, 210), Paint()..color = const Color(0xFF141422));
    for (int row = 0; row < 4; row++) {
      for (int i = 0; i < 36; i++) {
        final bob = sin(crowdPulse + i * 0.7 + row) * 3.5;
        final cx = i * 29.0 + (row.isEven ? 0 : 12);
        final cy = 62.0 + row * 28.0 + bob;
        final headColor = (i + row) % 3 == 0
            ? const Color(0xFF2D2B42)
            : (i % 5 == 0 ? const Color(0xFF3E3556) : const Color(0xFF222133));
        canvas.drawCircle(Offset(cx, cy), 9, Paint()..color = headColor);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy + 16), width: 22, height: 18),
          Paint()..color = headColor,
        );
      }
    }

    // 2. Jumbotron central
    if (showScoreboard) {
      final jRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(345, 18, 310, 74),
        const Radius.circular(10),
      );
      canvas.drawRRect(jRect, Paint()..color = const Color(0xFF0A0A12));
      canvas.drawRRect(
        jRect,
        Paint()
          ..color = const Color(0xFFFFB703)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      _drawText(canvas, 'OLD', 385, 36, 13, const Color(0xFFFF5E00));
      _drawText(canvas, '$scoreOld', 385, 62, 26, Colors.white);
      _drawText(canvas, 'NEW', 615, 36, 13, const Color(0xFF38BDF8));
      _drawText(canvas, '$scoreNew', 615, 62, 26, Colors.white);
      final sec = timeLeft.ceil().toString().padLeft(2, '0');
      _drawText(
        canvas,
        '00:$sec',
        500,
        54,
        24,
        timeLeft < 10 ? const Color(0xFFFF3B30) : const Color(0xFFFFD166),
      );
    }

    // 3. Parquet bois doré
    final floorPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFC98A3C), Color(0xFFE5A952), Color(0xFFB8792E)],
      ).createShader(const Rect.fromLTWH(0, 175, 1000, 345));
    canvas.drawRect(const Rect.fromLTWH(0, 175, 1000, 345), floorPaint);

    final lineP = Paint()
      ..color = Colors.white.withOpacity(0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawLine(const Offset(0, 175), const Offset(1000, 175), lineP..color = Colors.black);
    canvas.drawLine(const Offset(500, 175), const Offset(500, 520), lineP..color = Colors.white70);
    canvas.drawCircle(const Offset(500, 345), 62, lineP);
    canvas.drawRect(const Rect.fromLTWH(0, 260, 175, 170), lineP);
    canvas.drawRect(const Rect.fromLTWH(825, 260, 175, 170), lineP);

    // 4. Paniers
    _drawHoop(canvas, _GameScreenState.hoopLeftX, true);
    _drawHoop(canvas, _GameScreenState.hoopRightX, false);

    // 5. Particules de poussière sous les joueurs
    for (final p in particles.where((pt) => pt.isSmoke)) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.size * (1.4 - alpha * 0.4),
        Paint()..color = p.color.withOpacity(alpha * 0.55),
      );
    }

    // 6. Traînée du ballon
    for (int i = 0; i < ballTrail.length; i++) {
      final t = (i + 1) / ballTrail.length;
      canvas.drawCircle(
        ballTrail[i],
        ballOnFire ? (16 * t) : (10 * t),
        Paint()
          ..color = (ballOnFire ? const Color(0xFFFF5E00) : Colors.orange)
              .withOpacity(t * (ballOnFire ? 0.6 : 0.25)),
      );
    }

    // 7. Joueurs (Vrais sprites PNG triés par profondeur Y)
    if (p1Y < p2Y) {
      _drawPlayer(canvas, p1, p1Sprite, p1X, p1Y, p1Z, p1FacingRight, p1Moving, p1Stun > 0, p1Fire >= 100, p1AnimPhase);
      _drawPlayer(canvas, p2, p2Sprite, p2X, p2Y, p2Z, p2FacingRight, p2Moving, p2Stun > 0, p2Fire >= 100, p2AnimPhase);
    } else {
      _drawPlayer(canvas, p2, p2Sprite, p2X, p2Y, p2Z, p2FacingRight, p2Moving, p2Stun > 0, p2Fire >= 100, p2AnimPhase);
      _drawPlayer(canvas, p1, p1Sprite, p1X, p1Y, p1Z, p1FacingRight, p1Moving, p1Stun > 0, p1Fire >= 100, p1AnimPhase);
    }

    // 8. Ballon
    canvas.drawOval(
      Rect.fromCenter(center: Offset(bX, bY + 6), width: 24, height: 10),
      Paint()..color = Colors.black.withOpacity(0.35),
    );
    final ballCenter = Offset(bX, bY - bZ);
    if (ballOnFire) {
      canvas.drawCircle(ballCenter, 22, Paint()..color = const Color(0xFFFF5E00).withOpacity(0.55));
    }
    canvas.drawCircle(ballCenter, ballInAir ? 15 : 13, Paint()..color = const Color(0xFFF26419));
    canvas.drawCircle(
      ballCenter,
      ballInAir ? 15 : 13,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // 9. Jauge de timing de tir
    if (shotCharge > 0) {
      final bx = p1X - 42;
      final by = p1Y - p1Z - 175;
      canvas.drawRect(Rect.fromLTWH(bx, by, 84, 13), Paint()..color = Colors.black);
      canvas.drawRect(Rect.fromLTWH(bx + 54, by, 18, 13), Paint()..color = const Color(0xFF4ADE80));
      canvas.drawRect(
        Rect.fromLTWH(bx, by, 84 * shotCharge, 13),
        Paint()..color = shotCharge > 0.65 && shotCharge < 0.88 ? Colors.yellow : Colors.orange,
      );
      canvas.drawRect(
        Rect.fromLTWH(bx, by, 84, 13),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    // 10. Étincelles & flammes
    for (final p in particles.where((pt) => !pt.isSmoke)) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.size * alpha,
        Paint()..color = p.color.withOpacity(alpha * 0.9),
      );
    }

    // 11. Callouts comics
    for (final c in callouts) {
      _drawText(canvas, c.text, c.x, c.y, 24, c.color);
    }

    canvas.restore();
  }

  void _drawHoop(Canvas canvas, double x, bool isLeft) {
    final postX = isLeft ? x - 48 : x + 48;
    final outline = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    canvas.drawRect(Rect.fromLTWH(postX - 7, 150, 14, 175), Paint()..color = const Color(0xFF2B2D42));
    canvas.drawRect(Rect.fromLTWH(postX - 7, 150, 14, 175), outline);

    final boardX = isLeft ? x - 20 : x + 10;
    canvas.drawRect(Rect.fromLTWH(boardX, 125, 10, 82), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(boardX, 125, 10, 82), outline);

    canvas.drawRect(
      Rect.fromCenter(center: Offset(x, _GameScreenState.hoopY), width: 38, height: 7),
      Paint()..color = const Color(0xFFFF4D00),
    );
    final netPath = Path()
      ..moveTo(x - 16, _GameScreenState.hoopY + 3)
      ..lineTo(x - 9, _GameScreenState.hoopY + 34)
      ..lineTo(x + 9, _GameScreenState.hoopY + 34)
      ..lineTo(x + 16, _GameScreenState.hoopY + 3);
    canvas.drawPath(
      netPath,
      Paint()
        ..color = Colors.white.withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  void _drawPlayer(
    Canvas canvas,
    PlayerData data,
    ui.Image? sprite,
    double x,
    double y,
    double z,
    bool facingRight,
    bool moving,
    bool stunned,
    bool onFire,
    double phase,
  ) {
    final s = data.heightScale;

    // Ombre dynamique au sol
    final shadowScale = (1.0 - (z / 260.0)).clamp(0.45, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, y + 6),
        width: 68 * s * shadowScale,
        height: 22 * shadowScale,
      ),
      Paint()..color = Colors.black.withOpacity(0.38 * shadowScale),
    );

    canvas.save();
    canvas.translate(x, y - z);

    // Aura ON FIRE sous le joueur
    if (onFire) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, -70 * s), width: 88 * s, height: 148 * s),
        Paint()..color = const Color(0xFFFF5E00).withOpacity(0.30),
      );
    }

    // Inclinaison dynamique de course / saut / ankle-breaker
    if (stunned) {
      canvas.rotate(0.38);
    } else if (z > 5) {
      canvas.rotate(facingRight ? 0.14 : -0.14);
    } else if (moving) {
      final runTilt = sin(phase * 1.6) * 0.08 + (facingRight ? 0.08 : -0.08);
      canvas.rotate(runTilt);
    }

    // Rebond + effet Squash & Stretch à chaque foulée
    final stride = moving ? sin(phase * 2.2).abs() : 0.0;
    final bob = stride * 12.0;
    canvas.translate(0, -bob);

    final stretchY = z > 10 ? 1.08 : (moving ? (1.0 - stride * 0.06 + (1 - stride) * 0.05) : 1.0);
    final stretchX = 1.0 / stretchY;
    canvas.scale(stretchX, stretchY);

    if (sprite != null) {
      final drawH = 152.0 * s;
      final drawW = drawH * (sprite.width / sprite.height);

      if (!facingRight) {
        canvas.scale(-1.0, 1.0);
      }

      final src = Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble());
      final dst = Rect.fromLTWH(-drawW / 2, -drawH + 10, drawW, drawH);
      canvas.drawImageRect(sprite, src, dst, Paint()..filterQuality = FilterQuality.medium);
    } else {
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -56 * s), width: 38 * s, height: 54 * s),
        const Radius.circular(8),
      );
      canvas.drawRRect(r, Paint()..color = data.jerseyColor);
      _drawText(canvas, data.number, 0, -56 * s, 18 * s, Colors.white);
    }

    canvas.restore();
  }

  void _drawText(Canvas canvas, String text, double x, double y, double size, Color color) {
    final tpStroke = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5
            ..color = Colors.black,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tpStroke.paint(canvas, Offset(x - tpStroke.width / 2, y - tpStroke.height / 2));

    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CourtPainter oldDelegate) => true;
}
