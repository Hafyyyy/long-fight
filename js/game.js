// Corridor Pit — Prototype v0.1 Core Engine
(function () {
  const { WEAPONS, FUSIONS, PASSIVES, ENEMIES, ROOM_FORKS, PRE_BOSS_FORKS } = window.GameData;
  const AudioFX = window.AudioFX;

  // Logical 9:16 portrait coordinates
  const W = 360;
  const H = 640;
  const WALL_L = 24;
  const WALL_R = W - 24;
  const PLAY_TOP = 64;
  const PLAY_BOTTOM = H - 52;

  // DOM References
  const canvas = document.getElementById('game-canvas');
  const ctx = canvas.getContext('2d');

  const hudTop = document.getElementById('hud-top');
  const hudBottom = document.getElementById('hud-bottom');
  const progressWrap = document.getElementById('progress-wrap');
  const progressFill = document.getElementById('progress-fill');
  const progressMarker = document.getElementById('progress-marker');

  const hudGold = document.getElementById('hud-gold');
  const hudRoom = document.getElementById('hud-room');
  const hudWeapons = document.getElementById('hud-weapons');
  const hudHp = document.getElementById('hud-hp');
  const hpOrbFill = document.getElementById('hp-orb-fill');
  const hudLvl = document.getElementById('hud-lvl');
  const xpBarFill = document.getElementById('xp-bar-fill');
  const statDmg = document.getElementById('stat-dmg');
  const statSpd = document.getElementById('stat-spd');
  const statCrit = document.getElementById('stat-crit');

  const bossBarWrap = document.getElementById('boss-bar-wrap');
  const bossNameEl = document.getElementById('boss-name');
  const bossFill = document.getElementById('boss-fill');

  const screenStart = document.getElementById('screen-start');
  const screenUpgrade = document.getElementById('screen-upgrade');
  const upgradeTitle = document.getElementById('upgrade-title');
  const upgradeSubtitle = document.getElementById('upgrade-subtitle');
  const upgradeChoicesEl = document.getElementById('upgrade-choices');
  const btnReroll = document.getElementById('btn-reroll');
  const rerollCostEl = document.getElementById('reroll-cost');

  const screenFork = document.getElementById('screen-fork');
  const forkSubtitle = document.getElementById('fork-subtitle');
  const forkChoicesEl = document.getElementById('fork-choices');

  const screenPause = document.getElementById('screen-pause');
  const screenEnd = document.getElementById('screen-end');
  const endBadge = document.getElementById('end-badge');
  const endTitle = document.getElementById('end-title');
  const endSummary = document.getElementById('end-summary');

  const btnStart = document.getElementById('btn-start');
  const btnMute = document.getElementById('btn-mute');
  const btnPause = document.getElementById('btn-pause');
  const btnResume = document.getElementById('btn-resume');
  const btnRestartPause = document.getElementById('btn-restart-pause');
  const btnRestart = document.getElementById('btn-restart');

  // Helpers
  const rand = (a, b) => a + Math.random() * (b - a);
  const randInt = (a, b) => Math.floor(rand(a, b + 1));
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  const dist = (x1, y1, x2, y2) => Math.hypot(x2 - x1, y2 - y1);

  function shuffle(arr) {
    const copy = arr.slice();
    for (let i = copy.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [copy[i], copy[j]] = [copy[j], copy[i]];
    }
    return copy;
  }

  // Input State
  const keys = {};
  const pointer = {
    active: false,
    id: null,
    lastX: 0,
    lastY: 0,
  };

  // Global Game State
  let state = 'start'; // start | playing | upgrade | fork | pause | end
  let lastTime = 0;
  let scrollY = 0;
  let shakeTime = 0;
  let shakeMag = 0;
  let hitStop = 0;
  let damageFlash = 0;
  let bannerText = '';
  let bannerTimer = 0;

  let player = null;
  let room = null;
  let enemies = [];
  let bullets = [];
  let enemyBullets = [];
  let barrels = [];
  let pickups = [];
  let particles = [];
  let decals = [];
  let bolts = [];
  let wallFlashes = [];
  let floatTexts = [];
  let shockwaves = [];

  // Upgrade modal state
  let currentRerollCost = 15;
  let upgradeQueue = []; // queued callbacks after upgrade modal closes
  let upgradeOptions = [];
  let currentUpgradeMode = 'level'; // level | fusion_priority | bonus

  // Run Stats
  let stats = {
    kills: 0,
    goldEarned: 0,
    fusionsMade: 0,
    roomsCleared: 0,
    timePlayed: 0,
  };

  // Resize canvas crisply
  function resizeCanvas() {
    const rect = canvas.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const cw = Math.max(1, Math.floor(rect.width * dpr));
    const ch = Math.max(1, Math.floor(rect.height * dpr));
    if (canvas.width !== cw || canvas.height !== ch) {
      canvas.width = cw;
      canvas.height = ch;
    }
  }
  window.addEventListener('resize', resizeCanvas);
  resizeCanvas();

  // Convert client pointer to logical canvas coords
  function clientToLogical(cx, cy) {
    const rect = canvas.getBoundingClientRect();
    return {
      x: ((cx - rect.left) / rect.width) * W,
      y: ((cy - rect.top) / rect.height) * H,
    };
  }

  // Input Listeners
  canvas.addEventListener('pointerdown', (e) => {
    AudioFX.init();
    if (state !== 'playing') return;
    canvas.setPointerCapture(e.pointerId);
    const p = clientToLogical(e.clientX, e.clientY);
    pointer.active = true;
    pointer.id = e.pointerId;
    pointer.lastX = p.x;
    pointer.lastY = p.y;
  });

  canvas.addEventListener('pointermove', (e) => {
    if (!pointer.active || e.pointerId !== pointer.id || state !== 'playing' || !player) return;
    const p = clientToLogical(e.clientX, e.clientY);
    const dx = (p.x - pointer.lastX) * 1.15;
    const dy = (p.y - pointer.lastY) * 1.15;
    pointer.lastX = p.x;
    pointer.lastY = p.y;
    player.x = clamp(player.x + dx, WALL_L + player.radius + 2, WALL_R - player.radius - 2);
    player.y = clamp(player.y + dy, PLAY_TOP + 60, PLAY_BOTTOM);
  });

  function endPointer(e) {
    if (e.pointerId === pointer.id) {
      pointer.active = false;
      pointer.id = null;
    }
  }
  canvas.addEventListener('pointerup', endPointer);
  canvas.addEventListener('pointercancel', endPointer);

  window.addEventListener('keydown', (e) => {
    keys[e.code] = true;
    if ((e.code === 'Escape' || e.code === 'KeyP') && (state === 'playing' || state === 'pause')) {
      togglePause();
    }
  });
  window.addEventListener('keyup', (e) => {
    keys[e.code] = false;
  });

  // UI Button Listeners
  btnStart.addEventListener('click', () => {
    AudioFX.init();
    startNewRun();
  });

  btnMute.addEventListener('click', () => {
    AudioFX.init();
    const muted = AudioFX.toggleMute();
    btnMute.textContent = muted ? '🔇' : '🔊';
  });

  btnPause.addEventListener('click', () => {
    if (state === 'playing' || state === 'pause') togglePause();
  });

  btnResume.addEventListener('click', () => {
    if (state === 'pause') togglePause();
  });

  btnRestartPause.addEventListener('click', () => {
    AudioFX.init();
    startNewRun();
  });

  btnRestart.addEventListener('click', () => {
    AudioFX.init();
    startNewRun();
  });

  btnReroll.addEventListener('click', () => {
    if (state !== 'upgrade' || !player) return;
    if (player.gold < currentRerollCost) return;
    player.gold -= currentRerollCost;
    currentRerollCost += 5;
    AudioFX.pickup('gold');
    populateUpgradeChoices(currentUpgradeMode);
    updateHUD();
  });

  function togglePause() {
    if (state === 'playing') {
      state = 'pause';
      screenPause.classList.remove('hidden');
    } else if (state === 'pause') {
      state = 'playing';
      screenPause.classList.add('hidden');
      lastTime = performance.now();
    }
  }

  function showBanner(text, duration = 2.0) {
    bannerText = text;
    bannerTimer = duration;
  }

  function addShake(mag, duration = 0.14) {
    shakeMag = Math.max(shakeMag, mag);
    shakeTime = Math.max(shakeTime, duration);
  }

  // Initialize a fresh run
  function startNewRun() {
    screenStart.classList.add('hidden');
    screenUpgrade.classList.add('hidden');
    screenFork.classList.add('hidden');
    screenPause.classList.add('hidden');
    screenEnd.classList.add('hidden');
    bossBarWrap.classList.add('hidden');

    hudTop.classList.remove('hidden');
    hudBottom.classList.remove('hidden');
    progressWrap.classList.remove('hidden');

    player = {
      x: W / 2,
      y: H - 125,
      radius: 13,
      hp: 100,
      maxHp: 100,
      speed: 235,
      xp: 0,
      xpToNext: 28,
      level: 1,
      gold: 15,
      dmgMult: 1.0,
      atkSpdMult: 1.0,
      critChance: 0.12,
      critMult: 1.75,
      knockbackMult: 1.0,
      bonusBounces: 0,
      pickupRadius: 68,
      goldMult: 1.0,
      invuln: 0,
      weapons: [{ id: 'ricochet', level: 1, cd: 0.15 }],
      maxWeapons: 4,
    };

    stats = {
      kills: 0,
      goldEarned: 15,
      fusionsMade: 0,
      roomsCleared: 0,
      timePlayed: 0,
    };

    upgradeQueue = [];
    clearEntities();
    startRoom(1, { hpMult: 1.0, goldMult: 1.0, barrelRate: 1.0, label: 'Вход в коридор' });
    state = 'playing';
    updateHUD();
    lastTime = performance.now();
  }

  function clearEntities() {
    enemies = [];
    bullets = [];
    enemyBullets = [];
    barrels = [];
    pickups = [];
    particles = [];
    decals = [];
    bolts = [];
    wallFlashes = [];
    floatTexts = [];
    shockwaves = [];
  }

  function startRoom(index, mod = {}) {
    const isBoss = index === 4;
    const durations = [0, 26, 30, 34, 999];

    room = {
      index,
      isBoss,
      elapsed: 0,
      duration: durations[index] || 30,
      spawnTimer: 0.6,
      barrelTimer: 2.2,
      clearing: false,
      bossSpawned: false,
      mod: {
        hpMult: mod.hpMult || 1.0,
        goldMult: mod.goldMult || 1.0,
        barrelRate: mod.barrelRate || 1.0,
        bonusUpgrade: !!mod.bonusUpgrade,
        label: mod.label || (isBoss ? 'Логово Босса' : 'Коридор'),
      },
    };

    // Keep decals lightly cleared between rooms
    enemies = [];
    enemyBullets = [];
    barrels = [];
    bullets = [];
    bolts = [];
    shockwaves = [];

    if (isBoss) {
      hudRoom.textContent = 'БОСС';
      bossBarWrap.classList.remove('hidden');
      spawnBoss();
      showBanner('БОСС: КОСТЯНОЙ ДЖАГГЕРНАУТ', 2.6);
      AudioFX.bossRoar();
      addShake(9, 0.45);
    } else {
      hudRoom.textContent = `Комната ${index}/3`;
      bossBarWrap.classList.add('hidden');
      showBanner(`КОМНАТА ${index}/3 — ${room.mod.label.toUpperCase()}`, 2.0);
      // Spawn an initial explosive barrel to invite immediate ricochet/explosion fun
      spawnBarrel(rand(WALL_L + 55, WALL_R - 55), rand(150, 230));
    }

    updateHUD();
  }

  // Weapon definitions helper
  function getWeaponDef(id) {
    return WEAPONS[id] || FUSIONS[id];
  }

  function getAvailableFusions() {
    const ownedIds = new Set(player.weapons.map((w) => w.id));
    const list = [];
    for (const key in FUSIONS) {
      const f = FUSIONS[key];
      if (!ownedIds.has(f.id) && ownedIds.has(f.requires[0]) && ownedIds.has(f.requires[1])) {
        list.push(f);
      }
    }
    return list;
  }

  // Spawn enemies
  function spawnEnemy(typeId, x, y, extraHpMult = 1) {
    const def = ENEMIES[typeId];
    const roomScale = 1 + (room.index - 1) * 0.32;
    const hp = Math.round(def.hp * roomScale * room.mod.hpMult * extraHpMult);

    enemies.push({
      id: typeId,
      x: x !== undefined ? x : rand(WALL_L + def.radius + 10, WALL_R - def.radius - 10),
      y: y !== undefined ? y : -def.radius - rand(6, 36),
      vx: 0,
      vy: 0,
      radius: def.radius,
      hp,
      maxHp: hp,
      speed: def.speed * (1 + (room.index - 1) * 0.06),
      damage: def.damage,
      knockResist: def.knockResist,
      xp: def.xp,
      gold: def.gold,
      color: def.color,
      accent: def.accent,
      hitFlash: 0,
      slowTimer: 0,
      slowFactor: 1,
      squash: 0,
      // AI fields
      aiState: 'approach',
      aiTimer: rand(0.9, 1.8),
      targetX: W / 2,
      targetY: H / 2,
      chargeDx: 0,
      chargeDy: 1,
      weavePhase: rand(0, Math.PI * 2),
      isBoss: false,
    });
  }

  function spawnBoss() {
    const def = ENEMIES.boss;
    const boss = {
      id: 'boss',
      name: def.name,
      x: W / 2,
      y: -55,
      vx: 0,
      vy: 0,
      radius: def.radius,
      hp: def.hp,
      maxHp: def.hp,
      speed: def.speed,
      damage: def.damage,
      knockResist: def.knockResist,
      xp: def.xp,
      gold: def.gold,
      color: def.color,
      accent: def.accent,
      hitFlash: 0,
      slowTimer: 0,
      slowFactor: 1,
      squash: 0,
      isBoss: true,
      phase2: false,
      aiState: 'enter', // enter | idle | volley | telegraph | charge | recover
      aiTimer: 1.5,
      patternIdx: 0,
      chargeDx: 0,
      chargeDy: 1,
      targetX: W / 2,
      targetY: H / 2,
    };
    enemies.push(boss);
    room.bossSpawned = true;
    bossNameEl.textContent = def.name;
    bossFill.style.width = '100%';
  }

  function spawnBarrel(x, y) {
    barrels.push({
      x: x !== undefined ? x : rand(WALL_L + 42, WALL_R - 42),
      y: y !== undefined ? y : -24,
      radius: 15,
      hp: 26,
      maxHp: 26,
      hitFlash: 0,
      pulse: rand(0, Math.PI * 2),
    });
  }

  function explodeBarrel(b) {
    AudioFX.explosion();
    addShake(8, 0.25);
    const radius = 92;
    const dmg = Math.round((58 + room.index * 16) * player.dmgMult);

    shockwaves.push({ x: b.x, y: b.y, r: 8, maxR: radius, color: '#ff7b3b', life: 0.28, maxLife: 0.28 });
    decals.push({ x: b.x, y: b.y, r: 28, color: 'rgba(12, 8, 8, 0.65)', alpha: 0.8 });

    for (let i = 0; i < 24; i++) {
      const ang = rand(0, Math.PI * 2);
      const spd = rand(70, 260);
      particles.push({
        x: b.x,
        y: b.y,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        r: rand(2.5, 6),
        color: i % 2 === 0 ? '#ff6b35' : '#ffd166',
        life: rand(0.22, 0.48),
        maxLife: 0.48,
      });
    }

    // Damage enemies in radius
    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      const d = dist(b.x, b.y, e.x, e.y);
      if (d <= radius + e.radius) {
        const ang = Math.atan2(e.y - b.y, e.x - b.x);
        damageEnemy(e, dmg, true, Math.cos(ang) * 320, Math.sin(ang) * 320, '#ff9248');
      }
    }

    // Chain-detonate nearby barrels
    for (let i = barrels.length - 1; i >= 0; i--) {
      const other = barrels[i];
      if (other !== b && other.hp > 0 && dist(b.x, b.y, other.x, other.y) < radius + 14) {
        other.hp = 0;
      }
    }
  }

  // Damage & Kill Handling
  function damageEnemy(e, rawDmg, isCrit, kbX = 0, kbY = 0, customColor = null, meta = {}) {
    if (e.hp <= 0) return;
    e.hp -= rawDmg;
    e.hitFlash = 0.08;
    e.squash = 0.28;

    const resist = 1 - e.knockResist;
    e.vx += kbX * player.knockbackMult * resist;
    e.vy += kbY * player.knockbackMult * resist;

    if (meta.slow && meta.slowDuration) {
      e.slowFactor = Math.min(e.slowFactor, 1 - meta.slow);
      e.slowTimer = Math.max(e.slowTimer, meta.slowDuration);
    }

    AudioFX.hit(isCrit);
    if (isCrit) addShake(2.2, 0.07);

    floatTexts.push({
      x: e.x + rand(-8, 8),
      y: e.y - e.radius - 4,
      text: isCrit ? `${Math.round(rawDmg)}!` : `${Math.round(rawDmg)}`,
      color: customColor || (isCrit ? '#ffd166' : '#ffffff'),
      size: isCrit ? 15 : 12,
      vy: isCrit ? -58 : -42,
      life: isCrit ? 0.62 : 0.45,
      maxLife: isCrit ? 0.62 : 0.45,
    });

    // Hit sparks
    for (let i = 0; i < (isCrit ? 6 : 3); i++) {
      const ang = rand(0, Math.PI * 2);
      const spd = rand(40, 140);
      particles.push({
        x: e.x,
        y: e.y,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        r: rand(1.8, 3.5),
        color: isCrit ? '#ffd166' : e.accent,
        life: rand(0.14, 0.28),
        maxLife: 0.28,
      });
    }

    if (e.hp <= 0) {
      killEnemy(e, meta);
    }
  }

  function killEnemy(e, meta = {}) {
    stats.kills++;
    AudioFX.kill();

    // Floor blood/ichor decal
    decals.push({
      x: e.x,
      y: e.y,
      r: e.isBoss ? 36 : rand(10, 18),
      color: e.isBoss ? 'rgba(160, 20, 50, 0.55)' : 'rgba(130, 18, 38, 0.48)',
      alpha: 0.78,
    });

    // Death chunks
    const count = e.isBoss ? 42 : 10;
    for (let i = 0; i < count; i++) {
      const ang = rand(0, Math.PI * 2);
      const spd = rand(50, e.isBoss ? 280 : 170);
      particles.push({
        x: e.x,
        y: e.y,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        r: rand(2.5, e.isBoss ? 7 : 4.5),
        color: i % 3 === 0 ? '#ffffff' : e.color,
        life: rand(0.24, 0.55),
        maxLife: 0.55,
      });
    }

    // Shatter Blast fusion: killed enemies burst into ice splinters!
    if (meta.shatterOnKill) {
      shockwaves.push({ x: e.x, y: e.y, r: 4, maxR: 48, color: '#38bdf8', life: 0.2, maxLife: 0.2 });
      for (let k = 0; k < 5; k++) {
        const ang = (Math.PI * 2 * k) / 5 + rand(-0.2, 0.2);
        bullets.push({
          x: e.x,
          y: e.y,
          vx: Math.cos(ang) * 380,
          vy: Math.sin(ang) * 380,
          radius: 4,
          damage: Math.round(14 * player.dmgMult),
          color: '#7dd3fc',
          bounces: 1,
          pierce: 1,
          knockback: 90,
          life: 0.35,
          hitIds: new Set([e]),
          isSplinter: true,
        });
      }
    }

    // Drop XP & Gold
    const xpGems = e.isBoss ? 8 : e.id === 'tank' ? 3 : 1;
    for (let i = 0; i < xpGems; i++) {
      pickups.push({
        type: 'xp',
        x: e.x + rand(-10, 10),
        y: e.y + rand(-10, 10),
        vx: rand(-55, 55),
        vy: rand(-75, -15),
        value: Math.ceil(e.xp / xpGems),
        radius: 5,
      });
    }

    const goldChance = e.isBoss ? 1 : 0.65;
    if (Math.random() < goldChance) {
      const coins = e.isBoss ? 10 : e.id === 'tank' ? 2 : 1;
      for (let i = 0; i < coins; i++) {
        pickups.push({
          type: 'gold',
          x: e.x + rand(-12, 12),
          y: e.y + rand(-12, 12),
          vx: rand(-65, 65),
          vy: rand(-85, -20),
          value: Math.ceil((e.gold / coins) * player.goldMult * room.mod.goldMult),
          radius: 5.5,
        });
      }
    }

    // Small chance to drop a heart when player is hurt
    if (!e.isBoss && player.hp < player.maxHp * 0.75 && Math.random() < 0.055) {
      pickups.push({
        type: 'heal',
        x: e.x,
        y: e.y,
        vx: rand(-30, 30),
        vy: -55,
        value: 16,
        radius: 7,
      });
    }

    if (e.isBoss) {
      addShake(14, 0.55);
      AudioFX.explosion();
      AudioFX.victory();
      bossBarWrap.classList.add('hidden');
      stats.roomsCleared = 4;
      setTimeout(() => {
        if (state === 'playing') endRun(true);
      }, 900);
    }
  }

  // Chain Lightning Helper
  function triggerChainLightning(startX, startY, firstTarget, dmg, maxChains, chainRange, color = '#facc15') {
    const hitSet = new Set();
    let currX = startX;
    let currY = startY;
    let target = firstTarget;

    for (let step = 0; step < maxChains; step++) {
      if (!target) {
        // Find nearest unhit enemy within chainRange
        let best = null;
        let bestD = chainRange;
        for (const e of enemies) {
          if (e.hp <= 0 || hitSet.has(e)) continue;
          const d = dist(currX, currY, e.x, e.y);
          if (d < bestD) {
            bestD = d;
            best = e;
          }
        }
        target = best;
      }

      if (!target || target.hp <= 0) break;
      hitSet.add(target);

      bolts.push({
        x1: currX,
        y1: currY,
        x2: target.x,
        y2: target.y,
        color,
        life: 0.16,
        maxLife: 0.16,
      });

      const isCrit = Math.random() < player.critChance;
      const finalDmg = dmg * (isCrit ? player.critMult : 1);
      const ang = Math.atan2(target.y - currY, target.x - currX);
      damageEnemy(target, finalDmg, isCrit, Math.cos(ang) * 55, Math.sin(ang) * 55, color);

      currX = target.x;
      currY = target.y;
      target = null;
    }
  }

  // Find target for auto-fire
  function findAimTarget() {
    let best = null;
    let bestScore = Infinity;
    for (const e of enemies) {
      if (e.hp <= 0 || e.y < -20) continue;
      const d = dist(player.x, player.y, e.x, e.y);
      if (d < bestScore) {
        bestScore = d;
        best = e;
      }
    }
    if (!best && barrels.length > 0) {
      for (const b of barrels) {
        if (b.hp <= 0 || b.y < 10) continue;
        const d = dist(player.x, player.y, b.x, b.y);
        if (d < bestScore) {
          bestScore = d;
          best = b;
        }
      }
    }
    return best;
  }

  // Fire a weapon
  function fireWeapon(wSlot) {
    const def = getWeaponDef(wSlot.id);
    const lvl = wSlot.level;
    const dmgScale = (1 + (lvl - 1) * 0.25) * player.dmgMult;

    // Instant chain lightning weapon
    if (wSlot.id === 'lightning') {
      let nearest = null;
      let bestD = def.range;
      for (const e of enemies) {
        if (e.hp <= 0 || e.y < -10) continue;
        const d = dist(player.x, player.y, e.x, e.y);
        if (d < bestD) {
          bestD = d;
          nearest = e;
        }
      }
      if (!nearest) return false; // Wait until enemy in range
      AudioFX.shoot('lightning');
      triggerChainLightning(
        player.x,
        player.y - 10,
        nearest,
        def.damage * dmgScale,
        def.chains + (lvl - 1),
        def.chainRange,
        '#fde047'
      );
      return true;
    }

    const target = findAimTarget();
    let baseAngle = -Math.PI / 2;
    if (target) {
      baseAngle = Math.atan2(target.y - player.y, target.x - player.x);
    } else {
      // Slight angled shot so ricochets bounce off corridor walls even when pre-firing
      baseAngle = -Math.PI / 2 + rand(-0.22, 0.22);
    }

    AudioFX.shoot(wSlot.id);

    let count = def.count || 1;
    if (wSlot.id === 'shotgun' || wSlot.id === 'shatter_blast' || wSlot.id === 'plasma_ricochet') {
      count += Math.floor((lvl - 1) * 0.75);
    } else if (wSlot.id === 'ricochet' && lvl >= 4) {
      count = 2;
    }

    const spread = def.spread || 0.14;
    for (let i = 0; i < count; i++) {
      const offset = count === 1 ? 0 : ((i / (count - 1)) - 0.5) * spread;
      const ang = baseAngle + offset + rand(-0.025, 0.025);
      const spd = def.speed;

      bullets.push({
        weaponId: wSlot.id,
        x: player.x + Math.cos(ang) * 14,
        y: player.y + Math.sin(ang) * 14,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        radius: def.radius + (wSlot.id === 'saw' ? (lvl - 1) * 1 : 0),
        damage: def.damage * dmgScale,
        color: def.color,
        bounces: (def.bounces || 0) + player.bonusBounces + (wSlot.id === 'ricochet' || wSlot.id === 'storm_pinball' ? (lvl - 1) : 0),
        pierce: (def.pierce || 0) + (wSlot.id === 'frost' || wSlot.id === 'saw' ? (lvl - 1) : 0),
        knockback: def.knockback || 100,
        slow: def.slow || 0,
        slowDuration: def.slowDuration || 0,
        life: def.life || 2.8,
        hitIds: new Set(),
        spin: 0,
        isSaw: wSlot.id === 'saw' || wSlot.id === 'volt_saw',
        isStormPinball: wSlot.id === 'storm_pinball',
        chainDamage: (def.chainDamage || 0) * dmgScale,
        chainRange: def.chainRange || 105,
        shatterOnKill: !!def.shatterOnKill,
        explodeOnEnd: !!def.explodeOnEnd,
        explodeRadius: def.explodeRadius || 64,
        shockAuraRadius: def.shockAuraRadius || 0,
        shockDamage: (def.shockDamage || 0) * dmgScale,
        shockTimer: 0.12,
      });
    }
    return true;
  }

  function explodePlasmaBullet(b) {
    AudioFX.explosion();
    addShake(4.5, 0.14);
    shockwaves.push({ x: b.x, y: b.y, r: 5, maxR: b.explodeRadius, color: '#ff5d47', life: 0.22, maxLife: 0.22 });
    decals.push({ x: b.x, y: b.y, r: 18, color: 'rgba(20, 10, 10, 0.5)', alpha: 0.65 });

    for (let i = 0; i < 14; i++) {
      const ang = rand(0, Math.PI * 2);
      const spd = rand(40, 180);
      particles.push({
        x: b.x,
        y: b.y,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        r: rand(2, 4.5),
        color: i % 2 === 0 ? '#ff5d47' : '#fde047',
        life: rand(0.18, 0.35),
        maxLife: 0.35,
      });
    }

    for (const e of enemies) {
      if (e.hp <= 0) continue;
      if (dist(b.x, b.y, e.x, e.y) <= b.explodeRadius + e.radius) {
        const ang = Math.atan2(e.y - b.y, e.x - b.x);
        damageEnemy(e, b.damage * 1.15, false, Math.cos(ang) * 240, Math.sin(ang) * 240, '#ff8552');
      }
    }
  }

  // Player damage
  function hurtPlayer(amount) {
    if (player.invuln > 0 || state !== 'playing') return;
    player.hp = Math.max(0, player.hp - amount);
    player.invuln = 0.65;
    damageFlash = 0.35;
    AudioFX.playerHit();
    addShake(7, 0.22);

    floatTexts.push({
      x: player.x,
      y: player.y - 18,
      text: `-${amount}`,
      color: '#ff4d6d',
      size: 16,
      vy: -55,
      life: 0.65,
      maxLife: 0.65,
    });

    updateHUD();
    if (player.hp <= 0) {
      AudioFX.gameOver();
      endRun(false);
    }
  }

  // XP & Level Up
  function gainXp(amount) {
    player.xp += amount;
    if (player.xp >= player.xpToNext) {
      player.xp -= player.xpToNext;
      player.level++;
      player.xpToNext = Math.round(player.xpToNext * 1.32 + 10);
      AudioFX.levelUp();
      openUpgradeModal('level');
    }
  }

  // Upgrade Modal Logic
  function openUpgradeModal(mode = 'level', onDone = null) {
    if (onDone) upgradeQueue.push(onDone);
    state = 'upgrade';
    currentUpgradeMode = mode;
    currentRerollCost = 15;

    if (mode === 'fusion_priority') {
      upgradeTitle.textContent = 'АЛТАРЬ СЛИЯНИЯ!';
      upgradeSubtitle.textContent = 'Объедини оружие или забери редкое усиление';
    } else if (mode === 'bonus') {
      upgradeTitle.textContent = 'НАГРАДА ЗА КОМНАТУ!';
      upgradeSubtitle.textContent = 'Выбери усиление для следующего коридора';
    } else {
      upgradeTitle.textContent = `УРОВЕНЬ ${player.level}!`;
      upgradeSubtitle.textContent = 'Выбери усиление или слияние оружия';
    }

    populateUpgradeChoices(mode);
    screenUpgrade.classList.remove('hidden');
    updateHUD();
  }

  function populateUpgradeChoices(mode) {
    const choices = [];
    const usedIds = new Set();

    // 1. Always prioritize available Fusions!
    const fusions = getAvailableFusions();
    if (fusions.length > 0) {
      const f = fusions[Math.floor(Math.random() * fusions.length)];
      choices.push({
        type: 'fusion',
        id: f.id,
        name: f.name,
        icon: f.icon,
        rarity: 'fusion',
        tag: 'СЛИЯНИЕ',
        desc: f.desc,
        apply() {
          // Replace the 2 base weapons with the fused weapon
          const w1 = player.weapons.find((w) => w.id === f.requires[0]);
          const w2 = player.weapons.find((w) => w.id === f.requires[1]);
          const newLvl = Math.min(f.maxLevel, Math.max(1, Math.floor(((w1 ? w1.level : 1) + (w2 ? w2.level : 1)) / 2)));
          player.weapons = player.weapons.filter((w) => w.id !== f.requires[0] && w.id !== f.requires[1]);
          player.weapons.push({ id: f.id, level: newLvl, cd: 0.1 });
          stats.fusionsMade++;
          AudioFX.fusion();
          showBanner(`СЛИЯНИЕ: ${f.name.toUpperCase()}!`, 2.4);
          addShake(6, 0.25);
        },
      });
      usedIds.add(f.id);
    }

    // Build candidate pool: new base weapons + upgrades for owned weapons + passives
    const ownedIds = new Set(player.weapons.map((w) => w.id));
    const weaponCandidates = [];

    // New weapons if player has empty slot
    if (player.weapons.length < player.maxWeapons) {
      for (const key in WEAPONS) {
        if (!ownedIds.has(key)) {
          const w = WEAPONS[key];
          // Hint if this weapon enables a fusion with an already owned weapon!
          let fusionHint = '';
          for (const fk in FUSIONS) {
            const f = FUSIONS[fk];
            if (f.requires.includes(key)) {
              const other = f.requires[0] === key ? f.requires[1] : f.requires[0];
              if (ownedIds.has(other)) {
                fusionHint = ` ✨ Сливается с ${WEAPONS[other].icon} в «${f.name}»!`;
                break;
              }
            }
          }
          weaponCandidates.push({
            type: 'new_weapon',
            id: w.id,
            name: w.name,
            icon: w.icon,
            rarity: fusionHint ? 'rare' : 'common',
            tag: fusionHint ? 'К СЛИЯНИЮ' : 'НОВОЕ',
            desc: w.desc + fusionHint,
            apply() {
              player.weapons.push({ id: w.id, level: 1, cd: 0.15 });
            },
          });
        }
      }
    }

    // Upgrades for owned weapons
    for (const slot of player.weapons) {
      const def = getWeaponDef(slot.id);
      if (slot.level < def.maxLevel) {
        weaponCandidates.push({
          type: 'upg_weapon',
          id: 'upg_' + slot.id,
          name: `${def.name} ур.${slot.level + 1}`,
          icon: def.icon,
          rarity: def.isFusion ? 'fusion' : 'common',
          tag: `УР. ${slot.level + 1}`,
          desc: def.upgradeDesc,
          apply() {
            slot.level++;
          },
        });
      }
    }

    // Passives
    const passiveCandidates = PASSIVES.filter((p) => {
      if (p.id === 'medkit' && player.hp > player.maxHp * 0.85) return false;
      return true;
    }).map((p) => ({
      type: 'passive',
      id: p.id,
      name: p.name,
      icon: p.icon,
      rarity: p.rarity,
      tag: p.tag,
      desc: p.desc,
      apply() {
        p.apply(player);
      },
    }));

    // Mix nicely: at least 1 weapon option + 1 passive option when possible
    const shuffledW = shuffle(weaponCandidates);
    const shuffledP = shuffle(passiveCandidates);

    if (choices.length < 3 && shuffledW.length > 0) {
      const pick = shuffledW.shift();
      choices.push(pick);
      usedIds.add(pick.id);
    }
    if (choices.length < 3 && shuffledP.length > 0) {
      const pick = shuffledP.shift();
      choices.push(pick);
      usedIds.add(pick.id);
    }

    const rest = shuffle([...shuffledW, ...shuffledP]);
    while (choices.length < 3 && rest.length > 0) {
      const pick = rest.shift();
      if (!usedIds.has(pick.id)) {
        choices.push(pick);
        usedIds.add(pick.id);
      }
    }

    upgradeOptions = choices;
    renderUpgradeChoices();
  }

  function renderUpgradeChoices() {
    upgradeChoicesEl.innerHTML = '';
    upgradeOptions.forEach((opt) => {
      const btn = document.createElement('button');
      btn.className = `choice-btn${opt.rarity === 'rare' ? ' rarity-rare' : opt.rarity === 'fusion' ? ' rarity-fusion' : ''}`;
      btn.innerHTML = `
        <div class="choice-icon">${opt.icon}</div>
        <div class="choice-body">
          <div class="choice-top">
            <span class="choice-name">${opt.name}</span>
            <span class="choice-tag">${opt.tag}</span>
          </div>
          <div class="choice-desc">${opt.desc}</div>
        </div>
      `;
      btn.addEventListener('click', () => {
        opt.apply();
        screenUpgrade.classList.add('hidden');
        updateHUD();
        const nextCb = upgradeQueue.shift();
        if (nextCb) {
          nextCb();
        } else {
          state = 'playing';
          lastTime = performance.now();
        }
      });
      upgradeChoicesEl.appendChild(btn);
    });

    rerollCostEl.textContent = currentRerollCost;
    btnReroll.disabled = player.gold < currentRerollCost;
  }

  // Room Fork Modal Logic
  function openRoomFork() {
    state = 'fork';
    const nextRoomIndex = room.index + 1;
    const isPreBoss = nextRoomIndex === 4;

    forkSubtitle.textContent = isPreBoss
      ? 'Впереди Босс! Выбери подготовку перед ареной'
      : `Выбери путь в Комнату ${nextRoomIndex}/3`;

    let picks;
    if (isPreBoss) {
      picks = PRE_BOSS_FORKS.slice();
    } else {
      // Pick 3 distinct forks; prioritize Fusion Altar if fusion is available
      const hasFusion = getAvailableFusions().length > 0;
      const pool = shuffle(ROOM_FORKS);
      if (hasFusion) {
        const altar = pool.find((f) => f.id === 'fusion_altar');
        const others = pool.filter((f) => f.id !== 'fusion_altar').slice(0, 2);
        picks = [altar, ...others];
      } else {
        picks = pool.slice(0, 3);
      }
    }

    forkChoicesEl.innerHTML = '';
    picks.forEach((fork) => {
      const btn = document.createElement('button');
      btn.className = `choice-btn${fork.rarity === 'rare' ? ' rarity-rare' : fork.rarity === 'fusion' ? ' rarity-fusion' : ''}`;
      btn.innerHTML = `
        <div class="choice-icon">${fork.icon}</div>
        <div class="choice-body">
          <div class="choice-top">
            <span class="choice-name">${fork.name}</span>
            <span class="choice-tag">${fork.tag}</span>
          </div>
          <div class="choice-desc">${fork.desc}</div>
        </div>
      `;
      btn.addEventListener('click', () => {
        screenFork.classList.add('hidden');
        applyForkAndStartRoom(fork, nextRoomIndex);
      });
      forkChoicesEl.appendChild(btn);
    });

    screenFork.classList.remove('hidden');
  }

  function applyForkAndStartRoom(fork, nextRoomIndex) {
    const m = fork.mod || {};

    // Instant effects
    if (m.instantGold) {
      player.gold += m.instantGold;
      stats.goldEarned += m.instantGold;
    }
    if (m.instantHeal) {
      player.hp = Math.min(player.maxHp, player.hp + m.instantHeal);
    }
    if (m.bloodPact) {
      player.hp = Math.max(10, player.hp - 15);
      player.dmgMult += 0.30;
    }
    if (m.preBossHealPct) {
      player.hp = Math.min(player.maxHp, player.hp + Math.round(player.maxHp * m.preBossHealPct));
    }
    if (m.preBossDmg) player.dmgMult += m.preBossDmg;
    if (m.preBossSpd) player.atkSpdMult += m.preBossSpd;

    updateHUD();

    const beginNext = () => {
      startRoom(nextRoomIndex, m);
      state = 'playing';
      lastTime = performance.now();
    };

    if (m.preUpgrade || m.preBossUpgrade) {
      openUpgradeModal(m.preBossUpgrade ? 'fusion_priority' : 'bonus', beginNext);
    } else if (m.triggerFusionOrWeapon) {
      if (getAvailableFusions().length > 0) {
        openUpgradeModal('fusion_priority', beginNext);
      } else {
        player.gold += 15;
        stats.goldEarned += 15;
        openUpgradeModal('fusion_priority', beginNext);
      }
    } else {
      beginNext();
    }
  }

  // End Run Modal
  function endRun(victory) {
    state = 'end';
    endBadge.textContent = victory ? 'ПОБЕДА' : 'ПОРАЖЕНИЕ';
    endBadge.style.color = victory ? '#86efac' : '#ff9c7a';
    endTitle.textContent = victory ? 'КОРИДОР ЗАЧИЩЕН!' : 'ТЫ ПАЛ В КОРИДОРЕ';

    const weaponIcons = player.weapons.map((w) => getWeaponDef(w.id).icon).join(' ');
    endSummary.innerHTML = `
      <div>🚪 Комнат пройдено: <b>${stats.roomsCleared}/4</b></div>
      <div>💀 Врагов уничтожено: <b>${stats.kills}</b></div>
      <div>⭐ Уровень героя: <b>${player.level}</b></div>
      <div>🔮 Слияний собрано: <b>${stats.fusionsMade}</b></div>
      <div>🪙 Золота собрано: <b>${stats.goldEarned}</b></div>
      <div>🔫 Арсенал: <b>${weaponIcons}</b></div>
    `;
    screenEnd.classList.remove('hidden');
  }

  // Update HUD DOM
  function updateHUD() {
    if (!player) return;
    hudGold.textContent = player.gold;
    hudHp.textContent = Math.ceil(player.hp);
    hpOrbFill.style.height = `${clamp((player.hp / player.maxHp) * 100, 0, 100)}%`;
    hudLvl.textContent = player.level;
    xpBarFill.style.width = `${clamp((player.xp / player.xpToNext) * 100, 0, 100)}%`;

    statDmg.textContent = `${Math.round(player.dmgMult * 100)}%`;
    statSpd.textContent = `${Math.round(player.atkSpdMult * 100)}%`;
    statCrit.textContent = `${Math.round(player.critChance * 100)}%`;

    // Render weapon chips
    hudWeapons.innerHTML = '';
    player.weapons.forEach((w) => {
      const def = getWeaponDef(w.id);
      const chip = document.createElement('div');
      chip.className = `weapon-chip${def.isFusion ? ' fused' : ''}`;
      chip.innerHTML = `${def.icon}<span class="chip-lvl">${w.level}</span>`;
      hudWeapons.appendChild(chip);
    });
  }

  // Room Wave Spawner
  function updateSpawner(dt) {
    if (room.isBoss) return;

    room.elapsed += dt;
    const pct = clamp(room.elapsed / room.duration, 0, 1);
    progressFill.style.height = `${pct * 100}%`;
    progressMarker.style.bottom = `${pct * 100}%`;

    // Explosive barrels spawning
    room.barrelTimer -= dt * room.mod.barrelRate;
    if (room.barrelTimer <= 0 && !room.clearing) {
      room.barrelTimer = rand(4.6, 7.2);
      if (barrels.length < 3) spawnBarrel();
    }

    if (room.elapsed < room.duration) {
      room.spawnTimer -= dt;
      if (room.spawnTimer <= 0) {
        const pace = Math.max(0.45, 1.35 - room.index * 0.16 - pct * 0.35);
        room.spawnTimer = pace;

        // Choose enemy mix based on room index
        const roll = Math.random();
        if (room.index === 1) {
          if (roll < 0.62) {
            const pack = randInt(2, 3);
            const cx = rand(WALL_L + 40, WALL_R - 40);
            for (let i = 0; i < pack; i++) spawnEnemy('swarm', clamp(cx + rand(-28, 28), WALL_L + 16, WALL_R - 16), -15 - i * 18);
          } else if (roll < 0.84) {
            spawnEnemy('tank');
          } else {
            spawnEnemy('charger');
          }
        } else if (room.index === 2) {
          if (roll < 0.42) {
            const pack = randInt(2, 4);
            for (let i = 0; i < pack; i++) spawnEnemy('swarm');
          } else if (roll < 0.64) {
            spawnEnemy('charger');
          } else if (roll < 0.84) {
            spawnEnemy('shooter');
          } else {
            spawnEnemy('tank');
          }
        } else {
          // Room 3: full chaotic mix
          if (roll < 0.34) {
            const pack = randInt(3, 5);
            for (let i = 0; i < pack; i++) spawnEnemy('swarm');
          } else if (roll < 0.56) {
            spawnEnemy('charger');
          } else if (roll < 0.78) {
            spawnEnemy('shooter');
          } else {
            spawnEnemy('tank');
          }
        }
      }
    } else {
      room.clearing = true;
      // Room clear condition: no enemies left
      if (enemies.length === 0) {
        stats.roomsCleared = room.index;
        // Pull all remaining pickups instantly
        for (const p of pickups) {
          if (p.type === 'xp') gainXp(p.value);
          else if (p.type === 'gold') {
            player.gold += p.value;
            stats.goldEarned += p.value;
          } else if (p.type === 'heal') {
            player.hp = Math.min(player.maxHp, player.hp + p.value);
          }
        }
        pickups = [];
        updateHUD();

        // If player just leveled up from the last gems, queue the fork after the level-up modal
        const proceedToFork = () => {
          if (room.mod.bonusUpgrade) {
            room.mod.bonusUpgrade = false;
            openUpgradeModal('bonus', () => openRoomFork());
          } else {
            openRoomFork();
          }
        };

        if (state === 'upgrade') {
          upgradeQueue.push(proceedToFork);
        } else {
          proceedToFork();
        }
      }
    }
  }

  // Boss AI Update
  function updateBoss(e, dt) {
    // Update boss HP bar
    bossFill.style.width = `${clamp((e.hp / e.maxHp) * 100, 0, 100)}%`;

    if (!e.phase2 && e.hp < e.maxHp * 0.5) {
      e.phase2 = true;
      AudioFX.bossRoar();
      addShake(9, 0.35);
      showBanner('ДЖАГГЕРНАУТ В ЯРОСТИ!', 1.8);
      shockwaves.push({ x: e.x, y: e.y, r: 10, maxR: 130, color: '#ff2a55', life: 0.35, maxLife: 0.35 });
    }

    const spdMult = e.phase2 ? 1.32 : 1.0;

    if (e.aiState === 'enter') {
      e.y += 95 * dt;
      if (e.y >= 135) {
        e.y = 135;
        e.aiState = 'idle';
        e.aiTimer = 1.0;
      }
      return;
    }

    if (e.aiState === 'idle') {
      // Track player horizontally at the top of the arena
      const dx = player.x - e.x;
      e.x += clamp(dx, -90, 90) * dt * spdMult;
      e.y += (135 - e.y) * 2.5 * dt;
      e.aiTimer -= dt * spdMult;

      if (e.aiTimer <= 0) {
        const pattern = e.patternIdx % 3;
        e.patternIdx++;
        if (pattern === 0) {
          // Fan volley with wall-bouncing outer orbs
          const count = e.phase2 ? 7 : 5;
          const aim = Math.atan2(player.y - e.y, player.x - e.x);
          for (let i = 0; i < count; i++) {
            const ang = aim + ((i / (count - 1)) - 0.5) * 1.15;
            enemyBullets.push({
              x: e.x,
              y: e.y + 20,
              vx: Math.cos(ang) * (e.phase2 ? 215 : 185),
              vy: Math.sin(ang) * (e.phase2 ? 215 : 185),
              radius: 6.5,
              damage: 16,
              bounces: (i === 0 || i === count - 1) ? 2 : 0,
              color: '#ff4d6d',
              life: 4.0,
            });
          }
          AudioFX.shoot('shotgun');
          e.aiTimer = 1.65;
        } else if (pattern === 1) {
          // Telegraphed Juggernaut Charge
          e.aiState = 'telegraph';
          e.aiTimer = e.phase2 ? 0.72 : 0.92;
          const ang = Math.atan2(player.y - e.y, player.x - e.x);
          e.chargeDx = Math.cos(ang);
          e.chargeDy = Math.sin(ang);
          AudioFX.dashTelegraph();
        } else {
          // Summon minions + drop an explosive barrel!
          for (let i = 0; i < (e.phase2 ? 4 : 3); i++) {
            spawnEnemy('swarm', clamp(e.x + rand(-70, 70), WALL_L + 20, WALL_R - 20), e.y + 25);
          }
          if (barrels.length < 2) {
            spawnBarrel(rand(WALL_L + 50, WALL_R - 50), rand(220, 320));
          }
          AudioFX.bossRoar();
          e.aiTimer = 1.9;
        }
      }
    } else if (e.aiState === 'telegraph') {
      e.aiTimer -= dt;
      if (e.aiTimer <= 0) {
        e.aiState = 'charge';
        e.aiTimer = 0.85;
        AudioFX.explosion();
      }
    } else if (e.aiState === 'charge') {
      const cSpd = ENEMIES.boss.chargeSpeed * spdMult;
      e.x += e.chargeDx * cSpd * dt;
      e.y += e.chargeDy * cSpd * dt;
      e.aiTimer -= dt;

      if (e.x < WALL_L + e.radius) {
        e.x = WALL_L + e.radius;
        e.chargeDx = Math.abs(e.chargeDx);
        addShake(5, 0.12);
      } else if (e.x > WALL_R - e.radius) {
        e.x = WALL_R - e.radius;
        e.chargeDx = -Math.abs(e.chargeDx);
        addShake(5, 0.12);
      }

      if (e.y > PLAY_BOTTOM - 30 || e.aiTimer <= 0) {
        // Slam shockwave + radial burst
        addShake(8, 0.22);
        shockwaves.push({ x: e.x, y: e.y, r: 10, maxR: 88, color: '#ff4d6d', life: 0.25, maxLife: 0.25 });
        const ring = e.phase2 ? 8 : 6;
        for (let i = 0; i < ring; i++) {
          const ang = (Math.PI * 2 * i) / ring;
          enemyBullets.push({
            x: e.x,
            y: e.y,
            vx: Math.cos(ang) * 165,
            vy: Math.sin(ang) * 165,
            radius: 5.5,
            damage: 14,
            bounces: 0,
            color: '#fb7185',
            life: 2.5,
          });
        }
        e.aiState = 'recover';
        e.aiTimer = 1.1;
      }
    } else if (e.aiState === 'recover') {
      e.x += (W / 2 - e.x) * 2.2 * dt;
      e.y += (135 - e.y) * 2.4 * dt;
      e.aiTimer -= dt;
      if (e.aiTimer <= 0) {
        e.aiState = 'idle';
        e.aiTimer = 1.0;
      }
    }
  }

  // Main Update Loop
  function update(dt) {
    if (hitStop > 0) {
      hitStop -= dt;
      return;
    }

    stats.timePlayed += dt;
    const floorSpeed = room.isBoss ? 22 : 76;
    scrollY = (scrollY + floorSpeed * dt) % 48;

    if (shakeTime > 0) {
      shakeTime = Math.max(0, shakeTime - dt);
      if (shakeTime === 0) shakeMag = 0;
    }
    if (damageFlash > 0) damageFlash = Math.max(0, damageFlash - dt);
    if (bannerTimer > 0) bannerTimer = Math.max(0, bannerTimer - dt);

    // Keyboard movement
    let mx = 0;
    let my = 0;
    if (keys['KeyA'] || keys['ArrowLeft']) mx -= 1;
    if (keys['KeyD'] || keys['ArrowRight']) mx += 1;
    if (keys['KeyW'] || keys['ArrowUp']) my -= 1;
    if (keys['KeyS'] || keys['ArrowDown']) my += 1;
    if (mx !== 0 || my !== 0) {
      const len = Math.hypot(mx, my);
      player.x = clamp(player.x + (mx / len) * player.speed * dt, WALL_L + player.radius + 2, WALL_R - player.radius - 2);
      player.y = clamp(player.y + (my / len) * player.speed * dt, PLAY_TOP + 60, PLAY_BOTTOM);
    }

    if (player.invuln > 0) player.invuln = Math.max(0, player.invuln - dt);

    // Auto-fire weapons
    for (const wSlot of player.weapons) {
      wSlot.cd -= dt * player.atkSpdMult;
      if (wSlot.cd <= 0) {
        const def = getWeaponDef(wSlot.id);
        const fired = fireWeapon(wSlot);
        if (fired) {
          const lvlSpd = wSlot.id === 'ricochet' ? Math.max(0.7, 1 - (wSlot.level - 1) * 0.06) : 1;
          wSlot.cd = def.cooldown * lvlSpd;
        } else {
          wSlot.cd = 0.15;
        }
      }
    }

    // Spawner
    updateSpawner(dt);

    // Update Barrels
    for (let i = barrels.length - 1; i >= 0; i--) {
      const b = barrels[i];
      b.y += (room.isBoss ? 14 : 34) * dt;
      b.pulse += dt * 5;
      if (b.hitFlash > 0) b.hitFlash -= dt;
      if (b.hp <= 0) {
        explodeBarrel(b);
        barrels.splice(i, 1);
      } else if (b.y > H + 30) {
        barrels.splice(i, 1);
      }
    }

    // Update Player Bullets
    for (let i = bullets.length - 1; i >= 0; i--) {
      const b = bullets[i];
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.life -= dt;
      if (b.isSaw) b.spin += dt * 16;

      // Volt Saw electric aura pulse
      if (b.shockAuraRadius > 0) {
        b.shockTimer -= dt;
        if (b.shockTimer <= 0) {
          b.shockTimer = 0.18;
          triggerChainLightning(b.x, b.y, null, b.shockDamage, 2, b.shockAuraRadius, '#c084fc');
        }
      }

      // Corridor Wall Ricochets!
      let bounced = false;
      if (b.x - b.radius < WALL_L) {
        b.x = WALL_L + b.radius;
        b.vx = Math.abs(b.vx);
        bounced = true;
        wallFlashes.push({ side: 'L', y: b.y, color: b.color, life: 0.18, maxLife: 0.18 });
      } else if (b.x + b.radius > WALL_R) {
        b.x = WALL_R - b.radius;
        b.vx = -Math.abs(b.vx);
        bounced = true;
        wallFlashes.push({ side: 'R', y: b.y, color: b.color, life: 0.18, maxLife: 0.18 });
      } else if (b.y - b.radius < 10 && b.vy < 0 && b.bounces > 0) {
        b.y = 10 + b.radius;
        b.vy = Math.abs(b.vy);
        bounced = true;
      }

      if (bounced) {
        if (b.bounces > 0) {
          b.bounces--;
          b.hitIds.clear(); // Allow hitting enemies again after a wall bounce!
          AudioFX.bounce();
          for (let s = 0; s < 4; s++) {
            particles.push({
              x: b.x,
              y: b.y,
              vx: rand(-90, 90),
              vy: rand(-90, 90),
              r: 2.2,
              color: b.color,
              life: 0.16,
              maxLife: 0.16,
            });
          }
          // Storm Pinball: emit chain lightning on every wall bounce!
          if (b.isStormPinball) {
            triggerChainLightning(b.x, b.y, null, b.chainDamage, 2, b.chainRange, '#d8b4fe');
          }
        } else {
          if (b.explodeOnEnd) explodePlasmaBullet(b);
          bullets.splice(i, 1);
          continue;
        }
      }

      // Check barrel collisions
      let consumed = false;
      for (const bar of barrels) {
        if (bar.hp <= 0 || b.hitIds.has(bar)) continue;
        if (dist(b.x, b.y, bar.x, bar.y) < b.radius + bar.radius) {
          bar.hp -= b.damage;
          bar.hitFlash = 0.08;
          b.hitIds.add(bar);
          AudioFX.hit(false);
          if (b.pierce > 0) {
            b.pierce--;
          } else {
            consumed = true;
            break;
          }
        }
      }
      if (consumed) {
        if (b.explodeOnEnd) explodePlasmaBullet(b);
        bullets.splice(i, 1);
        continue;
      }

      // Check enemy collisions
      for (const e of enemies) {
        if (e.hp <= 0 || b.hitIds.has(e)) continue;
        if (dist(b.x, b.y, e.x, e.y) < b.radius + e.radius) {
          b.hitIds.add(e);
          const isCrit = Math.random() < player.critChance;
          const dmg = b.damage * (isCrit ? player.critMult : 1);
          const spd = Math.hypot(b.vx, b.vy) || 1;
          damageEnemy(
            e,
            dmg,
            isCrit,
            (b.vx / spd) * b.knockback,
            (b.vy / spd) * b.knockback,
            b.slow ? '#7dd3fc' : null,
            { slow: b.slow, slowDuration: b.slowDuration, shatterOnKill: b.shatterOnKill }
          );

          if (b.isStormPinball) {
            triggerChainLightning(e.x, e.y, null, b.chainDamage, 2, b.chainRange, '#c084fc');
          }

          if (b.pierce > 0) {
            b.pierce--;
          } else if (b.bounces > 0 && (b.weaponId === 'ricochet' || b.isStormPinball)) {
            // Bounce off enemy like BALL x PIT!
            b.bounces--;
            const nx = b.x - e.x;
            const ny = b.y - e.y;
            const nLen = Math.hypot(nx, ny) || 1;
            const speedMag = Math.hypot(b.vx, b.vy);
            b.vx = (nx / nLen) * speedMag;
            b.vy = (ny / nLen) * speedMag;
            AudioFX.bounce();
          } else {
            consumed = true;
            break;
          }
        }
      }

      if (consumed || b.life <= 0 || b.y < -40 || b.y > H + 40) {
        if (b.explodeOnEnd && (consumed || b.life <= 0)) explodePlasmaBullet(b);
        bullets.splice(i, 1);
      }
    }

    // Update Enemy Bullets
    for (let i = enemyBullets.length - 1; i >= 0; i--) {
      const eb = enemyBullets[i];
      eb.x += eb.vx * dt;
      eb.y += eb.vy * dt;
      eb.life -= dt;

      if (eb.bounces > 0) {
        if (eb.x - eb.radius < WALL_L) {
          eb.x = WALL_L + eb.radius;
          eb.vx = Math.abs(eb.vx);
          eb.bounces--;
          AudioFX.bounce();
        } else if (eb.x + eb.radius > WALL_R) {
          eb.x = WALL_R - eb.radius;
          eb.vx = -Math.abs(eb.vx);
          eb.bounces--;
          AudioFX.bounce();
        }
      }

      if (dist(eb.x, eb.y, player.x, player.y) < eb.radius + player.radius - 2) {
        hurtPlayer(eb.damage);
        enemyBullets.splice(i, 1);
        continue;
      }

      if (eb.life <= 0 || eb.x < 0 || eb.x > W || eb.y < -30 || eb.y > H + 30) {
        enemyBullets.splice(i, 1);
      }
    }

    // Update Enemies
    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (e.hp <= 0) {
        enemies.splice(i, 1);
        continue;
      }

      if (e.hitFlash > 0) e.hitFlash -= dt;
      if (e.squash > 0) e.squash = Math.max(0, e.squash - dt * 2.2);
      if (e.slowTimer > 0) {
        e.slowTimer -= dt;
        if (e.slowTimer <= 0) e.slowFactor = 1;
      }

      // Apply knockback velocity decay
      e.x += e.vx * dt;
      e.y += e.vy * dt;
      e.vx *= Math.pow(0.015, dt);
      e.vy *= Math.pow(0.015, dt);

      const moveMult = e.slowFactor;

      if (e.isBoss) {
        updateBoss(e, dt * moveMult);
      } else if (e.id === 'charger') {
        if (e.aiState === 'approach') {
          const ang = Math.atan2(player.y - e.y, player.x - e.x);
          e.x += Math.cos(ang) * e.speed * moveMult * dt;
          e.y += Math.sin(ang) * e.speed * moveMult * dt;
          if (e.y > 120 && dist(e.x, e.y, player.x, player.y) < 280) {
            e.aiState = 'telegraph';
            e.aiTimer = 0.78;
            const cAng = Math.atan2(player.y - e.y, player.x - e.x);
            e.chargeDx = Math.cos(cAng);
            e.chargeDy = Math.sin(cAng);
            AudioFX.dashTelegraph();
          }
        } else if (e.aiState === 'telegraph') {
          e.aiTimer -= dt;
          if (e.aiTimer <= 0) {
            e.aiState = 'charge';
            e.aiTimer = 0.75;
          }
        } else if (e.aiState === 'charge') {
          e.x += e.chargeDx * ENEMIES.charger.chargeSpeed * moveMult * dt;
          e.y += e.chargeDy * ENEMIES.charger.chargeSpeed * moveMult * dt;
          e.aiTimer -= dt;
          if (e.aiTimer <= 0) {
            e.aiState = 'approach';
          }
        }
      } else if (e.id === 'shooter') {
        e.weavePhase += dt * 2.4;
        const desiredY = 165;
        if (e.y < desiredY) {
          e.y += e.speed * moveMult * dt;
        } else {
          e.x += Math.sin(e.weavePhase) * 48 * moveMult * dt;
        }
        e.aiTimer -= dt * moveMult;
        if (e.aiTimer <= 0 && e.y > 40) {
          e.aiTimer = room.index >= 3 ? 1.7 : 2.1;
          const ang = Math.atan2(player.y - e.y, player.x - e.x);
          enemyBullets.push({
            x: e.x,
            y: e.y + 8,
            vx: Math.cos(ang) * 185,
            vy: Math.sin(ang) * 185,
            radius: 5.5,
            damage: e.damage,
            bounces: 0,
            color: '#f472b6',
            life: 3.2,
          });
        }
      } else {
        // Swarm & Tank: pursue player down the corridor
        const ang = Math.atan2(player.y - e.y, player.x - e.x);
        e.x += Math.cos(ang) * e.speed * moveMult * dt;
        e.y += Math.sin(ang) * e.speed * moveMult * dt;
      }

      // Clamp to corridor walls
      e.x = clamp(e.x, WALL_L + e.radius, WALL_R - e.radius);

      // Soft separation between enemies
      for (let j = i - 1; j >= 0; j--) {
        const o = enemies[j];
        const dx = e.x - o.x;
        const dy = e.y - o.y;
        const d = Math.hypot(dx, dy);
        const minD = e.radius + o.radius - 2;
        if (d > 0.01 && d < minD) {
          const push = (minD - d) * 0.35;
          const nx = dx / d;
          const ny = dy / d;
          e.x += nx * push;
          e.y += ny * push;
          o.x -= nx * push;
          o.y -= ny * push;
        }
      }

      // Player collision
      if (dist(e.x, e.y, player.x, player.y) < e.radius + player.radius - 2) {
        hurtPlayer(e.damage);
      }

      // Despawn enemies that somehow escaped way below bottom
      if (!e.isBoss && e.y > H + 60) {
        enemies.splice(i, 1);
      }
    }

    // Update Pickups (XP, Gold, Heal)
    for (let i = pickups.length - 1; i >= 0; i--) {
      const p = pickups[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt + (room.isBoss ? 8 : 26) * dt;
      p.vx *= Math.pow(0.04, dt);
      p.vy *= Math.pow(0.04, dt);
      p.x = clamp(p.x, WALL_L + 8, WALL_R - 8);

      const d = dist(p.x, p.y, player.x, player.y);
      if (d < player.pickupRadius) {
        const ang = Math.atan2(player.y - p.y, player.x - p.x);
        const pull = 360 + (player.pickupRadius - d) * 3;
        p.x += Math.cos(ang) * pull * dt;
        p.y += Math.sin(ang) * pull * dt;
      }

      if (d < player.radius + p.radius + 5) {
        AudioFX.pickup(p.type);
        if (p.type === 'xp') {
          gainXp(p.value);
        } else if (p.type === 'gold') {
          player.gold += p.value;
          stats.goldEarned += p.value;
        } else if (p.type === 'heal') {
          player.hp = Math.min(player.maxHp, player.hp + p.value);
          floatTexts.push({
            x: player.x,
            y: player.y - 16,
            text: `+${p.value} HP`,
            color: '#4ade80',
            size: 13,
            vy: -45,
            life: 0.6,
            maxLife: 0.6,
          });
        }
        pickups.splice(i, 1);
        updateHUD();
        continue;
      }

      if (p.y > H + 24) pickups.splice(i, 1);
    }

    // Update VFX (particles, decals, bolts, wallFlashes, shockwaves, floatTexts)
    for (let i = decals.length - 1; i >= 0; i--) {
      decals[i].y += floorSpeed * dt;
      decals[i].alpha -= dt * 0.045;
      if (decals[i].y > H + 40 || decals[i].alpha <= 0) decals.splice(i, 1);
    }

    for (let i = particles.length - 1; i >= 0; i--) {
      const pt = particles[i];
      pt.x += pt.vx * dt;
      pt.y += pt.vy * dt;
      pt.vx *= Math.pow(0.15, dt);
      pt.vy *= Math.pow(0.15, dt);
      pt.life -= dt;
      if (pt.life <= 0) particles.splice(i, 1);
    }

    for (let i = bolts.length - 1; i >= 0; i--) {
      bolts[i].life -= dt;
      if (bolts[i].life <= 0) bolts.splice(i, 1);
    }

    for (let i = wallFlashes.length - 1; i >= 0; i--) {
      wallFlashes[i].life -= dt;
      if (wallFlashes[i].life <= 0) wallFlashes.splice(i, 1);
    }

    for (let i = shockwaves.length - 1; i >= 0; i--) {
      const sw = shockwaves[i];
      sw.life -= dt;
      sw.r = sw.maxR * (1 - sw.life / sw.maxLife);
      if (sw.life <= 0) shockwaves.splice(i, 1);
    }

    for (let i = floatTexts.length - 1; i >= 0; i--) {
      const ft = floatTexts[i];
      ft.y += ft.vy * dt;
      ft.life -= dt;
      if (ft.life <= 0) floatTexts.splice(i, 1);
    }
  }

  // Rendering
  function drawCorridor() {
    // Base stone floor
    ctx.fillStyle = '#191116';
    ctx.fillRect(0, 0, W, H);

    // Scrolling dungeon floor tiles
    ctx.strokeStyle = 'rgba(255, 220, 200, 0.055)';
    ctx.lineWidth = 1;
    const tile = 48;
    for (let y = scrollY - tile; y < H + tile; y += tile) {
      ctx.beginPath();
      ctx.moveTo(WALL_L, y);
      ctx.lineTo(WALL_R, y);
      ctx.stroke();

      const rowIdx = Math.floor((y - scrollY) / tile);
      const offset = (rowIdx % 2) * (tile / 2);
      for (let x = WALL_L + offset; x < WALL_R; x += tile) {
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x, y + tile);
        ctx.stroke();
      }
    }

    // Center lane subtle carpet / worn path
    const laneGrad = ctx.createLinearGradient(WALL_L, 0, WALL_R, 0);
    laneGrad.addColorStop(0, 'rgba(0, 0, 0, 0.45)');
    laneGrad.addColorStop(0.15, 'rgba(0, 0, 0, 0)');
    laneGrad.addColorStop(0.5, 'rgba(255, 110, 70, 0.04)');
    laneGrad.addColorStop(0.85, 'rgba(0, 0, 0, 0)');
    laneGrad.addColorStop(1, 'rgba(0, 0, 0, 0.45)');
    ctx.fillStyle = laneGrad;
    ctx.fillRect(WALL_L, 0, WALL_R - WALL_L, H);

    // Persistent floor decals (blood & scorch marks)
    for (const d of decals) {
      ctx.save();
      ctx.globalAlpha = clamp(d.alpha, 0, 1);
      ctx.fillStyle = d.color;
      ctx.beginPath();
      ctx.arc(d.x, d.y, d.r, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }

    // Left & Right Stone Corridor Walls
    ctx.fillStyle = '#291b22';
    ctx.fillRect(0, 0, WALL_L, H);
    ctx.fillRect(WALL_R, 0, W - WALL_R, H);

    // Wall bricks & inner bevel
    ctx.strokeStyle = 'rgba(0, 0, 0, 0.45)';
    ctx.lineWidth = 1.5;
    for (let y = (scrollY % 32) - 32; y < H + 32; y += 32) {
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(WALL_L, y);
      ctx.moveTo(WALL_R, y);
      ctx.lineTo(W, y);
      ctx.stroke();
    }

    // Glowing inner wall edges (emphasizing ricochet surfaces!)
    ctx.fillStyle = 'rgba(255, 140, 100, 0.22)';
    ctx.fillRect(WALL_L - 2, 0, 2, H);
    ctx.fillRect(WALL_R, 0, 2, H);

    // Wall Torches with warm flickering glow
    const flicker = 0.88 + Math.sin(performance.now() * 0.014) * 0.12;
    for (let y = ((scrollY * 1) % 160) - 40; y < H + 80; y += 160) {
      [WALL_L + 2, WALL_R - 2].forEach((tx) => {
        const g = ctx.createRadialGradient(tx, y, 2, tx, y, 42 * flicker);
        g.addColorStop(0, 'rgba(255, 170, 70, 0.34)');
        g.addColorStop(1, 'rgba(255, 90, 30, 0)');
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(tx, y, 42 * flicker, 0, Math.PI * 2);
        ctx.fill();

        ctx.fillStyle = '#ffae42';
        ctx.beginPath();
        ctx.arc(tx, y, 3.2, 0, Math.PI * 2);
        ctx.fill();
      });
    }

    // Wall bounce flashes
    for (const wf of wallFlashes) {
      const a = wf.life / wf.maxLife;
      ctx.save();
      ctx.globalAlpha = a;
      ctx.fillStyle = wf.color;
      const wx = wf.side === 'L' ? WALL_L - 3 : WALL_R - 1;
      ctx.fillRect(wx, wf.y - 18, 4, 36);
      ctx.restore();
    }
  }

  function drawBarrels() {
    for (const b of barrels) {
      ctx.save();
      ctx.translate(b.x, b.y);
      // Danger glow
      const glow = 0.2 + Math.sin(b.pulse) * 0.1;
      ctx.fillStyle = `rgba(255, 80, 40, ${glow})`;
      ctx.beginPath();
      ctx.arc(0, 0, b.radius + 7, 0, Math.PI * 2);
      ctx.fill();

      // Barrel body
      ctx.fillStyle = b.hitFlash > 0 ? '#ffffff' : '#991b1b';
      ctx.strokeStyle = '#fbbf24';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(0, 0, b.radius, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();

      // Hazard symbol
      ctx.fillStyle = '#fef08a';
      ctx.font = 'bold 13px sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('💥', 0, 1);
      ctx.restore();
    }
  }

  function drawPickups() {
    for (const p of pickups) {
      ctx.save();
      ctx.translate(p.x, p.y);
      if (p.type === 'xp') {
        ctx.fillStyle = '#38bdf8';
        ctx.beginPath();
        ctx.moveTo(0, -6);
        ctx.lineTo(5, 0);
        ctx.lineTo(0, 6);
        ctx.lineTo(-5, 0);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = '#e0f2fe';
        ctx.fillRect(-1.5, -2.5, 3, 3);
      } else if (p.type === 'gold') {
        ctx.fillStyle = '#facc15';
        ctx.strokeStyle = '#a16207';
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.arc(0, 0, 5.5, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
      } else {
        ctx.fillStyle = '#4ade80';
        ctx.beginPath();
        ctx.arc(0, 0, 7, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(-1.5, -4, 3, 8);
        ctx.fillRect(-4, -1.5, 8, 3);
      }
      ctx.restore();
    }
  }

  function drawEnemies() {
    // First draw charger / boss telegraph lines underneath enemies
    for (const e of enemies) {
      if (e.aiState === 'telegraph') {
        ctx.save();
        ctx.strokeStyle = 'rgba(255, 50, 70, 0.85)';
        ctx.lineWidth = e.isBoss ? 14 : 5;
        ctx.setLineDash([10, 8]);
        ctx.beginPath();
        ctx.moveTo(e.x, e.y);
        ctx.lineTo(e.x + e.chargeDx * 460, e.y + e.chargeDy * 460);
        ctx.stroke();

        // Outer warning glow
        ctx.strokeStyle = 'rgba(255, 190, 60, 0.9)';
        ctx.lineWidth = 2;
        ctx.setLineDash([]);
        ctx.stroke();
        ctx.restore();
      }
    }

    // Draw enemy bodies
    for (const e of enemies) {
      ctx.save();
      ctx.translate(e.x, e.y);

      // Squash & stretch on hit
      const sx = 1 + e.squash * 0.45;
      const sy = 1 - e.squash * 0.35;
      ctx.scale(sx, sy);

      // Drop shadow
      ctx.fillStyle = 'rgba(0, 0, 0, 0.38)';
      ctx.beginPath();
      ctx.ellipse(0, e.radius * 0.75, e.radius * 0.9, e.radius * 0.4, 0, 0, Math.PI * 2);
      ctx.fill();

      // Boss phase 2 rage aura
      if (e.isBoss && e.phase2) {
        ctx.strokeStyle = 'rgba(255, 40, 80, 0.7)';
        ctx.lineWidth = 4;
        ctx.beginPath();
        ctx.arc(0, 0, e.radius + 6 + Math.sin(performance.now() * 0.02) * 3, 0, Math.PI * 2);
        ctx.stroke();
      }

      // Main silhouette
      const fill = e.hitFlash > 0 ? '#ffffff' : e.slowTimer > 0 ? '#38bdf8' : e.color;
      ctx.fillStyle = fill;
      ctx.strokeStyle = e.hitFlash > 0 ? '#ffffff' : '#12080c';
      ctx.lineWidth = 2;

      if (e.id === 'tank') {
        // Armored hexagon/square shield bearer
        ctx.beginPath();
        ctx.roundRect(-e.radius, -e.radius, e.radius * 2, e.radius * 2, 6);
        ctx.fill();
        ctx.stroke();
        // Front shield plate
        ctx.fillStyle = e.hitFlash > 0 ? '#fff' : '#c4b5fd';
        ctx.fillRect(-e.radius + 3, e.radius - 6, e.radius * 2 - 6, 5);
      } else if (e.id === 'charger') {
        // Spiky diamond berserker
        ctx.beginPath();
        ctx.moveTo(0, e.radius + 4);
        ctx.lineTo(e.radius, -4);
        ctx.lineTo(0, -e.radius);
        ctx.lineTo(-e.radius, -4);
        ctx.closePath();
        ctx.fill();
        ctx.stroke();
      } else if (e.id === 'shooter') {
        // Hooded cultist triangle
        ctx.beginPath();
        ctx.moveTo(0, -e.radius - 2);
        ctx.lineTo(e.radius, e.radius);
        ctx.lineTo(-e.radius, e.radius);
        ctx.closePath();
        ctx.fill();
        ctx.stroke();
      } else {
        // Swarm & Boss circular body
        ctx.beginPath();
        ctx.arc(0, 0, e.radius, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();

        if (e.isBoss) {
          // Bone Juggernaut horns & skull visor
          ctx.fillStyle = '#f8fafc';
          ctx.beginPath();
          ctx.moveTo(-24, -18);
          ctx.lineTo(-38, -36);
          ctx.lineTo(-12, -26);
          ctx.closePath();
          ctx.fill();
          ctx.beginPath();
          ctx.moveTo(24, -18);
          ctx.lineTo(38, -36);
          ctx.lineTo(12, -26);
          ctx.closePath();
          ctx.fill();
        }
      }

      // Angry glowing eyes
      ctx.fillStyle = e.hitFlash > 0 ? '#ff4d6d' : '#fef08a';
      const eyeY = e.isBoss ? 4 : 2;
      const eyeX = e.isBoss ? 12 : Math.max(3.5, e.radius * 0.34);
      const eyeR = e.isBoss ? 4.5 : 2.2;
      ctx.beginPath();
      ctx.arc(-eyeX, eyeY, eyeR, 0, Math.PI * 2);
      ctx.arc(eyeX, eyeY, eyeR, 0, Math.PI * 2);
      ctx.fill();

      ctx.restore();

      // Mini HP bar for damaged non-boss enemies
      if (!e.isBoss && e.hp < e.maxHp) {
        const bw = e.radius * 1.9;
        const bx = e.x - bw / 2;
        const by = e.y - e.radius - 8;
        ctx.fillStyle = 'rgba(0, 0, 0, 0.7)';
        ctx.fillRect(bx, by, bw, 3.5);
        ctx.fillStyle = '#ff4d6d';
        ctx.fillRect(bx, by, bw * clamp(e.hp / e.maxHp, 0, 1), 3.5);
      }
    }
  }

  function drawPlayer() {
    if (!player) return;
    if (player.invuln > 0 && Math.floor(player.invuln * 20) % 2 === 0) return;

    ctx.save();
    ctx.translate(player.x, player.y);

    // Pickup magnet subtle ring
    ctx.strokeStyle = 'rgba(125, 211, 252, 0.12)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(0, 0, player.radius + 7, 0, Math.PI * 2);
    ctx.stroke();

    // Shadow
    ctx.fillStyle = 'rgba(0, 0, 0, 0.45)';
    ctx.beginPath();
    ctx.ellipse(0, 10, 13, 6, 0, 0, Math.PI * 2);
    ctx.fill();

    // Hero cloak / body
    ctx.fillStyle = '#38bdf8';
    ctx.strokeStyle = '#ffffff';
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.arc(0, 0, player.radius, 0, Math.PI * 2);
    ctx.fill();
    ctx.stroke();

    // Helmet visor pointing upward
    ctx.fillStyle = '#0f172a';
    ctx.fillRect(-7, -7, 14, 5);
    ctx.fillStyle = '#fef08a';
    ctx.fillRect(-5, -6, 4, 3);
    ctx.fillRect(1, -6, 4, 3);

    ctx.restore();
  }

  function drawBullets() {
    // Player bullets
    for (const b of bullets) {
      ctx.save();
      ctx.translate(b.x, b.y);
      if (b.isSaw) {
        ctx.rotate(b.spin);
        ctx.fillStyle = b.color;
        ctx.strokeStyle = '#ffffff';
        ctx.lineWidth = 1.5;
        const teeth = 8;
        ctx.beginPath();
        for (let i = 0; i < teeth * 2; i++) {
          const r = i % 2 === 0 ? b.radius : b.radius * 0.65;
          const a = (Math.PI * i) / teeth;
          if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
          else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        }
        ctx.closePath();
        ctx.fill();
        ctx.stroke();
      } else {
        // Glowing projectile orb / bolt
        ctx.fillStyle = b.color;
        ctx.shadowColor = b.color;
        ctx.shadowBlur = 10;
        ctx.beginPath();
        ctx.arc(0, 0, b.radius, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#ffffff';
        ctx.beginPath();
        ctx.arc(0, 0, b.radius * 0.45, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.restore();
    }

    // Enemy bullets
    for (const eb of enemyBullets) {
      ctx.save();
      ctx.fillStyle = eb.color;
      ctx.shadowColor = eb.color;
      ctx.shadowBlur = 10;
      ctx.beginPath();
      ctx.arc(eb.x, eb.y, eb.radius, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#fff';
      ctx.beginPath();
      ctx.arc(eb.x, eb.y, eb.radius * 0.4, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }
  }

  function drawVFX() {
    // Shockwaves
    for (const sw of shockwaves) {
      ctx.save();
      ctx.globalAlpha = clamp(sw.life / sw.maxLife, 0, 1);
      ctx.strokeStyle = sw.color;
      ctx.lineWidth = 3.5;
      ctx.beginPath();
      ctx.arc(sw.x, sw.y, sw.r, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // Lightning bolts (jagged polylines)
    for (const b of bolts) {
      const a = clamp(b.life / b.maxLife, 0, 1);
      ctx.save();
      ctx.globalAlpha = a;
      ctx.strokeStyle = b.color;
      ctx.shadowColor = b.color;
      ctx.shadowBlur = 10;
      ctx.lineWidth = 2.6;
      ctx.beginPath();
      ctx.moveTo(b.x1, b.y1);
      const segs = 4;
      for (let s = 1; s < segs; s++) {
        const t = s / segs;
        const lx = b.x1 + (b.x2 - b.x1) * t + rand(-9, 9);
        const ly = b.y1 + (b.y2 - b.y1) * t + rand(-9, 9);
        ctx.lineTo(lx, ly);
      }
      ctx.lineTo(b.x2, b.y2);
      ctx.stroke();
      ctx.restore();
    }

    // Particles
    for (const pt of particles) {
      ctx.save();
      ctx.globalAlpha = clamp(pt.life / pt.maxLife, 0, 1);
      ctx.fillStyle = pt.color;
      ctx.beginPath();
      ctx.arc(pt.x, pt.y, pt.r, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }

    // Floating Damage Numbers
    for (const ft of floatTexts) {
      ctx.save();
      ctx.globalAlpha = clamp(ft.life / ft.maxLife, 0, 1);
      ctx.font = `900 ${ft.size}px -apple-system, BlinkMacSystemFont, sans-serif`;
      ctx.textAlign = 'center';
      ctx.strokeStyle = 'rgba(0,0,0,0.85)';
      ctx.lineWidth = 3;
      ctx.strokeText(ft.text, ft.x, ft.y);
      ctx.fillStyle = ft.color;
      ctx.fillText(ft.text, ft.x, ft.y);
      ctx.restore();
    }

    // Room / Event Banner
    if (bannerTimer > 0 && bannerText) {
      const alpha = Math.min(1, bannerTimer * 1.5);
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.fillStyle = 'rgba(14, 8, 14, 0.78)';
      ctx.fillRect(WALL_L + 10, 108, WALL_R - WALL_L - 20, 34);
      ctx.strokeStyle = 'rgba(255, 130, 90, 0.55)';
      ctx.lineWidth = 1;
      ctx.strokeRect(WALL_L + 10, 108, WALL_R - WALL_L - 20, 34);
      ctx.fillStyle = '#fff';
      ctx.font = '800 12px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(bannerText, W / 2, 125);
      ctx.restore();
    }

    // Red damage vignette
    if (damageFlash > 0) {
      ctx.save();
      ctx.fillStyle = `rgba(220, 20, 40, ${damageFlash * 0.6})`;
      ctx.fillRect(0, 0, W, H);
      ctx.restore();
    }
  }

  function render() {
    ctx.save();
    ctx.scale(canvas.width / W, canvas.height / H);

    // Camera Shake
    if (shakeTime > 0 && shakeMag > 0) {
      ctx.translate(rand(-shakeMag, shakeMag), rand(-shakeMag, shakeMag));
    }

    drawCorridor();
    drawBarrels();
    drawPickups();
    drawEnemies();
    drawPlayer();
    drawBullets();
    drawVFX();

    ctx.restore();
  }

  // Main Animation Loop
  function loop(now) {
    requestAnimationFrame(loop);
    const dt = Math.min(0.05, (now - lastTime) / 1000 || 0.016);
    lastTime = now;

    if (state === 'playing') {
      update(dt);
    } else if (state === 'start') {
      scrollY = (scrollY + 38 * dt) % 48;
    }

    render();
  }

  lastTime = performance.now();
  requestAnimationFrame(loop);
})();
