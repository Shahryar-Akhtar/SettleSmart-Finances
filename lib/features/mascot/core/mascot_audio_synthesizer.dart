import 'dart:math';
import 'dart:typed_data';

/// Self-contained audio synthesizer producing pure PCM WAV buffers for all Notey mascot sound effects.
class MascotAudioSynthesizer {
  static const int sampleRate = 44100;

  static Uint8List encodeWav(List<double> buffer, {int rate = sampleRate}) {
    final numSamples = buffer.length;
    const numChannels = 1;
    const bitsPerSample = 16;
    final byteRate = rate * numChannels * (bitsPerSample ~/ 8);
    const blockAlign = numChannels * (bitsPerSample ~/ 8);
    final subChunk2Size = numSamples * numChannels * (bitsPerSample ~/ 8);
    final chunkSize = 36 + subChunk2Size;

    final b = BytesBuilder();
    // "RIFF"
    b.add([0x52, 0x49, 0x46, 0x46]);
    b.add([chunkSize & 0xFF, (chunkSize >> 8) & 0xFF, (chunkSize >> 16) & 0xFF, (chunkSize >> 24) & 0xFF]);
    // "WAVE"
    b.add([0x57, 0x41, 0x56, 0x45]);
    // "fmt "
    b.add([0x66, 0x6D, 0x74, 0x20]);
    b.add([16, 0, 0, 0]);
    b.add([1, 0]); // AudioFormat PCM
    b.add([numChannels, 0]);
    b.add([rate & 0xFF, (rate >> 8) & 0xFF, (rate >> 16) & 0xFF, (rate >> 24) & 0xFF]);
    b.add([byteRate & 0xFF, (byteRate >> 8) & 0xFF, (byteRate >> 16) & 0xFF, (byteRate >> 24) & 0xFF]);
    b.add([blockAlign, 0]);
    b.add([bitsPerSample, 0]);
    // "data"
    b.add([0x64, 0x61, 0x74, 0x61]);
    b.add([subChunk2Size & 0xFF, (subChunk2Size >> 8) & 0xFF, (subChunk2Size >> 16) & 0xFF, (subChunk2Size >> 24) & 0xFF]);

    final byteData = ByteData(numSamples * 2);
    for (int i = 0; i < numSamples; i++) {
      final val = (buffer[i] * 32767.0).clamp(-32768.0, 32767.0).round();
      byteData.setInt16(i * 2, val, Endian.little);
    }
    b.add(byteData.buffer.asUint8List());

    return b.toBytes();
  }

  static Uint8List renderAudio({
    List<ToneDef> tones = const [],
    List<NoiseDef> noises = const [],
  }) {
    double totalDuration = 0.0;
    for (final t in tones) {
      final end = t.delay + t.duration + 0.05;
      if (end > totalDuration) totalDuration = end;
    }
    for (final n in noises) {
      final end = n.delay + n.duration + 0.05;
      if (end > totalDuration) totalDuration = end;
    }
    // Android AudioTrack/MediaCodec require at least ~0.25s to avoid minBufferSize truncation
    if (totalDuration < 0.28) totalDuration = 0.28;

    final totalSamples = (totalDuration * sampleRate).ceil();
    final buffer = List<double>.filled(totalSamples, 0.0);

    for (final t in tones) {
      final startIdx = (t.delay * sampleRate).round();
      final durSamples = (t.duration * sampleRate).round();
      final endIdx = min(totalSamples, startIdx + durSamples);

      double phase = 0.0;
      final peak = 0.75 * t.volume;

      for (int i = startIdx; i < endIdx; i++) {
        final prog = (i - startIdx) / durSamples;
        final freq = (t.f1 == t.f2) ? t.f1 : t.f1 * pow(t.f2 / t.f1, prog);

        phase += 2.0 * pi * freq / sampleRate;
        if (phase > 2.0 * pi) phase -= 2.0 * pi * (phase ~/ (2.0 * pi));

        double sample;
        switch (t.waveType) {
          case 'triangle':
            final norm = phase / (2.0 * pi);
            sample = 4.0 * (norm - 0.5).abs() - 1.0;
            break;
          case 'sawtooth':
            final norm = phase / (2.0 * pi);
            sample = 2.0 * (norm - 0.5);
            break;
          case 'sine':
          default:
            sample = sin(phase);
            break;
        }

        final timeInSec = (i - startIdx) / sampleRate;
        double env;
        if (timeInSec < 0.012) {
          env = (timeInSec / 0.012) * peak;
        } else {
          final decayProg = (timeInSec - 0.012) / max(0.001, t.duration - 0.012);
          env = peak * exp(-4.2 * decayProg);
        }

        buffer[i] += sample * env;
      }
    }

    final random = Random(42);
    for (final n in noises) {
      final startIdx = (n.delay * sampleRate).round();
      final durSamples = (n.duration * sampleRate).round();
      final endIdx = min(totalSamples, startIdx + durSamples);

      final peak = 0.65 * n.volume;
      final alpha = (2.0 * pi * n.cutoff / sampleRate).clamp(0.01, 0.95);
      double filtered = 0.0;

      for (int i = startIdx; i < endIdx; i++) {
        final raw = random.nextDouble() * 2.0 - 1.0;
        filtered += alpha * (raw - filtered);

        final timeInSec = (i - startIdx) / sampleRate;
        double env;
        if (timeInSec < 0.02) {
          env = (timeInSec / 0.02) * peak;
        } else {
          final decayProg = (timeInSec - 0.02) / max(0.001, n.duration - 0.02);
          env = peak * exp(-4.0 * decayProg);
        }

        buffer[i] += filtered * env;
      }
    }

    double maxAmp = 0.0;
    for (final s in buffer) {
      final a = s.abs();
      if (a > maxAmp) maxAmp = a;
    }
    if (maxAmp > 0.95) {
      final factor = 0.95 / maxAmp;
      for (int i = 0; i < buffer.length; i++) {
        buffer[i] *= factor;
      }
    }

    return encodeWav(buffer, rate: sampleRate);
  }

  static Uint8List getSoundBytes(String name) {
    switch (name) {
      case 'squeak':
        return renderAudio(tones: [
          const ToneDef(f1: 650, f2: 1250, duration: 0.10, waveType: 'triangle'),
        ]);
      case 'boing':
        return renderAudio(tones: [
          const ToneDef(f1: 180, f2: 520, duration: 0.12, waveType: 'sine'),
          const ToneDef(f1: 520, f2: 150, duration: 0.28, delay: 0.12, waveType: 'sine'),
        ]);
      case 'giggle':
        return renderAudio(tones: [
          for (int i = 0; i < 4; i++)
            ToneDef(
              f1: (i % 2 == 1) ? 720.0 : 560.0,
              f2: (i % 2 == 1) ? 800.0 : 620.0,
              duration: 0.07,
              delay: i * 0.085,
              waveType: 'triangle',
            ),
        ]);
      case 'pop':
        return renderAudio(tones: [
          const ToneDef(f1: 420, f2: 840, duration: 0.06, waveType: 'triangle'),
        ]);
      case 'coin':
        return renderAudio(tones: [
          const ToneDef(f1: 1318, f2: 1318, duration: 0.07, waveType: 'triangle'),
          const ToneDef(f1: 1976, f2: 1976, duration: 0.35, delay: 0.07, waveType: 'triangle'),
        ]);
      case 'whee':
        return renderAudio(tones: [
          const ToneDef(f1: 380, f2: 1100, duration: 0.28, waveType: 'sine'),
          const ToneDef(f1: 1100, f2: 620, duration: 0.30, delay: 0.28, waveType: 'sine'),
        ]);
      case 'dizzy':
        return renderAudio(tones: [
          for (int i = 0; i < 5; i++)
            ToneDef(
              f1: (520 - i * 45).toDouble(),
              f2: (470 - i * 45).toDouble(),
              duration: 0.14,
              delay: i * 0.15,
              waveType: 'sine',
            ),
        ]);
      case 'sigh':
        return renderAudio(
          tones: [
            const ToneDef(f1: 420, f2: 260, duration: 0.55, volume: 0.5, waveType: 'sine'),
          ],
          noises: [
            const NoiseDef(duration: 0.60, cutoff: 900, volume: 0.5),
          ],
        );
      case 'burp':
        return renderAudio(tones: [
          const ToneDef(f1: 140, f2: 60, duration: 0.38, volume: 0.8, waveType: 'sawtooth'),
        ]);
      case 'fanfare':
        return renderAudio(tones: [
          const ToneDef(f1: 523, f2: 523, duration: 0.22, delay: 0.0, waveType: 'triangle'),
          const ToneDef(f1: 659, f2: 659, duration: 0.22, delay: 0.11, waveType: 'triangle'),
          const ToneDef(f1: 784, f2: 784, duration: 0.22, delay: 0.22, waveType: 'triangle'),
          const ToneDef(f1: 1047, f2: 1047, duration: 0.22, delay: 0.33, waveType: 'triangle'),
        ]);
      case 'chomp':
        return renderAudio(noises: [
          const NoiseDef(duration: 0.09, cutoff: 1800, volume: 0.9),
        ]);
      case 'thud':
        return renderAudio(tones: [
          const ToneDef(f1: 150, f2: 60, duration: 0.16, waveType: 'sine'),
        ]);
      case 'yawn':
        return renderAudio(tones: [
          const ToneDef(f1: 500, f2: 250, duration: 0.90, volume: 0.4, waveType: 'sine'),
        ]);
      case 'wrong':
        return renderAudio(tones: [
          const ToneDef(f1: 220, f2: 140, duration: 0.35, volume: 0.5, waveType: 'sawtooth'),
        ]);
      default:
        if (name.startsWith('pad_')) {
          final idx = int.tryParse(name.split('_').last) ?? 0;
          const padf = [330.0, 392.0, 494.0, 587.0];
          final f = padf[idx.clamp(0, padf.length - 1)];
          return renderAudio(tones: [
            ToneDef(f1: f, f2: f, duration: 0.25, waveType: 'triangle'),
          ]);
        }
        return renderAudio(tones: [
          const ToneDef(f1: 440, f2: 440, duration: 0.1, waveType: 'sine'),
        ]);
    }
  }
}

class ToneDef {
  final double f1;
  final double f2;
  final double duration;
  final double delay;
  final double volume;
  final String waveType;

  const ToneDef({
    required this.f1,
    required this.f2,
    required this.duration,
    this.delay = 0.0,
    this.volume = 1.0,
    this.waveType = 'sine',
  });
}

class NoiseDef {
  final double duration;
  final double cutoff;
  final double delay;
  final double volume;

  const NoiseDef({
    required this.duration,
    required this.cutoff,
    this.delay = 0.0,
    this.volume = 1.0,
  });
}
