import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/mascot_audio_haptic.dart';
import '../../../core/mascot_game_service.dart';
import '../notey_mascot.dart';
import '../../controllers/notey_animation_controller.dart';
import '../../../domain/models/mascot_enums.dart';

class CoinItem {
  final String id;
  final bool isBigIvory;
  final int points;
  final double x;
  double y;
  final double speed;
  bool popped;

  CoinItem({
    required this.id,
    required this.isBigIvory,
    required this.points,
    required this.x,
    required this.y,
    required this.speed,
    this.popped = false,
  });
}

class CoinCatchGame extends StatefulWidget {
  const CoinCatchGame({super.key});

  @override
  State<CoinCatchGame> createState() => _CoinCatchGameState();
}

class _CoinCatchGameState extends State<CoinCatchGame> with TickerProviderStateMixin {
  late final NoteyAnimationController _catchNoteyController;
  final List<CoinItem> _coins = [];
  bool _isPlaying = false;
  int _score = 0;
  int _timeLeft = 30;
  int _bestScore = 0;
  String _overlayMessage = 'Tap the falling coins. Ivory coins are worth three.';

  Timer? _gameTimer;
  Timer? _ticker;
  final Random _rand = Random();

  @override
  void initState() {
    super.initState();
    _catchNoteyController = NoteyAnimationController(vsync: this);
    _bestScore = MascotGameService.bestCoinCatch;
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _ticker?.cancel();
    _catchNoteyController.dispose();
    super.dispose();
  }

  void _startGame() {
    setState(() {
      _isPlaying = true;
      _score = 0;
      _timeLeft = 30;
      _coins.clear();
      _overlayMessage = '';
    });

    _catchNoteyController.setMood(MascotMood.happy);

    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _timeLeft--;
        if (_timeLeft <= 0) {
          _endGame();
        }
      });
    });

    _ticker?.cancel();
    int frameCount = 0;
    _ticker = Timer.periodic(const Duration(milliseconds: 33), (timer) {
      if (!mounted || !_isPlaying) return;
      frameCount++;

      setState(() {
        // Spawn coin
        if (frameCount % 18 == 0) {
          final isBig = _rand.nextDouble() < 0.15;
          _coins.add(
            CoinItem(
              id: '${DateTime.now().microsecondsSinceEpoch}',
              isBigIvory: isBig,
              points: isBig ? 3 : 1,
              x: 20.0 + _rand.nextDouble() * 260.0,
              y: -40,
              speed: (isBig ? 4.5 : 3.2) + _rand.nextDouble() * 2.0,
            ),
          );
        }

        // Update positions
        for (final coin in _coins) {
          if (!coin.popped) {
            coin.y += coin.speed;
          }
        }

        // Remove off-screen coins
        _coins.removeWhere((c) => c.y > 280);
      });
    });
  }

  void _endGame() {
    _gameTimer?.cancel();
    _ticker?.cancel();
    _isPlaying = false;

    if (_score > 0) {
      MascotGameService.addCoins(_score);
    }

    if (_score > _bestScore) {
      _bestScore = _score;
      MascotGameService.updateCoinCatchScore(_score);
      _overlayMessage = '+$_score coins earned! New best score!';
      _catchNoteyController.playCelebrate(message: 'Woohoo!');
    } else {
      _overlayMessage = '+$_score coins added to your balance!';
      _catchNoteyController.playGiggle();
    }
    setState(() {});
  }

  void _popCoin(CoinItem coin) {
    if (coin.popped || !_isPlaying) return;
    MascotAudioHaptic.playCoin();
    setState(() {
      coin.popped = true;
      _score += coin.points;
    });
    _catchNoteyController.playHop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B2E29),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF6DFA4).withValues(alpha: 0.16)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Coin catch',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Baloo 2',
                  color: Color(0xFFF5EFE0),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('30 SECONDS', style: TextStyle(fontSize: 11, color: Color(0xFFA9C0B8))),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Score: $_score', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFF6DFA4))),
              Text('Time: ${_timeLeft}s', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              Text('Best: $_bestScore', style: const TextStyle(color: Color(0xFFA9C0B8))),
            ],
          ),
          const SizedBox(height: 14),
          // Game Arena
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 280,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF00283D), Color(0xFF00281F)],
                ),
              ),
              child: Stack(
                children: [
                  // Notey sitting at the bottom
                  Positioned(
                    bottom: -10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: NoteyMascot(
                        controller: _catchNoteyController,
                        size: 96,
                        interactive: false,
                      ),
                    ),
                  ),

                  // Falling coins
                  for (final coin in _coins)
                    if (!coin.popped)
                      Positioned(
                        left: coin.x,
                        top: coin.y,
                        child: GestureDetector(
                          onTapDown: (_) => _popCoin(coin),
                          child: Container(
                            width: coin.isBigIvory ? 36 : 46,
                            height: coin.isBigIvory ? 36 : 46,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: coin.isBigIvory
                                    ? [Colors.white, const Color(0xFFF5EFE0), const Color(0xFFC9BFA5)]
                                    : [const Color(0xFFFFF3C4), const Color(0xFFCFA44E), const Color(0xFF9C7430)],
                              ),
                              border: Border.all(
                                color: coin.isBigIvory ? const Color(0xFFA89F88) : const Color(0xFF9C7430),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                  // Game Over / Start Overlay
                  if (!_isPlaying)
                    Container(
                      color: const Color(0xFF00281F).withValues(alpha: 0.78),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _overlayMessage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFFF5EFE0), fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFCFA44E),
                              foregroundColor: const Color(0xFF0B2A24),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: _startGame,
                            child: Text(
                              _score > 0 ? 'Play again' : 'Start',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
