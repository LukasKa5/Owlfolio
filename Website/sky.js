// The app's intro sky, behind the whole page: the same colors, sun, glow, stars and moon as IntroBackdrop.swift
// and Marketing/ScreenshotStudio/sky.py. Scrolling down is the day going by: the low winter sun crosses the sky and
// sets, dusk comes, the stars come out and the full moon rises over the forest by the time you reach the end.
(() => {
  const canvas = document.querySelector(".sky-canvas");
  if (!canvas) return;
  const ctx = canvas.getContext("2d");
  const root = document.documentElement;
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Where the page starts and ends in the intro's day: mid afternoon at the top, moonlight at the bottom.
  // On a phone the hero fills the width, so the day starts at sunrise there, with the sun low on the left beside Dippy.
  const END = 1.0;
  const start = () => innerWidth < 900 ? 0.1 : 0.4;

  const peak = 0.8, fullDay = 0.6, fullNight = -0.5;
  const smooth = (x) => { x = Math.min(1, Math.max(0, x)); return x * x * x * (x * (x * 6 - 15) + 10); };
  const darknessAt = (a) => a >= 0 ? 0.5 * (1 - Math.min(1, a / fullDay)) ** 2 : 0.5 + 0.5 * smooth(a / fullNight);
  const glowAt = (a) => Math.exp(-(((a + 0.04) / 0.28) ** 2));
  const warmthAt = (a) => 1 - smooth(a / fullDay);
  const altitudeAt = (p) => {
    const arc = p / 0.69;
    return arc <= 1 ? peak * Math.sin(Math.PI * Math.max(0, arc)) : -peak * Math.sin(Math.PI * Math.min(0.5, (arc - 1) * 0.55));
  };

  const day = [[0, [18, 78, 112]], [0.45, [32, 114, 144]], [0.78, [70, 168, 168]], [1, [96, 192, 176]]];
  const dusk = [[0, [26, 38, 78]], [0.4, [78, 66, 116]], [0.7, [150, 98, 132]], [1, [186, 122, 134]]];
  const night = [[0, [10, 26, 44]], [0.45, [20, 58, 82]], [0.72, [30, 80, 104]], [1, [10, 28, 44]]];
  const glowCore = [255, 150, 72], glowEdge = [238, 118, 112];

  const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
  const sample = (stops, t) => {
    for (let i = 1; i < stops.length; i++) {
      if (t <= stops[i][0]) return mix(stops[i - 1][1], stops[i][1], (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]));
    }
    return stops[stops.length - 1][1];
  };
  const rgba = (c, a = 1) => `rgba(${c[0] | 0}, ${c[1] | 0}, ${c[2] | 0}, ${a})`;

  // The same stars every visit.
  let seed = 19;
  const rand = () => { seed = (seed * 1664525 + 1013904223) % 4294967296; return seed / 4294967296; };
  const stars = Array.from({ length: 140 }, () => ({ x: rand(), y: rand() * 0.7, r: 0.6 + rand() * 1.1, a: 0.25 + rand() * 0.5, phase: rand() * 6.28, depth: 0.3 + rand() }));

  // The sky itself is soft gradients, so it's painted once into a small picture and only repainted when the time of
  // day has actually moved; each frame just stretches that picture over the window and draws the crisp things on
  // top: stars, the sun and the moon. That keeps every frame cheap, even on a big Retina display.
  const sky = document.createElement("canvas");
  const skyCtx = sky.getContext("2d");
  // Painted at the page's own size (not a quarter of it, which showed as blocky rings in the sunset glow on Retina
  // screens) and finished with a faint, fixed grain at full resolution, which hides the 8-bit steps of a soft gradient.
  const SKY_SCALE = 1;
  const grain = (() => {
    const tile = document.createElement("canvas");
    tile.width = tile.height = 128;
    const g = tile.getContext("2d"), data = g.createImageData(128, 128);
    for (let i = 0; i < data.data.length; i += 4) {
      const v = rand() < 0.5 ? 0 : 255;
      data.data[i] = data.data[i + 1] = data.data[i + 2] = v; data.data[i + 3] = 3;
    }
    g.putImageData(data, 0, 0);
    return ctx.createPattern(tile, "repeat");
  })();
  let skyProgress = -1;

  let width = 0, height = 0, dpr = 1, over = 0;
  const resize = () => {
    // The canvas's own size: the full window with Safari's bars hidden, which doesn't change as the bars come and go,
    // so scrolling on iPhone never resizes (and repaints) the sky.
    // The canvas reaches past the window above and below (see .scenery); everything is laid out for the window itself.
    over = parseFloat(getComputedStyle(canvas.parentElement).getPropertyValue("--over")) || 0;
    const w = canvas.clientWidth || innerWidth, h = (canvas.clientHeight || innerHeight + 2 * over) - 2 * over;
    const scale = Math.min(devicePixelRatio || 1, 2);
    if (w === width && h === height && scale === dpr) return false;
    dpr = scale; width = w; height = h;
    canvas.width = Math.round(width * dpr); canvas.height = Math.round((height + 2 * over) * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, over * dpr);
    sky.width = Math.max(1, Math.round(width * SKY_SCALE)); sky.height = Math.max(1, Math.round((height + 2 * over) * SKY_SCALE));
    skyProgress = -1;
    measure();
    return true;
  };

  // How far down the page can go, measured when the page loads or the window changes size, and not when a question
  // in the FAQ opens: opening one makes the page longer, which would otherwise nudge the sun or moon.
  let maxScroll = 1;
  const measure = () => { maxScroll = Math.max(1, document.documentElement.scrollHeight - (height || innerHeight)); };
  // Legal pages hold a fixed time of day instead of following the scroll.
  const fixed = document.body.dataset.sky ? parseFloat(document.body.dataset.sky) : null;

  // The sky's horizon sits low in the window, and the sun climbs higher than in the app, since there's more sky here.
  const treeline = () => height * 0.94;
  const position = (p) => ({
    x: width * (0.08 + 0.84 * p),
    y: treeline() - peak * Math.sin(Math.PI * Math.min(1.5, Math.max(-0.5, p))) * height * 0.62,
  });

  const target = () => fixed ?? start() + (END - start()) * Math.min(1, Math.max(0, scrollY / maxScroll));

  let progress = target();
  let pointer = { x: 0, y: 0 }, pointerEased = { x: 0, y: 0 };
  let shooting = null, nextShot = performance.now() + 4000;

  const draw = (time) => {
    const altitude = altitudeAt(progress);
    const d = darknessAt(altitude);
    const sunArc = progress / 0.69;

    if (Math.abs(progress - skyProgress) > 0.0004) { paintSky(progress, altitude, d, sunArc); skyProgress = progress; }
    ctx.imageSmoothingQuality = "high";
    ctx.drawImage(sky, 0, -over, width, height + 2 * over);
    ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.fillStyle = grain; ctx.fillRect(0, 0, canvas.width, canvas.height); ctx.restore();
    drawSky(time, altitude, d, sunArc);
  };

  // The gradient and the sunset glow, into the small picture.
  const paintSky = (progress, altitude, d, sunArc) => {
    // The small picture covers the extra strips too: the gradient runs over the window and holds its end colors beyond.
    const o = over * SKY_SCALE;
    const ctx = skyCtx, width = sky.width, height = sky.height - 2 * o;
    const treeline = () => height * 0.94;
    const position = (p) => ({ x: width * (0.08 + 0.84 * p) });
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, sky.width, sky.height);
    ctx.translate(0, o);
    const gradient = ctx.createLinearGradient(0, 0, 0, height);
    for (let i = 0; i <= 12; i++) {
      const t = i / 12;
      const c = d <= 0.5 ? mix(sample(day, t), sample(dusk, t), d * 2) : mix(sample(dusk, t), sample(night, t), d * 2 - 1);
      gradient.addColorStop(t, rgba(c));
    }
    ctx.fillStyle = gradient;
    ctx.fillRect(0, -o, width, height + 2 * o);

    // The orange of sunset around where the sun goes down.
    const strength = glowAt(altitude);
    if (strength > 0.004) {
      const cx = position(Math.min(sunArc, 1)).x, cy = treeline();
      const rx = Math.max(width, height * 0.6) * 0.62, ry = cy * 0.78;
      ctx.save();
      ctx.translate(cx, cy);
      ctx.scale(rx / 3, ry / 3);
      const glow = ctx.createRadialGradient(0, 0, 0, 0, 0, 3);
      for (let i = 0; i <= 24; i++) {
        const dd = 3 * i / 24, d2 = dd * dd;
        const near = Math.exp(-d2 * 2.2), wide = Math.exp(-d2 * 0.55);
        glow.addColorStop(i / 24, rgba(mix(glowEdge, glowCore, Math.min(1, near)), Math.min(0.95, (0.92 * near + 0.38 * wide) * strength)));
      }
      ctx.fillStyle = glow;
      ctx.beginPath(); ctx.arc(0, 0, 3, 0, Math.PI * 2); ctx.fill();
      ctx.restore();
    }
  };

  // Stars, the shooting star, the sun and the moon, crisp at full resolution.
  const drawSky = (time, altitude, d, sunArc) => {

    // Stars come out once it's properly dark, twinkling, drifting a little with the pointer.
    const starLight = Math.max(0, Math.min(1, (d - 0.5) / 0.4));
    if (starLight > 0) {
      for (const s of stars) {
        const twinkle = reduce ? 1 : 0.7 + 0.3 * Math.sin(time / 900 + s.phase);
        const x = s.x * width + pointerEased.x * 10 * s.depth, y = s.y * height + pointerEased.y * 6 * s.depth;
        ctx.fillStyle = `rgba(255, 255, 255, ${s.a * twinkle * starLight})`;
        ctx.beginPath(); ctx.arc(x, y, s.r, 0, Math.PI * 2); ctx.fill();
      }
      // Now and then a shooting star.
      if (!reduce && starLight > 0.7) {
        if (!shooting && time > nextShot) {
          shooting = { x: width * (0.2 + Math.random() * 0.6), y: height * (0.05 + Math.random() * 0.2), start: time };
        }
        if (shooting) {
          const t = (time - shooting.start) / 900;
          if (t > 1) { shooting = null; nextShot = time + 6000 + Math.random() * 9000; }
          else {
            const len = 140, dx = 1, dy = 0.45, x = shooting.x + t * 320, y = shooting.y + t * 320 * dy;
            const tail = ctx.createLinearGradient(x, y, x - len * dx, y - len * dy);
            tail.addColorStop(0, `rgba(255, 255, 255, ${0.9 * Math.sin(Math.PI * t)})`);
            tail.addColorStop(1, "rgba(255, 255, 255, 0)");
            ctx.strokeStyle = tail; ctx.lineWidth = 1.6; ctx.lineCap = "round";
            ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - len * dx, y - len * dy); ctx.stroke();
          }
        }
      }
    }

    // The sun until it sets, then the full moon rising opposite it.
    const r = Math.min(width, height) * (width < 900 ? 0.045 : 0.055);
    const body = (p, isSun) => {
      const pos = position(p);
      const x = pos.x + pointerEased.x * 16, y = pos.y + pointerEased.y * 10;
      const w = warmthAt(altitude);
      const disc = isSun ? [255, 253 - 77 * w, 238 - 154 * w] : [255, 245, 214];
      const halo = isSun ? [255, 240 - 84 * w, 170 - 104 * w] : [255, 245, 214];
      const glowR = isSun ? r * 5 : r * 2.6;
      const g = ctx.createRadialGradient(x, y, r * 0.6, x, y, glowR);
      g.addColorStop(0, rgba(halo, isSun ? 0.75 : 0.32));
      g.addColorStop(0.35, rgba(halo, isSun ? 0.28 : 0.12));
      g.addColorStop(1, rgba(halo, 0));
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(x, y, glowR, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = rgba(disc);
      ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
      if (!isSun) {
        ctx.fillStyle = "rgb(230, 214, 173)";
        ctx.beginPath(); ctx.arc(x - r * 0.3, y - r * 0.2, r * 0.25, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.arc(x + r * 0.35, y + r * 0.3, r * 0.16, 0, Math.PI * 2); ctx.fill();
      }
    };
    if (sunArc <= 1.2) body(sunArc, true);
    const moon = (progress - 0.74) / 0.42;
    if (moon >= 0) body(moon, false);

    // The forests blend from day through dusk to night the way the app's do; only written when they change.
    // Each tint fades in over a fully solid one beneath it, so the trees are never see-through halfway between two.
    const forest = `${d <= 0.5 ? 1 : 0}|${(d <= 0.5 ? d * 2 : 1).toFixed(3)}|${(d <= 0.5 ? 0 : d * 2 - 1).toFixed(3)}`;
    if (forest !== lastForest) {
      lastForest = forest;
      const [a, b, c] = forest.split("|");
      root.style.setProperty("--forest-day", a);
      root.style.setProperty("--forest-dusk", b);
      root.style.setProperty("--forest-night", c);
      // The forest floor's color: Safari on iPhone fills the strip under its tab bar with it, so the trees carry on
      // into the bar instead of stopping at a band of another color.
      const ground = d <= 0.5 ? mix([13, 44, 49], [29, 16, 38], d * 2) : mix([29, 16, 38], [5, 9, 21], d * 2 - 1);
      root.style.setProperty("--ground", rgba(ground));
    }
  };
  let lastForest = "";

  let last = 0, drawn = false;
  const frame = (time) => {
    // The day glides toward where the page is, the same amount per second whatever the display's frame rate, so a
    // flick of the wheel or trackpad eases in smoothly instead of jumping or stuttering.
    const dt = Math.min(0.1, Math.max(0, (time - last) / 1000));
    last = time;
    const goal = target();
    progress = reduce ? goal : progress + (goal - progress) * (1 - Math.exp(-dt * 5));
    if (Math.abs(goal - progress) < 1e-5) progress = goal;
    const follow = 1 - Math.exp(-dt * 3);
    pointerEased.x += (pointer.x - pointerEased.x) * follow;
    pointerEased.y += (pointer.y - pointerEased.y) * follow;
    // Nothing to redraw while the day stands still in daylight and the pointer rests.
    const still = Math.abs(goal - progress) < 1e-4 && Math.abs(pointer.x - pointerEased.x) < 1e-3 && Math.abs(pointer.y - pointerEased.y) < 1e-3;
    if (!still || darknessAt(altitudeAt(progress)) > 0.5 || !drawn) { draw(time); drawn = true; }
    requestAnimationFrame(frame);
  };

  resize();
  addEventListener("resize", () => { if (resize()) drawn = false; });
  addEventListener("load", measure);
  if (!reduce) {
    addEventListener("pointermove", (e) => {
      pointer = { x: e.clientX / innerWidth - 0.5, y: e.clientY / innerHeight - 0.5 };
    }, { passive: true });
  }
  requestAnimationFrame((t) => { last = t; frame(t); });
})();
