// Contour promo: about 29 seconds.
const BLUE = '#0a84ff';
const DURATION = 29;

function layout(W, H) {
  const vertical = H > W;
  const stageY = vertical ? 1060 : 575;
  const tp = { w: 720, h: 450 };
  tp.x = W / 2 - tp.w / 2 - (vertical ? 0 : 200);
  tp.y = stageY - tp.h / 2;
  return {
    vertical, stageY, tp,
    captionY: vertical ? H - 450 : H - 95,
    hud: vertical ? { x: W / 2, y: tp.y - 260 } : { x: tp.x + tp.w + 310, y: stageY },
    chipX: vertical ? W / 2 : tp.x + tp.w / 2,
    chipY: tp.y - (vertical ? 35 : 50),
  };
}

/** Trackpad point from u (0 left .. 1 right), v (0 top .. 1 bottom). */
const at = (tp, u, v) => ({ x: tp.x + u * tp.w, y: tp.y + v * tp.h });

function drawTrackpad(ctx, tp, alpha, glow) {
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.shadowColor = 'rgba(0,0,0,0.6)';
  ctx.shadowBlur = 60;
  ctx.shadowOffsetY = 20;
  L.rr(ctx, tp.x, tp.y, tp.w, tp.h, 42);
  const g = ctx.createLinearGradient(0, tp.y, 0, tp.y + tp.h);
  g.addColorStop(0, '#2b2b31');
  g.addColorStop(1, '#1c1c21');
  ctx.fillStyle = g;
  ctx.fill();
  ctx.shadowColor = 'transparent';
  ctx.strokeStyle = 'rgba(255,255,255,0.14)';
  ctx.lineWidth = 2;
  ctx.stroke();
  // Edge strips: faint always, bright when in use.
  const strip = 46;
  const edges = {
    left: [tp.x, tp.y, strip, tp.h],
    right: [tp.x + tp.w - strip, tp.y, strip, tp.h],
    top: [tp.x, tp.y, tp.w, strip],
    bottom: [tp.x, tp.y + tp.h - strip, tp.w, strip],
  };
  for (const [name, r] of Object.entries(edges)) {
    const a = 0.05 + (glow[name] || 0) * 0.3;
    L.rr(ctx, ...r, 22);
    ctx.fillStyle = `rgba(10,132,255,${a})`;
    ctx.fill();
  }
  ctx.restore();
}

function drawFinger(ctx, p, alpha, pressed = 1, ripple = 0) {
  if (alpha <= 0) return;
  ctx.save();
  ctx.globalAlpha = alpha;
  if (ripple > 0) {
    ctx.beginPath();
    ctx.arc(p.x, p.y, 36 + ripple * 34, 0, Math.PI * 2);
    ctx.strokeStyle = `rgba(255,255,255,${(1 - ripple) * 0.45})`;
    ctx.lineWidth = 3;
    ctx.stroke();
  }
  const r = 34 * (0.92 + 0.08 * pressed);
  const g = ctx.createRadialGradient(p.x, p.y, 0, p.x, p.y, r * 2.2);
  g.addColorStop(0, 'rgba(255,255,255,0.35)');
  g.addColorStop(1, 'rgba(255,255,255,0)');
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(p.x, p.y, r * 2.2, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.arc(p.x, p.y, r, 0, Math.PI * 2);
  ctx.fillStyle = 'rgba(255,255,255,0.92)';
  ctx.fill();
  ctx.restore();
}

// --- Icons, drawn in white at (x, y) with size s.
function speaker(ctx, x, y, s, muted, waves = 3) {
  ctx.save();
  ctx.fillStyle = '#fff';
  ctx.strokeStyle = '#fff';
  ctx.lineWidth = s * 0.07;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(x - s * 0.45, y - s * 0.15);
  ctx.lineTo(x - s * 0.25, y - s * 0.15);
  ctx.lineTo(x, y - s * 0.38);
  ctx.lineTo(x, y + s * 0.38);
  ctx.lineTo(x - s * 0.25, y + s * 0.15);
  ctx.lineTo(x - s * 0.45, y + s * 0.15);
  ctx.closePath();
  ctx.fill();
  if (muted) {
    ctx.beginPath();
    ctx.moveTo(x + s * 0.12, y - s * 0.16); ctx.lineTo(x + s * 0.44, y + s * 0.16);
    ctx.moveTo(x + s * 0.44, y - s * 0.16); ctx.lineTo(x + s * 0.12, y + s * 0.16);
    ctx.stroke();
  } else {
    for (let i = 1; i <= waves; i++) {
      ctx.beginPath();
      ctx.arc(x + s * 0.02, y, s * (0.12 + i * 0.12), -0.8, 0.8);
      ctx.stroke();
    }
  }
  ctx.restore();
}

function sun(ctx, x, y, s, half = false) {
  ctx.save();
  ctx.fillStyle = '#fff';
  ctx.strokeStyle = '#fff';
  ctx.lineWidth = s * 0.07;
  ctx.lineCap = 'round';
  ctx.beginPath();
  if (half) ctx.arc(x, y + s * 0.12, s * 0.2, Math.PI, 0); else ctx.arc(x, y, s * 0.2, 0, Math.PI * 2);
  ctx.fill();
  const n = half ? 5 : 8;
  for (let i = 0; i < n; i++) {
    const a = half ? Math.PI + (i + 0.5) * Math.PI / n : i * Math.PI * 2 / n;
    const cy = half ? y + s * 0.12 : y;
    ctx.beginPath();
    ctx.moveTo(x + Math.cos(a) * s * 0.32, cy + Math.sin(a) * s * 0.32);
    ctx.lineTo(x + Math.cos(a) * s * 0.45, cy + Math.sin(a) * s * 0.45);
    ctx.stroke();
  }
  if (half) {
    L.rr(ctx, x - s * 0.36, y + s * 0.22, s * 0.72, s * 0.14, s * 0.05);
    ctx.fill();
  }
  ctx.restore();
}

/** macOS-style overlay: icon and 16 segments. */
function hud(ctx, x, y, kind, value, alpha) {
  if (alpha <= 0) return;
  ctx.save();
  ctx.globalAlpha = alpha;
  const s = 0.94 + 0.06 * L.easeOut(alpha);
  ctx.translate(x, y);
  ctx.scale(s, s);
  L.rr(ctx, -120, -120, 240, 240, 40);
  ctx.fillStyle = 'rgba(38,38,44,0.92)';
  ctx.fill();
  ctx.strokeStyle = 'rgba(255,255,255,0.1)';
  ctx.lineWidth = 1.5;
  ctx.stroke();
  if (kind === 'volume') speaker(ctx, 10, -25, 110, false);
  if (kind === 'mute') speaker(ctx, 10, -25, 110, true);
  if (kind === 'brightness') sun(ctx, 0, -25, 120);
  if (kind === 'keyboard') sun(ctx, 0, -35, 120, true);
  const segs = 16, bw = 170, gap = 3, sw = (bw - gap * (segs - 1)) / segs;
  const filled = kind === 'mute' ? 0 : value * segs;
  for (let i = 0; i < segs; i++) {
    const f = L.clamp(filled - i);
    L.rr(ctx, -bw / 2 + i * (sw + gap), 70, sw, 12, 2);
    ctx.fillStyle = 'rgba(255,255,255,0.18)';
    ctx.fill();
    if (f > 0) {
      ctx.save();
      ctx.beginPath();
      ctx.rect(-bw / 2 + i * (sw + gap), 70, sw * f, 12);
      ctx.clip();
      L.rr(ctx, -bw / 2 + i * (sw + gap), 70, sw, 12, 2);
      ctx.fillStyle = '#fff';
      ctx.fill();
      ctx.restore();
    }
  }
  ctx.restore();
}

function appChip(ctx, x, y, name, color, alpha) {
  if (alpha <= 0) return;
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.font = '600 30px Inter';
  const label = `In ${name}`;
  const w = ctx.measureText(label).width + 100;
  L.rr(ctx, x - w / 2, y - 30, w, 60, 30);
  ctx.fillStyle = 'rgba(255,255,255,0.1)';
  ctx.fill();
  L.rr(ctx, x - w / 2 + 14, y - 18, 36, 36, 9);
  ctx.fillStyle = color;
  ctx.fill();
  ctx.fillStyle = '#fff';
  ctx.textBaseline = 'middle';
  ctx.textAlign = 'left';
  ctx.fillText(label, x - w / 2 + 64, y + 1);
  ctx.restore();
}

function videoWindow(ctx, x, y, progress, alpha) {
  if (alpha <= 0) return;
  ctx.save();
  ctx.globalAlpha = alpha;
  const w = 440, h = 270;
  L.rr(ctx, x - w / 2, y - h / 2, w, h, 22);
  ctx.save();
  ctx.clip();
  const g = ctx.createLinearGradient(x - w / 2, y - h / 2, x + w / 2, y + h / 2);
  const hue = 200 + progress * 140;
  g.addColorStop(0, `hsl(${hue}, 70%, 45%)`);
  g.addColorStop(1, `hsl(${hue + 60}, 70%, 25%)`);
  ctx.fillStyle = g;
  ctx.fillRect(x - w / 2, y - h / 2, w, h);
  // A few hills so the "video" visibly changes as it scrubs.
  ctx.fillStyle = 'rgba(0,0,0,0.25)';
  ctx.beginPath();
  ctx.moveTo(x - w / 2, y + h / 2);
  for (let i = 0; i <= 20; i++) {
    const px = x - w / 2 + (i / 20) * w;
    ctx.lineTo(px, y + 30 + Math.sin(i * 0.7 + progress * 12) * 26);
  }
  ctx.lineTo(x + w / 2, y + h / 2);
  ctx.fill();
  ctx.restore();
  // Scrub bar.
  const bx = x - w / 2 + 28, bw = w - 56, by = y + h / 2 - 34;
  L.rr(ctx, bx, by, bw, 8, 4);
  ctx.fillStyle = 'rgba(255,255,255,0.3)';
  ctx.fill();
  L.rr(ctx, bx, by, bw * progress, 8, 4);
  ctx.fillStyle = '#fff';
  ctx.fill();
  ctx.beginPath();
  ctx.arc(bx + bw * progress, by + 4, 11, 0, Math.PI * 2);
  ctx.fill();
  const secs = Math.round(progress * 1740);
  L.text(ctx, `${Math.floor(secs / 60)}:${String(secs % 60).padStart(2, '0')}`, bx, by - 26, { size: 24, weight: 600, align: 'left' });
  ctx.restore();
}

function tabStrip(ctx, x, y, active, alpha) {
  if (alpha <= 0) return;
  ctx.save();
  ctx.globalAlpha = alpha;
  const n = 4, w = 500, h = 76;
  L.rr(ctx, x - w / 2, y - h / 2, w, h, 20);
  ctx.fillStyle = 'rgba(38,38,44,0.95)';
  ctx.fill();
  const tw = (w - 24) / n;
  const names = ['Docs', 'Mail', 'News', 'Maps'];
  for (let i = 0; i < n; i++) {
    const tx = x - w / 2 + 12 + i * tw;
    const on = Math.max(0, 1 - Math.abs(active - i));
    L.rr(ctx, tx + 3, y - h / 2 + 12, tw - 6, h - 24, 12);
    ctx.fillStyle = `rgba(255,255,255,${0.06 + on * 0.22})`;
    ctx.fill();
    L.text(ctx, names[i], tx + tw / 2, y, { size: 24, weight: on > 0.5 ? 700 : 500, color: on > 0.5 ? '#fff' : 'rgba(255,255,255,0.55)' });
  }
  ctx.restore();
}

/** A finger slide along an edge between times a and b; returns finger state and progress. */
function slide(t, a, b, from, to) {
  const appear = L.span(t, a - 0.35, a), leave = 1 - L.span(t, b + 0.15, b + 0.5);
  const p = L.ease((t - a) / (b - a));
  return { u: L.lerp(from[0], to[0], p), v: L.lerp(from[1], to[1], p), alpha: Math.min(appear, leave), p, active: t > a - 0.1 && t < b + 0.3 };
}

function drawContour(ctx, W, H, t) {
  const lay = layout(W, H);
  const { tp } = lay;
  L.background(ctx, W, H, 'rgba(10,132,255,0.16)', t);

  // Intro.
  const intro = L.window(t, 0.2, 2.9, 0.5, 0.5);
  L.text(ctx, 'Your trackpad has edges.', W / 2, H / 2 - 45, { size: lay.vertical ? 76 : 88, weight: 700, alpha: intro });
  L.text(ctx, 'Use them.', W / 2, H / 2 + 55, { size: lay.vertical ? 76 : 88, weight: 700, color: BLUE, alpha: L.window(t, 0.9, 2.9, 0.5, 0.5) });

  const stage = L.window(t, 2.7, 25.1, 0.6, 0.5);
  if (stage > 0) {
    // Wordmark.
    if (lay.vertical) {
      L.text(ctx, 'Contour', W / 2, 250, { size: 84, weight: 700, alpha: stage });
      L.text(ctx, 'Free trackpad controls for Mac', W / 2, 330, { size: 34, weight: 500, color: 'rgba(255,255,255,0.6)', alpha: stage });
    } else {
      L.text(ctx, 'Contour', 80, 80, { size: 44, weight: 700, align: 'left', alpha: stage });
    }

    const glow = {};
    let finger = null, ripple = 0;

    // 1. Volume: right edge, slide up.
    const vol = slide(t, 3.6, 5.8, [0.965, 0.78], [0.965, 0.22]);
    const volValue = L.lerp(0.3, 0.88, vol.p);
    if (vol.active) { glow.right = vol.alpha; finger = { ...vol }; ripple = (volValue * 16) % 1; }
    hud(ctx, lay.hud.x, lay.hud.y, 'volume', volValue, L.window(t, 3.6, 6.9, 0.25, 0.4));
    L.caption(ctx, 'Slide the right edge  →  volume', W / 2, lay.captionY, L.window(t, 3.3, 6.7));

    // 2. Brightness: left edge.
    const bri = slide(t, 7.4, 9.6, [0.035, 0.3], [0.035, 0.8]);
    const briValue = L.lerp(0.9, 0.35, bri.p);
    if (bri.active) { glow.left = bri.alpha; finger = { ...bri }; ripple = (briValue * 16) % 1; }
    hud(ctx, lay.hud.x, lay.hud.y, 'brightness', briValue, L.window(t, 7.4, 10.6, 0.25, 0.4));
    L.caption(ctx, 'Left edge  →  brightness', W / 2, lay.captionY, L.window(t, 7.1, 10.4));

    // 3. Keyboard light: top edge.
    const kb = slide(t, 11.1, 12.9, [0.25, 0.045], [0.75, 0.045]);
    const kbValue = L.lerp(0.15, 0.8, kb.p);
    if (kb.active) { glow.top = kb.alpha; finger = { ...kb }; ripple = (kbValue * 16) % 1; }
    hud(ctx, lay.hud.x, lay.hud.y, 'keyboard', kbValue, L.window(t, 11.1, 13.9, 0.25, 0.4));
    L.caption(ctx, 'Top edge  →  keyboard light', W / 2, lay.captionY, L.window(t, 10.8, 13.7));

    // 4. Corner double-tap: mute.
    const tapA = 14.7, tapB = 15.05;
    const inTap = t > tapA - 0.4 && t < tapB + 0.6;
    if (inTap) {
      const down = (t > tapA && t < tapA + 0.12) || (t > tapB && t < tapB + 0.12);
      const r1 = L.clamp((t - tapA) / 0.45), r2 = L.clamp((t - tapB) / 0.45);
      finger = { u: 0.94, v: 0.09, alpha: L.window(t, tapA - 0.4, tapB + 0.6, 0.3, 0.3), pressed: down ? 0 : 1 };
      ripple = t > tapB ? r2 : t > tapA ? r1 : 0;
      if (ripple >= 1) ripple = 0;
    }
    hud(ctx, lay.hud.x, lay.hud.y, 'mute', 0, L.window(t, tapB, 17.2, 0.15, 0.4));
    L.caption(ctx, 'Double-tap a corner  →  mute', W / 2, lay.captionY, L.window(t, 14.2, 17.0));

    // 5. Per app: IINA scrubs video along the bottom.
    const iinaA = L.window(t, 17.4, 21.4, 0.4, 0.4);
    appChip(ctx, lay.chipX, lay.chipY - 20, 'IINA', '#5e5ce6', iinaA);
    const scrub = slide(t, 18.3, 20.6, [0.2, 0.955], [0.82, 0.955]);
    if (scrub.active) { glow.bottom = scrub.alpha; finger = { ...scrub }; ripple = (scrub.p * 10) % 1; }
    videoWindow(ctx, lay.hud.x, lay.vertical ? lay.hud.y - 20 : lay.hud.y, L.lerp(0.15, 0.78, scrub.p), L.window(t, 17.7, 21.3, 0.35, 0.4));
    L.caption(ctx, 'Every app gets its own edges', W / 2, lay.captionY, L.window(t, 17.4, 23.6, 0.4, 0.4), { accent: '#5e5ce6' });

    // 6. Safari switches tabs along the top.
    appChip(ctx, lay.chipX, lay.chipY - 20, 'Safari', '#0a84ff', L.window(t, 21.5, 23.9, 0.3, 0.4));
    const tabs = slide(t, 22.1, 23.3, [0.2, 0.045], [0.8, 0.045]);
    if (tabs.active) { glow.top = tabs.alpha; finger = { ...tabs }; ripple = (tabs.p * 3) % 1; }
    tabStrip(ctx, lay.hud.x, lay.hud.y, tabs.p * 3, L.window(t, 21.6, 23.9, 0.3, 0.4));

    // 7. Three-finger tap.
    const three = 24.2;
    const threeA = L.window(t, three - 0.3, three + 0.7, 0.2, 0.3);
    L.caption(ctx, 'Three-finger tap  →  middle click', W / 2, lay.captionY, L.window(t, 23.9, 25.1, 0.25, 0.3));

    drawTrackpad(ctx, tp, stage, glow);
    if (finger) {
      const p = at(tp, finger.u, finger.v);
      drawFinger(ctx, p, finger.alpha * stage, finger.pressed ?? 1, ripple);
    }
    if (threeA > 0) {
      const r = L.clamp((t - three) / 0.5);
      for (const [u, v] of [[0.38, 0.5], [0.5, 0.44], [0.62, 0.5]]) {
        drawFinger(ctx, at(tp, u, v), threeA * stage, t > three && t < three + 0.12 ? 0 : 1, r > 0 && r < 1 ? r : 0);
      }
    }
  }

  L.endCard(ctx, W, H, t, L.span(t, 25.3, 26.0), {
    name: 'Contour',
    line: 'Your trackpad’s edges, tuned to every app.',
    cmd: 'github.com/getstudionine/contour',
    url: 'Download free on GitHub, or install with Homebrew',
    accent: BLUE,
  });
}

window.SCENE = { draw: drawContour, duration: DURATION };
