// Corridor Pit — 3D Prototype v0.2 (Three.js Corridor Perspective + BALL x PIT Lane Formations)
(function () {
  if (!window.THREE) {
    alert('Не удалось загрузить Three.js. Проверь подключение к интернету.');
    return;
  }

  const THREE = window.THREE;
  const { WEAPONS, FUSIONS, PASSIVES, ENEMIES, ROOM_FORKS, PRE_BOSS_FORKS } = window.GameData;
  const AudioFX = window.AudioFX;

  // 3D Corridor World Constants
  const WALL_X = 4.55;         // Inner corridor walls at x = -4.55 and +4.55
  const LANES = [-3.2, -1.6, 0, 1.6, 3.2];
  const PLAYER_MIN_Z = 3.6;
  const PLAYER_MAX_Z = 7.7;
  const SPAWN_Z = -19.5;
  const BREACH_Z = 8.9;
  const TOP_BOUNCE_Z = -18.5;

  // DOM References
  const canvas = document.getElementById('game-canvas');
  const fxCanvas = document.getElementById('fx-canvas');
  const fxCtx = fxCanvas.getContext('2d');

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
  const dist2D = (x1, z1, x2, z2) => Math.hypot(x2 - x1, z2 - z1);

  function shuffle(arr) {
    const copy = arr.slice();
    for (let i = copy.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [copy[i], copy[j]] = [copy[j], copy[i]];
    }
    return copy;
  }

  // =========================================================================
  // THREE.JS 2.5D CARDBOARD POP-UP BOOK SCENE & FUNGAL MINE CORRIDOR
  // =========================================================================
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  // NoToneMapping keeps stylized 2D hand-drawn colors rich & saturated (ACESFilmic bleaches bright sprites to white!)
  renderer.toneMapping = THREE.NoToneMapping;
  renderer.outputEncoding = THREE.sRGBEncoding;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  // Shroom & Gloom Balanced 2.5D Diorama Biomes (MeshLambertMaterial = crisp hand-drawn colors + REAL 3D shadows & depth!)
  const BIOMES = {
    1: {
      // Ref Screenshot 2: Grounded Deep Moss-Olive Floor + Warm Terracotta Walls + Deep Crimson-Brown Cavern Depth
      bg: 0x1c0809,
      fog: 0x260b0c,
      fogDensity: 0.036,
      floorTint: 0x527a34,
      wallTint: 0xa64d32,
      propTint: 0x6ea142,
      hemiSky: 0xdff5cc,
      hemiGround: 0x211014,
      playerLight: 0xffe4a8,
      accentA: 0xa6ff4d,
      accentB: 0xff7b36,
    },
    2: {
      // Ref Screenshot 3: Deep Cobalt-Indigo Cavern + Crisp Cyan Glow
      bg: 0x070d26,
      fog: 0x0b153b,
      fogDensity: 0.036,
      floorTint: 0x2a54a8,
      wallTint: 0x244294,
      propTint: 0x389ce0,
      hemiSky: 0x9ceeff,
      hemiGround: 0x0d1438,
      playerLight: 0x80fff2,
      accentA: 0x26ffff,
      accentB: 0x818cf8,
    },
    3: {
      // Ref Screenshot 1: Deep Violet Shadows + Warm Ochre Stone + Golden Glow
      bg: 0x140a21,
      fog: 0x1f1033,
      fogDensity: 0.036,
      floorTint: 0x8f694e,
      wallTint: 0x6c4a85,
      propTint: 0x8a64a8,
      hemiSky: 0xffe4b5,
      hemiGround: 0x1e1030,
      playerLight: 0xffe082,
      accentA: 0xffdc40,
      accentB: 0xc084fc,
    },
    4: {
      // Boss: Deep Berry-Magenta Mycelium Heart
      bg: 0x1c0515,
      fog: 0x2b0821,
      fogDensity: 0.034,
      floorTint: 0x853064,
      wallTint: 0xa32658,
      propTint: 0xc754a8,
      hemiSky: 0xffc2eb,
      hemiGround: 0x24071b,
      playerLight: 0xff94d6,
      accentA: 0xff52a8,
      accentB: 0xe879f9,
    },
  };

  scene.background = new THREE.Color(BIOMES[1].bg);
  scene.fog = new THREE.FogExp2(BIOMES[1].fog, BIOMES[1].fogDensity);

  // Steep corridor perspective camera (~50° downward angle)
  const camera = new THREE.PerspectiveCamera(48, 9 / 16, 0.5, 70);
  const BASE_CAM_Y = 14.2;
  const BASE_CAM_Z = 14.0;
  const LOOK_Z = 0.2;
  camera.position.set(0, BASE_CAM_Y, BASE_CAM_Z);
  camera.lookAt(0, 0, LOOK_Z);

  // Crisp 2.5D Diorama Lighting: real cast shadows + gentle depth falloff, zero sepia wash!
  const hemiLight = new THREE.HemisphereLight(BIOMES[1].hemiSky, BIOMES[1].hemiGround, 0.58);
  scene.add(hemiLight);

  const dirLight = new THREE.DirectionalLight(0xffffff, 0.72);
  dirLight.position.set(4.5, 16, 8.5);
  dirLight.castShadow = true;
  dirLight.shadow.mapSize.width = 1024;
  dirLight.shadow.mapSize.height = 1024;
  dirLight.shadow.camera.near = 2;
  dirLight.shadow.camera.far = 42;
  dirLight.shadow.camera.left = -7.5;
  dirLight.shadow.camera.right = 7.5;
  dirLight.shadow.camera.top = 22;
  dirLight.shadow.camera.bottom = -12;
  dirLight.shadow.bias = -0.001;
  scene.add(dirLight);

  // Focused lantern pool around hero for foreground depth
  const playerLight = new THREE.PointLight(BIOMES[1].playerLight, 1.35, 14, 1.6);
  playerLight.position.set(0, 3.0, 6.4);
  scene.add(playerLight);

  const torchLights = [];
  for (let i = 0; i < 3; i++) {
    const tl = new THREE.PointLight(i % 2 === 0 ? BIOMES[1].accentA : BIOMES[1].accentB, 1.05, 11, 1.8);
    tl.position.set(i % 2 === 0 ? -3.4 : 3.4, 2.8, -14 + i * 10);
    scene.add(tl);
    torchLights.push(tl);
  }

  // Hand-drawn Shroom & Gloom Procedural Marker Textures (85% clean bright surface + playful black marker strokes!)
  const texLoader = new THREE.TextureLoader();
  const maxAniso = Math.min(4, renderer.capabilities.getMaxAnisotropy());

  function createShroomFloorTexture() {
    const c = document.createElement('canvas');
    c.width = 512;
    c.height = 512;
    const g = c.getContext('2d');

    // Clean bright off-white/cream base so biome floorTint renders 100% pure & juicy (ZERO muddy black!)
    g.fillStyle = '#eef5e4';
    g.fillRect(0, 0, 512, 512);

    // Soft organic lighter/slightly-deeper moss patches (very gentle, never dark!)
    let seed = 1337;
    const sRand = () => {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    };

    for (let i = 0; i < 36; i++) {
      const x = sRand() * 512;
      const y = sRand() * 512;
      const rx = 28 + sRand() * 56;
      const ry = 14 + sRand() * 28;
      g.fillStyle = i % 2 === 0 ? 'rgba(255, 255, 255, 0.28)' : 'rgba(90, 115, 70, 0.14)';
      g.beginPath();
      g.ellipse(x, y, rx, ry, (sRand() - 0.5) * 0.4, 0, Math.PI * 2);
      g.fill();
    }

    // Playful Shroom & Gloom horizontal marker moss ridges, little grass tufts & pebbles (like Ref Screenshot 2!)
    g.strokeStyle = '#111116';
    g.lineCap = 'round';
    g.lineJoin = 'round';

    for (let i = 0; i < 68; i++) {
      const x = sRand() * 480 + 16;
      const y = sRand() * 480 + 16;
      const len = 18 + sRand() * 44;
      g.lineWidth = 3 + sRand() * 2.5;
      g.beginPath();
      g.moveTo(x, y);
      g.quadraticCurveTo(x + len * 0.5, y - 5 - sRand() * 6, x + len, y + (sRand() - 0.5) * 5);
      g.stroke();

      // Occasional little cartoon sprout / tuft
      if (i % 3 === 0) {
        g.lineWidth = 2.8;
        g.beginPath();
        g.moveTo(x + len * 0.4, y - 2);
        g.lineTo(x + len * 0.32, y - 12);
        g.moveTo(x + len * 0.55, y - 2);
        g.lineTo(x + len * 0.65, y - 11);
        g.stroke();
      }
    }

    // Scattered hand-drawn cartoon pebbles & tiny dots
    for (let i = 0; i < 28; i++) {
      const x = sRand() * 490 + 10;
      const y = sRand() * 490 + 10;
      const r = 4 + sRand() * 7;
      g.fillStyle = '#dde6d0';
      g.lineWidth = 3;
      g.beginPath();
      g.ellipse(x, y, r * 1.25, r * 0.78, (sRand() - 0.5) * 0.6, 0, Math.PI * 2);
      g.fill();
      g.stroke();
    }

    const tex = new THREE.CanvasTexture(c);
    tex.encoding = THREE.sRGBEncoding;
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(2.2, 11.5);
    tex.anisotropy = maxAniso;
    return tex;
  }

  function createShroomWallTexture() {
    const c = document.createElement('canvas');
    c.width = 512;
    c.height = 512;
    const g = c.getContext('2d');

    // Clean bright hand-drawn cavern rock base (tinted vividly by biome wallTint!)
    g.fillStyle = '#ebdfd8';
    g.fillRect(0, 0, 512, 512);

    let seed = 4242;
    const sRand = () => {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    };

    // Bold organic cavern wall folds & crooked bricks with thick black marker outlines
    g.strokeStyle = '#111116';
    g.lineCap = 'round';
    g.lineJoin = 'round';

    for (let row = 0; row < 6; row++) {
      const y0 = row * 86;
      const offset = (row % 2) * 58;
      for (let col = -1; col < 5; col++) {
        const x0 = col * 116 + offset;
        const w = 108 + (sRand() - 0.5) * 14;
        const h = 76 + (sRand() - 0.5) * 10;
        g.fillStyle = sRand() > 0.5 ? '#f5ede8' : '#d6c5bc';
        g.lineWidth = 5;
        g.beginPath();
        g.roundRect(x0 + 4, y0 + 4, w, h, 14);
        g.fill();
        g.stroke();

        // Couple of quick cartoon marker dashes inside stone
        g.lineWidth = 3;
        g.beginPath();
        g.moveTo(x0 + 18, y0 + 22);
        g.lineTo(x0 + 38, y0 + 18);
        g.stroke();
      }
    }

    const tex = new THREE.CanvasTexture(c);
    tex.encoding = THREE.sRGBEncoding;
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(1.2, 1.3);
    tex.anisotropy = maxAniso;
    return tex;
  }

  const floorTex = createShroomFloorTexture();
  const wallTex = createShroomWallTexture();

  const propShroomTex = texLoader.load('assets/sprites/prop_mushrooms.png');
  propShroomTex.encoding = THREE.sRGBEncoding;
  propShroomTex.anisotropy = maxAniso;

  // MeshLambertMaterial: crisp hand-drawn colors + REAL cast/receive 3D shadows & depth!
  const floorMat = new THREE.MeshLambertMaterial({
    map: floorTex,
    color: new THREE.Color(BIOMES[1].floorTint),
  });

  const floorMesh = new THREE.Mesh(new THREE.PlaneGeometry(WALL_X * 2 + 1.4, 56), floorMat);
  floorMesh.rotation.x = -Math.PI / 2;
  floorMesh.position.set(0, 0, -8);
  floorMesh.receiveShadow = true;
  scene.add(floorMesh);

  // Soft dark Ambient Occlusion shadow strips hugging both left & right corridor walls for instant 3D tunnel depth!
  function createWallAoTex(fromLeft) {
    const c = document.createElement('canvas');
    c.width = 128;
    c.height = 16;
    const g = c.getContext('2d');
    const grad = g.createLinearGradient(fromLeft ? 0 : 128, 0, fromLeft ? 128 : 0, 0);
    grad.addColorStop(0, 'rgba(6, 4, 10, 0.78)');
    grad.addColorStop(0.45, 'rgba(6, 4, 10, 0.32)');
    grad.addColorStop(1, 'rgba(6, 4, 10, 0)');
    g.fillStyle = grad;
    g.fillRect(0, 0, 128, 16);
    return new THREE.CanvasTexture(c);
  }
  [-1, 1].forEach((side) => {
    const aoMesh = new THREE.Mesh(
      new THREE.PlaneGeometry(2.3, 56),
      new THREE.MeshBasicMaterial({ map: createWallAoTex(side === -1), transparent: true, depthWrite: false })
    );
    aoMesh.rotation.x = -Math.PI / 2;
    aoMesh.position.set(side * (WALL_X - 0.95), 0.015, -8);
    scene.add(aoMesh);
  });

  const stoneMat = new THREE.MeshLambertMaterial({
    map: wallTex,
    color: new THREE.Color(BIOMES[1].wallTint),
  });
  const propMat = new THREE.MeshLambertMaterial({
    map: propShroomTex,
    color: new THREE.Color(BIOMES[1].propTint),
    alphaTest: 0.42,
    side: THREE.DoubleSide,
  });
  const trimMat = new THREE.MeshLambertMaterial({ color: 0x16121c });
  const sporeTealMat = new THREE.MeshBasicMaterial({ color: BIOMES[1].accentA, fog: false });
  const sporeAmberMat = new THREE.MeshBasicMaterial({ color: BIOMES[1].accentB, fog: false });

  function applyBiome(roomIndex) {
    const b = BIOMES[roomIndex] || BIOMES[1];
    scene.background.setHex(b.bg);
    scene.fog.color.setHex(b.fog);
    scene.fog.density = b.fogDensity;
    floorMat.color.setHex(b.floorTint);
    stoneMat.color.setHex(b.wallTint);
    propMat.color.setHex(b.propTint);
    hemiLight.color.setHex(b.hemiSky);
    hemiLight.groundColor.setHex(b.hemiGround);
    playerLight.color.setHex(b.playerLight);
    for (let i = 0; i < torchLights.length; i++) {
      torchLights[i].color.setHex(i % 2 === 0 ? b.accentA : b.accentB);
    }
    sporeTealMat.color.setHex(b.accentA);
    sporeAmberMat.color.setHex(b.accentB);
  }

  const SEG_LEN = 6.5;
  const SEG_COUNT = 8;
  const corridorSegments = [];
  const flameMeshes = [];

  const propClusterGeo = new THREE.PlaneGeometry(3.2, 3.6);
  propClusterGeo.translate(0, 1.8, 0);

  function buildCorridorSegment(zPos) {
    const group = new THREE.Group();
    group.position.z = zPos;

    [-1, 1].forEach((side, idx) => {
      const wx = side * (WALL_X + 0.65);

      // Main tall inked cavern wall
      const wall = new THREE.Mesh(new THREE.BoxGeometry(1.3, 8.2, SEG_LEN), stoneMat);
      wall.position.set(wx, 4.1, 0);
      wall.receiveShadow = true;
      group.add(wall);

      // Subtle baseboard trim (highlights ricochet wall edge)
      const trim = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.36, SEG_LEN), trimMat);
      trim.position.set(side * (WALL_X + 0.04), 0.18, 0);
      group.add(trim);

      // Layered 2D Mushroom Diorama Cutouts lining the corridor edges (true Shroom & Gloom pop-up book depth!)
      const zOffsets = [-2.2, 0.4, 2.5];
      zOffsets.forEach((zo, k) => {
        const shroom = new THREE.Mesh(propClusterGeo, propMat);
        const s = 0.72 + ((Math.abs(Math.round(zPos)) + k * 3 + idx) % 4) * 0.14;
        shroom.scale.set(side * s, s, 1);
        shroom.position.set(side * (WALL_X - 0.05 + (k % 2) * 0.25), -0.05, zo);
        shroom.rotation.y = side * (0.28 + (k % 2) * 0.14);
        shroom.rotation.x = -0.15;
        group.add(shroom);
      });

      // Glowing bioluminescent spore bulb nestled in the side mushrooms
      const isA = (Math.round(zPos) + idx) % 2 === 0;
      const cap = new THREE.Mesh(new THREE.SphereGeometry(0.22, 8, 8), isA ? sporeTealMat : sporeAmberMat);
      cap.position.set(side * (WALL_X - 0.35), 2.5, -1.0);
      group.add(cap);
      flameMeshes.push(cap);
    });

    scene.add(group);
    return group;
  }

  for (let i = 0; i < SEG_COUNT; i++) {
    corridorSegments.push(buildCorridorSegment(-30 + i * SEG_LEN));
  }

  // Atmospheric Drifting Bioluminescent Spore Motes in the 3D Tunnel
  const SPORE_COUNT = 95;
  const sporePositions = new Float32Array(SPORE_COUNT * 3);
  const sporeColors = new Float32Array(SPORE_COUNT * 3);
  const cTeal = new THREE.Color(0x4ef5de);
  const cAmber = new THREE.Color(0xffa63d);
  for (let i = 0; i < SPORE_COUNT; i++) {
    sporePositions[i * 3] = rand(-WALL_X + 0.3, WALL_X - 0.3);
    sporePositions[i * 3 + 1] = rand(0.5, 5.2);
    sporePositions[i * 3 + 2] = rand(-22, 10);
    const col = i % 3 === 0 ? cAmber : cTeal;
    sporeColors[i * 3] = col.r;
    sporeColors[i * 3 + 1] = col.g;
    sporeColors[i * 3 + 2] = col.b;
  }
  const sporeGeo = new THREE.BufferGeometry();
  sporeGeo.setAttribute('position', new THREE.BufferAttribute(sporePositions, 3));
  sporeGeo.setAttribute('color', new THREE.BufferAttribute(sporeColors, 3));
  const sporeMat = new THREE.PointsMaterial({
    size: 0.18,
    vertexColors: true,
    transparent: true,
    opacity: 0.72,
    depthWrite: false,
  });
  const sporePoints = new THREE.Points(sporeGeo, sporeMat);
  scene.add(sporePoints);

  // Dynamic Entity Container
  const dynamicGroup = new THREE.Group();
  scene.add(dynamicGroup);

  // Shared Geometries & Materials
  const decalGeo = new THREE.CircleGeometry(1, 10);
  const chunkGeo = new THREE.DodecahedronGeometry(0.16, 0);
  const sparkGeo = new THREE.BoxGeometry(0.14, 0.14, 0.14);
  const bulletCapsuleGeo = new THREE.CylinderGeometry(0.13, 0.13, 0.55, 8);
  bulletCapsuleGeo.rotateX(Math.PI / 2);
  const orbBulletGeo = new THREE.SphereGeometry(0.22, 12, 10);
  const orbRingGeo = new THREE.TorusGeometry(0.30, 0.045, 6, 16);
  const pelletGeo = new THREE.ConeGeometry(0.11, 0.50, 6);
  pelletGeo.rotateX(Math.PI / 2);
  const frostShardGeo = new THREE.OctahedronGeometry(0.20, 0);
  frostShardGeo.scale(0.8, 0.72, 2.35);
  const sawGeo = new THREE.CylinderGeometry(0.46, 0.46, 0.10, 12);
  const sawToothGeo = new THREE.BoxGeometry(1.06, 0.08, 0.18);
  const enemyBulletGeo = new THREE.SphereGeometry(0.24, 10, 10);
  const xpGeo = new THREE.OctahedronGeometry(0.23, 0);
  xpGeo.scale(0.82, 1.48, 0.82);
  const xpAuraGeo = new THREE.RingGeometry(0.18, 0.30, 12);
  const goldGeo = new THREE.CylinderGeometry(0.22, 0.22, 0.08, 12);
  const healGeo = new THREE.BoxGeometry(0.32, 0.32, 0.32);

  // Preload 2.5D Cardboard Cutout Sprite Textures
  const spriteTexCache = {};
  function getSpriteTex(path) {
    if (!spriteTexCache[path]) {
      const t = texLoader.load(path);
      t.encoding = THREE.sRGBEncoding;
      t.anisotropy = maxAniso;
      spriteTexCache[path] = t;
    }
    return spriteTexCache[path];
  }

  // Pre-warm all cutouts immediately
  [
    'assets/sprites/hero.png',
    'assets/sprites/barrel.png',
    'assets/sprites/enemy_swarm.png',
    'assets/sprites/enemy_tank.png',
    'assets/sprites/enemy_charger.png',
    'assets/sprites/enemy_shooter.png',
    'assets/sprites/enemy_boss.png',
  ].forEach(getSpriteTex);

  const shadowDiscGeo = new THREE.CircleGeometry(1, 16);
  const shadowDiscMat = new THREE.MeshBasicMaterial({
    color: 0x040708,
    transparent: true,
    opacity: 0.52,
    depthWrite: false,
  });

  // Soft radial glow texture for Shroom & Gloom under-mob & death spore glow!
  function createSoftGlowTex() {
    const c = document.createElement('canvas');
    c.width = 128;
    c.height = 128;
    const g = c.getContext('2d');
    const grad = g.createRadialGradient(64, 64, 4, 64, 64, 62);
    grad.addColorStop(0, 'rgba(255,255,255,0.9)');
    grad.addColorStop(0.42, 'rgba(255,255,255,0.42)');
    grad.addColorStop(1, 'rgba(255,255,255,0)');
    g.fillStyle = grad;
    g.fillRect(0, 0, 128, 128);
    return new THREE.CanvasTexture(c);
  }
  const softGlowTex = createSoftGlowTex();
  const glowPlaneGeo = new THREE.PlaneGeometry(1, 1);

  // Build an Upright 2.5D Cardboard Cutout Standee with Exact Silhouette Shadow + Soft Biome Glow!
  function createCardboardStandee(texPath, width, height, shadowScale, tiltX = -0.26, glowHex = null) {
    const g = new THREE.Group();
    const tex = getSpriteTex(texPath);

    // Upright plane pivoted at bottom center (y = 0) so standee rocks & topples from its feet
    const planeGeo = new THREE.PlaneGeometry(width, height);
    planeGeo.translate(0, height * 0.5, 0);

    const mat = new THREE.MeshLambertMaterial({
      map: tex,
      color: new THREE.Color(0xffffff),
      alphaTest: 0.42,
      side: THREE.DoubleSide,
      emissiveMap: tex,
      emissive: new THREE.Color(0xffffff),
      emissiveIntensity: 0.22,
    });

    const card = new THREE.Mesh(planeGeo, mat);
    card.rotation.x = tiltX;
    card.castShadow = true;
    card.receiveShadow = true;
    card.customDepthMaterial = new THREE.MeshDepthMaterial({
      depthPacking: THREE.RGBADepthPacking,
      map: tex,
      alphaTest: 0.42,
    });
    g.add(card);

    // Soft additive Shroom & Gloom glow pool on the floor around the mob (like Screenshot 2!)
    if (glowHex) {
      const glowMat = new THREE.MeshBasicMaterial({
        map: softGlowTex,
        color: glowHex,
        transparent: true,
        opacity: 0.48,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
      });
      const glowDisc = new THREE.Mesh(glowPlaneGeo, glowMat);
      glowDisc.rotation.x = -Math.PI / 2;
      glowDisc.position.y = 0.03;
      glowDisc.scale.set(shadowScale * 2.9, shadowScale * 2.2, 1);
      g.add(glowDisc);
      g.userData.glowDisc = glowDisc;
    }

    // Crisp small dark contact shadow directly under the feet
    const disc = new THREE.Mesh(shadowDiscGeo, shadowDiscMat);
    disc.rotation.x = -Math.PI / 2;
    disc.position.y = 0.022;
    disc.scale.set(shadowScale * 0.85, shadowScale * 0.55, 1);
    g.add(disc);

    g.userData.cardMesh = card;
    g.userData.cardMat = mat;
    g.userData.baseTiltX = tiltX;
    g.userData.shadowDisc = disc;
    return g;
  }

  // Build Cardboard Hero Standee (Fungal Extermination Agency Cleaner)
  function buildHeroMesh() {
    const g = createCardboardStandee('assets/sprites/hero.png', 1.75, 2.05, 0.68, -0.32, 0x52fff0);

    // Subtle glowing ring under hero feet
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(0.58, 0.72, 22),
      new THREE.MeshBasicMaterial({ color: 0x52fff0, transparent: true, opacity: 0.5, side: THREE.DoubleSide })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.038;
    g.add(ring);

    return g;
  }

  // Build Cardboard Enemy Standees with Luminous Shroom & Gloom Floor Glow
  function buildEnemyMesh(typeId) {
    if (typeId === 'swarm') {
      return createCardboardStandee('assets/sprites/enemy_swarm.png', 1.34, 1.42, 0.54, -0.26, 0x9eff66);
    } else if (typeId === 'tank') {
      return createCardboardStandee('assets/sprites/enemy_tank.png', 2.15, 2.2, 0.92, -0.26, 0x7bffc4);
    } else if (typeId === 'charger') {
      return createCardboardStandee('assets/sprites/enemy_charger.png', 1.82, 1.88, 0.74, -0.26, 0xffb347);
    } else if (typeId === 'shooter') {
      return createCardboardStandee('assets/sprites/enemy_shooter.png', 1.66, 2.08, 0.65, -0.26, 0xf082ff);
    } else if (typeId === 'boss') {
      return createCardboardStandee('assets/sprites/enemy_boss.png', 3.95, 4.2, 1.85, -0.22, 0xff5c8a);
    }
    return createCardboardStandee('assets/sprites/enemy_swarm.png', 1.34, 1.42, 0.54, -0.26, 0x9eff66);
  }

  function buildBarrelMesh() {
    const g = createCardboardStandee('assets/sprites/barrel.png', 1.38, 1.58, 0.58, -0.26, 0xff9b38);

    const ring = new THREE.Mesh(
      new THREE.RingGeometry(0.55, 0.7, 18),
      new THREE.MeshBasicMaterial({ color: 0xffb347, transparent: true, opacity: 0.55, side: THREE.DoubleSide })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.038;
    g.add(ring);

    g.userData.cyl = g.userData.cardMesh;
    return g;
  }

  function setGroupFlash(group, mode) {
    // mode: 'normal' | 'hit' | 'slow' — crisp Lambert emissive tint!
    if (!group || !group.userData || !group.userData.cardMat) return;
    const mat = group.userData.cardMat;
    if (mode === 'hit') {
      mat.emissive.setHex(0xffffff);
      mat.emissiveIntensity = 1.05;
    } else if (mode === 'slow') {
      mat.emissive.setHex(0x38bdf8);
      mat.emissiveIntensity = 0.75;
    } else {
      mat.emissive.setHex(0xffffff);
      mat.emissiveIntensity = 0.22;
    }
  }

  // Project 3D world point to 2D fx-canvas pixels
  const _projVec = new THREE.Vector3();
  function projectToScreen(x, y, z) {
    _projVec.set(x, y, z);
    _projVec.project(camera);
    const sx = (_projVec.x * 0.5 + 0.5) * fxCanvas.width;
    const sy = (-_projVec.y * 0.5 + 0.5) * fxCanvas.height;
    return { x: sx, y: sy, visible: _projVec.z < 1 };
  }

  // =========================================================================
  // GAME STATE & INPUT
  // =========================================================================
  const keys = {};
  const pointer = { active: false, id: null, lastX: 0, lastY: 0 };

  let state = 'start';
  let lastTime = 0;
  let shakeTime = 0;
  let shakeMag = 0;
  let damageFlash = 0;
  let bannerText = '';
  let bannerTimer = 0;

  let player = null;
  let playerMesh = null;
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
  let fallingCutouts = [];
  let upgradeGates = [];
  let hazards = [];
  let delayedShots = [];
  let orbitalSaw = { angle: 0, mesh: null, isVolt: false, hitTimers: new Map() };
  let gateSpawnTimer = 3.2;
  let pinataTimer = 11.0;

  // Dynamism & Game Feel State (Combo, Overdrive, Hit-Stop, FOV Kick)
  let combo = 0;
  let comboTimer = 0;
  let comboPop = 0;
  let overdriveMeter = 0;
  let overdriveTimer = 0;
  let hitStopTimer = 0;
  let fovKick = 0;
  const BASE_FOV = 48;

  let currentRerollCost = 15;
  let upgradeQueue = [];
  let upgradeOptions = [];
  let currentUpgradeMode = 'level';

  let stats = {
    kills: 0,
    goldEarned: 0,
    fusionsMade: 0,
    roomsCleared: 0,
    timePlayed: 0,
  };

  function resize() {
    const rect = canvas.getBoundingClientRect();
    const w = Math.max(1, rect.width);
    const h = Math.max(1, rect.height);
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();

    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    fxCanvas.width = Math.floor(w * dpr);
    fxCanvas.height = Math.floor(h * dpr);
  }
  window.addEventListener('resize', resize);
  resize();

  // Touch / Mouse Drag Input
  canvas.addEventListener('pointerdown', (e) => {
    AudioFX.init();
    if (state !== 'playing') return;
    canvas.setPointerCapture(e.pointerId);
    pointer.active = true;
    pointer.id = e.pointerId;
    pointer.lastX = e.clientX;
    pointer.lastY = e.clientY;
  });

  canvas.addEventListener('pointermove', (e) => {
    if (!pointer.active || e.pointerId !== pointer.id || state !== 'playing' || !player) return;
    const rect = canvas.getBoundingClientRect();
    const dxNorm = (e.clientX - pointer.lastX) / rect.width;
    const dyNorm = (e.clientY - pointer.lastY) / rect.height;
    pointer.lastX = e.clientX;
    pointer.lastY = e.clientY;

    const worldDx = dxNorm * (WALL_X * 2.55);
    const worldDz = dyNorm * 12.0;
    player.x = clamp(player.x + worldDx, -WALL_X + player.radius + 0.15, WALL_X - player.radius - 0.15);
    player.z = clamp(player.z + worldDz, PLAYER_MIN_Z, PLAYER_MAX_Z);
    player.tilt = clamp(-worldDx * 1.4, -0.32, 0.32);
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

  // UI Buttons
  btnStart.addEventListener('click', () => {
    AudioFX.init();
    startNewRun();
  });
  btnMute.addEventListener('click', () => {
    AudioFX.init();
    btnMute.textContent = AudioFX.toggleMute() ? '🔇' : '🔊';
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
    if (state !== 'upgrade' || !player || player.gold < currentRerollCost) return;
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

  let lastShakeAt = 0;
  function addShake(mag, duration = 0.14) {
    const now = performance.now();
    // Prevent non-stop jitter from rapid triggers; only override if significantly stronger
    if (now - lastShakeAt < 220 && mag <= shakeMag) return;
    lastShakeAt = now;
    shakeMag = Math.min(0.36, Math.max(shakeMag, mag));
    shakeTime = Math.min(0.28, Math.max(shakeTime, duration));
  }

  function removeMesh(m) {
    if (m && m.parent) m.parent.remove(m);
  }

  function clearEntities() {
    while (dynamicGroup.children.length > 0) {
      dynamicGroup.remove(dynamicGroup.children[0]);
    }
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
    fallingCutouts = [];
    upgradeGates = [];
    hazards = [];
    delayedShots = [];
    orbitalSaw = { angle: 0, mesh: null, isVolt: false, hitTimers: new Map() };
    gateSpawnTimer = 3.0;
    pinataTimer = 11.0;
    combo = 0;
    comboTimer = 0;
    comboPop = 0;
    overdriveMeter = 0;
    overdriveTimer = 0;
    hitStopTimer = 0;
    fovKick = 0;
  }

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

    clearEntities();

    player = {
      x: 0,
      z: 6.4,
      radius: 0.56,
      hp: 100,
      maxHp: 100,
      speed: 7.8,
      xp: 0,
      xpToNext: 24,
      level: 1,
      gold: 15,
      dmgMult: 1.0,
      atkSpdMult: 1.18,
      critChance: 0.10,
      critMult: 1.8,
      knockbackMult: 1.0,
      bonusBounces: 0,
      pickupRadius: 2.8,
      goldMult: 1.0,
      invuln: 0,
      tilt: 0,
      weapons: [{ id: 'ricochet', level: 1, cd: 0.15, shotCount: 0 }],
      maxWeapons: 4,
    };

    playerMesh = buildHeroMesh();
    playerMesh.position.set(player.x, 0, player.z);
    dynamicGroup.add(playerMesh);

    stats = { kills: 0, goldEarned: 15, fusionsMade: 0, roomsCleared: 0, timePlayed: 0 };
    upgradeQueue = [];

    startRoom(1, { hpMult: 1.0, goldMult: 1.0, barrelRate: 1.0, label: 'Каменный Коридор' });
    state = 'playing';
    updateHUD();
    lastTime = performance.now();
  }

  function startRoom(index, mod = {}) {
    const isBoss = index === 4;
    const durations = [0, 26, 30, 34, 999];
    applyBiome(index);

    room = {
      index,
      isBoss,
      elapsed: 0,
      duration: durations[index] || 30,
      waveTimer: 0.4,
      waveCount: 0,
      barrelTimer: 2.5,
      clearing: false,
      mod: {
        hpMult: mod.hpMult || 1.0,
        goldMult: mod.goldMult || 1.0,
        barrelRate: mod.barrelRate || 1.0,
        bonusUpgrade: !!mod.bonusUpgrade,
        eliteChanceBonus: mod.eliteChanceBonus || 0,
        enemySpeedMult: 1.0,
        label: mod.label || (isBoss ? 'Логово Босса' : 'Коридор'),
      },
    };

    // Clean active combat objects (keep heroMesh)
    enemies.forEach((e) => { removeMesh(e.mesh); removeMesh(e.telegraphMesh); removeMesh(e.shieldMesh); });
    bullets.forEach((b) => removeMesh(b.mesh));
    enemyBullets.forEach((eb) => removeMesh(eb.mesh));
    barrels.forEach((b) => removeMesh(b.mesh));
    hazards.forEach((h) => removeMesh(h.mesh));
    upgradeGates.forEach((g) => {
      if (g.left && g.left.mat && g.left.mat.map) g.left.mat.map.dispose();
      if (g.right && g.right.mat && g.right.mat.map) g.right.mat.map.dispose();
      removeMesh(g.group);
    });
    enemies = [];
    bullets = [];
    enemyBullets = [];
    barrels = [];
    bolts = [];
    shockwaves = [];
    hazards = [];
    delayedShots = [];
    upgradeGates = [];

    if (isBoss) {
      hudRoom.textContent = 'БОСС';
      bossBarWrap.classList.remove('hidden');
      spawnBoss();
      showBanner('БОСС: КОСТЯНОЙ ДЖАГГЕРНАУТ', 2.6);
      AudioFX.bossRoar();
      addShake(0.45, 0.45);
    } else {
      hudRoom.textContent = `Комната ${index}/3`;
      bossBarWrap.classList.add('hidden');
      showBanner(`КОМНАТА ${index}/3 — ${room.mod.label.toUpperCase()}`, 2.0);
      spawnBarrel(LANES[randInt(1, 3)], -9.5);
      gateSpawnTimer = 4.5;
    }
    updateHUD();
  }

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

  // =========================================================================
  // INTERACTIVE SHOOT-TO-CHARGE DUAL UPGRADE GATES + GOLDEN PINATA MUSHROOM
  // =========================================================================
  const GATE_UPGRADES = [
    {
      title: 'УРОН',
      sub: 'СТРЕЛЯЙ ДЛЯ ПРОКАЧКИ',
      unit: '%',
      startVal: 6,
      negStart: -8,
      step: 2,
      maxVal: 36,
      color: '#ff6b2b',
      hex: 0xff6b2b,
      apply(v) {
        player.dmgMult = Math.max(0.5, player.dmgMult + v / 100);
      },
    },
    {
      title: 'ТЕМП',
      sub: 'СТРЕЛЯЙ ДЛЯ ПРОКАЧКИ',
      unit: '%',
      startVal: 6,
      negStart: -6,
      step: 2,
      maxVal: 34,
      color: '#00f5d4',
      hex: 0x00f5d4,
      apply(v) {
        player.atkSpdMult = Math.max(0.6, player.atkSpdMult + v / 100);
      },
    },
    {
      title: 'ЛЕЧЕНИЕ',
      sub: 'ВОССТАНОВЛЕНИЕ ХП',
      unit: ' ХП',
      startVal: 14,
      negStart: -10,
      step: 3,
      maxVal: 55,
      color: '#39ff14',
      hex: 0x39ff14,
      apply(v) {
        if (v >= 0) player.hp = Math.min(player.maxHp, player.hp + v);
        else player.hp = Math.max(10, player.hp + v);
      },
    },
    {
      title: 'МАКС ХП',
      sub: 'БРОНЯ И ЗАПАС ХП',
      unit: '',
      startVal: 10,
      negStart: -6,
      step: 3,
      maxVal: 45,
      color: '#cbd5e1',
      hex: 0xcbd5e1,
      apply(v) {
        player.maxHp = Math.max(50, player.maxHp + v);
        if (v > 0) player.hp = Math.min(player.maxHp, player.hp + v);
        else player.hp = Math.min(player.hp, player.maxHp);
      },
    },
    {
      title: 'КРИТ',
      sub: 'ШАНС КРИТА',
      unit: '%',
      startVal: 5,
      negStart: -5,
      step: 2,
      maxVal: 26,
      color: '#d946ef',
      hex: 0xd946ef,
      apply(v) {
        player.critChance = clamp(player.critChance + v / 100, 0.05, 0.85);
      },
    },
    {
      title: 'ЗОЛОТО',
      sub: 'ПРЕМИЯ АГЕНТСТВА',
      unit: '',
      startVal: 18,
      negStart: 8,
      step: 5,
      maxVal: 80,
      color: '#facc15',
      hex: 0xfacc15,
      apply(v) {
        player.gold += Math.max(0, v);
        stats.goldEarned += Math.max(0, v);
      },
    },
    {
      title: 'ОТБРОС',
      sub: 'УДАРНАЯ ВОЛНА',
      unit: '%',
      startVal: 10,
      negStart: -8,
      step: 3,
      maxVal: 45,
      color: '#fb7185',
      hex: 0xfb7185,
      apply(v) {
        player.knockbackMult = Math.max(0.5, player.knockbackMult + v / 100);
      },
    },
    {
      title: 'ОД-ЗАРЯД',
      sub: 'ЗАРЯД OVERDRIVE',
      unit: '%',
      startVal: 25,
      negStart: 15,
      step: 8,
      maxVal: 100,
      color: '#ff9e22',
      hex: 0xff9e22,
      apply(v) {
        addOverdrive(Math.max(0, v));
      },
    },
  ];

  function drawGateCanvas(side) {
    const c = side.canvas;
    const g = side.ctx;
    const opt = side.opt;
    const val = side.value;
    const isNeg = val < 0;
    const activeColor = isNeg ? '#e11d48' : opt.color;

    g.clearRect(0, 0, 512, 256);

    // Translucent colored energy/glass field
    const grad = g.createLinearGradient(0, 0, 0, 256);
    grad.addColorStop(0, activeColor + 'd8');
    grad.addColorStop(0.55, activeColor + '90');
    grad.addColorStop(1, activeColor + '48');
    g.fillStyle = grad;
    g.fillRect(6, 6, 500, 244);

    // Subtle grunge scanlines
    g.fillStyle = 'rgba(0,0,0,0.2)';
    for (let y = 14; y < 246; y += 16) {
      g.fillRect(10, y, 492, 3);
    }

    // Heavy black marker + bright glowing border
    g.strokeStyle = '#050507';
    g.lineWidth = 14;
    g.strokeRect(7, 7, 498, 242);

    g.strokeStyle = isNeg ? '#ff4d6d' : '#ffffff';
    g.lineWidth = 5;
    g.strokeRect(13, 13, 486, 230);

    // Bold high-contrast live value label
    const sign = val > 0 ? '+' : '';
    const mainText = `${sign}${val}${opt.unit} ${opt.title}`;
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.font = '900 50px "Segoe UI", system-ui, sans-serif';
    g.lineWidth = 12;
    g.strokeStyle = '#050507';
    g.strokeText(mainText, 256, 110);
    g.fillStyle = isNeg ? '#ffe4e6' : '#ffffff';
    g.fillText(mainText, 256, 110);

    // Subtitle / Shoot hint
    const subText = val >= opt.maxVal ? '★ МАКСИМУМ! ★' : (isNeg ? '🎯 СТРЕЛЯЙ, ЧТОБЫ ПЕРЕВЕРНУТЬ!' : opt.sub);
    g.font = '800 22px "Segoe UI", system-ui, sans-serif';
    g.lineWidth = 6;
    g.strokeStyle = '#050507';
    g.strokeText(subText, 256, 180);
    g.fillStyle = val >= opt.maxVal ? '#fef08a' : '#f8fafc';
    g.fillText(subText, 256, 180);

    side.tex.needsUpdate = true;
    side.floorStrip.material.color.setHex(isNeg ? 0xe11d48 : opt.hex);
  }

  function spawnUpgradeGatePair() {
    const picks = shuffle(GATE_UPGRADES).slice(0, 2);
    const leftOpt = picks[0];
    const rightOpt = picks[1];
    // 45% chance one side starts NEGATIVE/RED so shooting it to flip green feels super rewarding!
    const negSide = Math.random() < 0.45 ? (Math.random() < 0.5 ? 0 : 1) : -1;

    const panelW = WALL_X - 0.16;
    const panelH = 2.25;
    const group = new THREE.Group();
    group.position.set(0, 0, SPAWN_Z);

    function makePanel(opt, cx, startNegative) {
      const canvasEl = document.createElement('canvas');
      canvasEl.width = 512;
      canvasEl.height = 256;
      const ctxEl = canvasEl.getContext('2d');
      const tex = new THREE.CanvasTexture(canvasEl);
      tex.encoding = THREE.sRGBEncoding;
      tex.anisotropy = maxAniso;

      const mat = new THREE.MeshBasicMaterial({
        map: tex,
        transparent: true,
        opacity: 0.92,
        side: THREE.DoubleSide,
        depthWrite: false,
        fog: false,
      });
      const mesh = new THREE.Mesh(new THREE.PlaneGeometry(panelW, panelH), mat);
      mesh.position.set(cx, panelH * 0.5 + 0.08, 0);
      group.add(mesh);

      const floorStrip = new THREE.Mesh(
        new THREE.PlaneGeometry(panelW, 0.42),
        new THREE.MeshBasicMaterial({ color: opt.hex, transparent: true, opacity: 0.72, side: THREE.DoubleSide, depthWrite: false, fog: false })
      );
      floorStrip.rotation.x = -Math.PI / 2;
      floorStrip.position.set(cx, 0.05, 0);
      group.add(floorStrip);

      const side = {
        mesh,
        mat,
        floorStrip,
        opt,
        canvas: canvasEl,
        ctx: ctxEl,
        tex,
        value: startNegative ? opt.negStart : opt.startVal,
        pop: 0,
      };
      drawGateCanvas(side);
      return side;
    }

    const left = makePanel(leftOpt, -WALL_X * 0.5, negSide === 0);
    const right = makePanel(rightOpt, WALL_X * 0.5, negSide === 1);

    const divider = new THREE.Mesh(
      new THREE.BoxGeometry(0.16, panelH + 0.25, 0.16),
      new THREE.MeshBasicMaterial({ color: 0x050505 })
    );
    divider.position.set(0, (panelH + 0.25) * 0.5, 0);
    group.add(divider);

    dynamicGroup.add(group);
    upgradeGates.push({
      group,
      left,
      right,
      z: SPAWN_Z,
      speed: 2.55,
      triggered: false,
    });
  }

  function addOverdrive(amount) {
    if (overdriveTimer > 0) return;
    overdriveMeter = Math.min(100, overdriveMeter + amount);
    if (overdriveMeter >= 100) {
      overdriveMeter = 0;
      overdriveTimer = 5.0;
      fovKick = Math.max(fovKick, 6.0);
      AudioFX.overdrive();
      showBanner('🔥 OVERDRIVE! ТЕМП +65%!', 1.8);
      if (player) {
        spawnParticles3D(player.x, 0.9, player.z, 20, 0xffd166, 7.5, false);
        spawnParticles3D(player.x, 0.9, player.z, 12, 0x00f5d4, 6.5, false);
      }
    }
  }

  // Golden Pinata Mushroom: fast zig-zagging loot mini-objective!
  function spawnPinataMushroom() {
    const startSide = Math.random() < 0.5 ? -1 : 1;
    const x = startSide * (WALL_X - 1.1);
    const z = -17.5;
    const mesh = createCardboardStandee('assets/sprites/enemy_swarm.png', 1.65, 1.75, 0.72, -0.26, 0xffd700);
    if (mesh.userData && mesh.userData.cardMat) {
      mesh.userData.cardMat.color.setHex(0xffe66d);
      mesh.userData.cardMat.emissive.setHex(0xffb703);
      mesh.userData.cardMat.emissiveIntensity = 0.45;
    }
    mesh.position.set(x, 0, z);
    dynamicGroup.add(mesh);

    const hp = Math.round(75 * (1 + (room.index - 1) * 0.65));
    enemies.push({
      id: 'swarm',
      isPinata: true,
      mesh,
      telegraphMesh: null,
      shieldMesh: null,
      x,
      z,
      vx: -startSide * 3.8,
      vz: 0,
      radius: 0.68,
      baseScale: 1.15,
      hp,
      maxHp: hp,
      speed: 2.3,
      damage: 0,
      knockResist: 0.5,
      xp: 38,
      gold: 45,
      color: '#ffd700',
      isBoss: false,
      isElite: true,
      hitFlash: 0,
      squash: 0,
      slowFactor: 1,
      slowTimer: 0,
      shockTimer: 0,
      brittleTimer: 0,
      burnTimer: 0,
      burnDps: 0,
      bleedTimer: 0,
      bleedPct: 0,
      stunTimer: 0,
      stunImmune: 0,
      dotTick: 0.5,
      aiState: 'pinata',
      aiTimer: 0,
      hopPhase: 0,
      pinataDir: -startSide,
    });
    showBanner('⭐ ЗОЛОТОЙ ГРИБ-ПИНЬЯТА! УСПЕЙ РАЗБИТЬ!', 1.7);
  }

  // =========================================================================
  // BALL x PIT CORRIDOR-MARCH ENEMY FORMATIONS
  // =========================================================================
  function spawnEnemy(typeId, laneX, zPos, extraHpMult = 1, forceElite = false) {
    const def = ENEMIES[typeId];
    const roomScales = [1, 1.0, 1.9, 3.2, 3.8];
    const roomScale = roomScales[room.index] || 3.2;
    const progressPct = room.isBoss ? 0.5 : clamp(room.elapsed / Math.max(1, room.duration), 0, 1);
    const timeScale = 1 + progressPct * 0.35;

    let eliteChance = 0;
    if (!room.isBoss) {
      if (room.index === 1 && room.elapsed > 12) eliteChance = 0.06;
      else if (room.index === 2) eliteChance = 0.12;
      else if (room.index >= 3) eliteChance = 0.20;
      eliteChance += (room.mod.eliteChanceBonus || 0);
    }
    const isElite = forceElite || (typeId !== 'boss' && Math.random() < eliteChance);
    const eliteMult = isElite ? 2.4 : 1.0;

    const hp = Math.round(def.hp * roomScale * timeScale * room.mod.hpMult * extraHpMult * eliteMult);
    const radiusMap = { swarm: 0.48, tank: 0.78, charger: 0.62, shooter: 0.56, boss: 1.45 };
    const speedMap = { swarm: 2.45, tank: 1.42, charger: 1.95, shooter: 1.72, boss: 1.65 };

    const mesh = buildEnemyMesh(typeId);
    const x = laneX !== undefined ? laneX : LANES[randInt(0, LANES.length - 1)];
    const z = zPos !== undefined ? zPos : SPAWN_Z;
    mesh.position.set(x, 0, z);

    if (isElite) {
      const eliteRing = new THREE.Mesh(
        new THREE.RingGeometry(0.68, 0.92, 22),
        new THREE.MeshBasicMaterial({ color: 0xfacc15, transparent: true, opacity: 0.78, side: THREE.DoubleSide, fog: false })
      );
      eliteRing.rotation.x = -Math.PI / 2;
      eliteRing.position.y = 0.05;
      mesh.add(eliteRing);
    }

    dynamicGroup.add(mesh);

    const baseScale = isElite ? 1.24 : 1.0;
    const knockResist = Math.min(0.92, def.knockResist + (room.index - 1) * 0.08 + (isElite ? 0.15 : 0));

    enemies.push({
      id: typeId,
      mesh,
      telegraphMesh: null,
      shieldMesh: null,
      x,
      z,
      vx: 0,
      vz: 0,
      radius: (radiusMap[typeId] || 0.55) * (isElite ? 1.18 : 1.0),
      baseScale,
      hp,
      maxHp: hp,
      speed: (speedMap[typeId] || 2.0) * (1 + (room.index - 1) * 0.11) * (isElite ? 1.08 : 1.0),
      damage: Math.round(def.damage * (1 + (room.index - 1) * 0.12) * (isElite ? 1.25 : 1.0)),
      knockResist,
      xp: Math.round(def.xp * (isElite ? 2.0 : 1.0)),
      gold: Math.round(def.gold * (isElite ? 2.5 : 1.0)),
      color: isElite ? '#facc15' : def.color,
      hitFlash: 0,
      slowTimer: 0,
      slowFactor: 1,
      shockTimer: 0,
      brittleTimer: 0,
      burnTimer: 0,
      burnDps: 0,
      burnTick: 0,
      bleedTimer: 0,
      bleedPct: 0,
      bleedTick: 0,
      stunTimer: 0,
      stunImmune: 0,
      shieldTimer: 0,
      squash: 0,
      hopPhase: rand(0, Math.PI * 2),
      aiState: 'march',
      aiTimer: rand(0.9, 1.8),
      chargeDx: 0,
      chargeDz: 1,
      isElite,
      isBoss: false,
    });
  }

  function spawnCorridorFormation() {
    room.waveCount++;
    const r = room.index;
    const roll = Math.random();

    if (r === 1) {
      if (roll < 0.48) {
        // Horizontal rank of 4-5 swarm marching in formation
        const lanes = shuffle(LANES).slice(0, randInt(3, 5));
        lanes.forEach((lx) => spawnEnemy('swarm', lx + rand(-0.15, 0.15), SPAWN_Z + rand(-0.6, 0.6)));
      } else if (roll < 0.78) {
        // Shield Wall: 2 Tanks in front + 3 Swarm behind them!
        const front = shuffle(LANES).slice(0, 2);
        front.forEach((lx) => spawnEnemy('tank', lx, SPAWN_Z));
        const back = shuffle(LANES).slice(0, 3);
        back.forEach((lx) => spawnEnemy('swarm', lx, SPAWN_Z - 2.2));
      } else {
        // Lane Charger + flanking swarm
        const cLane = LANES[randInt(1, 3)];
        spawnEnemy('charger', cLane, SPAWN_Z);
        spawnEnemy('swarm', LANES[0], SPAWN_Z - 1.2);
        spawnEnemy('swarm', LANES[4], SPAWN_Z - 1.2);
      }
    } else if (r === 2) {
      if (roll < 0.35) {
        // Double rank swarm phalanx
        LANES.forEach((lx, idx) => {
          if (idx % 2 === 0) spawnEnemy('swarm', lx, SPAWN_Z);
          else spawnEnemy('swarm', lx, SPAWN_Z - 1.9);
        });
      } else if (roll < 0.62) {
        // Shield wall + Cultist Shooters behind!
        spawnEnemy('tank', LANES[1], SPAWN_Z);
        spawnEnemy('tank', LANES[3], SPAWN_Z);
        spawnEnemy('shooter', LANES[0], SPAWN_Z - 2.5);
        spawnEnemy('shooter', LANES[2], SPAWN_Z - 2.5);
        spawnEnemy('shooter', LANES[4], SPAWN_Z - 2.5);
      } else if (roll < 0.85) {
        // Twin Chargers in parallel lanes
        const picks = shuffle(LANES).slice(0, 2);
        picks.forEach((lx) => spawnEnemy('charger', lx, SPAWN_Z));
        spawnEnemy('swarm', LANES[2], SPAWN_Z - 1.8);
      } else {
        // 3 Tanks fortress wall
        [LANES[0], LANES[2], LANES[4]].forEach((lx) => spawnEnemy('tank', lx, SPAWN_Z));
      }
    } else {
      // Room 3: Intense full corridor formations
      if (roll < 0.34) {
        LANES.forEach((lx) => spawnEnemy('swarm', lx, SPAWN_Z + rand(-0.4, 0.4)));
        [LANES[1], LANES[3]].forEach((lx) => spawnEnemy('shooter', lx, SPAWN_Z - 2.4));
      } else if (roll < 0.64) {
        [LANES[1], LANES[2], LANES[3]].forEach((lx) => spawnEnemy('tank', lx, SPAWN_Z));
        [LANES[0], LANES[4]].forEach((lx) => spawnEnemy('charger', lx, SPAWN_Z - 1.8));
      } else {
        const picks = shuffle(LANES).slice(0, 2);
        picks.forEach((lx) => spawnEnemy('charger', lx, SPAWN_Z));
        [LANES[0], LANES[2], LANES[4]].forEach((lx) => spawnEnemy('shooter', lx, SPAWN_Z - 2.2));
      }
    }
  }

  function spawnBoss() {
    const def = ENEMIES.boss;
    const mesh = buildEnemyMesh('boss');
    mesh.position.set(0, 0, SPAWN_Z - 1);
    dynamicGroup.add(mesh);

    const bossHp = Math.round(def.hp + player.level * 260);

    enemies.push({
      id: 'boss',
      name: def.name,
      mesh,
      telegraphMesh: null,
      shieldMesh: null,
      x: 0,
      z: SPAWN_Z - 1,
      vx: 0,
      vz: 0,
      radius: 1.45,
      baseScale: 1.0,
      hp: bossHp,
      maxHp: bossHp,
      speed: 2.35,
      damage: def.damage,
      knockResist: def.knockResist,
      xp: def.xp,
      gold: def.gold,
      color: def.color,
      hitFlash: 0,
      slowTimer: 0,
      slowFactor: 1,
      shockTimer: 0,
      brittleTimer: 0,
      burnTimer: 0,
      burnDps: 0,
      burnTick: 0,
      bleedTimer: 0,
      bleedPct: 0,
      bleedTick: 0,
      stunTimer: 0,
      stunImmune: 0,
      shieldTimer: 0,
      squash: 0,
      hopPhase: 0,
      isElite: false,
      isBoss: true,
      phase2: false,
      aiState: 'enter',
      aiTimer: 1.0,
      patternIdx: 0,
      chargeDx: 0,
      chargeDz: 1,
    });
    bossNameEl.textContent = def.name;
    bossFill.style.width = '100%';
  }

  function createTelegraphBeam(e, width) {
    removeMesh(e.telegraphMesh);
    const mat = new THREE.MeshBasicMaterial({
      color: 0xff2a44,
      transparent: true,
      opacity: 0.48,
      side: THREE.DoubleSide,
    });
    const len = 24;
    const beam = new THREE.Mesh(new THREE.PlaneGeometry(width, len), mat);
    beam.rotation.x = -Math.PI / 2;
    const angle = Math.atan2(e.chargeDx, e.chargeDz);
    beam.rotation.z = angle;
    beam.position.set(e.x + e.chargeDx * (len / 2), 0.06, e.z + e.chargeDz * (len / 2));
    dynamicGroup.add(beam);
    e.telegraphMesh = beam;
  }

  // Explosive Barrels
  function spawnBarrel(x, z) {
    const mesh = buildBarrelMesh();
    const bx = x !== undefined ? x : LANES[randInt(0, LANES.length - 1)];
    const bz = z !== undefined ? z : SPAWN_Z + 1;
    mesh.position.set(bx, 0, bz);
    dynamicGroup.add(mesh);
    barrels.push({
      mesh,
      x: bx,
      z: bz,
      radius: 0.56,
      hp: 26,
      hitFlash: 0,
    });
  }

  function spawnFloorDecal(x, z, r, colorHex, opacity = 0.72) {
    if (decals.length > 75) {
      const old = decals.shift();
      removeMesh(old.mesh);
    }
    const mat = new THREE.MeshBasicMaterial({
      color: colorHex,
      transparent: true,
      opacity,
      depthWrite: false,
    });
    const m = new THREE.Mesh(decalGeo, mat);
    m.rotation.x = -Math.PI / 2;
    m.scale.set(r * rand(0.8, 1.3), r * rand(0.8, 1.3), 1);
    m.position.set(x, 0.03 + Math.random() * 0.015, z);
    dynamicGroup.add(m);
    decals.push({ mesh: m, mat, life: 16 });
  }

  function spawnParticles3D(x, y, z, count, colorHex, speed = 5.5, useChunks = false) {
    const mat = new THREE.MeshBasicMaterial({ color: colorHex });
    for (let i = 0; i < count; i++) {
      const m = new THREE.Mesh(useChunks ? chunkGeo : sparkGeo, mat);
      m.position.set(x, y, z);
      const ang = rand(0, Math.PI * 2);
      const spd = rand(speed * 0.4, speed);
      dynamicGroup.add(m);
      particles.push({
        mesh: m,
        vx: Math.cos(ang) * spd,
        vy: rand(2.2, 6.2),
        vz: Math.sin(ang) * spd,
        life: rand(0.28, 0.65),
        maxLife: 0.65,
        gravity: useChunks ? 16 : 10,
      });
    }
  }

  function explodeBarrel(b) {
    AudioFX.explosion();
    hitStopTimer = Math.max(hitStopTimer, 0.028);
    addShake(0.30, 0.20);
    const radius = 3.2;
    const dmg = Math.round((56 + room.index * 22) * (1 + (player.dmgMult - 1) * 0.55));

    spawnParticles3D(b.x, 0.5, b.z, 16, 0xff9b38, 7.5, false);
    spawnParticles3D(b.x, 0.6, b.z, 10, 0xa6ff66, 6.0, false);

    // 3D Shockwave ring
    const ringMat = new THREE.MeshBasicMaterial({ color: 0xff7b3b, transparent: true, opacity: 0.85, side: THREE.DoubleSide });
    const ring = new THREE.Mesh(new THREE.RingGeometry(0.2, 0.55, 24), ringMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(b.x, 0.12, b.z);
    dynamicGroup.add(ring);
    shockwaves.push({ mesh: ring, mat: ringMat, maxScale: radius * 1.9, life: 0.28, maxLife: 0.28 });

    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (dist2D(b.x, b.z, e.x, e.z) <= radius + e.radius) {
        const ang = Math.atan2(e.z - b.z, e.x - b.x);
        damageEnemy(e, dmg, true, Math.cos(ang) * 9, Math.sin(ang) * 9 - 4, '#ff9248');
      }
    }

    for (const other of barrels) {
      if (other !== b && other.hp > 0 && dist2D(b.x, b.z, other.x, other.z) < radius + 0.5) {
        other.hp = 0;
      }
    }
  }

  // =========================================================================
  // COMBAT, DAMAGE, WEAPONS & FUSIONS
  // =========================================================================
  function spawnLightningOrb(x, z, dmg, duration = 2.0) {
    const group = new THREE.Group();
    const core = new THREE.Mesh(orbBulletGeo, new THREE.MeshBasicMaterial({ color: 0xfef08a, fog: false }));
    core.scale.setScalar(1.15);
    group.add(core);
    const ring = new THREE.Mesh(orbRingGeo, new THREE.MeshBasicMaterial({ color: 0xfacc15, transparent: true, opacity: 0.85, fog: false }));
    ring.rotation.x = Math.PI / 2;
    ring.scale.setScalar(1.8);
    group.add(ring);
    group.position.set(clamp(x, -WALL_X + 0.5, WALL_X - 0.5), 0.9, clamp(z, SPAWN_Z + 1, BREACH_Z - 1));
    dynamicGroup.add(group);
    hazards.push({
      type: 'lightning_orb',
      mesh: group,
      x: group.position.x,
      z: group.position.z,
      radius: 3.3,
      damage: dmg,
      life: duration,
      maxLife: duration,
      tick: 0.15,
    });
  }

  function spawnIcePatch(x, z, dmg, duration = 2.5) {
    if (hazards.length > 36) {
      const idx = hazards.findIndex((h) => h.type === 'ice_patch');
      if (idx !== -1) {
        removeMesh(hazards[idx].mesh);
        hazards.splice(idx, 1);
      }
    }
    const mat = new THREE.MeshBasicMaterial({
      color: 0x38bdf8,
      transparent: true,
      opacity: 0.45,
      side: THREE.DoubleSide,
      depthWrite: false,
    });
    const m = new THREE.Mesh(decalGeo, mat);
    m.rotation.x = -Math.PI / 2;
    m.scale.set(1.05, 1.05, 1);
    m.position.set(clamp(x, -WALL_X + 0.4, WALL_X - 0.4), 0.045, z);
    dynamicGroup.add(m);
    hazards.push({
      type: 'ice_patch',
      mesh: m,
      mat,
      x: m.position.x,
      z,
      radius: 1.15,
      damage: dmg,
      life: duration,
      maxLife: duration,
      tick: 0.25,
    });
  }

  function triggerFrostNova(x, z, dmg) {
    const radius = 2.8;
    const ringMat = new THREE.MeshBasicMaterial({ color: 0x7dd3fc, transparent: true, opacity: 0.88, side: THREE.DoubleSide });
    const ring = new THREE.Mesh(new THREE.RingGeometry(0.25, 0.52, 24), ringMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(x, 0.14, z);
    dynamicGroup.add(ring);
    shockwaves.push({ mesh: ring, mat: ringMat, maxScale: radius * 1.75, life: 0.3, maxLife: 0.3 });
    spawnParticles3D(x, 0.7, z, 12, 0x7dd3fc, 6.2, false);

    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (e.hp <= 0) continue;
      if (dist2D(x, z, e.x, e.z) <= radius + e.radius) {
        damageEnemy(e, dmg, false, 0, -1.2, '#7dd3fc', { slow: 0.55, slowDuration: 2.4, stun: 0.72, brittle: true });
      }
    }
  }

  function triggerThunderStrike(x, z, dmg) {
    const radius = 2.4;
    const ringMat = new THREE.MeshBasicMaterial({ color: 0xfef08a, transparent: true, opacity: 0.9, side: THREE.DoubleSide });
    const ring = new THREE.Mesh(new THREE.RingGeometry(0.2, 0.48, 20), ringMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(x, 0.16, z);
    dynamicGroup.add(ring);
    shockwaves.push({ mesh: ring, mat: ringMat, maxScale: radius * 1.65, life: 0.24, maxLife: 0.24 });
    bolts.push({ x1: x, z1: z - 0.1, x2: x + rand(-0.4, 0.4), z2: z - 4.5, color: '#fef08a', life: 0.2, maxLife: 0.2 });
    addShake(0.14, 0.1);

    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (e.hp <= 0) continue;
      if (dist2D(x, z, e.x, e.z) <= radius + e.radius) {
        damageEnemy(e, dmg, false, 0, -1.0, '#fde047', { shock: true, stun: 0.4 });
      }
    }
  }

  function damageEnemy(e, rawDmg, isCrit, kbX = 0, kbZ = 0, customColor = null, meta = {}) {
    if (e.hp <= 0) return;

    // Boss phase-transition invulnerability shield
    if (e.shieldTimer > 0) {
      if (Math.random() < 0.35) {
        floatTexts.push({
          x: e.x + rand(-0.5, 0.5),
          y: 3.1,
          z: e.z,
          text: 'ЩИТ',
          color: '#38bdf8',
          size: 16,
          vy: 1.6,
          life: 0.4,
          maxLife: 0.4,
        });
      }
      return;
    }

    // Shock status: +25% damage taken from all sources!
    let finalDmg = rawDmg;
    if (e.shockTimer > 0 && !meta.isDot) {
      finalDmg *= 1.25;
    }

    e.hp -= finalDmg;
    e.hitFlash = 0.08;
    e.squash = Math.min(0.35, e.squash + 0.24);
    setGroupFlash(e.mesh, 'hit');

    if (kbX !== 0 || kbZ !== 0) {
      const resist = 1 - e.knockResist;
      e.vx += kbX * player.knockbackMult * resist;
      e.vz += kbZ * player.knockbackMult * resist;
    }

    if (meta.slow && meta.slowDuration) {
      e.slowFactor = Math.min(e.slowFactor, 1 - meta.slow);
      e.slowTimer = Math.max(e.slowTimer, meta.slowDuration);
    }
    if (meta.shock) {
      e.shockTimer = Math.max(e.shockTimer, 3.0);
    }
    if (meta.brittle) {
      e.brittleTimer = Math.max(e.brittleTimer, 2.8);
    }
    if (meta.burnDps) {
      e.burnTimer = Math.max(e.burnTimer, 3.0);
      e.burnDps = Math.min(meta.burnDps * 3.5, e.burnDps + meta.burnDps);
    }
    if (meta.bleedPct) {
      e.bleedTimer = Math.max(e.bleedTimer, 3.5);
      e.bleedPct = Math.max(e.bleedPct, meta.bleedPct);
    }
    if (meta.stun && e.stunImmune <= 0) {
      const dur = e.isBoss ? meta.stun * 0.4 : meta.stun;
      e.stunTimer = Math.max(e.stunTimer, dur);
      if (e.isBoss) e.stunImmune = 2.6;
    }

    if (!meta.isDot) {
      AudioFX.hit(isCrit);
    }

    floatTexts.push({
      x: e.x + rand(-0.35, 0.35),
      y: e.isBoss ? 3.2 : 1.5,
      z: e.z,
      text: isCrit ? `${Math.round(finalDmg)}!` : `${Math.round(finalDmg)}`,
      color: customColor || (isCrit ? '#ffd166' : '#ffffff'),
      size: isCrit ? 22 : (meta.isDot ? 14 : 17),
      vy: isCrit ? 2.4 : 1.7,
      life: isCrit ? 0.65 : 0.46,
      maxLife: isCrit ? 0.65 : 0.46,
    });

    if (!meta.isDot) {
      spawnParticles3D(e.x, 0.6, e.z, isCrit ? 5 : 2, isCrit ? 0xffd166 : new THREE.Color(e.color).getHex(), 4.5);
    }

    if (e.hp <= 0) {
      killEnemy(e, meta);
    }
  }

  function killEnemy(e, meta = {}) {
    stats.kills++;
    combo++;
    comboTimer = 3.2;
    comboPop = 1.0;
    AudioFX.kill(combo);
    addOverdrive(e.isPinata ? 35 : e.isElite ? 16 : e.id === 'tank' ? 12 : 7);
    if (e.isPinata || e.isElite || e.id === 'tank' || e.isBoss) {
      hitStopTimer = Math.max(hitStopTimer, e.isBoss ? 0.055 : 0.026);
    }
    if (e.isPinata) {
      // Golden Pinata loot fountain!
      for (let p = 0; p < 6; p++) {
        spawnPickup('xp', e.x + rand(-0.7, 0.7), e.z + rand(-0.7, 0.7), 8);
        spawnPickup('gold', e.x + rand(-0.7, 0.7), e.z + rand(-0.7, 0.7), 8);
      }
      spawnPickup('heal', e.x, e.z, 25);
      spawnParticles3D(e.x, 0.9, e.z, 24, 0xffd700, 8.0, false);
      floatTexts.push({ x: e.x, y: 2.2, z: e.z, text: '⭐ ПИНЬЯТА! +ЛУТ!', color: '#ffd700', size: 22, vy: 2.2, life: 1.1, maxLife: 1.1 });
    }
    removeMesh(e.telegraphMesh);
    removeMesh(e.shieldMesh);

    // Detach cardboard cutout to topple backward flat onto the tunnel floor!
    if (e.mesh && e.mesh.parent) {
      setGroupFlash(e.mesh, 'normal');
      if (e.mesh.userData && e.mesh.userData.shadowDisc) {
        e.mesh.userData.shadowDisc.visible = false;
      }
      if (e.mesh.userData && e.mesh.userData.glowDisc) {
        e.mesh.userData.glowDisc.visible = false;
      }
      fallingCutouts.push({
        mesh: e.mesh,
        rotX: (e.mesh.userData && e.mesh.userData.baseTiltX) || -0.26,
        velRot: -4.2,
        vy: 1.6,
        vz: -2.2,
        life: 0.62,
        maxLife: 0.62,
      });
      e.mesh = null; // Prevent immediate removal in enemy cleanup loop
    }

    // Light, clean Shroom & Gloom spore-puff death effect (no muddy floor puddles!)
    const puffHex = e.isBoss ? 0xff77cc : e.id === 'shooter' ? 0xf082ff : e.id === 'charger' ? 0xffb347 : 0xa6ff66;
    const ringMat = new THREE.MeshBasicMaterial({
      color: puffHex,
      transparent: true,
      opacity: 0.72,
      side: THREE.DoubleSide,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      fog: false,
    });
    const ring = new THREE.Mesh(new THREE.RingGeometry(0.18, 0.36, 20), ringMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(e.x, 0.08, e.z);
    dynamicGroup.add(ring);
    shockwaves.push({ mesh: ring, mat: ringMat, maxScale: e.isBoss ? 5.2 : 2.1, life: 0.30, maxLife: 0.30 });

    // Light luminous spore motes floating gently upward
    const puffCount = e.isBoss ? 22 : 7;
    const puffMat = new THREE.MeshBasicMaterial({ color: puffHex, fog: false });
    for (let k = 0; k < puffCount; k++) {
      const m = new THREE.Mesh(orbBulletGeo, puffMat);
      const s = e.isBoss ? rand(0.55, 1.1) : rand(0.32, 0.62);
      m.scale.setScalar(s);
      m.position.set(e.x + rand(-0.25, 0.25), rand(0.35, 0.9), e.z + rand(-0.25, 0.25));
      const ang = rand(0, Math.PI * 2);
      const spd = rand(1.4, e.isBoss ? 5.2 : 3.2);
      dynamicGroup.add(m);
      particles.push({
        mesh: m,
        vx: Math.cos(ang) * spd,
        vy: rand(2.2, 4.4),
        vz: Math.sin(ang) * spd,
        life: rand(0.26, 0.48),
        maxLife: 0.48,
        gravity: 3.5,
      });
    }

    if (meta.shatterOnKill) {
      const shards = meta.shatterCount || 5;
      for (let k = 0; k < shards; k++) {
        const ang = (Math.PI * 2 * k) / shards + rand(-0.2, 0.2);
        spawnBulletMesh({
          weaponId: 'frost',
          x: e.x,
          z: e.z,
          vx: Math.cos(ang) * 14,
          vz: Math.sin(ang) * 14,
          radius: 0.22,
          damage: Math.round(14 * player.dmgMult),
          color: '#7dd3fc',
          bounces: 1,
          pierce: shards >= 8 ? 2 : 1,
          knockback: 2.8,
          slow: 0.4,
          slowDuration: 1.6,
          life: 0.42,
          maxLife: 0.42,
          hitIds: new Set([e]),
        });
      }
    }

    // Drop XP & Gold
    const xpGems = e.isBoss ? 8 : (e.isElite ? 4 : (e.id === 'tank' ? 3 : 1));
    for (let i = 0; i < xpGems; i++) {
      spawnPickup('xp', e.x + rand(-0.4, 0.4), e.z + rand(-0.4, 0.4), Math.ceil(e.xp / xpGems));
    }
    if (e.isBoss || e.isElite || Math.random() < 0.65) {
      const coins = e.isBoss ? 10 : (e.isElite ? 4 : (e.id === 'tank' ? 2 : 1));
      for (let i = 0; i < coins; i++) {
        spawnPickup('gold', e.x + rand(-0.5, 0.5), e.z + rand(-0.5, 0.5), Math.ceil((e.gold / coins) * player.goldMult * room.mod.goldMult));
      }
    }
    if (!e.isBoss && player.hp < player.maxHp * 0.78 && Math.random() < (e.isElite ? 0.45 : 0.05)) {
      spawnPickup('heal', e.x, e.z, e.isElite ? 22 : 15);
    }

    if (e.isBoss) {
      addShake(0.6, 0.55);
      AudioFX.explosion();
      AudioFX.victory();
      bossBarWrap.classList.add('hidden');
      stats.roomsCleared = 4;
      setTimeout(() => {
        if (state === 'playing') endRun(true);
      }, 950);
    }
  }

  function spawnPickup(type, x, z, value) {
    const group = new THREE.Group();

    if (type === 'xp') {
      // Faceted glowing crystal diamond with bright inner core + floor halo
      const outerMat = new THREE.MeshStandardMaterial({
        color: 0x00f0ff,
        emissive: 0x00d8ff,
        emissiveIntensity: 0.78,
        roughness: 0.14,
        metalness: 0.35,
        transparent: true,
        opacity: 0.92,
        fog: false,
      });
      const crystal = new THREE.Mesh(xpGeo, outerMat);
      group.add(crystal);

      const core = new THREE.Mesh(
        xpGeo,
        new THREE.MeshBasicMaterial({ color: 0xe0ffff, fog: false })
      );
      core.scale.set(0.52, 0.52, 0.52);
      group.add(core);

      const aura = new THREE.Mesh(
        xpAuraGeo,
        new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.55, side: THREE.DoubleSide, depthWrite: false, fog: false })
      );
      aura.rotation.x = -Math.PI / 2;
      aura.position.y = -0.26;
      group.add(aura);
    } else if (type === 'gold') {
      const coin = new THREE.Mesh(
        goldGeo,
        new THREE.MeshStandardMaterial({ color: 0xfacc15, emissive: 0xca8a04, emissiveIntensity: 0.65, roughness: 0.25, metalness: 0.7, fog: false })
      );
      coin.rotation.x = Math.PI * 0.35;
      group.add(coin);
    } else {
      // Glowing emerald cross medkit
      const healMat = new THREE.MeshBasicMaterial({ color: 0x4ade80, fog: false });
      const bar1 = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.14, 0.14), healMat);
      const bar2 = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.36, 0.14), healMat);
      group.add(bar1, bar2);
    }

    group.position.set(x, 0.42, z);
    dynamicGroup.add(group);
    pickups.push({
      type,
      mesh: group,
      x,
      z,
      vx: rand(-2.2, 2.2),
      vz: rand(-2.2, 1.5),
      value,
      radius: 0.34,
    });
  }

  function triggerChainLightning(startX, startZ, firstTarget, dmg, maxChains, chainRange, color = '#facc15', opts = {}) {
    const hitSet = new Set();
    let cx = startX;
    let cz = startZ;
    let target = firstTarget;
    let lastTarget = null;
    let extraSingleHits = opts.repeatSingle || 0;

    for (let step = 0; step < maxChains; step++) {
      if (!target) {
        let best = null;
        let bestD = chainRange;
        for (const e of enemies) {
          if (e.hp <= 0 || hitSet.has(e)) continue;
          const d = dist2D(cx, cz, e.x, e.z);
          if (d < bestD) {
            bestD = d;
            best = e;
          }
        }
        target = best;
      }

      // Lightning Rod (lvl 3+): if no other enemy is in range, re-strike the same target!
      let isRepeatStrike = false;
      if (!target && lastTarget && lastTarget.hp > 0 && extraSingleHits > 0) {
        target = lastTarget;
        extraSingleHits--;
        isRepeatStrike = true;
      }

      if (!target || target.hp <= 0) break;
      hitSet.add(target);
      lastTarget = target;

      if (isRepeatStrike) {
        // Dramatic overhead arc back onto the same target
        bolts.push({ x1: target.x + rand(-0.6, 0.6), z1: target.z - 2.2, x2: target.x, z2: target.z, color, life: 0.18, maxLife: 0.18 });
      } else {
        bolts.push({ x1: cx, z1: cz, x2: target.x, z2: target.z, color, life: 0.17, maxLife: 0.17 });
      }

      const critBonus = target.brittleTimer > 0 ? 0.25 : 0;
      const isCrit = Math.random() < Math.min(0.95, player.critChance + critBonus);
      const baseD = isRepeatStrike ? dmg * 0.55 : dmg;
      const finalDmg = baseD * (isCrit ? player.critMult : 1);
      damageEnemy(target, finalDmg, isCrit, 0, -0.8, color, { shock: !!opts.shock });

      if (isCrit && opts.critStun) {
        triggerThunderStrike(target.x, target.z, dmg * 0.85);
      }

      cx = target.x;
      cz = target.z;
      target = null;
    }

    if (opts.spawnOrb && lastTarget) {
      spawnLightningOrb(lastTarget.x, lastTarget.z, dmg * 0.62, 2.0);
    }
  }

  function spawnBulletMesh(b) {
    const col = new THREE.Color(b.color);
    const group = new THREE.Group();
    const wid = b.weaponId || '';

    if (b.isSaw || wid === 'saw' || wid === 'volt_saw') {
      // Notched spinning metallic buzzsaw blade (with violet shock ring for Volt Saw)
      const isVolt = wid === 'volt_saw' || !!b.shockAuraRadius;
      const disk = new THREE.Mesh(
        sawGeo,
        new THREE.MeshBasicMaterial({ color: isVolt ? 0xd8b4fe : 0xe2e8f0, fog: false })
      );
      if (isVolt) disk.scale.set(1.25, 1, 1.25);
      group.add(disk);

      const toothMat = new THREE.MeshBasicMaterial({ color: isVolt ? 0xa855f7 : 0x94a3b8, fog: false });
      for (let t = 0; t < 3; t++) {
        const tooth = new THREE.Mesh(sawToothGeo, toothMat);
        tooth.rotation.y = (Math.PI / 3) * t;
        if (isVolt) tooth.scale.set(1.25, 1, 1.25);
        group.add(tooth);
      }

      const hub = new THREE.Mesh(
        orbBulletGeo,
        new THREE.MeshBasicMaterial({ color: isVolt ? 0x00f5d4 : 0xff4d4d, fog: false })
      );
      hub.scale.set(0.65, 0.4, 0.65);
      group.add(hub);

      if (isVolt) {
        const shockRing = new THREE.Mesh(
          orbRingGeo,
          new THREE.MeshBasicMaterial({ color: 0xc084fc, transparent: true, opacity: 0.7, fog: false })
        );
        shockRing.rotation.x = Math.PI / 2;
        shockRing.scale.setScalar(2.3);
        group.add(shockRing);
      }
    } else if (wid === 'shotgun') {
      // Fiery orange-gold sharp buckshot dart
      const dart = new THREE.Mesh(
        pelletGeo,
        new THREE.MeshBasicMaterial({ color: 0xfff3c4, fog: false })
      );
      group.add(dart);
      const glow = new THREE.Mesh(
        pelletGeo,
        new THREE.MeshBasicMaterial({ color: 0xff6b1a, transparent: true, opacity: 0.65, fog: false })
      );
      glow.scale.set(1.5, 1.5, 1.25);
      group.add(glow);
    } else if (wid === 'frost' || wid === 'shatter_blast' || b.slow) {
      // Jagged icy crystal spear
      const isFusion = wid === 'shatter_blast';
      const shard = new THREE.Mesh(
        frostShardGeo,
        new THREE.MeshBasicMaterial({ color: 0xe0f7ff, fog: false })
      );
      if (isFusion) shard.scale.set(1.2, 1.2, 1.2);
      group.add(shard);
      const sheath = new THREE.Mesh(
        frostShardGeo,
        new THREE.MeshBasicMaterial({ color: isFusion ? 0x00e5ff : 0x38bdf8, transparent: true, opacity: 0.55, fog: false })
      );
      sheath.scale.set(1.45, 1.45, 1.15);
      group.add(sheath);
    } else if (wid === 'plasma_ricochet' || b.explodeOnEnd) {
      // Blazing magma-red explosive pinball sphere
      const core = new THREE.Mesh(
        orbBulletGeo,
        new THREE.MeshBasicMaterial({ color: 0xfff0b3, fog: false })
      );
      core.scale.setScalar(1.15);
      group.add(core);
      const shell = new THREE.Mesh(
        orbBulletGeo,
        new THREE.MeshBasicMaterial({ color: 0xff3b1f, transparent: true, opacity: 0.62, fog: false })
      );
      shell.scale.setScalar(1.65);
      group.add(shell);
    } else if (wid === 'storm_pinball' || b.isStormPinball) {
      // Crackling electric-violet plasma sphere with twin rings
      const core = new THREE.Mesh(
        orbBulletGeo,
        new THREE.MeshBasicMaterial({ color: 0xf5d0fe, fog: false })
      );
      core.scale.setScalar(1.1);
      group.add(core);
      const ring1 = new THREE.Mesh(
        orbRingGeo,
        new THREE.MeshBasicMaterial({ color: 0xc084fc, fog: false })
      );
      ring1.rotation.x = Math.PI / 2;
      group.add(ring1);
      const ring2 = new THREE.Mesh(
        orbRingGeo,
        new THREE.MeshBasicMaterial({ color: 0xfef08a, fog: false })
      );
      ring2.rotation.y = Math.PI / 2;
      group.add(ring2);
    } else if (wid === 'ricochet') {
      // Crisp electric-cyan ricochet pinball orb + glowing ring
      const core = new THREE.Mesh(
        orbBulletGeo,
        new THREE.MeshBasicMaterial({ color: 0xffffff, fog: false })
      );
      group.add(core);
      const ring = new THREE.Mesh(
        orbRingGeo,
        new THREE.MeshBasicMaterial({ color: 0x00f5d4, fog: false })
      );
      ring.rotation.x = Math.PI / 2;
      group.add(ring);
    } else {
      // Fallback glowing bolt
      const bolt = new THREE.Mesh(
        bulletCapsuleGeo,
        new THREE.MeshBasicMaterial({ color: 0xfff8e7, fog: false })
      );
      group.add(bolt);
      const glow = new THREE.Mesh(
        bulletCapsuleGeo,
        new THREE.MeshBasicMaterial({ color: col, transparent: true, opacity: 0.5, fog: false })
      );
      glow.scale.set(1.5, 1.5, 1.2);
      group.add(glow);
    }

    if (b.scaleMult && b.scaleMult !== 1) {
      group.scale.setScalar(b.scaleMult);
    }
    group.position.set(b.x, 0.78, b.z);
    group.rotation.y = Math.atan2(b.vx, b.vz);
    dynamicGroup.add(group);
    b.mesh = group;
    b.maxLife = b.maxLife || b.life;
    bullets.push(b);
  }

  function findAimTarget() {
    let best = null;
    let bestScore = Infinity;
    for (const e of enemies) {
      if (e.hp <= 0 || e.z < SPAWN_Z) continue;
      // Prioritize closest enemies marching down the corridor
      const d = dist2D(player.x, player.z, e.x, e.z);
      if (d < bestScore) {
        bestScore = d;
        best = e;
      }
    }
    if (!best && barrels.length > 0) {
      for (const b of barrels) {
        if (b.hp <= 0) continue;
        const d = dist2D(player.x, player.z, b.x, b.z);
        if (d < bestScore) {
          bestScore = d;
          best = b;
        }
      }
    }
    return best;
  }

  function fireWeapon(wSlot, isDoubleTap = false) {
    const def = getWeaponDef(wSlot.id);
    const lvl = wSlot.level;
    const dmgScale = (1 + (lvl - 1) * 0.14) * player.dmgMult;

    if (!isDoubleTap) {
      wSlot.shotCount = (wSlot.shotCount || 0) + 1;
    }
    const shotNum = wSlot.shotCount || 1;

    if (wSlot.id === 'lightning') {
      let nearest = null;
      let bestD = 15.5;
      for (const e of enemies) {
        if (e.hp <= 0 || e.z < SPAWN_Z) continue;
        const d = dist2D(player.x, player.z, e.x, e.z);
        if (d < bestD) {
          bestD = d;
          nearest = e;
        }
      }
      if (!nearest) return false;
      AudioFX.shoot('lightning');
      const bonusChains = (lvl >= 2 ? 1 : 0) + (lvl >= 4 ? 1 : 0);
      triggerChainLightning(
        player.x,
        player.z - 0.5,
        nearest,
        def.damage * dmgScale,
        def.chains + bonusChains,
        4.6,
        '#fde047',
        {
          shock: lvl >= 2,
          repeatSingle: lvl >= 3 ? 2 : 0,
          spawnOrb: lvl >= 4,
          critStun: lvl >= 5,
        }
      );
      return true;
    }

    const target = findAimTarget();
    // Base angle in (x, z) plane: straight down corridor is (0, -1) => angle = -PI/2
    let baseAngle = -Math.PI / 2;
    if (target) {
      baseAngle = Math.atan2(target.z - player.z, target.x - player.x);
    } else {
      baseAngle = -Math.PI / 2 + rand(-0.22, 0.22);
    }

    AudioFX.shoot(wSlot.id);

    // Double-Tap second volley for Shotgun lvl>=2, Shatter Blast lvl>=2, Plasma Ricochet lvl>=3
    if (!isDoubleTap) {
      if (
        (wSlot.id === 'shotgun' && lvl >= 2) ||
        (wSlot.id === 'shatter_blast' && lvl >= 2) ||
        (wSlot.id === 'plasma_ricochet' && lvl >= 3)
      ) {
        delayedShots.push({ wSlot, delay: 0.15 });
      }
    }

    let count = def.count || 1;
    if (wSlot.id === 'shotgun') {
      count += (lvl >= 3 ? 1 : 0) + (lvl >= 5 ? 1 : 0);
    } else if (wSlot.id === 'shatter_blast') {
      count += (lvl >= 3 ? 1 : 0) + (lvl >= 5 ? 1 : 0);
    } else if (wSlot.id === 'plasma_ricochet') {
      count += (lvl >= 5 ? 1 : 0);
    }

    const spread = (def.spread || 0.16) * (isDoubleTap ? 1.22 : 1.0);
    const speed3D = (def.speed || 440) * 0.04;

    const isRicochetGiga = wSlot.id === 'ricochet' && lvl >= 5 && shotNum % 4 === 0;
    const isStormGiga = wSlot.id === 'storm_pinball' && lvl >= 5 && shotNum % 3 === 0;
    const isFrostNovaShot =
      (wSlot.id === 'frost' && lvl >= 3 && shotNum % 3 === 0) ||
      (wSlot.id === 'shatter_blast' && lvl >= 3 && !isDoubleTap && shotNum % 2 === 0);

    const extraBounces =
      (wSlot.id === 'ricochet' ? (lvl >= 2 ? 1 : 0) + (lvl >= 4 ? 1 : 0) : 0) +
      (wSlot.id === 'storm_pinball' ? (lvl >= 4 ? 1 : 0) : 0) +
      (wSlot.id === 'plasma_ricochet' ? (lvl >= 3 ? 1 : 0) : 0);

    const extraPierce =
      wSlot.id === 'frost' ? (lvl >= 2 ? 1 : 0) + (lvl >= 4 ? 1 : 0) : 0;

    for (let i = 0; i < count; i++) {
      const offset = count === 1 ? 0 : ((i / (count - 1)) - 0.5) * spread;
      const ang = baseAngle + offset + rand(-0.025, 0.025);

      const giga = isRicochetGiga || (isStormGiga && i === 0);
      const life = def.life || 2.6;

      spawnBulletMesh({
        weaponId: wSlot.id,
        weaponLevel: lvl,
        x: player.x + Math.cos(ang) * 0.6,
        z: player.z + Math.sin(ang) * 0.6,
        vx: Math.cos(ang) * speed3D * (giga ? 0.85 : 1.0),
        vz: Math.sin(ang) * speed3D * (giga ? 0.85 : 1.0),
        radius: (def.radius || 6) * 0.042 * (giga ? 1.85 : 1.0),
        scaleMult: giga ? 1.85 : 1.0,
        damage: def.damage * dmgScale * (giga ? 1.75 : 1.0),
        color: def.color,
        bounces: (def.bounces || 0) + player.bonusBounces + extraBounces,
        pierce: giga ? 99 : (def.pierce || 0) + extraPierce,
        knockback: (def.knockback || 110) * 0.026 * (giga ? 1.6 : 1.0),
        slow: def.slow || 0,
        slowDuration: def.slowDuration || 0,
        life,
        maxLife: life,
        hitIds: new Set(),
        enemiesHit: 0,
        kineticWall: (wSlot.id === 'ricochet' && lvl >= 2) || (wSlot.id === 'storm_pinball' && lvl >= 2) || (wSlot.id === 'plasma_ricochet' && lvl >= 2),
        kineticStacks: 0,
        splitOnFirstWall: wSlot.id === 'ricochet' && lvl >= 3 && !giga,
        homingBounce: (wSlot.id === 'ricochet' && lvl >= 4) || (wSlot.id === 'storm_pinball' && lvl >= 3),
        shrapnelWall: wSlot.id === 'shotgun' && lvl >= 5,
        pointBlankBonus:
          wSlot.id === 'shotgun' && lvl >= 4 ? 0.55 :
          (wSlot.id === 'shatter_blast' && lvl >= 4) || (wSlot.id === 'plasma_ricochet' && lvl >= 4) ? 0.50 : 0,
        burnDps:
          wSlot.id === 'shotgun' && lvl >= 3 ? def.damage * dmgScale * 0.55 :
          wSlot.id === 'plasma_ricochet' && lvl >= 2 ? def.damage * dmgScale * 0.65 : 0,
        brittle: (wSlot.id === 'frost' && lvl >= 2) || (wSlot.id === 'shatter_blast' && lvl >= 2),
        frostNova: isFrostNovaShot && i === Math.floor(count / 2),
        iceTrail: (wSlot.id === 'frost' && lvl >= 4) || (wSlot.id === 'shatter_blast' && lvl >= 4 && i % 2 === 0),
        iceTrailTimer: 0.08,
        frostShardBurst: wSlot.id === 'frost' && lvl >= 5,
        shatterOnKill: !!def.shatterOnKill,
        shatterCount: wSlot.id === 'shatter_blast' && lvl >= 5 ? 8 : 5,
        isSaw: wSlot.id === 'saw' || wSlot.id === 'volt_saw',
        boomerang: (wSlot.id === 'saw' && lvl >= 2) || (wSlot.id === 'volt_saw' && lvl >= 2),
        returning: false,
        bleedPct:
          wSlot.id === 'saw' && lvl >= 3 ? 0.036 :
          wSlot.id === 'volt_saw' && lvl >= 3 ? 0.032 : 0,
        meatgrinder: (wSlot.id === 'saw' && lvl >= 4) || (wSlot.id === 'volt_saw' && lvl >= 4),
        grindTimer: 0,
        shockOnHit: wSlot.id === 'storm_pinball' || (wSlot.id === 'volt_saw' && lvl >= 2),
        isStormPinball: wSlot.id === 'storm_pinball',
        stormOrbOnEnd: wSlot.id === 'storm_pinball' && lvl >= 4,
        stormCritStun: wSlot.id === 'storm_pinball' && lvl >= 5,
        stormRepeatSingle: wSlot.id === 'storm_pinball' && lvl >= 3 ? 1 : 0,
        stormExtraChain: wSlot.id === 'storm_pinball' && lvl >= 2 ? 1 : 0,
        chainDamage: (def.chainDamage || 0) * dmgScale,
        chainRange: 4.5,
        explodeOnEnd: !!def.explodeOnEnd,
        explodeRadius: wSlot.id === 'plasma_ricochet' && lvl >= 4 ? 3.3 : 2.6,
        supernovaSplit: wSlot.id === 'plasma_ricochet' && lvl >= 5,
        shockAuraRadius: def.shockAuraRadius ? 3.2 : 0,
        shockDamage: (def.shockDamage || 0) * dmgScale,
        shockTimer: 0.14,
      });
    }
    return true;
  }

  function explodePlasmaBullet(b) {
    AudioFX.explosion();
    spawnParticles3D(b.x, 0.5, b.z, 10, 0xff7b3b, 5.5);
    const ringMat = new THREE.MeshBasicMaterial({ color: 0xff6b35, transparent: true, opacity: 0.75, side: THREE.DoubleSide, fog: false });
    const ring = new THREE.Mesh(new THREE.RingGeometry(0.18, 0.42, 18), ringMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(b.x, 0.1, b.z);
    dynamicGroup.add(ring);
    shockwaves.push({ mesh: ring, mat: ringMat, maxScale: b.explodeRadius * 1.4, life: 0.22, maxLife: 0.22 });

    for (const e of enemies) {
      if (e.hp <= 0) continue;
      if (dist2D(b.x, b.z, e.x, e.z) <= b.explodeRadius + e.radius) {
        const pb = b.pointBlankBonus && e.z > -1.0 ? 1 + b.pointBlankBonus : 1;
        damageEnemy(e, b.damage * 1.15 * pb, false, 0, -2.5, '#ff8552', { burnDps: b.burnDps });
      }
    }

    if (b.supernovaSplit) {
      for (let k = 0; k < 3; k++) {
        const ang = (Math.PI * 2 * k) / 3 + rand(-0.3, 0.3);
        spawnBulletMesh({
          weaponId: 'plasma_ricochet',
          x: b.x,
          z: b.z,
          vx: Math.cos(ang) * 14.5,
          vz: Math.sin(ang) * 14.5,
          radius: 0.2,
          scaleMult: 0.7,
          damage: b.damage * 0.55,
          color: '#ff5d47',
          bounces: 2,
          pierce: 0,
          knockback: 2.0,
          burnDps: b.burnDps,
          life: 0.85,
          maxLife: 0.85,
          hitIds: new Set(),
        });
      }
    }
  }

  function spawnWallFlash(side, z, colorHex) {
    const mat = new THREE.MeshBasicMaterial({ color: colorHex, transparent: true, opacity: 0.9, side: THREE.DoubleSide });
    const m = new THREE.Mesh(new THREE.PlaneGeometry(1.1, 1.5), mat);
    m.rotation.y = side === 'L' ? Math.PI / 2 : -Math.PI / 2;
    m.position.set(side === 'L' ? -WALL_X + 0.05 : WALL_X - 0.05, 0.85, z);
    dynamicGroup.add(m);
    wallFlashes.push({ mesh: m, mat, life: 0.18, maxLife: 0.18 });
  }

  function hurtPlayer(amount) {
    if (player.invuln > 0 || state !== 'playing') return;
    player.hp = Math.max(0, player.hp - amount);
    player.invuln = 0.65;
    damageFlash = 0.36;
    AudioFX.playerHit();
    addShake(0.32, 0.22);

    floatTexts.push({
      x: player.x,
      y: 1.8,
      z: player.z,
      text: `-${amount}`,
      color: '#ff4d6d',
      size: 22,
      vy: 2.2,
      life: 0.65,
      maxLife: 0.65,
    });

    updateHUD();
    if (player.hp <= 0) {
      AudioFX.gameOver();
      endRun(false);
    }
  }

  function gainXp(amount) {
    player.xp += amount;
    if (player.xp >= player.xpToNext) {
      player.xp -= player.xpToNext;
      player.level++;
      player.xpToNext = Math.round(player.xpToNext * 1.38 + 14);
      AudioFX.levelUp();
      openUpgradeModal('level');
    }
  }

  // =========================================================================
  // MODALS: UPGRADES, FUSIONS, ROOM FORKS, END SCREEN
  // =========================================================================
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

  function populateUpgradeChoices() {
    const choices = [];
    const usedIds = new Set();

    const fusions = getAvailableFusions();
    if (fusions.length > 0) {
      const f = fusions[Math.floor(Math.random() * fusions.length)];
      choices.push({
        id: f.id,
        name: f.name,
        icon: f.icon,
        rarity: 'fusion',
        tag: 'СЛИЯНИЕ',
        desc: f.desc,
        apply() {
          const w1 = player.weapons.find((w) => w.id === f.requires[0]);
          const w2 = player.weapons.find((w) => w.id === f.requires[1]);
          const newLvl = Math.min(f.maxLevel, Math.max(1, Math.floor(((w1 ? w1.level : 1) + (w2 ? w2.level : 1)) / 2)));
          player.weapons = player.weapons.filter((w) => w.id !== f.requires[0] && w.id !== f.requires[1]);
          player.weapons.push({ id: f.id, level: newLvl, cd: 0.1, shotCount: 0 });
          stats.fusionsMade++;
          AudioFX.fusion();
          showBanner(`СЛИЯНИЕ: ${f.name.toUpperCase()}!`, 2.4);
          addShake(0.28, 0.25);
        },
      });
      usedIds.add(f.id);
    }

    const ownedIds = new Set(player.weapons.map((w) => w.id));
    const weaponCandidates = [];

    if (player.weapons.length < player.maxWeapons) {
      for (const key in WEAPONS) {
        if (!ownedIds.has(key)) {
          const w = WEAPONS[key];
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
            id: w.id,
            name: w.name,
            icon: w.icon,
            rarity: fusionHint ? 'rare' : 'common',
            tag: fusionHint ? 'К СЛИЯНИЮ' : 'НОВОЕ',
            desc: w.desc + fusionHint,
            apply() {
              player.weapons.push({ id: w.id, level: 1, cd: 0.15, shotCount: 0 });
            },
          });
        }
      }
    }

    for (const slot of player.weapons) {
      const def = getWeaponDef(slot.id);
      if (slot.level < def.maxLevel) {
        const nextLvl = slot.level + 1;
        const modInfo = def.levelMods && def.levelMods[nextLvl];
        weaponCandidates.push({
          id: 'upg_' + slot.id,
          name: modInfo ? `${def.name}: ${modInfo.title}` : `${def.name} ур.${nextLvl}`,
          icon: def.icon,
          rarity: def.isFusion ? 'fusion' : (nextLvl === def.maxLevel ? 'rare' : 'common'),
          tag: modInfo ? modInfo.tag : `УР. ${nextLvl}`,
          desc: modInfo ? modInfo.desc : def.upgradeDesc,
          apply() {
            slot.level++;
          },
        });
      }
    }

    const passiveCandidates = PASSIVES.filter((p) => !(p.id === 'medkit' && player.hp > player.maxHp * 0.85)).map((p) => ({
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

    const sw = shuffle(weaponCandidates);
    const sp = shuffle(passiveCandidates);

    if (choices.length < 3 && sw.length > 0) {
      const pick = sw.shift();
      choices.push(pick);
      usedIds.add(pick.id);
    }
    if (choices.length < 3 && sp.length > 0) {
      const pick = sp.shift();
      choices.push(pick);
      usedIds.add(pick.id);
    }
    const rest = shuffle([...sw, ...sp]);
    while (choices.length < 3 && rest.length > 0) {
      const pick = rest.shift();
      if (!usedIds.has(pick.id)) {
        choices.push(pick);
        usedIds.add(pick.id);
      }
    }

    upgradeOptions = choices;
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
        if (nextCb) nextCb();
        else {
          state = 'playing';
          lastTime = performance.now();
        }
      });
      upgradeChoicesEl.appendChild(btn);
    });

    rerollCostEl.textContent = currentRerollCost;
    btnReroll.disabled = player.gold < currentRerollCost;
  }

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
      const hasFusion = getAvailableFusions().length > 0;
      const pool = shuffle(ROOM_FORKS);
      if (hasFusion) {
        const altar = pool.find((f) => f.id === 'fusion_altar');
        picks = [altar, ...pool.filter((f) => f.id !== 'fusion_altar').slice(0, 2)];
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
    if (m.instantGold) {
      player.gold += m.instantGold;
      stats.goldEarned += m.instantGold;
    }
    if (m.instantHeal) player.hp = Math.min(player.maxHp, player.hp + m.instantHeal);
    if (m.bloodPact) {
      player.hp = Math.max(10, player.hp - 20);
      player.dmgMult += 0.20;
    }
    if (m.preBossHealPct) player.hp = Math.min(player.maxHp, player.hp + Math.round(player.maxHp * m.preBossHealPct));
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
      if (getAvailableFusions().length === 0) {
        player.gold += 15;
        stats.goldEarned += 15;
      }
      openUpgradeModal('fusion_priority', beginNext);
    } else {
      beginNext();
    }
  }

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

    hudWeapons.innerHTML = '';
    player.weapons.forEach((w) => {
      const def = getWeaponDef(w.id);
      const chip = document.createElement('div');
      chip.className = `weapon-chip${def.isFusion ? ' fused' : ''}`;
      chip.innerHTML = `${def.icon}<span class="chip-lvl">${w.level}</span>`;
      hudWeapons.appendChild(chip);
    });
  }

  // =========================================================================
  // BOSS AI & ROOM SPAWNER
  // =========================================================================
  function spawnEnemyBullet(x, z, vx, vz, damage, colorHex, bounces = 0) {
    const group = new THREE.Group();
    const core = new THREE.Mesh(enemyBulletGeo, new THREE.MeshBasicMaterial({ color: colorHex, fog: false }));
    group.add(core);
    const dangerRing = new THREE.Mesh(
      orbRingGeo,
      new THREE.MeshBasicMaterial({ color: 0xff1e7a, fog: false })
    );
    dangerRing.rotation.x = Math.PI / 2;
    dangerRing.scale.setScalar(1.05);
    group.add(dangerRing);
    group.position.set(x, 0.82, z);
    dynamicGroup.add(group);
    enemyBullets.push({ mesh: group, x, z, vx, vz, radius: 0.25, damage, bounces, life: 4.5 });
  }

  function updateBoss(e, dt) {
    bossFill.style.width = `${clamp((e.hp / e.maxHp) * 100, 0, 100)}%`;

    if (e.shieldTimer > 0) {
      e.shieldTimer = Math.max(0, e.shieldTimer - dt);
      if (e.shieldMesh) {
        e.shieldMesh.position.set(e.x, 0.25, e.z);
        e.shieldMesh.rotation.z += dt * 4;
      }
      if (e.shieldTimer <= 0 && e.shieldMesh) {
        removeMesh(e.shieldMesh);
        e.shieldMesh = null;
      }
    }

    if (!e.phase2 && e.hp < e.maxHp * 0.5) {
      e.phase2 = true;
      e.shieldTimer = 1.25;
      AudioFX.bossRoar();
      addShake(0.5, 0.45);
      showBanner('ДЖАГГЕРНАУТ В ЯРОСТИ! ЩИТ АКТИВИРОВАН!', 2.2);

      // Visual phase-2 invulnerability shield ring
      const sRing = new THREE.Mesh(
        new THREE.RingGeometry(1.7, 2.05, 28),
        new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.85, side: THREE.DoubleSide, fog: false })
      );
      sRing.rotation.x = -Math.PI / 2;
      sRing.position.set(e.x, 0.25, e.z);
      dynamicGroup.add(sRing);
      e.shieldMesh = sRing;

      // Shockwave & deflect nearby player bullets
      const waveMat = new THREE.MeshBasicMaterial({ color: 0xff2a55, transparent: true, opacity: 0.9, side: THREE.DoubleSide });
      const wave = new THREE.Mesh(new THREE.RingGeometry(0.4, 0.9, 28), waveMat);
      wave.rotation.x = -Math.PI / 2;
      wave.position.set(e.x, 0.16, e.z);
      dynamicGroup.add(wave);
      shockwaves.push({ mesh: wave, mat: waveMat, maxScale: 7.5, life: 0.38, maxLife: 0.38 });

      for (let bi = bullets.length - 1; bi >= 0; bi--) {
        if (dist2D(bullets[bi].x, bullets[bi].z, e.x, e.z) < 5.5) {
          removeMesh(bullets[bi].mesh);
          bullets.splice(bi, 1);
        }
      }

      // Phase-2 guard squad
      spawnEnemy('charger', LANES[0], e.z + 1.5, 0.75);
      spawnEnemy('charger', LANES[4], e.z + 1.5, 0.75);
      spawnEnemy('shooter', LANES[2], e.z + 2.2, 0.75);
    }

    const spdMult = e.phase2 ? 1.38 : 1.0;

    if (e.aiState === 'enter') {
      e.z += 5.8 * dt;
      if (e.z >= -8.5) {
        e.z = -8.5;
        e.aiState = 'idle';
        e.aiTimer = 0.85;
      }
      return;
    }

    if (e.aiState === 'idle') {
      e.x += clamp(player.x - e.x, -3.5, 3.5) * dt * spdMult;
      e.z += (-8.5 - e.z) * 2.5 * dt;
      e.aiTimer -= dt * spdMult;

      if (e.aiTimer <= 0) {
        const pat = e.patternIdx % 3;
        e.patternIdx++;
        if (pat === 0) {
          // Ricocheting corridor fan volley (double staggered in Phase 2!)
          const count = e.phase2 ? 7 : 5;
          const aim = Math.atan2(player.z - e.z, player.x - e.x);
          for (let i = 0; i < count; i++) {
            const ang = aim + ((i / (count - 1)) - 0.5) * 1.18;
            const spd = e.phase2 ? 10.2 : 8.4;
            const bounceCount = (i <= 1 || i >= count - 2) ? 2 : 0;
            spawnEnemyBullet(e.x, e.z + 1.0, Math.cos(ang) * spd, Math.sin(ang) * spd, 18, 0xff4d6d, bounceCount);
          }
          if (e.phase2) {
            for (let i = 0; i < 4; i++) {
              const ang = aim + ((i / 3) - 0.5) * 0.85;
              spawnEnemyBullet(e.x, e.z + 1.4, Math.cos(ang) * 7.6, Math.sin(ang) * 7.6, 16, 0xd946ef, 1);
            }
          }
          AudioFX.shoot('shotgun');
          e.aiTimer = e.phase2 ? 1.35 : 1.55;
        } else if (pat === 1) {
          // Telegraphed corridor lane charge
          e.aiState = 'telegraph';
          e.aiTimer = e.phase2 ? 0.62 : 0.85;
          const ang = Math.atan2(player.z - e.z, player.x - e.x);
          e.chargeDx = Math.cos(ang);
          e.chargeDz = Math.sin(ang);
          createTelegraphBeam(e, 2.5);
          AudioFX.dashTelegraph();
        } else {
          // Summon corridor squad + explosive barrel
          if (e.phase2) {
            spawnEnemy('charger', LANES[0], e.z + 1.8, 0.7);
            spawnEnemy('shooter', LANES[2], e.z + 1.8, 0.7);
            spawnEnemy('charger', LANES[4], e.z + 1.8, 0.7);
          } else {
            spawnEnemy('swarm', LANES[0], e.z + 1.8, 0.8);
            spawnEnemy('shooter', LANES[2], e.z + 1.8, 0.75);
            spawnEnemy('swarm', LANES[4], e.z + 1.8, 0.8);
          }
          if (barrels.length < 2) spawnBarrel(LANES[randInt(1, 3)], e.z + 3.2);
          AudioFX.bossRoar();
          e.aiTimer = e.phase2 ? 1.55 : 1.8;
        }
      }
    } else if (e.aiState === 'telegraph') {
      e.aiTimer -= dt;
      if (e.aiTimer <= 0) {
        removeMesh(e.telegraphMesh);
        e.telegraphMesh = null;
        e.aiState = 'charge';
        e.aiTimer = 0.88;
        AudioFX.explosion();
      }
    } else if (e.aiState === 'charge') {
      const cSpd = 17.2 * spdMult;
      e.x += e.chargeDx * cSpd * dt;
      e.z += e.chargeDz * cSpd * dt;
      e.aiTimer -= dt;

      if (e.x < -WALL_X + e.radius) {
        e.x = -WALL_X + e.radius;
        e.chargeDx = Math.abs(e.chargeDx);
        addShake(0.24, 0.14);
      } else if (e.x > WALL_X - e.radius) {
        e.x = WALL_X - e.radius;
        e.chargeDx = -Math.abs(e.chargeDx);
        addShake(0.24, 0.14);
      }

      if (e.z > 5.8 || e.aiTimer <= 0) {
        addShake(0.38, 0.24);
        const ring = e.phase2 ? 10 : 8;
        for (let i = 0; i < ring; i++) {
          const ang = (Math.PI * 2 * i) / ring;
          spawnEnemyBullet(e.x, e.z, Math.cos(ang) * 7.8, Math.sin(ang) * 7.8, 16, 0xfb7185, 0);
        }
        e.aiState = 'recover';
        e.aiTimer = e.phase2 ? 0.9 : 1.05;
      }
    } else if (e.aiState === 'recover') {
      e.x += (0 - e.x) * 2.4 * dt;
      e.z += (-8.5 - e.z) * 2.6 * dt;
      e.aiTimer -= dt;
      if (e.aiTimer <= 0) {
        e.aiState = 'idle';
        e.aiTimer = e.phase2 ? 0.75 : 0.9;
      }
    }
  }

  function updateSpawner(dt) {
    if (room.isBoss) return;
    room.elapsed += dt;
    const pct = clamp(room.elapsed / room.duration, 0, 1);
    progressFill.style.height = `${pct * 100}%`;
    progressMarker.style.bottom = `${pct * 100}%`;

    room.barrelTimer -= dt * room.mod.barrelRate;
    if (room.barrelTimer <= 0 && !room.clearing) {
      room.barrelTimer = rand(5.2, 7.8);
      if (barrels.length < 3) spawnBarrel();
    }

    if (room.elapsed < room.duration) {
      room.waveTimer -= dt;
      if (room.waveTimer <= 0) {
        spawnCorridorFormation();
        room.waveTimer = Math.max(1.45, 3.05 - room.index * 0.42 - pct * 0.65);
      }
    } else {
      room.clearing = true;
      if (enemies.length === 0) {
        stats.roomsCleared = room.index;
        for (const p of pickups) {
          removeMesh(p.mesh);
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

        const proceedToFork = () => {
          if (room.mod.bonusUpgrade) {
            room.mod.bonusUpgrade = false;
            openUpgradeModal('bonus', () => openRoomFork());
          } else {
            openRoomFork();
          }
        };

        if (state === 'upgrade') upgradeQueue.push(proceedToFork);
        else proceedToFork();
      }
    }
  }

  // =========================================================================
  // MAIN UPDATE LOOP
  // =========================================================================
  function scrollCorridor(dt, speed) {
    floorTex.offset.y += speed * dt * 0.25;
    for (const seg of corridorSegments) {
      seg.position.z += speed * dt;
      if (seg.position.z > 20) {
        seg.position.z -= SEG_LEN * SEG_COUNT;
      }
    }

    const t = performance.now() * 0.015;
    for (let i = 0; i < flameMeshes.length; i++) {
      const f = flameMeshes[i];
      const s = 0.85 + Math.sin(t + i * 1.7) * 0.22;
      f.scale.set(s, s * 1.3, s);
    }
    for (let i = 0; i < torchLights.length; i++) {
      const tl = torchLights[i];
      tl.position.z += speed * dt;
      if (tl.position.z > 14) tl.position.z -= 30;
      tl.intensity = 1.05 + Math.sin(t * 1.3 + i * 2.1) * 0.2;
    }

    // Drift bioluminescent spore motes through the tunnel air
    const posAttr = sporeGeo.attributes.position;
    for (let i = 0; i < SPORE_COUNT; i++) {
      let x = posAttr.getX(i) + Math.sin(t * 0.25 + i * 1.3) * dt * 0.35;
      let y = posAttr.getY(i) + Math.cos(t * 0.3 + i * 0.9) * dt * 0.22;
      let z = posAttr.getZ(i) + speed * 0.75 * dt;
      if (z > 12) {
        z = -22;
        x = rand(-WALL_X + 0.3, WALL_X - 0.3);
        y = rand(0.5, 5.2);
      }
      posAttr.setXYZ(i, x, y, z);
    }
    posAttr.needsUpdate = true;
  }

  function update(dt) {
    stats.timePlayed += dt;
    if (comboTimer > 0) {
      comboTimer -= dt;
      if (comboTimer <= 0) combo = 0;
    }
    if (comboPop > 0) comboPop = Math.max(0, comboPop - dt * 4.5);
    if (overdriveTimer > 0) overdriveTimer = Math.max(0, overdriveTimer - dt);
    if (fovKick > 0) fovKick = Math.max(0, fovKick - dt * 9.5);

    const odMult = overdriveTimer > 0 ? 1.45 : 1.0;
    const marchSpeed = (room.isBoss ? 0.9 : 3.4) * odMult;
    scrollCorridor(dt, marchSpeed);

    if (shakeTime > 0) {
      shakeTime = Math.max(0, shakeTime - dt);
      if (shakeTime === 0) shakeMag = 0;
    }
    if (damageFlash > 0) damageFlash = Math.max(0, damageFlash - dt);
    if (bannerTimer > 0) bannerTimer = Math.max(0, bannerTimer - dt);

    // Keyboard movement
    let mx = 0;
    let mz = 0;
    if (keys['KeyA'] || keys['ArrowLeft']) mx -= 1;
    if (keys['KeyD'] || keys['ArrowRight']) mx += 1;
    if (keys['KeyW'] || keys['ArrowUp']) mz -= 1;
    if (keys['KeyS'] || keys['ArrowDown']) mz += 1;
    if (mx !== 0 || mz !== 0) {
      const len = Math.hypot(mx, mz);
      player.x = clamp(player.x + (mx / len) * player.speed * dt, -WALL_X + player.radius + 0.15, WALL_X - player.radius - 0.15);
      player.z = clamp(player.z + (mz / len) * player.speed * dt, PLAYER_MIN_Z, PLAYER_MAX_Z);
      player.tilt = clamp(-(mx / len) * 0.22, -0.3, 0.3);
    } else {
      player.tilt *= Math.pow(0.01, dt);
    }

    if (player.invuln > 0) player.invuln = Math.max(0, player.invuln - dt);

    // Sync Hero Mesh & Camera
    playerMesh.position.set(player.x, Math.abs(Math.sin(stats.timePlayed * 10)) * 0.08, player.z);
    playerMesh.rotation.z = player.tilt;
    playerMesh.visible = !(player.invuln > 0 && Math.floor(player.invuln * 20) % 2 === 0);
    playerLight.position.set(player.x, 2.5, player.z);

    // Auto-fire weapons (+65% attack speed during OVERDRIVE!)
    const fireRateMult = player.atkSpdMult * (overdriveTimer > 0 ? 1.65 : 1.0);
    for (const wSlot of player.weapons) {
      wSlot.cd -= dt * fireRateMult;
      if (wSlot.cd <= 0) {
        const def = getWeaponDef(wSlot.id);
        const fired = fireWeapon(wSlot);
        if (fired) {
          const lvlSpd = wSlot.id === 'ricochet' ? Math.max(0.76, 1 - (wSlot.level - 1) * 0.05) : 1;
          wSlot.cd = def.cooldown * lvlSpd;
        } else {
          wSlot.cd = 0.15;
        }
      }
    }

    // Delayed Double-Tap shots (Shotgun lvl>=2, Shatter Blast lvl>=2, Plasma Ricochet lvl>=3)
    for (let i = delayedShots.length - 1; i >= 0; i--) {
      delayedShots[i].delay -= dt;
      if (delayedShots[i].delay <= 0) {
        const ds = delayedShots.splice(i, 1)[0];
        if (player.weapons.includes(ds.wSlot)) {
          fireWeapon(ds.wSlot, true);
        }
      }
    }

    // Orbital Saw Blade (Saw lvl 5 or Volt Saw lvl 5)
    const orbSlot = player.weapons.find((w) => (w.id === 'volt_saw' && w.level >= 5) || (w.id === 'saw' && w.level >= 5));
    if (orbSlot) {
      const wantVolt = orbSlot.id === 'volt_saw';
      if (!orbitalSaw.mesh || orbitalSaw.isVolt !== wantVolt) {
        removeMesh(orbitalSaw.mesh);
        const g = new THREE.Group();
        const disk = new THREE.Mesh(sawGeo, new THREE.MeshBasicMaterial({ color: wantVolt ? 0xd8b4fe : 0xe2e8f0, fog: false }));
        g.add(disk);
        const tMat = new THREE.MeshBasicMaterial({ color: wantVolt ? 0xa855f7 : 0x94a3b8, fog: false });
        for (let t = 0; t < 3; t++) {
          const tooth = new THREE.Mesh(sawToothGeo, tMat);
          tooth.rotation.y = (Math.PI / 3) * t;
          g.add(tooth);
        }
        g.scale.setScalar(0.95);
        dynamicGroup.add(g);
        orbitalSaw.mesh = g;
        orbitalSaw.isVolt = wantVolt;
      }
      orbitalSaw.angle += dt * 4.8;
      const ox = player.x + Math.cos(orbitalSaw.angle) * 1.65;
      const oz = player.z + Math.sin(orbitalSaw.angle) * 1.65;
      orbitalSaw.mesh.position.set(ox, 0.72, oz);
      orbitalSaw.mesh.rotation.y += dt * 20;

      for (const [enemyRef, tLeft] of orbitalSaw.hitTimers.entries()) {
        if (tLeft - dt <= 0) orbitalSaw.hitTimers.delete(enemyRef);
        else orbitalSaw.hitTimers.set(enemyRef, tLeft - dt);
      }

      const def = getWeaponDef(orbSlot.id);
      const orbDmg = def.damage * (1 + (orbSlot.level - 1) * 0.14) * player.dmgMult * 0.75;
      for (const e of enemies) {
        if (e.hp <= 0 || orbitalSaw.hitTimers.has(e)) continue;
        if (dist2D(ox, oz, e.x, e.z) < 0.55 + e.radius) {
          orbitalSaw.hitTimers.set(e, 0.34);
          const critBonus = e.brittleTimer > 0 ? 0.25 : 0;
          const isCrit = Math.random() < Math.min(0.95, player.critChance + critBonus);
          damageEnemy(e, orbDmg * (isCrit ? player.critMult : 1), isCrit, 0, -2.5, wantVolt ? '#c084fc' : '#e2e8f0', {
            bleedPct: 0.032,
            shock: wantVolt,
          });
          if (wantVolt) {
            triggerChainLightning(e.x, e.z, null, orbDmg * 0.6, 2, 3.8, '#c084fc', { shock: true });
          }
        }
      }
    } else if (orbitalSaw.mesh) {
      removeMesh(orbitalSaw.mesh);
      orbitalSaw.mesh = null;
    }

    updateSpawner(dt);

    // Update Barrels
    for (let i = barrels.length - 1; i >= 0; i--) {
      const b = barrels[i];
      b.z += (room.isBoss ? 0.5 : 1.35) * dt;
      b.mesh.position.set(b.x, 0, b.z);
      if (b.hitFlash > 0) {
        b.hitFlash -= dt;
        setGroupFlash(b.mesh, b.hitFlash > 0 ? 'hit' : 'normal');
      }
      if (b.hp <= 0) {
        removeMesh(b.mesh);
        explodeBarrel(b);
        barrels.splice(i, 1);
      } else if (b.z > BREACH_Z + 1.5) {
        removeMesh(b.mesh);
        barrels.splice(i, 1);
      }
    }

    // Update Player Bullets (3D Wall Ricochets & Level Modifiers!)
    for (let i = bullets.length - 1; i >= 0; i--) {
      const b = bullets[i];

      // Meatgrinder (Saw / Volt Saw lvl>=4): slow down & grind inside Tank, Elite, or Boss!
      let speedFactor = 1.0;
      if (b.meatgrinder) {
        let grindingHeavy = false;
        for (const e of enemies) {
          if (e.hp > 0 && (e.isBoss || e.isElite || e.id === 'tank') && dist2D(b.x, b.z, e.x, e.z) < b.radius + e.radius + 0.15) {
            grindingHeavy = true;
            break;
          }
        }
        if (grindingHeavy) {
          speedFactor = 0.24;
          b.grindTimer = (b.grindTimer || 0) - dt;
          if (b.grindTimer <= 0) {
            b.grindTimer = 0.22;
            b.hitIds.clear();
          }
        }
      }

      // Boomerang (Saw / Volt Saw lvl>=2): return back to hero on second half of life!
      if (b.boomerang && !b.returning && b.life < b.maxLife * 0.48) {
        b.returning = true;
        b.hitIds.clear();
      }
      if (b.returning) {
        const dx = player.x - b.x;
        const dz = player.z - b.z;
        const d = Math.hypot(dx, dz) || 1;
        const sm = Math.max(11.5, Math.hypot(b.vx, b.vz));
        b.vx = (dx / d) * sm;
        b.vz = (dz / d) * sm;
        if (d < 0.85) {
          removeMesh(b.mesh);
          bullets.splice(i, 1);
          continue;
        }
      }

      b.x += b.vx * speedFactor * dt;
      b.z += b.vz * speedFactor * dt;
      b.life -= dt;

      if (b.isSaw) b.mesh.rotation.y += dt * (speedFactor < 0.5 ? 32 : 18);
      else b.mesh.rotation.y = Math.atan2(b.vx, b.vz);
      b.mesh.position.set(b.x, 0.72, b.z);

      // Shoot-to-charge interactive upgrade gates! (Bullets pass cleanly through while boosting gate value)
      for (const gate of upgradeGates) {
        if (gate.triggered || b.hitIds.has(gate)) continue;
        if (Math.abs(b.z - gate.z) < 0.55) {
          b.hitIds.add(gate);
          const side = b.x < 0 ? gate.left : gate.right;
          if (side.value < side.opt.maxVal) {
            side.value = Math.min(side.opt.maxVal, side.value + side.opt.step);
            side.pop = 1.0;
            drawGateCanvas(side);
            AudioFX.gateCharge(side.value >= 0);
            spawnParticles3D(b.x, 1.1, gate.z, 4, side.value < 0 ? 0xe11d48 : side.opt.hex, 4.5, false);
          }
        }
      }

      // Ice Trail (Frost / Shatter Blast lvl>=4)
      if (b.iceTrail) {
        b.iceTrailTimer -= dt;
        if (b.iceTrailTimer <= 0) {
          b.iceTrailTimer = 0.14;
          spawnIcePatch(b.x, b.z, b.damage * 0.35, 2.5);
        }
      }

      if (b.shockAuraRadius > 0) {
        b.shockTimer -= dt;
        if (b.shockTimer <= 0) {
          b.shockTimer = b.weaponLevel >= 3 ? 0.13 : 0.18;
          triggerChainLightning(b.x, b.z, null, b.shockDamage, 2, b.shockAuraRadius, '#c084fc', {
            shock: b.shockOnHit,
            spawnOrb: false,
          });
        }
      }

      // Corridor 3D wall bounce!
      let bounced = false;
      let sideWallBounce = false;
      if (b.x - b.radius < -WALL_X) {
        b.x = -WALL_X + b.radius;
        b.vx = Math.abs(b.vx);
        bounced = true;
        sideWallBounce = true;
        spawnWallFlash('L', b.z, b.color);
      } else if (b.x + b.radius > WALL_X) {
        b.x = WALL_X - b.radius;
        b.vx = -Math.abs(b.vx);
        bounced = true;
        sideWallBounce = true;
        spawnWallFlash('R', b.z, b.color);
      } else if (b.z < TOP_BOUNCE_Z && b.vz < 0 && b.bounces > 0) {
        b.z = TOP_BOUNCE_Z;
        b.vz = Math.abs(b.vz);
        bounced = true;
      }

      if (bounced) {
        if (b.bounces > 0) {
          b.bounces--;
          b.hitIds.clear();
          AudioFX.bounce();
          spawnParticles3D(b.x, 0.7, b.z, 4, new THREE.Color(b.color).getHex(), 4.5);

          // Kinetic Wall Bounce (Ricochet / Storm Pinball / Plasma Ricochet lvl>=2)
          if (b.kineticWall && (b.kineticStacks || 0) < 5) {
            b.kineticStacks = (b.kineticStacks || 0) + 1;
            const dmgBoost = b.weaponId === 'ricochet' ? 1.25 : 1.20;
            b.damage *= dmgBoost;
            b.vx *= 1.15;
            b.vz *= 1.15;
            b.scaleMult = Math.min(1.6, (b.scaleMult || 1) * 1.08);
            b.mesh.scale.setScalar(b.scaleMult);
          }

          // Wall Split (Ricochet lvl>=3): split into 2 mini-balls on first wall bounce!
          if (b.splitOnFirstWall && sideWallBounce) {
            b.splitOnFirstWall = false;
            const baseAng = Math.atan2(b.vz, b.vx);
            const sm = Math.hypot(b.vx, b.vz);
            [-0.24, 0.24].forEach((off) => {
              spawnBulletMesh({
                weaponId: 'ricochet',
                x: b.x,
                z: b.z,
                vx: Math.cos(baseAng + off) * sm,
                vz: Math.sin(baseAng + off) * sm,
                radius: b.radius * 0.72,
                scaleMult: 0.72,
                damage: b.damage * 0.55,
                color: b.color,
                bounces: 2,
                pierce: 0,
                knockback: b.knockback * 0.6,
                homingBounce: b.homingBounce,
                life: 1.5,
                maxLife: 1.5,
                hitIds: new Set(),
              });
            });
          }

          // Shotgun Wall Shrapnel (Shotgun lvl 5): bounce into 2 shrapnel darts toward corridor center!
          if (b.shrapnelWall && sideWallBounce) {
            b.shrapnelWall = false;
            const baseAng = Math.atan2(b.vz, b.vx);
            const sm = Math.hypot(b.vx, b.vz) * 1.05;
            [-0.22, 0.22].forEach((off) => {
              spawnBulletMesh({
                weaponId: 'shotgun',
                x: b.x,
                z: b.z,
                vx: Math.cos(baseAng + off) * sm,
                vz: Math.sin(baseAng + off) * sm,
                radius: b.radius * 0.85,
                scaleMult: 0.85,
                damage: b.damage * 0.75,
                color: '#fb923c',
                bounces: 0,
                pierce: 0,
                knockback: b.knockback * 0.7,
                burnDps: b.burnDps,
                pointBlankBonus: b.pointBlankBonus,
                life: 0.52,
                maxLife: 0.52,
                hitIds: new Set(),
              });
            });
          }

          if (b.isStormPinball) {
            triggerChainLightning(b.x, b.z, null, b.chainDamage, 2 + (b.stormExtraChain || 0), b.chainRange, '#d8b4fe', {
              shock: true,
              repeatSingle: b.stormRepeatSingle || 0,
              critStun: !!b.stormCritStun,
            });
          }
        } else if (b.boomerang && !b.returning) {
          b.returning = true;
          b.hitIds.clear();
        } else {
          if (b.explodeOnEnd) explodePlasmaBullet(b);
          if (b.stormOrbOnEnd) spawnLightningOrb(b.x, b.z, b.chainDamage * 0.9, 2.0);
          removeMesh(b.mesh);
          bullets.splice(i, 1);
          continue;
        }
      }

      // Barrel hit
      let consumed = false;
      for (const bar of barrels) {
        if (bar.hp <= 0 || b.hitIds.has(bar)) continue;
        if (dist2D(b.x, b.z, bar.x, bar.z) < b.radius + bar.radius) {
          bar.hp -= b.damage;
          bar.hitFlash = 0.08;
          b.hitIds.add(bar);
          AudioFX.hit(false);
          if (b.pierce > 0) b.pierce--;
          else {
            consumed = true;
            break;
          }
        }
      }
      if (consumed) {
        if (b.explodeOnEnd) explodePlasmaBullet(b);
        if (b.stormOrbOnEnd) spawnLightningOrb(b.x, b.z, b.chainDamage * 0.9, 2.0);
        removeMesh(b.mesh);
        bullets.splice(i, 1);
        continue;
      }

      // Enemy hit
      for (const e of enemies) {
        if (e.hp <= 0 || b.hitIds.has(e)) continue;
        if (dist2D(b.x, b.z, e.x, e.z) < b.radius + e.radius) {
          b.hitIds.add(e);
          b.enemiesHit = (b.enemiesHit || 0) + 1;

          const critBonus = e.brittleTimer > 0 ? 0.25 : 0;
          const isCrit = Math.random() < Math.min(0.95, player.critChance + critBonus);
          const isPointBlank = b.pointBlankBonus > 0 && e.z > -1.0;
          const pbMult = isPointBlank ? 1 + b.pointBlankBonus : 1;
          const kbMult = isPointBlank ? 2.0 : 1.0;
          const dmg = b.damage * pbMult * (isCrit ? player.critMult : 1);
          const spd = Math.hypot(b.vx, b.vz) || 1;

          damageEnemy(
            e,
            dmg,
            isCrit,
            (b.vx / spd) * b.knockback * kbMult,
            (b.vz / spd) * b.knockback * kbMult - 0.45,
            b.slow ? '#7dd3fc' : (isPointBlank ? '#ff9248' : null),
            {
              slow: b.slow,
              slowDuration: b.slowDuration,
              shatterOnKill: b.shatterOnKill,
              shatterCount: b.shatterCount,
              shock: !!b.shockOnHit,
              brittle: !!b.brittle,
              burnDps: b.burnDps || 0,
              bleedPct: b.bleedPct || 0,
            }
          );

          // Frost Nova (Frost lvl>=3, Shatter Blast lvl>=3)
          if (b.frostNova) {
            b.frostNova = false;
            triggerFrostNova(e.x, e.z, b.damage * 0.9);
          }

          // Volt Saw lvl>=4 spawns lightning orb on heavy contact once
          if (b.weaponId === 'volt_saw' && b.weaponLevel >= 4 && !b.orbSpawned && (e.isBoss || e.isElite || e.id === 'tank')) {
            b.orbSpawned = true;
            spawnLightningOrb(e.x, e.z, b.shockDamage * 0.95, 2.0);
          }

          if (b.isStormPinball) {
            triggerChainLightning(e.x, e.z, null, b.chainDamage, 2 + (b.stormExtraChain || 0), b.chainRange, '#c084fc', {
              shock: true,
              repeatSingle: b.stormRepeatSingle || 0,
              critStun: !!b.stormCritStun,
            });
          }

          if (b.pierce > 0) {
            b.pierce--;
          } else if (b.bounces > 0 && (b.weaponId === 'ricochet' || b.isStormPinball)) {
            // BALL x PIT enemy pinball bounce (Smart Homing at lvl>=4!)
            b.bounces--;
            const sm = Math.hypot(b.vx, b.vz);
            let aimed = false;
            if (b.homingBounce) {
              let bestNext = null;
              let bestD = 10.5;
              for (const other of enemies) {
                if (other === e || other.hp <= 0) continue;
                const d = dist2D(b.x, b.z, other.x, other.z);
                if (d < bestD) {
                  bestD = d;
                  bestNext = other;
                }
              }
              if (bestNext) {
                const ang = Math.atan2(bestNext.z - b.z, bestNext.x - b.x);
                b.vx = Math.cos(ang) * sm;
                b.vz = Math.sin(ang) * sm;
                aimed = true;
              }
            }
            if (!aimed) {
              const nx = b.x - e.x;
              const nz = b.z - e.z;
              const nLen = Math.hypot(nx, nz) || 1;
              b.vx = (nx / nLen) * sm;
              b.vz = (nz / nLen) * sm;
            }
            AudioFX.bounce();
          } else {
            consumed = true;
            break;
          }
        }
      }

      if (consumed || b.life <= 0 || b.z < -25 || b.z > 12) {
        if (b.explodeOnEnd && (consumed || b.life <= 0)) explodePlasmaBullet(b);
        if (b.stormOrbOnEnd && (consumed || b.life <= 0)) spawnLightningOrb(b.x, b.z, b.chainDamage * 0.9, 2.0);
        // Frost Shard Burst (Frost lvl 5): if pierced 2+ enemies, burst into 4 ice needles!
        if (b.frostShardBurst && (b.enemiesHit || 0) >= 2) {
          for (let k = 0; k < 4; k++) {
            const ang = (Math.PI * 2 * k) / 4 + Math.PI / 4;
            spawnBulletMesh({
              weaponId: 'frost',
              x: b.x,
              z: b.z,
              vx: Math.cos(ang) * 15,
              vz: Math.sin(ang) * 15,
              radius: 0.2,
              scaleMult: 0.78,
              damage: b.damage * 0.65,
              color: '#7dd3fc',
              bounces: 0,
              pierce: 1,
              knockback: 2.0,
              slow: 0.4,
              slowDuration: 1.8,
              brittle: true,
              life: 0.45,
              maxLife: 0.45,
              hitIds: new Set(),
            });
          }
        }
        removeMesh(b.mesh);
        bullets.splice(i, 1);
      }
    }

    // Update Persistent Hazards (Static Lightning Orbs & Ice Trail Patches)
    for (let i = hazards.length - 1; i >= 0; i--) {
      const h = hazards[i];
      h.life -= dt;
      h.tick -= dt;
      if (h.type === 'lightning_orb') {
        h.mesh.rotation.y += dt * 6;
        if (h.tick <= 0) {
          h.tick = 0.42;
          triggerChainLightning(h.x, h.z, null, h.damage, 2, h.radius, '#fde047', { shock: true });
        }
      } else if (h.type === 'ice_patch') {
        if (h.mat) h.mat.opacity = clamp((h.life / h.maxLife) * 0.48, 0, 0.48);
        if (h.tick <= 0) {
          h.tick = 0.45;
          for (const e of enemies) {
            if (e.hp > 0 && dist2D(h.x, h.z, e.x, e.z) <= h.radius + e.radius) {
              damageEnemy(e, h.damage, false, 0, 0, '#7dd3fc', { slow: 0.45, slowDuration: 0.9, brittle: true, isDot: true });
            }
          }
        }
      }
      if (h.life <= 0) {
        removeMesh(h.mesh);
        hazards.splice(i, 1);
      }
    }

    // Update Enemy Bullets
    for (let i = enemyBullets.length - 1; i >= 0; i--) {
      const eb = enemyBullets[i];
      eb.x += eb.vx * dt;
      eb.z += eb.vz * dt;
      eb.life -= dt;

      if (eb.bounces > 0) {
        if (eb.x - eb.radius < -WALL_X) {
          eb.x = -WALL_X + eb.radius;
          eb.vx = Math.abs(eb.vx);
          eb.bounces--;
          AudioFX.bounce();
        } else if (eb.x + eb.radius > WALL_X) {
          eb.x = WALL_X - eb.radius;
          eb.vx = -Math.abs(eb.vx);
          eb.bounces--;
          AudioFX.bounce();
        }
      }

      eb.mesh.position.set(eb.x, 0.8, eb.z);

      if (dist2D(eb.x, eb.z, player.x, player.z) < eb.radius + player.radius - 0.08) {
        hurtPlayer(eb.damage);
        removeMesh(eb.mesh);
        enemyBullets.splice(i, 1);
        continue;
      }

      if (eb.life <= 0 || eb.z > 12 || eb.z < -25) {
        removeMesh(eb.mesh);
        enemyBullets.splice(i, 1);
      }
    }

    // Update Enemies (Corridor Lane March!)
    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      if (e.hp <= 0) {
        removeMesh(e.mesh);
        removeMesh(e.telegraphMesh);
        removeMesh(e.shieldMesh);
        enemies.splice(i, 1);
        continue;
      }

      if (e.hitFlash > 0) {
        e.hitFlash -= dt;
        if (e.hitFlash <= 0) setGroupFlash(e.mesh, e.slowTimer > 0 ? 'slow' : 'normal');
      }
      if (e.squash > 0) e.squash = Math.max(0, e.squash - dt * 2.4);
      if (e.slowTimer > 0) {
        e.slowTimer -= dt;
        if (e.slowTimer <= 0) {
          e.slowFactor = 1;
          if (e.hitFlash <= 0) setGroupFlash(e.mesh, 'normal');
        }
      }
      if (e.shockTimer > 0) e.shockTimer = Math.max(0, e.shockTimer - dt);
      if (e.brittleTimer > 0) e.brittleTimer = Math.max(0, e.brittleTimer - dt);
      if (e.stunImmune > 0) e.stunImmune = Math.max(0, e.stunImmune - dt);

      // Burn DoT (Shotgun lvl>=3 / Plasma Ricochet lvl>=2)
      if (e.burnTimer > 0) {
        e.burnTimer -= dt;
        e.burnTick -= dt;
        if (e.burnTick <= 0) {
          e.burnTick = 0.4;
          damageEnemy(e, e.burnDps * 0.4, false, 0, 0, '#fb923c', { isDot: true });
          if (e.hp <= 0) continue;
        }
        if (e.burnTimer <= 0) e.burnDps = 0;
      }

      // Bleed % Max HP DoT (Saw lvl>=3 / Volt Saw lvl>=3)
      if (e.bleedTimer > 0) {
        e.bleedTimer -= dt;
        e.bleedTick -= dt;
        if (e.bleedTick <= 0) {
          e.bleedTick = 0.5;
          const pctRate = e.isBoss ? Math.min(0.016, e.bleedPct * 0.5) : e.bleedPct;
          const bleedDmg = Math.max(4, e.maxHp * pctRate * 0.5);
          damageEnemy(e, bleedDmg, false, 0, 0, '#f43f5e', { isDot: true });
          if (e.hp <= 0) continue;
        }
        if (e.bleedTimer <= 0) e.bleedPct = 0;
      }

      // Knockback velocity decay
      e.x += e.vx * dt;
      e.z += e.vz * dt;
      e.vx *= Math.pow(0.01, dt);
      e.vz *= Math.pow(0.01, dt);

      const isStunned = e.stunTimer > 0;
      if (isStunned) e.stunTimer = Math.max(0, e.stunTimer - dt);

      const moveMult = isStunned ? 0 : (e.slowFactor * (room.mod.enemySpeedMult || 1.0));
      e.hopPhase += dt * (e.id === 'swarm' ? 11 : 6.5) * moveMult;

      if (e.isBoss) {
        updateBoss(e, dt * moveMult);
      } else if (e.isPinata) {
        // Golden Pinata Mushroom sprints zig-zag across corridor!
        e.z += e.speed * moveMult * dt;
        e.x += e.pinataDir * 4.4 * moveMult * dt;
        if (e.x < -WALL_X + 0.85) { e.x = -WALL_X + 0.85; e.pinataDir = 1; }
        if (e.x > WALL_X - 0.85) { e.x = WALL_X - 0.85; e.pinataDir = -1; }
      } else if (e.id === 'charger') {
        if (e.aiState === 'march') {
          e.z += e.speed * moveMult * dt;
          if (e.z > -10.5 && e.z < -2.0) {
            e.aiState = 'telegraph';
            e.aiTimer = 0.85;
            // Lock straight down the corridor lane!
            e.chargeDx = 0;
            e.chargeDz = 1;
            createTelegraphBeam(e, 1.25);
            AudioFX.dashTelegraph();
          }
        } else if (e.aiState === 'telegraph') {
          e.aiTimer -= dt;
          if (e.telegraphMesh) {
            e.telegraphMesh.material.opacity = 0.35 + Math.sin(performance.now() * 0.03) * 0.25;
          }
          if (e.aiTimer <= 0) {
            removeMesh(e.telegraphMesh);
            e.telegraphMesh = null;
            e.aiState = 'charge';
            e.aiTimer = 1.2;
          }
        } else if (e.aiState === 'charge') {
          e.z += 13.5 * moveMult * dt;
          e.aiTimer -= dt;
          if (e.aiTimer <= 0) e.aiState = 'march';
        }
      } else if (e.id === 'shooter') {
        // March down corridor to firing rank, then advance slowly while shooting straight down
        const advance = e.z < -4.5 ? e.speed : e.speed * 0.32;
        e.z += advance * moveMult * dt;
        e.aiTimer -= dt * moveMult;
        if (e.aiTimer <= 0 && e.z > -15) {
          e.aiTimer = room.index >= 3 ? 1.85 : 2.3;
          const ang = Math.atan2(player.z - e.z, player.x - e.x);
          spawnEnemyBullet(e.x, e.z + 0.5, Math.cos(ang) * 7.2, Math.sin(ang) * 7.2, e.damage, 0xf472b6, 0);
        }
      } else {
        // Swarm & Tank: BALL x PIT straight corridor march down +Z!
        e.z += e.speed * moveMult * dt;
        // Very subtle lane sway only when close to player
        if (e.id === 'swarm' && e.z > 1.5) {
          e.x += clamp(player.x - e.x, -1.2, 1.2) * dt * moveMult;
        }
      }

      e.x = clamp(e.x, -WALL_X + e.radius, WALL_X - e.radius);

      // Soft separation
      for (let j = i - 1; j >= 0; j--) {
        const o = enemies[j];
        const dx = e.x - o.x;
        const dz = e.z - o.z;
        const d = Math.hypot(dx, dz);
        const minD = e.radius + o.radius - 0.08;
        if (d > 0.01 && d < minD) {
          const push = (minD - d) * 0.35;
          e.x += (dx / d) * push;
          e.z += (dz / d) * push;
          o.x -= (dx / d) * push;
          o.z -= (dz / d) * push;
        }
      }

      // Apply 2.5D cardboard standee wobble, hop & hit recoil
      const hopY = e.isBoss ? Math.abs(Math.sin(e.hopPhase * 0.5)) * 0.08 : Math.abs(Math.sin(e.hopPhase)) * 0.14;
      e.mesh.position.set(e.x, hopY, e.z);
      e.mesh.rotation.z = Math.sin(e.hopPhase) * (e.isBoss ? 0.05 : 0.13);
      if (e.mesh.userData && e.mesh.userData.cardMesh) {
        const baseTilt = e.mesh.userData.baseTiltX || -0.26;
        e.mesh.userData.cardMesh.rotation.x = baseTilt - e.squash * 0.45;
      }
      const bs = e.baseScale || 1.0;
      e.mesh.scale.set((1 + e.squash * 0.32) * bs, (1 - e.squash * 0.22) * bs, bs);

      // Contact with player OR corridor breach
      if (e.isPinata) {
        if (e.z > BREACH_Z) {
          removeMesh(e.mesh);
          enemies.splice(i, 1);
        }
      } else if (dist2D(e.x, e.z, player.x, player.z) < e.radius + player.radius - 0.08) {
        hurtPlayer(e.damage);
      } else if (!e.isBoss && e.z > BREACH_Z) {
        hurtPlayer(Math.max(8, Math.round(e.damage * 0.7)));
        removeMesh(e.mesh);
        removeMesh(e.telegraphMesh);
        enemies.splice(i, 1);
      }
    }

    // Animate toppling cardboard cutouts when enemies die
    for (let i = fallingCutouts.length - 1; i >= 0; i--) {
      const fc = fallingCutouts[i];
      fc.life -= dt;
      fc.velRot -= 18 * dt;
      fc.rotX = Math.max(-Math.PI * 0.49, fc.rotX + fc.velRot * dt);
      if (fc.rotX <= -Math.PI * 0.49 && fc.velRot < 0) {
        fc.velRot = -fc.velRot * 0.25; // Crisp cardboard bounce on the floor!
      }
      fc.vy -= 14 * dt;
      fc.mesh.position.y = Math.max(0.03, fc.mesh.position.y + fc.vy * dt);
      fc.mesh.position.z += (fc.vz + marchSpeed * 0.55) * dt;
      fc.vz *= Math.pow(0.08, dt);

      if (fc.mesh.userData && fc.mesh.userData.cardMesh) {
        fc.mesh.userData.cardMesh.rotation.x = fc.rotX;
      }
      if (fc.life < 0.22) {
        const s = Math.max(0.01, fc.life / 0.22);
        fc.mesh.scale.set(s, s, s);
      }
      if (fc.life <= 0) {
        removeMesh(fc.mesh);
        fallingCutouts.splice(i, 1);
      }
    }

    // Spawn & Update Scrolling Dual Upgrade Gates + Golden Pinata Mushroom
    if (!room.isBoss && !room.clearing && room.elapsed < room.duration - 2) {
      gateSpawnTimer -= dt;
      if (gateSpawnTimer <= 0 && upgradeGates.length === 0) {
        spawnUpgradeGatePair();
        gateSpawnTimer = 11.5;
      }
      pinataTimer -= dt;
      if (pinataTimer <= 0) {
        spawnPinataMushroom();
        pinataTimer = 14.5;
      }
    }

    for (let i = upgradeGates.length - 1; i >= 0; i--) {
      const gate = upgradeGates[i];
      gate.z += gate.speed * dt;
      gate.group.position.z = gate.z;

      if (gate.left.pop > 0) gate.left.pop = Math.max(0, gate.left.pop - dt * 5.5);
      if (gate.right.pop > 0) gate.right.pop = Math.max(0, gate.right.pop - dt * 5.5);

      // Highlight whichever side the player is currently aligned with + charge pop pulse
      const onLeft = player.x < 0;
      gate.left.mat.opacity = onLeft ? 0.98 : 0.62;
      gate.right.mat.opacity = !onLeft ? 0.98 : 0.62;
      gate.left.mesh.scale.setScalar((onLeft ? 1.03 : 0.98) + gate.left.pop * 0.08);
      gate.right.mesh.scale.setScalar((!onLeft ? 1.03 : 0.98) + gate.right.pop * 0.08);

      // Trigger when the moving frame reaches the player!
      if (!gate.triggered && gate.z >= player.z - 0.35) {
        gate.triggered = true;
        const chosen = onLeft ? gate.left : gate.right;
        const val = chosen.value;
        chosen.opt.apply(val);
        fovKick = Math.max(fovKick, 4.5);
        AudioFX.levelUp();
        addShake(0.18, 0.14);
        const isNeg = val < 0;
        const sign = val > 0 ? '+' : '';
        spawnParticles3D(onLeft ? -WALL_X * 0.5 : WALL_X * 0.5, 1.2, player.z, 22, isNeg ? 0xe11d48 : chosen.opt.hex, 7.5, false);
        floatTexts.push({
          x: player.x,
          y: 2.35,
          z: player.z,
          text: `${sign}${val}${chosen.opt.unit} ${chosen.opt.title}!`,
          color: isNeg ? '#ff4d6d' : chosen.opt.color,
          size: 24,
          vy: 2.1,
          life: 1.05,
          maxLife: 1.05,
        });
        updateHUD();

        // Dispose textures & remove gate pair
        gate.left.mat.map.dispose();
        gate.right.mat.map.dispose();
        removeMesh(gate.group);
        upgradeGates.splice(i, 1);
        continue;
      }

      if (gate.z > 12) {
        gate.left.mat.map.dispose();
        gate.right.mat.map.dispose();
        removeMesh(gate.group);
        upgradeGates.splice(i, 1);
      }
    }

    // Update Pickups
    for (let i = pickups.length - 1; i >= 0; i--) {
      const p = pickups[i];
      p.x += p.vx * dt;
      p.z += p.vz * dt + marchSpeed * 0.35 * dt;
      p.vx *= Math.pow(0.04, dt);
      p.vz *= Math.pow(0.04, dt);
      p.x = clamp(p.x, -WALL_X + 0.35, WALL_X - 0.35);

      const d = dist2D(p.x, p.z, player.x, player.z);
      if (d < player.pickupRadius) {
        const ang = Math.atan2(player.z - p.z, player.x - p.x);
        // +20% faster crystal/pickup pull toward player
        const pull = (12 + (player.pickupRadius - d) * 3) * 1.2;
        p.x += Math.cos(ang) * pull * dt;
        p.z += Math.sin(ang) * pull * dt;
      }

      p.mesh.position.set(p.x, 0.42 + Math.sin(stats.timePlayed * 6 + i) * 0.1, p.z);
      p.mesh.rotation.y += dt * 4.2;

      if (d < player.radius + p.radius + 0.25) {
        AudioFX.pickup(p.type);
        if (p.type === 'xp') gainXp(p.value);
        else if (p.type === 'gold') {
          player.gold += p.value;
          stats.goldEarned += p.value;
        } else if (p.type === 'heal') {
          player.hp = Math.min(player.maxHp, player.hp + p.value);
          floatTexts.push({ x: player.x, y: 1.8, z: player.z, text: `+${p.value} HP`, color: '#4ade80', size: 18, vy: 1.8, life: 0.6, maxLife: 0.6 });
        }
        removeMesh(p.mesh);
        pickups.splice(i, 1);
        updateHUD();
        continue;
      }

      if (p.z > 12) {
        removeMesh(p.mesh);
        pickups.splice(i, 1);
      }
    }

    // Update 3D Floor Decals (scroll toward camera with the cobblestones!)
    for (let i = decals.length - 1; i >= 0; i--) {
      const d = decals[i];
      d.mesh.position.z += marchSpeed * dt;
      d.life -= dt;
      if (d.life < 2) d.mat.opacity = Math.max(0, (d.life / 2) * 0.72);
      if (d.mesh.position.z > 13 || d.life <= 0) {
        removeMesh(d.mesh);
        decals.splice(i, 1);
      }
    }

    // Update 3D Particles
    for (let i = particles.length - 1; i >= 0; i--) {
      const pt = particles[i];
      pt.vy -= pt.gravity * dt;
      pt.mesh.position.x += pt.vx * dt;
      pt.mesh.position.y = Math.max(0.08, pt.mesh.position.y + pt.vy * dt);
      pt.mesh.position.z += pt.vz * dt;
      pt.mesh.rotation.x += dt * 8;
      pt.mesh.rotation.y += dt * 6;
      pt.life -= dt;
      const s = clamp(pt.life / pt.maxLife, 0.01, 1);
      pt.mesh.scale.setScalar(s);
      if (pt.life <= 0) {
        removeMesh(pt.mesh);
        particles.splice(i, 1);
      }
    }

    // Update 3D Shockwaves
    for (let i = shockwaves.length - 1; i >= 0; i--) {
      const sw = shockwaves[i];
      sw.life -= dt;
      const prog = 1 - sw.life / sw.maxLife;
      sw.mesh.scale.setScalar(1 + prog * sw.maxScale);
      sw.mat.opacity = clamp(sw.life / sw.maxLife, 0, 1);
      if (sw.life <= 0) {
        removeMesh(sw.mesh);
        shockwaves.splice(i, 1);
      }
    }

    // Update 3D Wall Bounce Flashes
    for (let i = wallFlashes.length - 1; i >= 0; i--) {
      const wf = wallFlashes[i];
      wf.life -= dt;
      wf.mat.opacity = clamp(wf.life / wf.maxLife, 0, 1);
      if (wf.life <= 0) {
        removeMesh(wf.mesh);
        wallFlashes.splice(i, 1);
      }
    }

    // Update 2D Projected FX
    for (let i = bolts.length - 1; i >= 0; i--) {
      bolts[i].life -= dt;
      if (bolts[i].life <= 0) bolts.splice(i, 1);
    }
    for (let i = floatTexts.length - 1; i >= 0; i--) {
      const ft = floatTexts[i];
      ft.y += ft.vy * dt;
      ft.life -= dt;
      if (ft.life <= 0) floatTexts.splice(i, 1);
    }
  }

  // =========================================================================
  // RENDER 3D SCENE + 2D OVERLAY FX
  // =========================================================================
  function renderFX() {
    const w = fxCanvas.width;
    const h = fxCanvas.height;
    fxCtx.clearRect(0, 0, w, h);
    const dpr = Math.min(window.devicePixelRatio || 1, 2);

    // Sleek Glowing Velocity Trails behind Player Projectiles
    for (const b of bullets) {
      const pHead = projectToScreen(b.x, 0.72, b.z);
      const pTail = projectToScreen(b.x - b.vx * 0.042, 0.72, b.z - b.vz * 0.042);
      if (!pHead.visible || !pTail.visible) continue;
      fxCtx.save();
      const grad = fxCtx.createLinearGradient(pHead.x, pHead.y, pTail.x, pTail.y);
      grad.addColorStop(0, b.color || '#4cc9f0');
      grad.addColorStop(1, 'rgba(255,255,255,0)');
      fxCtx.strokeStyle = grad;
      fxCtx.globalAlpha = 0.65;
      fxCtx.lineWidth = (b.isSaw ? 8 : 4.5) * dpr;
      fxCtx.lineCap = 'round';
      fxCtx.beginPath();
      fxCtx.moveTo(pHead.x, pHead.y);
      fxCtx.lineTo(pTail.x, pTail.y);
      fxCtx.stroke();
      fxCtx.restore();
    }

    // Jagged Chain Lightning Bolts (projected from 3D world to screen)
    for (const b of bolts) {
      const p1 = projectToScreen(b.x1, 0.85, b.z1);
      const p2 = projectToScreen(b.x2, 0.85, b.z2);
      if (!p1.visible || !p2.visible) continue;
      fxCtx.save();
      fxCtx.globalAlpha = clamp(b.life / b.maxLife, 0, 1);
      fxCtx.strokeStyle = b.color;
      fxCtx.shadowColor = b.color;
      fxCtx.shadowBlur = 12 * dpr;
      fxCtx.lineWidth = 3 * dpr;
      fxCtx.beginPath();
      fxCtx.moveTo(p1.x, p1.y);
      const segs = 4;
      for (let s = 1; s < segs; s++) {
        const t = s / segs;
        fxCtx.lineTo(p1.x + (p2.x - p1.x) * t + rand(-10, 10) * dpr, p1.y + (p2.y - p1.y) * t + rand(-10, 10) * dpr);
      }
      fxCtx.lineTo(p2.x, p2.y);
      fxCtx.stroke();
      fxCtx.restore();
    }

    // Mini HP Bars & Status Badges above 3D enemies
    for (const e of enemies) {
      if (e.hp <= 0) continue;
      const showBar = !e.isBoss && (e.hp < e.maxHp || e.isElite);
      let statusStr = '';
      if (e.shockTimer > 0) statusStr += '⚡';
      if (e.burnTimer > 0) statusStr += '🔥';
      if (e.bleedTimer > 0) statusStr += '🩸';
      if (e.stunTimer > 0) statusStr += '❄️';

      if (!showBar && !statusStr) continue;
      const yOff = e.isBoss ? 3.8 : (e.id === 'tank' ? 1.95 : 1.4) * (e.baseScale || 1);
      const p = projectToScreen(e.x, yOff, e.z);
      if (!p.visible) continue;

      if (showBar) {
        const bw = (e.isElite ? 44 : 34) * dpr;
        const bh = (e.isElite ? 5 : 4) * dpr;
        fxCtx.fillStyle = 'rgba(0,0,0,0.78)';
        fxCtx.fillRect(p.x - bw / 2, p.y, bw, bh);
        fxCtx.fillStyle = e.isElite ? '#facc15' : '#ff4d6d';
        fxCtx.fillRect(p.x - bw / 2, p.y, bw * clamp(e.hp / e.maxHp, 0, 1), bh);
      }
      if (statusStr) {
        fxCtx.save();
        fxCtx.font = `${Math.round(12 * dpr)}px sans-serif`;
        fxCtx.textAlign = 'center';
        fxCtx.fillText(statusStr, p.x, p.y - 4 * dpr);
        fxCtx.restore();
      }
    }

    // Big Crisp Floating Damage Numbers
    for (const ft of floatTexts) {
      const p = projectToScreen(ft.x, ft.y, ft.z);
      if (!p.visible) continue;
      fxCtx.save();
      fxCtx.globalAlpha = clamp(ft.life / ft.maxLife, 0, 1);
      fxCtx.font = `900 ${Math.round(ft.size * dpr)}px -apple-system, BlinkMacSystemFont, sans-serif`;
      fxCtx.textAlign = 'center';
      fxCtx.strokeStyle = 'rgba(0,0,0,0.9)';
      fxCtx.lineWidth = 3.5 * dpr;
      fxCtx.strokeText(ft.text, p.x, p.y);
      fxCtx.fillStyle = ft.color;
      fxCtx.fillText(ft.text, p.x, p.y);
      fxCtx.restore();
    }

    // Room Banner
    if (bannerTimer > 0 && bannerText) {
      fxCtx.save();
      fxCtx.globalAlpha = Math.min(1, bannerTimer * 1.5);
      const bw = Math.min(w - 32 * dpr, 320 * dpr);
      const bh = 34 * dpr;
      const bx = (w - bw) / 2;
      const by = 104 * dpr;
      fxCtx.fillStyle = 'rgba(14, 8, 12, 0.8)';
      fxCtx.fillRect(bx, by, bw, bh);
      fxCtx.strokeStyle = 'rgba(255, 140, 90, 0.6)';
      fxCtx.lineWidth = 1.5 * dpr;
      fxCtx.strokeRect(bx, by, bw, bh);
      fxCtx.fillStyle = '#fff';
      fxCtx.font = `800 ${12 * dpr}px -apple-system, BlinkMacSystemFont, sans-serif`;
      fxCtx.textAlign = 'center';
      fxCtx.textBaseline = 'middle';
      fxCtx.fillText(bannerText, w / 2, by + bh / 2);
      fxCtx.restore();
    }

    // Combo Counter & OVERDRIVE Bar (top-right under weapon strip)
    if (state === 'playing' && (combo >= 2 || overdriveMeter > 0 || overdriveTimer > 0)) {
      fxCtx.save();
      const rx = w - 14 * dpr;
      const ry = 66 * dpr;

      if (combo >= 2) {
        const sc = 1 + comboPop * 0.25;
        fxCtx.save();
        fxCtx.translate(rx, ry);
        fxCtx.scale(sc, sc);
        fxCtx.textAlign = 'right';
        fxCtx.textBaseline = 'middle';
        fxCtx.font = `900 ${Math.round(18 * dpr)}px -apple-system, BlinkMacSystemFont, sans-serif`;
        fxCtx.lineWidth = 4 * dpr;
        fxCtx.strokeStyle = '#050507';
        const txt = `x${combo} COMBO`;
        fxCtx.strokeText(txt, 0, 0);
        fxCtx.fillStyle = overdriveTimer > 0 ? '#ffd166' : (combo >= 10 ? '#ff6b2b' : '#a6ff4d');
        fxCtx.fillText(txt, 0, 0);
        fxCtx.restore();
      }

      // Slim glowing OVERDRIVE meter bar
      const barW = 104 * dpr;
      const barH = 9 * dpr;
      const bx = rx - barW;
      const by = ry + 15 * dpr;
      const pct = overdriveTimer > 0 ? clamp(overdriveTimer / 5.0, 0, 1) : clamp(overdriveMeter / 100, 0, 1);

      fxCtx.fillStyle = 'rgba(5, 5, 10, 0.85)';
      fxCtx.fillRect(bx - 2 * dpr, by - 2 * dpr, barW + 4 * dpr, barH + 4 * dpr);
      fxCtx.fillStyle = overdriveTimer > 0 ? '#ff9e22' : '#00f5d4';
      fxCtx.fillRect(bx, by, barW * pct, barH);

      fxCtx.textAlign = 'right';
      fxCtx.font = `900 ${Math.round(9.5 * dpr)}px -apple-system, BlinkMacSystemFont, sans-serif`;
      fxCtx.lineWidth = 3 * dpr;
      fxCtx.strokeStyle = '#050507';
      const odLabel = overdriveTimer > 0 ? '🔥 OVERDRIVE!' : 'OVERDRIVE';
      fxCtx.strokeText(odLabel, rx, by + barH + 10 * dpr);
      fxCtx.fillStyle = overdriveTimer > 0 ? '#fef08a' : '#cbd5e1';
      fxCtx.fillText(odLabel, rx, by + barH + 10 * dpr);
      fxCtx.restore();
    }

    // Active Overdrive golden-orange edge glow
    if (overdriveTimer > 0) {
      fxCtx.save();
      const pulse = 0.14 + Math.sin(performance.now() * 0.014) * 0.06;
      const grad = fxCtx.createRadialGradient(w * 0.5, h * 0.5, w * 0.34, w * 0.5, h * 0.5, h * 0.65);
      grad.addColorStop(0, 'rgba(255, 160, 40, 0)');
      grad.addColorStop(1, `rgba(255, 120, 20, ${pulse})`);
      fxCtx.fillStyle = grad;
      fxCtx.fillRect(0, 0, w, h);
      fxCtx.restore();
    }

    // Red Hit Vignette
    if (damageFlash > 0) {
      fxCtx.save();
      fxCtx.fillStyle = `rgba(220, 20, 40, ${damageFlash * 0.55})`;
      fxCtx.fillRect(0, 0, w, h);
      fxCtx.restore();
    }
  }

  function render() {
    // Subtle camera tracking + 3D screen shake + dynamic FOV kick on gates & Overdrive
    const targetFov = BASE_FOV + fovKick + (overdriveTimer > 0 ? 5.2 : 0);
    if (Math.abs(camera.fov - targetFov) > 0.05) {
      camera.fov += (targetFov - camera.fov) * 0.18;
      camera.updateProjectionMatrix();
    }

    const targetCamX = player ? player.x * 0.14 : 0;
    const sx = shakeTime > 0 ? rand(-shakeMag, shakeMag) : 0;
    const sy = shakeTime > 0 ? rand(-shakeMag, shakeMag) : 0;
    camera.position.set(targetCamX + sx, BASE_CAM_Y + sy, BASE_CAM_Z);
    camera.lookAt(targetCamX * 0.4, 0, LOOK_Z);

    renderer.render(scene, camera);
    renderFX();
  }

  function loop(now) {
    requestAnimationFrame(loop);
    const dt = Math.min(0.05, (now - lastTime) / 1000 || 0.016);
    lastTime = now;

    if (state === 'playing') {
      if (hitStopTimer > 0) {
        hitStopTimer = Math.max(0, hitStopTimer - dt);
      } else {
        update(dt);
      }
    } else if (state === 'start') {
      scrollCorridor(dt, 2.2);
    }

    render();
  }

  lastTime = performance.now();
  requestAnimationFrame(loop);
})();
