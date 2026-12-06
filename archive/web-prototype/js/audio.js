// Procedural WebAudio sound effects engine (zero external assets)
(function () {
  class AudioEngine {
    constructor() {
      this.ctx = null;
      this.muted = false;
      this.lastPlayed = {};
      this.noiseBuffer = null;
    }

    init() {
      if (!this.ctx) {
        const AudioCtx = window.AudioContext || window.webkitAudioContext;
        if (!AudioCtx) return;
        this.ctx = new AudioCtx();
        this._buildNoiseBuffer();
      }
      if (this.ctx && this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
    }

    _buildNoiseBuffer() {
      if (!this.ctx) return;
      const sampleRate = this.ctx.sampleRate;
      const length = Math.floor(sampleRate * 0.5);
      const buffer = this.ctx.createBuffer(1, length, sampleRate);
      const data = buffer.getChannelData(0);
      for (let i = 0; i < length; i++) {
        data[i] = Math.random() * 2 - 1;
      }
      this.noiseBuffer = buffer;
    }

    toggleMute() {
      this.muted = !this.muted;
      return this.muted;
    }

    _canPlay(key, minGapMs) {
      if (this.muted || !this.ctx || this.ctx.state !== 'running') return false;
      const now = performance.now();
      const prev = this.lastPlayed[key] || 0;
      if (now - prev < minGapMs) return false;
      this.lastPlayed[key] = now;
      return true;
    }

    _tone(type, startFreq, endFreq, duration, volume, delay = 0) {
      const t = this.ctx.currentTime + delay;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(startFreq, t);
      if (endFreq !== startFreq) {
        osc.frequency.exponentialRampToValueAtTime(Math.max(20, endFreq), t + duration);
      }
      gain.gain.setValueAtTime(volume, t);
      gain.gain.exponentialRampToValueAtTime(0.0008, t + duration);
      osc.connect(gain);
      gain.connect(this.ctx.destination);
      osc.start(t);
      osc.stop(t + duration + 0.01);
    }

    _noise(duration, volume, filterFreq, delay = 0) {
      if (!this.noiseBuffer) return;
      const t = this.ctx.currentTime + delay;
      const src = this.ctx.createBufferSource();
      src.buffer = this.noiseBuffer;

      const filter = this.ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.setValueAtTime(filterFreq, t);
      filter.frequency.exponentialRampToValueAtTime(120, t + duration);

      const gain = this.ctx.createGain();
      gain.gain.setValueAtTime(volume, t);
      gain.gain.exponentialRampToValueAtTime(0.001, t + duration);

      src.connect(filter);
      filter.connect(gain);
      gain.connect(this.ctx.destination);
      src.start(t);
      src.stop(t + duration + 0.01);
    }

    shoot(weaponId) {
      if (!this._canPlay('shoot_' + weaponId, 55)) return;
      const jitter = 0.92 + Math.random() * 0.16;

      switch (weaponId) {
        case 'shotgun':
        case 'shatter_blast':
        case 'plasma_ricochet':
          this._noise(0.11, 0.14, 1500);
          this._tone('triangle', 180 * jitter, 58, 0.1, 0.14);
          break;
        case 'lightning':
        case 'storm_pinball':
          this._tone('sawtooth', 880 * jitter, 240, 0.08, 0.07);
          this._tone('square', 1320 * jitter, 420, 0.05, 0.05, 0.015);
          break;
        case 'frost':
          this._tone('sine', 960 * jitter, 1480 * jitter, 0.07, 0.07);
          this._tone('triangle', 620 * jitter, 320, 0.08, 0.05);
          break;
        case 'saw':
        case 'volt_saw':
          this._tone('sawtooth', 260 * jitter, 170, 0.09, 0.08);
          break;
        default: // ricochet
          this._tone('triangle', 540 * jitter, 210, 0.07, 0.09);
          break;
      }
    }

    bounce() {
      if (!this._canPlay('bounce', 38)) return;
      const pitch = 680 + Math.random() * 280;
      this._tone('sine', pitch, pitch * 1.28, 0.045, 0.06);
    }

    hit(isCrit) {
      if (!this._canPlay(isCrit ? 'crit' : 'hit', isCrit ? 35 : 30)) return;
      const jitter = 0.9 + Math.random() * 0.2;
      if (isCrit) {
        this._tone('square', 720 * jitter, 1180 * jitter, 0.06, 0.08);
        this._tone('triangle', 220 * jitter, 90, 0.08, 0.11);
      } else {
        this._tone('triangle', 190 * jitter, 85, 0.05, 0.07);
      }
    }

    kill(combo = 1) {
      if (!this._canPlay('kill', 42)) return;
      // Musical pentatonic pitch climb on rapid kill combos!
      const scale = [1, 1.122, 1.26, 1.498, 1.682, 2.0, 2.245, 2.52];
      const mult = scale[Math.min(scale.length - 1, Math.floor((combo - 1) / 2))];
      const jitter = 0.96 + Math.random() * 0.08;
      this._tone('sawtooth', 240 * jitter, 72, 0.08, 0.075);
      this._tone('triangle', 392 * mult * jitter, 466 * mult, 0.065, 0.06);
      this._noise(0.05, 0.06, 1200);
    }

    gateCharge(positive = true) {
      if (!this._canPlay('gateCharge', 38)) return;
      const base = positive ? 660 : 380;
      this._tone('triangle', base, base * 1.38, 0.055, 0.075);
    }

    overdrive() {
      if (!this._canPlay('overdrive', 300)) return;
      this._tone('sawtooth', 220, 880, 0.28, 0.12);
      const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5];
      notes.forEach((n, i) => {
        this._tone('triangle', n, n * 1.05, 0.18, 0.10, i * 0.04);
      });
    }

    explosion() {
      if (!this._canPlay('explosion', 80)) return;
      this._noise(0.32, 0.24, 1400);
      this._tone('sine', 135, 34, 0.28, 0.22);
      this._tone('sawtooth', 90, 28, 0.22, 0.12);
    }

    pickup(type) {
      if (!this._canPlay('pickup_' + type, 32)) return;
      if (type === 'gold') {
        this._tone('sine', 1046, 1568, 0.08, 0.07);
        this._tone('sine', 1318, 1760, 0.07, 0.05, 0.03);
      } else if (type === 'heal') {
        this._tone('sine', 440, 660, 0.12, 0.09);
        this._tone('sine', 660, 880, 0.14, 0.08, 0.06);
      } else {
        const f = 640 + Math.random() * 180;
        this._tone('sine', f, f * 1.25, 0.055, 0.055);
      }
    }

    playerHit() {
      if (!this._canPlay('playerHit', 140)) return;
      this._noise(0.18, 0.2, 800);
      this._tone('sawtooth', 160, 48, 0.18, 0.18);
    }

    dashTelegraph() {
      if (!this._canPlay('dash', 150)) return;
      this._tone('sawtooth', 260, 560, 0.22, 0.06);
    }

    levelUp() {
      if (!this._canPlay('levelUp', 200)) return;
      const notes = [523.25, 659.25, 783.99, 1046.5];
      notes.forEach((n, i) => {
        this._tone('triangle', n, n * 1.02, 0.14, 0.1, i * 0.06);
      });
    }

    fusion() {
      if (!this._canPlay('fusion', 200)) return;
      this._tone('sawtooth', 220, 880, 0.35, 0.12);
      const chord = [523.25, 659.25, 783.99, 1046.5, 1318.5];
      chord.forEach((n, i) => {
        this._tone('triangle', n, n, 0.32, 0.09, 0.12 + i * 0.045);
      });
    }

    bossRoar() {
      if (!this._canPlay('bossRoar', 400)) return;
      this._tone('sawtooth', 110, 46, 0.55, 0.18);
      this._tone('square', 82, 38, 0.5, 0.12, 0.05);
      this._noise(0.4, 0.14, 650, 0.05);
    }

    victory() {
      if (!this._canPlay('victory', 300)) return;
      const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5];
      notes.forEach((n, i) => {
        this._tone('triangle', n, n, 0.26, 0.11, i * 0.09);
      });
    }

    roomClear() {
      if (!this._canPlay('roomClear', 400)) return;
      const notes = [440, 554.37, 659.25, 880];
      notes.forEach((n, i) => {
        this._tone('sine', n, n * 1.015, 0.22, 0.09, i * 0.065);
        this._tone('triangle', n * 0.5, n * 0.5, 0.18, 0.05, i * 0.065);
      });
    }

    sporeDoor() {
      if (!this._canPlay('sporeDoor', 300)) return;
      this._noise(0.42, 0.12, 950);
      this._tone('sine', 240, 620, 0.36, 0.1);
      const shimmer = [523.25, 659.25, 987.77];
      shimmer.forEach((n, i) => {
        this._tone('sine', n, n * 1.06, 0.28, 0.06, 0.05 + i * 0.055);
      });
    }

    gameOver() {
      if (!this._canPlay('gameOver', 300)) return;
      const notes = [392, 349.23, 311.13, 261.63];
      notes.forEach((n, i) => {
        this._tone('sawtooth', n, n * 0.94, 0.24, 0.09, i * 0.11);
      });
    }
  }

  window.AudioFX = new AudioEngine();
})();
