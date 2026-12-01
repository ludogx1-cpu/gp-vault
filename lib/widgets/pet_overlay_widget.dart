import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_constants.dart';
import '../src/firebase_service.dart';
import '../src/user_provider.dart';
import '../utils/pet_events.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'pet/pet_sprite_widget.dart';
import 'pet/pet_collar_painter.dart';
import 'pet/pet_depth_perspective.dart';
import 'pet/speech_bubble_widget.dart';
import 'pet/poo_layer_widget.dart';
import 'pet/fetch_ball_widget.dart';

double globalMouseX = 0;
double globalMouseY = 0;

class PetOverlayWidget extends StatefulWidget {
  const PetOverlayWidget({super.key});

  @override
  State<PetOverlayWidget> createState() => _PetOverlayWidgetState();
}

class _PetOverlayWidgetState extends State<PetOverlayWidget>
    with TickerProviderStateMixin {
  String _stage = 'baby';
  Timer? _statusTimer;
  Timer? _moveTimer;
  Timer? _chaseTimer;

  // Stats
  double _hunger = 50;
  double _happiness = 50;
  double _energy = 100;
  int _lastBoopTime = 0;
  String _petName = 'Golden Paw Shiba';
  List<String> _equippedAccessories = [];

  // 2.5D Continuous Position & Camera Depth Interpolation
  double _startX = 120;
  double _startY = 220;
  double _petX = 120;
  double _petY = 220;
  double _startCloseUpFactor = 0.0;
  double _targetCloseUpFactor = 0.0;
  Curve _moveCurve = Curves.easeInOut;
  bool _positionInitialized = false;

  bool _facingRight = true;
  bool _isWandering = false;
  bool _isCloseUp = false;
  bool _isChasing = false;
  bool _isSleepingOverlay = false;

  // Kennel: the Shiba walks into it to sleep (top-left of the play area).
  bool _inKennel = false;
  bool _kennelWalkPending = false;
  bool _isSick = false;
  int _sleepingUntil = 0;
  bool _userWantsSleep = false;
  int _lastStrokeTime = 0;

  // Animations
  late AnimationController _moveController;
  late AnimationController _ballFlightController;
  late AnimationController _shakeController;
  late AnimationController _walkController;
  late AnimationController _boopController;
  late AnimationController _trickController;
  late AnimationController _idleController;
  late AnimationController _reactionController;

  String _currentTrick = '';
  String _reactionEmoji = '';
  StreamSubscription? _trickSubscription;
  StreamSubscription? _sleepSubscription;
  StreamSubscription? _ballSubscription;
  StreamSubscription? _collarSubscription;
  StreamSubscription? _refreshSubscription;
  StreamSubscription? _reactionSubscription;
  StreamSubscription<User?>? _authSubscription;

  // Fetch Mechanics (with 2.5D flight & perspective)
  String _equippedBall = 'white';
  bool _isFetching = false;
  bool _isReturning = false;
  bool _isBallDragging = false;
  double _ballStartX = 400;
  double _ballStartY = 400;
  double _ballX = 400;
  double _ballY = 400;
  double _panStartBallX = 400;
  double _panStartBallY = 400;
  double _flightArcHeight = 85.0;
  bool _ballInitialized = false;
  final List<(Offset, int)> _recentDragSamples = [];

  // Speech Bubble
  String _currentSpeech = '';
  Timer? _speechTimer;

  // Poos
  final List<PooData> _poos = [];
  final Random _random = Random();

  double get _moveProgress =>
      _moveController.isAnimating
          ? _moveCurve.transform(_moveController.value)
          : (_moveController.status == AnimationStatus.completed ? 1.0 : 0.0);

  double get _currentPetX =>
      lerpDouble(_startX, _petX, _moveProgress) ?? _petX;

  double get _currentPetY =>
      lerpDouble(_startY, _petY, _moveProgress) ?? _petY;

  double get _currentCloseUpFactor =>
      lerpDouble(_startCloseUpFactor, _targetCloseUpFactor, _moveProgress) ??
      _targetCloseUpFactor;

  double get _ballFlightProgress =>
      _ballFlightController.isAnimating
          ? Curves.easeOutCubic.transform(_ballFlightController.value)
          : (_ballFlightController.status == AnimationStatus.completed
                ? 1.0
                : 0.0);

  double get _currentBallX =>
      lerpDouble(_ballStartX, _ballX, _ballFlightProgress) ?? _ballX;

  double get _currentBallY =>
      lerpDouble(_ballStartY, _ballY, _ballFlightProgress) ?? _ballY;

  @override
  void initState() {
    super.initState();

    _moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
      value: 1.0,
    );
    _ballFlightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _walkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _boopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _trickController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
    _reactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _listenForEvents();

    _fetchPetStatus();
    _statusTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _fetchPetStatus(),
    );

    // Start 2.5D wandering loop
    _moveTimer = Timer.periodic(
      const Duration(seconds: 7),
      (_) => _movePetRandomly(),
    );

    // Start speech loop
    _speechTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => _updateSpeech(),
    );

    // Load saved sleep state
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        _userWantsSleep = prefs.getBool('pet_sleeping') ?? false;
        _isSleepingOverlay = _userWantsSleep;
      });
    });
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _moveTimer?.cancel();
    _chaseTimer?.cancel();
    _speechTimer?.cancel();
    _trickSubscription?.cancel();
    _sleepSubscription?.cancel();
    _ballSubscription?.cancel();
    _collarSubscription?.cancel();
    _refreshSubscription?.cancel();
    _reactionSubscription?.cancel();
    _authSubscription?.cancel();
    _moveController.dispose();
    _ballFlightController.dispose();
    _shakeController.dispose();
    _walkController.dispose();
    _boopController.dispose();
    _trickController.dispose();
    _idleController.dispose();
    _reactionController.dispose();
    super.dispose();
  }

  /// Smoothly walks the Shiba from its exact current 2.5D coordinates & depth
  /// to `(targetX, targetY)`, syncing step bounces, facing direction, and DoF focus.
  void _animatePetTo(
    double targetX,
    double targetY, {
    required Duration duration,
    bool closeUp = false,
    Curve curve = Curves.easeInOut,
  }) {
    if (!mounted) return;
    final curX = _currentPetX;
    final curY = _currentPetY;
    final curCloseUp = _currentCloseUpFactor;

    setState(() {
      if ((targetX - curX).abs() > 4.0) {
        _facingRight = targetX >= curX;
      }
      _startX = curX;
      _startY = curY;
      _petX = targetX;
      _petY = targetY;
      _isCloseUp = closeUp;
      _startCloseUpFactor = curCloseUp;
      _targetCloseUpFactor = closeUp ? 1.0 : 0.0;
      _moveCurve = curve;
    });

    _moveController.duration = duration;
    if (!_walkController.isAnimating) {
      _walkController.repeat(reverse: true);
    }

    _moveController.forward(from: 0.0).then((_) {
      if (mounted &&
          !_moveController.isAnimating &&
          !_isChasing &&
          !_isFetching &&
          !_isReturning) {
        _walkController.stop();
        setState(() {});
      }
    });
  }

  (double, double) _horizontalBounds(Size size) {
    final double minX = 24.0;
    final double maxX = max(minX + 40.0, size.width - 124.0);
    return (minX, maxX);
  }

  /// Computes a poo position in the open left/right floor margins outside the
  /// center web page column and HTML iframes so poos are never hidden underneath
  /// page cards or platform-view iframes.
  Offset _spawnPooPosition(Size size, int index) {
    final minY = PetDepthPerspective.minYForScreen(size.height) + 45.0;
    final maxY = PetDepthPerspective.maxYForScreen(size.height);
    final py = minY + _random.nextDouble() * max(60.0, maxY - minY);

    if (size.width >= 900) {
      final centerHalfWidth = min(410.0, size.width * 0.34);
      final centerX = size.width / 2.0;
      final leftMin = 24.0;
      final leftMax = max(leftMin + 24.0, centerX - centerHalfWidth - 62.0);
      final rightMin = min(
        size.width - 96.0,
        centerX + centerHalfWidth + 14.0,
      );
      final rightMax = max(rightMin + 24.0, size.width - 68.0);

      final useLeftLane = (index % 2 == 0)
          ? (_random.nextDouble() < 0.7)
          : (_random.nextDouble() < 0.3);
      final px = useLeftLane
          ? (leftMin + _random.nextDouble() * max(16.0, leftMax - leftMin))
          : (rightMin + _random.nextDouble() * max(16.0, rightMax - rightMin));
      return Offset(px, py);
    }

    // On narrower screens, prefer the outer left/right edges away from centered iframes
    final placeLeft = (index % 2 == 0);
    final maxSafeX = max(64.0, size.width - 68.0);
    final px = placeLeft
        ? (16.0 + _random.nextDouble() * min(56.0, maxSafeX * 0.22))
        : max(16.0, maxSafeX - _random.nextDouble() * min(56.0, maxSafeX * 0.22));
    return Offset(px, py);
  }

  void _triggerReaction(String emoji) {
    if (!mounted) return;
    setState(() => _reactionEmoji = emoji);
    _reactionController.forward(from: 0.0).then((_) {
      if (mounted) setState(() => _reactionEmoji = '');
    });
  }

  void _listenForEvents() {
    _trickSubscription = PetEvents.trickStream.listen((trickName) {
      _playTrickAnimation(trickName);
      _triggerReaction('✨');
    });

    _sleepSubscription = PetEvents.sleepStream.listen((sleep) {
      if (mounted) {
        setState(() {
          _userWantsSleep = sleep;

          bool boopReady =
              (DateTime.now().millisecondsSinceEpoch - _lastBoopTime) >=
              (29 * 60 * 1000);

          if (_poos.isNotEmpty || boopReady || _isSick) {
            _isSleepingOverlay = false;
          } else {
            _isSleepingOverlay = sleep;
          }
        });
      }
    });

    _ballSubscription = PetEvents.equipBallStream.listen((color) {
      if (mounted) setState(() => _equippedBall = color);
    });

    _collarSubscription = PetEvents.equipCollarStream.listen((collars) {
      if (mounted) {
        setState(() => _equippedAccessories = List<String>.from(collars));
      }
    });

    _refreshSubscription = PetEvents.refreshStream.listen((_) {
      if (mounted) _fetchPetStatus();
    });

    _reactionSubscription = PetEvents.reactionStream.listen((emoji) {
      if (mounted) {
        _triggerReaction(emoji);
        _shakeController.forward(from: 0.0);
      }
    });

    if (Firebase.apps.isNotEmpty) {
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen((
        user,
      ) {
        if (user != null && mounted) {
          _fetchPetStatus();
        }
      });
    }
  }

  void _playTrickAnimation(String trickName) {
    if (!mounted) return;
    setState(() => _currentTrick = trickName);
    _trickController.forward(from: 0).then((_) {
      if (mounted) setState(() => _currentTrick = '');
    });
  }

  Future<void> _fetchPetStatus() async {
    try {
      final headers = await getAuthHeaders();
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/pet-status'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] && data['pet'] != null && mounted) {
          final wasEgg = _stage == 'egg';
          setState(() {
            _stage = data['pet']['stage'];
            _hunger = (data['pet']['hunger'] as num).toDouble();
            _happiness = (data['pet']['happiness'] as num).toDouble();
            _energy = (data['pet']['energy'] as num).toDouble();
            _lastBoopTime = data['pet']['last_boop_time'] ?? 0;
            _petName = data['pet']['name'] ?? 'Golden Paw Shiba';
            _equippedBall = data['pet']['equipped_ball'] ?? 'white';
            _equippedAccessories = PetCollars.normalizeList(
              List<String>.from(data['pet']['equipped_accessories'] ?? []),
            );

            if (_stage != 'egg') {
              _isWandering = true;
            } else {
              _isWandering = false;
              if (_random.nextDouble() > 0.5) {
                _shakeController.forward(from: 0.0);
              }
            }

            _isSick = data['pet']['sick'] ?? false;
            _sleepingUntil = data['pet']['sleeping_until'] ?? 0;

            int pendingPoos = data['pet']['pending_poos'] ?? 0;

            final now = DateTime.now().millisecondsSinceEpoch;
            bool boopReady = (now - _lastBoopTime) >= (29 * 60 * 1000);

            SharedPreferences.getInstance().then((prefs) {
              bool userWantsSleep = prefs.getBool('pet_sleeping') ?? false;
              if (mounted) {
                setState(() {
                  _userWantsSleep = userWantsSleep;
                  if (pendingPoos > 0 || boopReady || _isSick) {
                    _isSleepingOverlay = false;
                  } else {
                    _isSleepingOverlay = userWantsSleep;
                  }
                });
              }
            });

            // Spawn poos in open floor lanes outside the center web page / iframes
            if (pendingPoos > _poos.length) {
              final size = MediaQuery.of(context).size;
              int toAdd = pendingPoos - _poos.length;
              for (int i = 0; i < toAdd; i++) {
                final pos = _spawnPooPosition(size, _poos.length + i);
                _poos.add(
                  PooData(
                    id:
                        DateTime.now().millisecondsSinceEpoch.toString() +
                        i.toString(),
                    x: pos.dx,
                    y: pos.dy,
                  ),
                );
              }
            } else if (pendingPoos < _poos.length) {
              _poos.removeRange(0, _poos.length - pendingPoos);
            }
          });

          if (wasEgg && _stage != 'egg' && mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _movePetRandomly();
            });
          }
        }
      }
    } catch (e) {
      // ignore
    }
  }

  void _updateSpeech() {
    if (!mounted || _isSleepingOverlay || _stage == 'egg') return;

    if (_random.nextDouble() > 0.5) {
      setState(() => _currentSpeech = '');
      return;
    }

    String text = '';
    double avgStats = (_hunger + _happiness + _energy) / 3;

    if (_isSick || avgStats < 30) {
      const needy = [
        "I'm hungry! Please feed me.",
        "I need a nap... zZz",
        "Can we play fetch?",
        "I'm feeling a bit neglected...",
      ];
      text = needy[_random.nextInt(needy.length)];
    } else if (avgStats >= 30 && avgStats < 75) {
      const gpInfo = [
        "Did you know? You get 20% of your friends' claims for life!",
        "Boop my nose every 30 mins for a little DOGE bonus!",
        "Check the Updates Board to stay informed.",
        "Have you checked the Bonus Vault?",
        "Don't forget to walk me every 3 hours.",
      ];
      text = gpInfo[_random.nextInt(gpInfo.length)];
    } else {
      const cryptoInfo = [
                "Remember to do your own research (DYOR) before investing.",
        "Dogecoin was created in 2013 as a joke!",
        "Never invest more than you can afford to lose.",
        "Golden Paw is a game first. Play for fun!",
        "Take a break if you need one. I'll be here! 🐾",
        "Crypto prices go up AND down. Never risk money you need.",
      ];
      text = cryptoInfo[_random.nextInt(cryptoInfo.length)];
    }

    setState(() => _currentSpeech = text);

    Future.delayed(const Duration(seconds: 8), () {
      if (mounted && _currentSpeech == text) {
        setState(() => _currentSpeech = '');
      }
    });
  }

  void _say(String text) {
    if (!mounted) return;
    setState(() => _currentSpeech = text);
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted && _currentSpeech == text) {
        setState(() => _currentSpeech = '');
      }
    });
  }

  void _resumeWandering() {
    _moveTimer?.cancel();
    if (mounted && _stage != 'egg') {
      _isWandering = true;
      _moveTimer = Timer.periodic(
        const Duration(seconds: 7),
        (_) => _movePetRandomly(),
      );
    }
  }

  void _movePetRandomly() {
    if (!_isWandering || !mounted) return;
    if (_isSleepingOverlay && _stage != 'egg') return;
    if (_sleepingUntil > DateTime.now().millisecondsSinceEpoch) return;
    if (_isFetching || _isReturning) return;

    if (!_isCloseUp &&
        !_isChasing &&
        _stage != 'egg' &&
        (globalMouseX > 0 || globalMouseY > 0) &&
        _random.nextDouble() < 0.15) {
      _startChasingMouse();
      return;
    }

    final size = MediaQuery.of(context).size;
    final minY = PetDepthPerspective.minYForScreen(size.height);
    final maxY = PetDepthPerspective.maxYForScreen(size.height);
    final (minX, maxX) = _horizontalBounds(size);

    final now = DateTime.now().millisecondsSinceEpoch;
    bool boopReady = !_isSick && (now - _lastBoopTime) >= (29 * 60 * 1000);

    if (boopReady) {
      // Walk right up to the front-center camera lens for a close-up Boop!
      final targetX = ((size.width / 2) - 50).clamp(minX, maxX);
      final targetY = maxY;
      if (_isCloseUp &&
          !_moveController.isAnimating &&
          (_petX - targetX).abs() < 8 &&
          (_petY - targetY).abs() < 8) {
        // Already arrived at the camera lens waiting for a boop
        return;
      }
      final dist = Offset(
        targetX - _currentPetX,
        targetY - _currentPetY,
      ).distance;
      final ms = (dist * 8.5).round().clamp(1800, 4200);
      _animatePetTo(
        targetX,
        targetY,
        duration: Duration(milliseconds: ms),
        closeUp: true,
        curve: Curves.easeInOutCubic,
      );
      return;
    }

    // Varied 2.5D depth waypoints:
    // ~34% far background (small + soft DoF blur),
    // ~34% close foreground (large + crisp focus),
    // ~32% midground roam.
    final spanY = max(80.0, maxY - minY);
    final zoneRoll = _random.nextDouble();
    double targetY;
    if (zoneRoll < 0.34) {
      targetY = minY + _random.nextDouble() * (spanY * 0.30);
    } else if (zoneRoll < 0.68) {
      targetY = minY + (spanY * 0.70) + _random.nextDouble() * (spanY * 0.30);
    } else {
      targetY = minY + (spanY * 0.28) + _random.nextDouble() * (spanY * 0.44);
    }

    final targetX = minX + _random.nextDouble() * max(20.0, maxX - minX);
    final dist = Offset(
      targetX - _currentPetX,
      targetY - _currentPetY,
    ).distance;
    final ms = (dist * 9.0).round().clamp(2200, 4800);

    _animatePetTo(
      targetX,
      targetY,
      duration: Duration(milliseconds: ms),
      closeUp: false,
      curve: Curves.easeInOut,
    );
  }

  void _startChasingMouse() {
    _isChasing = true;
    _moveTimer?.cancel();

    _chaseTimer = Timer.periodic(const Duration(milliseconds: 950), (timer) {
      if (!mounted) return;
      final size = MediaQuery.of(context).size;
      final minY = PetDepthPerspective.minYForScreen(size.height);
      final maxY = PetDepthPerspective.maxYForScreen(size.height);
      final targetX = (globalMouseX - 50.0)
          .clamp(15.0, max(20.0, size.width - 115.0))
          .toDouble();
      final targetY = (globalMouseY - 50.0).clamp(minY, maxY).toDouble();

      _animatePetTo(
        targetX,
        targetY,
        duration: const Duration(milliseconds: 900),
        closeUp: false,
        curve: Curves.easeOutCubic,
      );

      if (timer.tick >= 10) {
        _stopChasingMouse();
      }
    });
  }

  void _stopChasingMouse() {
    _isChasing = false;
    _chaseTimer?.cancel();
    if (mounted) {
      _walkController.stop();
      _moveTimer = Timer.periodic(
        const Duration(seconds: 7),
        (_) => _movePetRandomly(),
      );
    }
  }

  Future<void> _cleanPoo(String pooId) async {
    setState(() {
      _poos.removeWhere((p) => p.id == pooId);
    });
    _triggerReaction('✨');

    try {
      final headers = await getAuthHeaders();
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/pet-clean-poo'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success']) {
        PetEvents.notifyStatusChanged();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Cleaned up! +${data['reward']} DOGE',
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['error'] ?? 'Failed to clean'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _boopPet() async {
    if (_isSick || _stage == 'egg') return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final int elapsed = now - _lastBoopTime;
    const int cooldownMs = 29 * 60 * 1000;

    if (elapsed < cooldownMs) {
      final remainingMin = ((cooldownMs - elapsed) / 60000).ceil();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pet is resting! Next boop ready in $remainingMin min.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    _boopController.forward().then((_) {
      if (mounted) _boopController.reverse();
    });
    _triggerReaction('💖');

    final prevBoopTime = _lastBoopTime;
    setState(() {
      _lastBoopTime = now;
      _isCloseUp = false;
    });

    try {
      final headers = await getAuthHeaders();
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/pet-boop'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success']) {
        PetEvents.notifyStatusChanged();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Boop! +${data['reward']} DOGE ❤️',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
        // Trot happily off into the room after being booped!
        _movePetRandomly();
      } else {
        if (mounted) {
          setState(() {
            _lastBoopTime = prevBoopTime;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                data['error'] ?? 'Boop failed. Please try again!',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _lastBoopTime = prevBoopTime;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Network error booping pet. Please try again!'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onBallPanStart(DragStartDetails details) {
    if (_isFetching || _isReturning || _stage == 'egg') return;

    final isSleeping = _isSleepingOverlay || _sleepingUntil > DateTime.now().millisecondsSinceEpoch;
    if (isSleeping) {
      _triggerReaction('💤');
      _say("Zzz... $_petName is sleeping soundly!");
      return;
    }
    if (_isSick) {
      _triggerReaction('🤒');
      _say("$_petName feels too unwell for fetch!");
      return;
    }

    _ballFlightController.stop();
    _ballFlightController.reset();
    setState(() {
      _isBallDragging = true;
      _panStartBallX = _ballX;
      _panStartBallY = _ballY;
      _recentDragSamples.clear();
      _recentDragSamples.add((Offset.zero, DateTime.now().millisecondsSinceEpoch));
    });
  }

  void _onBallPanUpdate(DragUpdateDetails details) {
    if (_isFetching || _isReturning || _stage == 'egg' || !_isBallDragging) return;
    _ballFlightController.stop();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _recentDragSamples.add((details.delta, nowMs));
    if (_recentDragSamples.length > 8) {
      _recentDragSamples.removeAt(0);
    }
    setState(() {
      _ballX += details.delta.dx;
      _ballY += details.delta.dy;
      _ballStartX = _ballX;
      _ballStartY = _ballY;
    });
  }

  void _onBallPanCancel() {
    if (_isFetching || _isReturning) return;
    setState(() {
      _isBallDragging = false;
      _recentDragSamples.clear();
    });
  }

  void _onBallTap() {
    if (_isFetching || _isReturning || _stage == 'egg' || !mounted) return;

    final isSleeping = _isSleepingOverlay || _sleepingUntil > DateTime.now().millisecondsSinceEpoch;
    if (isSleeping) {
      _triggerReaction('💤');
      _say("Zzz... $_petName is sleeping soundly!");
      return;
    }
    if (_isSick) {
      _triggerReaction('🤒');
      _say("$_petName feels too unwell for fetch!");
      return;
    }

    final size = MediaQuery.of(context).size;
    final throwRight = _facingRight || _currentBallX < (size.width / 2);
    final tossDir = Offset(throwRight ? 0.85 : -0.85, -0.65);
    _launchBallWithVector(velocity: tossDir * 380.0, displacement: tossDir * 90.0);
  }

  void _onBallPanEnd(DragEndDetails details) {
    if (_isFetching || _isReturning || _stage == 'egg') return;
    if (!_isBallDragging) return;
    setState(() => _isBallDragging = false);

    // 1. Gesture velocity
    final gestureVel = details.velocity.pixelsPerSecond;

    // 2. Velocity from recent drag history (crucial on Web/touch)
    Offset historyVel = Offset.zero;
    if (_recentDragSamples.length >= 2) {
      final dt = (_recentDragSamples.last.$2 - _recentDragSamples.first.$2) / 1000.0;
      if (dt > 0.015 && dt < 0.35) {
        Offset totalDelta = Offset.zero;
        for (final s in _recentDragSamples) {
          totalDelta += s.$1;
        }
        historyVel = totalDelta / dt;
      }
    }

    final effectiveVel = gestureVel.distance >= historyVel.distance ? gestureVel : historyVel;
    final totalDisp = Offset(_ballX - _panStartBallX, _ballY - _panStartBallY);

    _launchBallWithVector(velocity: effectiveVel, displacement: totalDisp);
  }

  void _launchBallWithVector({required Offset velocity, required Offset displacement}) {
    if (_isFetching || _isReturning || _stage == 'egg' || !mounted) return;

    final size = MediaQuery.of(context).size;
    final minY = PetDepthPerspective.minYForScreen(size.height) + 20.0;
    final maxY = PetDepthPerspective.maxYForScreen(size.height) + 35.0;
    final (minX, maxX) = _horizontalBounds(size);

    final curBX = _currentBallX;
    final curBY = _currentBallY;

    Offset throwDir;
    double throwDist;

    if (velocity.distance >= 90.0) {
      // High-momentum flick or throw
      throwDir = velocity / velocity.distance;
      // Ensure ball arcs upwards gracefully
      if (throwDir.dy > -0.25) {
        throwDir = Offset(throwDir.dx, -0.45);
        throwDir = throwDir / throwDir.distance;
      }
      throwDist = (velocity.distance * 1.6).clamp(320.0, 750.0);
    } else if (displacement.distance >= 15.0) {
      // Drag & release toss
      throwDir = displacement / displacement.distance;
      if (throwDir.dy > -0.25) {
        throwDir = Offset(throwDir.dx, -0.45);
        throwDir = throwDir / throwDir.distance;
      }
      throwDist = (displacement.distance * 4.5).clamp(300.0, 700.0);
    } else {
      // Tap or gentle nudge: toss forward into the open room
      final throwRight = _facingRight || curBX < (size.width / 2);
      throwDir = Offset(throwRight ? 0.85 : -0.85, -0.60);
      throwDir = throwDir / throwDir.distance;
      throwDist = 400.0;
    }

    // Projected landing coordinates
    double targetX = (curBX + (throwDir.dx * throwDist)).clamp(minX + 10.0, maxX - 10.0);
    double targetY = (curBY + (throwDir.dy * throwDist)).clamp(minY + 20.0, maxY - 20.0);

    // Guarantee the ball travels at least 220px across the yard so the dog gets a fun sprint!
    final actualDist = Offset(targetX - curBX, targetY - curBY).distance;
    if (actualDist < 220.0) {
      final fallbackDir = Offset(
        curBX < (size.width / 2) ? 1.0 : -1.0,
        -0.55,
      );
      final normFallback = fallbackDir / fallbackDir.distance;
      targetX = (curBX + normFallback.dx * 350.0).clamp(minX + 10.0, maxX - 10.0);
      targetY = (curBY + normFallback.dy * 350.0).clamp(minY + 20.0, maxY - 20.0);
    }

    _startFetchFlight(targetX, targetY);
  }

  Future<void> _startFetchFlight(double targetX, double targetY) async {
    if (!mounted) return;

    // Immediately halt mouse chasing and wandering timers so nothing interrupts the dog
    _stopChasingMouse();
    _moveTimer?.cancel();

    final curBX = _currentBallX;
    final curBY = _currentBallY;
    final flightDist = Offset(targetX - curBX, targetY - curBY).distance;

    // Parabolic flight arc scaled by distance
    final arcHeight = (flightDist * 0.28).clamp(65.0, 140.0);
    final flightDurationMs = (flightDist * 1.15).round().clamp(600, 950);

    setState(() {
      _isFetching = true;
      _ballStartX = curBX;
      _ballStartY = curBY;
      _ballX = targetX;
      _ballY = targetY;
      _flightArcHeight = arcHeight;
    });

    _ballFlightController.stop();
    _ballFlightController.reset();
    _ballFlightController.duration = Duration(milliseconds: flightDurationMs);
    _ballFlightController.forward(from: 0.0);

    // Shiba perks up immediately, barks happily and tracks the ball flight!
    _triggerReaction('👀');
    final size = MediaQuery.of(context).size;
    final (minX, maxX) = _horizontalBounds(size);
    final ballRightOfPet = targetX >= _currentPetX;
    setState(() {
      _facingRight = ballRightOfPet;
    });

    try {
      // 1. Wait for ball to land
      await Future.delayed(Duration(milliseconds: flightDurationMs));
      if (!mounted) return;

      // 2. Shiba detects the landing position and sprints over!
      final targetPetX = (ballRightOfPet ? (targetX - 45.0) : (targetX + 12.0)).clamp(minX, maxX);
      final targetPetY = (targetY - 50.0).clamp(
        PetDepthPerspective.minYForScreen(size.height),
        PetDepthPerspective.maxYForScreen(size.height),
      );

      _isChasing = true;
      final chaseDist = Offset(targetPetX - _currentPetX, targetPetY - _currentPetY).distance;
      final chaseDurationMs = (chaseDist * 4.2).round().clamp(650, 1400);

      _animatePetTo(
        targetPetX,
        targetPetY,
        duration: Duration(milliseconds: chaseDurationMs),
        closeUp: false,
        curve: Curves.easeOutCubic,
      );

      await Future.delayed(Duration(milliseconds: chaseDurationMs + 40));
      if (!mounted) return;

      // 3. Shiba scoops up the ball in mouth!
      _triggerReaction('🎾');
      await Future.delayed(const Duration(milliseconds: 320));
      if (!mounted) return;

      // 4. Shiba proudly trots back towards the player carrying the ball!
      final returnX = ((size.width / 2) + (_random.nextDouble() * 100.0 - 50.0)).clamp(minX, maxX);
      final returnY = (PetDepthPerspective.minYForScreen(size.height) +
          (PetDepthPerspective.maxYForScreen(size.height) - PetDepthPerspective.minYForScreen(size.height)) * 0.60);

      setState(() {
        _isChasing = false;
        _isReturning = true;
      });

      final returnDist = Offset(returnX - _currentPetX, returnY - _currentPetY).distance;
      final returnDurationMs = (returnDist * 5.2).round().clamp(1000, 2000);

      _animatePetTo(
        returnX,
        returnY,
        duration: Duration(milliseconds: returnDurationMs),
        closeUp: false,
        curve: Curves.easeInOut,
      );

      await Future.delayed(Duration(milliseconds: returnDurationMs + 40));
      if (!mounted) return;

      // 5. Dog arrives, drops the ball neatly at user's feet, and wags happily!
      _walkController.stop();
      _triggerReaction('❤️');
      setState(() {
        _ballX = _currentPetX + (_facingRight ? 52.0 : 14.0);
        _ballY = _currentPetY + 58.0;
        _ballStartX = _ballX;
        _ballStartY = _ballY;
        _isFetching = false;
        _isReturning = false;
        _isChasing = false;
      });

      _recordFetchResult();
    } finally {
      if (mounted) {
        _isFetching = false;
        _isReturning = false;
        _isChasing = false;
        _isBallDragging = false;
        _ballFlightController.reset();
        _resumeWandering();
      }
    }
  }

  Future<void> _recordFetchResult() async {
    try {
      final headers = await getAuthHeaders();
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/pet-fetch'),
        headers: headers,
      );
      final data = jsonDecode(response.body);
      if (data['success']) {
        int clicks = data['clicks'] ?? 0;
        if (clicks % 5 == 0) {
          _offerSmartlink();
        }
        _fetchPetStatus();
        PetEvents.notifyStatusChanged();
      }
    } catch (e) {
      // ignore
    }
  }

  /// Every 5th fetch, offer (never force) the Adsterra Smartlink. Opening it
  /// gives no reward, and Golden Paw Ad-Free players never see it.
  void _offerSmartlink() {
    if (UserProvider.adFree.value || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text("🐾 Sponsored: take a look at today's partner offer"),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Open', onPressed: _launchSmartlink),
      ),
    );
  }

  Future<void> _launchSmartlink() async {
    // Adsterra Smartlink_3 (ID 30107237, mainstream, no adult ads).
    final url = Uri.parse(
      'https://asiafilm.org/4/a7a2f7a7dae98e1083902b1e7285bdad',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _strokePet() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastStrokeTime < 2000) return;
    if (_isSleepingOverlay || _isSick) return;

    _lastStrokeTime = now;
    _shakeController.forward(from: 0.0);
    _triggerReaction('❤️');

    try {
      final headers = await getAuthHeaders();
      await http.post(
        Uri.parse('${ApiConstants.baseUrl}/pet-stroke'),
        headers: headers,
      );
      _fetchPetStatus();
      PetEvents.notifyStatusChanged();
    } catch (e) {
      // ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final minY = PetDepthPerspective.minYForScreen(size.height);
    final maxY = PetDepthPerspective.maxYForScreen(size.height);
    final (minX, maxX) = _horizontalBounds(size);

    if (!_positionInitialized && size.width > 0 && size.height > 0) {
      _petX = ((size.width / 2) - 50).clamp(minX, maxX);
      _petY = minY + (maxY - minY) * 0.54;
      _startX = _petX;
      _startY = _petY;
      _positionInitialized = true;
    }

    if (!_ballInitialized && size.width > 0 && size.height > 0) {
      _ballX = (size.width / 2 + 65).clamp(minX, maxX + 50);
      _ballY = (minY + (maxY - minY) * 0.62 + 55).clamp(minY, maxY + 45);
      _ballStartX = _ballX;
      _ballStartY = _ballY;
      _ballInitialized = true;
    } else if (_ballInitialized && !_isFetching && !_isReturning && !_isBallDragging) {
      _ballX = _ballX.clamp(minX, maxX + 60);
      _ballY = _ballY.clamp(minY + 10, maxY + 50);
      _ballStartX = _ballX;
      _ballStartY = _ballY;
    }

    final isNapping = _sleepingUntil > DateTime.now().millisecondsSinceEpoch;
    String emotion = '';
    if (isNapping && _stage != 'egg') {
      emotion = '💤';
    } else if (!_walkController.isAnimating &&
        !_isCloseUp &&
        !_isChasing &&
        _stage != 'egg') {
      if (_energy < 30) {
        emotion = '💤';
      } else if (_hunger < 30) {
        emotion = '🍖';
      } else if (_happiness > 80) {
        emotion = '❤️';
      }
    }

    // --- Kennel (always shown, top-left) ---
    final kennelW = size.width < 600 ? 120.0 : 190.0;
    // Warm light from inside the kennel, only in dark mode.
    final kennelLit = Theme.of(context).brightness == Brightness.dark;
    final kennelH = kennelW * 340 / 396;
    final kennelLeft = max(8.0, minX - 8);
    const kennelTop = 6.0;
    final doorX = kennelLeft + kennelW * 0.585;
    final sleepingNow = (_isSleepingOverlay || isNapping) && _stage != 'egg';

    if (sleepingNow && !_inKennel && !_kennelWalkPending) {
      _kennelWalkPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_isSleepingOverlay || !_positionInitialized) {
          // Wandering Shiba is hidden: go straight to bed.
          setState(() {
            _inKennel = true;
            _kennelWalkPending = false;
          });
          return;
        }
        // Walk to the kennel door, then curl up inside.
        _animatePetTo(
          (doorX - 50).clamp(minX, maxX),
          minY,
          duration: const Duration(milliseconds: 2200),
        );
        Future.delayed(const Duration(milliseconds: 2300), () {
          if (!mounted) return;
          setState(() {
            _inKennel = true;
            _kennelWalkPending = false;
          });
        });
      });
    } else if (!sleepingNow && _inKennel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          // Come back out of the kennel door.
          _inKennel = false;
          _petX = (doorX - 50).clamp(minX, maxX);
          _petY = minY;
          _startX = _petX;
          _startY = _petY;
        });
      });
    }

    final kennel = Positioned(
      left: kennelLeft,
      top: kennelTop,
      width: kennelW,
      height: kennelH,
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: Image.asset('assets/kennel.png', fit: BoxFit.contain)),
            // Warm lamp light from inside (dark mode only). Drawn with a
            // "screen" blend so it brightens the art like real light.
            if (kennelLit) const Positioned.fill(child: CustomPaint(painter: _KennelLightPainter())),
            if (_inKennel) ...[
              // The Shiba curled up on the bed inside the doorway.
              Positioned(
                left: kennelW * 0.585 - kennelW * 0.15,
                top: kennelH * 0.86 - kennelW * 0.30,
                width: kennelW * 0.30,
                height: kennelW * 0.30,
                child: Image.asset(
                  PetSpriteWidget.getImageAssetForStage(_stage),
                  fit: BoxFit.contain,
                ),
              ),
              Positioned(
                left: kennelW * 0.72,
                top: kennelH * 0.47,
                child: Text('💤', style: TextStyle(fontSize: kennelW * 0.13)),
              ),
            ],
          ],
        ),
      ),
    );

    if (_isSleepingOverlay && _stage != 'egg') {
      return Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          kennel,
          PooLayerWidget(poos: _poos, onClean: _cleanPoo),
        ],
      );
    }

    return AnimatedBuilder(
      animation: Listenable.merge([_moveController, _ballFlightController]),
      builder: (context, _) {
        final curPetX = _currentPetX;
        final curPetY = _currentPetY;
        final curCloseUp = _currentCloseUpFactor;

        final petPerspective = PetDepthPerspective.fromScreenY(
          y: curPetY,
          screenHeight: size.height,
          closeUpFactor: curCloseUp,
        );

        // Parabolic throw arc when ball is flying, or carried by Shiba when returning!
        final throwArc =
            (_ballFlightController.isAnimating && !_isReturning)
                ? -sin(_ballFlightController.value * pi) * _flightArcHeight
                : 0.0;
        final stageScale = PetSpriteWidget.stageScaleFor(_stage);
        final combinedPetScale = stageScale * petPerspective.scale;

        final liveBallX = _isReturning
            ? (curPetX + (_facingRight ? 58.0 : 12.0))
            : _currentBallX;
        final liveBallY = _isReturning
            ? (curPetY + 62.0)
            : (_currentBallY + throwArc);

        final ballPerspective = PetDepthPerspective.fromScreenY(
          y: liveBallY - 58.0,
          screenHeight: size.height,
          cameraCloseUpFactor: curCloseUp,
        );

        final petWidget =
            ((_isSleepingOverlay || _inKennel) && _stage != 'egg')
                ? const SizedBox.shrink()
                : Positioned(
                    left: curPetX,
                    top: curPetY,
                    child: PetSpriteWidget(
                      stage: _stage,
                      petName: _petName,
                      isSick: _isSick,
                      isSleeping:
                          _sleepingUntil >
                          DateTime.now().millisecondsSinceEpoch,
                      facingRight: _facingRight,
                      equippedAccessories: _equippedAccessories,
                      emotion: emotion,
                      reactionEmoji: _reactionEmoji,
                      isCloseUp: _isCloseUp,
                      isWalkAnimating: _walkController.isAnimating,
                      isChasing: _isChasing,
                      perspective: petPerspective,
                      shakeController: _shakeController,
                      walkController: _walkController,
                      boopController: _boopController,
                      trickController: _trickController,
                      idleController: _idleController,
                      reactionController: _reactionController,
                      currentTrick: _currentTrick,
                      onBoopDown: () {
                        if (_isSleepingOverlay || _isSick || _stage == 'egg') return;
                        _boopController.forward();
                      },
                      onBoopUp: () {
                        if (_isSleepingOverlay || _isSick || _stage == 'egg') return;
                        _boopController.reverse();
                        final now = DateTime.now().millisecondsSinceEpoch;
                        final bool boopReady = (now - _lastBoopTime) >= (29 * 60 * 1000);
                        if (_isCloseUp || boopReady) {
                          _boopPet();
                        } else {
                          _strokePet();
                        }
                      },
                      onBoopCancel: () {
                        if (_isSleepingOverlay || _isSick || _stage == 'egg') return;
                        _boopController.reverse();
                      },
                      onStroke: () {
                        if (_isSleepingOverlay || _isSick || _stage == 'egg') return;
                        _strokePet();
                      },
                    ),
                  );

        final ballWidget = (_stage != 'egg')
            ? FetchBallWidget(
                ballX: liveBallX,
                ballY: liveBallY,
                equippedBall: _equippedBall,
                perspective: ballPerspective,
                onPanStart: _onBallPanStart,
                onPanUpdate: _onBallPanUpdate,
                onPanEnd: _onBallPanEnd,
                onPanCancel: _onBallPanCancel,
                onTap: _onBallTap,
                isDragging: _isBallDragging,
              )
            : null;

        // 2.5D Painter's Algorithm Z-ordering: object closer to bottom renders in front!
        final petGroundY = curPetY + 95.0;
        final ballGroundY = _currentBallY + 34.0;
        final ballInFrontOfPet =
            _isReturning || (ballGroundY >= petGroundY && !_isCloseUp);

        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // The kennel sits at the back, top-left.
            kennel,
            // Ground layer Poos (with 2.5D perspective & background DoF)
            PooLayerWidget(
              poos: _poos,
              onClean: _cleanPoo,
              cameraCloseUpFactor: curCloseUp,
            ),

            if (ballWidget != null && !ballInFrontOfPet) ballWidget,
            petWidget,
            if (ballWidget != null && ballInFrontOfPet) ballWidget,

            // Speech Bubble anchored cleanly above the scaled Shiba's head
            if (_currentSpeech.isNotEmpty &&
                !_isSleepingOverlay &&
                !_inKennel &&
                _stage != 'egg')
              SpeechBubbleWidget(
                text: _currentSpeech,
                x: curPetX,
                y: curPetY,
                combinedPetScale: combinedPetScale,
                perspective: petPerspective,
              ),
          ],
        );
      },
    );
  }
}

/// Light from a lamp inside the kennel: fills the arched doorway (brightest
/// around the bed), a soft halo round the door frame, and an oval pool of
/// light on the ground in front. Fractions match assets/kennel.png.
class _KennelLightPainter extends CustomPainter {
  const _KennelLightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Doorway, clipped to the arch.
    final x0 = w * 0.47, x1 = w * 0.705, y0 = h * 0.50, y1 = h * 0.92;
    final r = Radius.circular((x1 - x0) / 2);
    final door = Rect.fromLTRB(x0, y0, x1, y1);
    final bed = Offset(w * 0.585, h * 0.78);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndCorners(door, topLeft: r, topRight: r));
    canvas.drawRect(
      door,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFE9A8), Color(0xFFE6AA46), Color(0xFF000000)],
          stops: [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: bed, radius: w * 0.20)),
    );
    canvas.restore();

    // 2. Soft halo around the door frame.
    final haloCentre = Offset(w * 0.585, h * 0.70);
    final haloRadius = w * 0.30;
    canvas.drawCircle(
      haloCentre,
      haloRadius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = const RadialGradient(
          colors: [Color(0xFF78551E), Color(0xFF000000)],
        ).createShader(Rect.fromCircle(center: haloCentre, radius: haloRadius)),
    );

    // 3. Oval pool of light on the ground in front of the door.
    final poolRadius = w * 0.35;
    canvas.save();
    canvas.translate(w * 0.585, h * 0.93);
    canvas.scale(1, 0.22);
    canvas.drawCircle(
      Offset.zero,
      poolRadius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = const RadialGradient(
          colors: [Color(0xFFAA782D), Color(0xFF000000)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: poolRadius)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

