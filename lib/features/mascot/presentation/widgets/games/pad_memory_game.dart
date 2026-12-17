import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/mascot_audio_haptic.dart';
import '../../../core/mascot_game_service.dart';
import '../notey_mascot.dart';
import '../../controllers/notey_animation_controller.dart';
import '../../../domain/models/mascot_enums.dart';

class PadMemoryGame extends StatefulWidget {
  const PadMemoryGame({super.key});

  @override
  State<PadMemoryGame> createState() => _PadMemoryGameState();
}

class _PadMemoryGameState extends State<PadMemoryGame> with TickerProviderStateMixin {
  late final NoteyAnimationController _padNoteyController;
  final List<int> _sequence = [];
  int _userStep = 0;
  int _level = 0;
  int _bestLevel = 0;
  bool _isWatching = false;
  int? _litPadIndex;
  String _statusText = 'WATCH, THEN REPEAT';
  final Random _rand = Random();

  @override
  void initState() {
    super.initState();
    _padNoteyController = NoteyAnimationController(vsync: this);
    _bestLevel = MascotGameService.bestPadMemory;
  }

  @override
  void dispose() {
    _padNoteyController.dispose();
    super.dispose();
  }

  void _startNewGame() {
    _sequence.clear();
    _level = 0;
    _nextRound();
  }

  void _nextRound() {
    _sequence.add(_rand.nextInt(4));
    _userStep = 0;
    _isWatching = true;
    _statusText = 'WATCH NOTEY';
    setState(() {});

    for (int k = 0; k < _sequence.length; k++) {
      final pad = _sequence[k];
      Future.delayed(Duration(milliseconds: 700 + (k * 650)), () {
        if (!mounted) return;
        _lightAndHop(pad);
      });
    }

    Future.delayed(Duration(milliseconds: 700 + (_sequence.length * 650)), () {
      if (!mounted) return;
      setState(() {
        _isWatching = false;
        _statusText = 'YOUR TURN';
      });
    });
  }

  void _lightAndHop(int pad) {
    setState(() {
      _litPadIndex = pad;
    });
    MascotAudioHaptic.playPad(pad);
    _padNoteyController.playHop();

    Future.delayed(const Duration(milliseconds: 320), () {
      if (mounted) {
        setState(() {
          _litPadIndex = null;
        });
      }
    });
  }

  void _handlePadTap(int pad) {
    if (_isWatching || _sequence.isEmpty) return;

    _lightAndHop(pad);

    if (pad != _sequence[_userStep]) {
      // Mistake
      MascotAudioHaptic.playWrong();
      _padNoteyController.setMood(MascotMood.worried);
      _padNoteyController.say('Oops!');
      if (_level > _bestLevel) {
        _bestLevel = _level;
        MascotGameService.updatePadMemoryScore(_level);
      }
      setState(() {
        _statusText = 'SO CLOSE. LEVEL $_level';
        _sequence.clear();
      });
      return;
    }

    _userStep++;
    if (_userStep == _sequence.length) {
      // Completed level
      _level++;
      MascotGameService.addCoins(5);
      if (_level > _bestLevel) {
        _bestLevel = _level;
        MascotGameService.updatePadMemoryScore(_level);
      }
      MascotAudioHaptic.playCoin();
      _padNoteyController.playGiggle();
      setState(() {
        _statusText = 'LEVEL $_level! +5 🪙';
        _isWatching = true;
      });
      Future.delayed(const Duration(milliseconds: 900), _nextRound);
    }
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
                'Pad memory',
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
                child: Text(_statusText, style: const TextStyle(fontSize: 11, color: Color(0xFFF6DFA4))),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Level: $_level', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFF6DFA4))),
              Text('Best: $_bestLevel', style: const TextStyle(color: Color(0xFFA9C0B8))),
            ],
          ),
          const SizedBox(height: 16),
          // 4-Pad Grid
          Center(
            child: SizedBox(
              width: 280,
              child: Column(
                children: [
                  // Little Notey indicator
                  SizedBox(
                    height: 80,
                    child: Center(
                      child: NoteyMascot(
                        controller: _padNoteyController,
                        size: 72,
                        interactive: false,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.5,
                    children: [
                      for (int i = 0; i < 4; i++) _buildPad(i),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFCFA44E),
                foregroundColor: const Color(0xFF0B2A24),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _startNewGame,
              child: Text(
                _sequence.isEmpty ? 'Start' : 'Restart',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPad(int index) {
    final isLit = _litPadIndex == index;
    return GestureDetector(
      onTap: () => _handlePadTap(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF9C7430), width: 2),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isLit
                ? [const Color(0xFFFFFBEA), const Color(0xFFF6DFA4), const Color(0xFFCFA44E)]
                : [const Color(0xFFF6DFA4), const Color(0xFFCFA44E), const Color(0xFF9C7430)],
          ),
          boxShadow: [
            BoxShadow(
              color: isLit ? const Color(0xFFF6DFA4).withValues(alpha: 0.6) : const Color(0xFF9C7430),
              offset: isLit ? const Offset(0, 1) : const Offset(0, 4),
              blurRadius: isLit ? 10 : 0,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '${index + 1}',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            fontFamily: 'Baloo 2',
            color: isLit ? Colors.white : const Color(0xFF0B2A24),
          ),
        ),
      ),
    );
  }
}
