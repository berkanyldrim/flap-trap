// Makes the store pictures: node store/build.js <output folder> [part of a target's name]
// Needs godot (4.8), xvfb-run, ImageMagick and Playwright. The design follows store/ of hali-saha-krali.
const { execFile, execFileSync } = require('child_process')
const fs = require('fs')
const os = require('os')
const path = require('path')
const { pathToFileURL } = require('url')
const { chromium } = require('playwright')

const out = path.resolve(process.argv[2])
const only = process.argv[3]
const app = path.join(path.dirname(__dirname), 'app')
// SHOTS keeps the game's pictures between runs while the layout is being tuned.
const temp = process.env.SHOTS ? path.resolve(process.env.SHOTS) : fs.mkdtempSync(path.join(os.tmpdir(), 'store-'))

const H = 2868 // every frame is laid out at this height, then scaled to its target
const WHITE = '#fff', NAVY = '#12323F', YELLOW = '#FFD23A', PLUM = '#4A1D8F'
const PAPER = ['#1FA84A', '#1FBFE0', '#FF6B35', '#7A4BE0', '#FFC72E', '#FF5C93', '#2F62E8', '#1FA84A']
// Headline lines: text, colour, size, more space below. Too long lines shrink to the frame.
const HEADS = {
  tr: [
    [['Yürü, uç,', WHITE, 230, 75], ['GÜM!', YELLOW, 430]],
    [['Yumurtanla', WHITE, 280], ['yolunu kes', NAVY, 240]],
    [['Boğa', WHITE, 370], ['geliyor!', NAVY, 270]],
    [['Kanat tak,', WHITE, 260], ['kalkan aç', YELLOW, 280]],
    [['Tavuğunu', PLUM, 260], ['giydir', WHITE, 370]],
    [['Arkadaşınla', WHITE, 230], ['kapış!', NAVY, 350]],
    [['Gece gündüz', YELLOW, 230], ['düello', WHITE, 350]],
    [['Tacı', YELLOW, 380], ['sen tak!', WHITE, 280]],
  ],
  en: [
    [['Walk, fly,', WHITE, 240], ['BAM!', YELLOW, 430]],
    [['Block them', WHITE, 260], ['with eggs', NAVY, 270]],
    [['Here comes', WHITE, 240], ['the bull!', NAVY, 310]],
    [['Grab wings,', WHITE, 230], ['shields up!', YELLOW, 240]],
    [['Dress up', PLUM, 290], ['your chicken', WHITE, 220]],
    [['Duel', WHITE, 400], ['your friends', NAVY, 230]],
    [['Day or night,', YELLOW, 220], ["it's on!", WHITE, 340]],
    [['Take', WHITE, 330], ['the crown', YELLOW, 280]],
  ],
}
const BUBBLE = { tr: 'Buradan<br>geçiş yok!', en: 'No way<br>through!' }

// Upright frames. device: what is in the picture.
const FRAMES = {
  'app-store/iphone-6.3': { w: 1206, h: 2622, device: 'phone' },
  'app-store/iphone-6.9': { w: 1320, h: 2868, device: 'phone' },
  'app-store/ipad-13': { w: 2064, h: 2752, device: 'tablet' },
  'google-play/telefon': { w: 1080, h: 1920, device: 'phone' },
}
// Google Play wants no added text on large screens, so these are the game alone.
const PLAIN = { 'google-play/tablet': { w: 1440, h: 2560 } }
// safe: x, y, width, height that no device crops. Apple's numbers, for Play our own margin.
const ARTS = {
  'app-store/header': { w: 3840, h: 1646, safe: [1097, 493, 1646, 661] },
  'app-store/search-results': { w: 3840, h: 2560, safe: [836, 765, 2168, 1030] },
  'app-store/header-ve-search-ortak': { w: 5244, h: 2950, safe: [1921, 660, 1402, 962] },
  'google-play/one-cikan-gorsel': { w: 1024, h: 500, safe: [40, 40, 720, 420] },
}
const SCENES = ['hit', 'eggs', 'bull', 'power', 'wardrobe', 'versus', 'night', 'win']
const NAMES = ['mac', 'yumurta', 'boga', 'gucler', 'tavugum', 'vs', 'temalar', 'kazan']
const SCREEN = { phone: [1206, 2622], tablet: [1536, 2048] }
const BOARD = [0, 930, 1206, 850] // the board on the phone's picture: x, y, width, height

const url = (file) => pathToFileURL(file).href
const art = (name) => path.join(__dirname, 'art', name)
const prop = (name) => path.join(temp, 'props', `${name}.png`)
const STYLE = `@font-face{font-family:Baslik;src:url(${url(path.join(app, 'fonts/Baloo2.ttf'))});font-weight:400 800}
  *{margin:0;box-sizing:border-box}body{overflow:hidden;position:relative;font-family:Baslik;font-weight:800}#all{position:absolute;left:0;top:0;transform-origin:0 0}#all *{position:absolute}
  b{font-weight:800;line-height:1;white-space:nowrap;letter-spacing:-.02em;-webkit-text-stroke:.022em currentColor}
  .say{background:#fff;color:${NAVY};line-height:1.02;padding:.4em .62em .36em;border-radius:.76em;filter:drop-shadow(0 .26em .26em #0004);white-space:nowrap}
  #all .say br{position:static}.say::after{content:"";position:absolute;left:1.6em;bottom:-.67em;border:solid transparent;border-width:.76em .65em 0 .1em;border-top-color:#fff}`

function game(script, folder, w, h, scenes) {
  return new Promise((done, fail) => execFile('xvfb-run', ['-a', '-s', '-screen 0 2600x2900x24', 'godot', '--path', app, '--rendering-driver', 'opengl3', '--audio-driver', 'Dummy',
    '--resolution', `${w}x${h}`, '--position', '0,0', '-s', path.join(__dirname, script)],
  { env: { ...process.env, OUT: folder, SCENES: scenes, ORDEK_FRESH: '1' }, maxBuffer: 1e8 },
  (error, text, errors) => (error || /SCRIPT ERROR|no English for/.test(text + errors) || !text.includes('DONE') ? fail(new Error(text + errors)) : done())))
}

async function shoot(w, h) {
  const folder = path.join(temp, `${w}x${h}`)
  if (!fs.existsSync(folder)) {
    fs.mkdirSync(folder + '.new', { recursive: true })
    await Promise.all(['hit,eggs,bull,power,wardrobe', 'versus,win,night,lotus'].map((scenes) => game('shots.gd', folder + '.new', w, h, scenes)))
    fs.renameSync(folder + '.new', folder)
  }
  return folder
}

// The matrix3d that puts a w × h box onto four corners (top left, then clockwise).
function onto(w, h, [[x0, y0], [x1, y1], [x2, y2], [x3, y3]]) {
  const sx = x0 - x1 + x2 - x3, sy = y0 - y1 + y2 - y3
  const dx1 = x1 - x2, dx2 = x3 - x2, dy1 = y1 - y2, dy2 = y3 - y2
  const det = dx1 * dy2 - dx2 * dy1
  const g = (sx * dy2 - dx2 * sy) / det, k = (dx1 * sy - sx * dy1) / det
  return [(x1 - x0 + g * x1) / w, (y1 - y0 + g * y1) / w, 0, g / w, (x3 - x0 + k * x3) / h, (y3 - y0 + k * y3) / h, 0, k / h, 0, 0, 1, 0, x0, y0, 0, 1].join()
}

// Everything below is placed by its centre: x, y, width.
const thing = (name, x, y, width, turn = 0, z = 1) =>
  `<img src="${url(prop(name))}" style="left:${x}px;top:${y}px;width:${width}px;transform:translate(-50%,-50%) rotate(${turn}deg);z-index:${z};filter:drop-shadow(0 ${width * 0.04}px ${width * 0.045}px #0005)">`
const card = (file, x, y, width, turn, round, z) =>
  `<img src="${url(file)}" style="left:${x}px;top:${y}px;width:${width}px;transform:translate(-50%,-50%) rotate(${turn}deg);z-index:${z};border-radius:${round}px;box-shadow:0 45px 80px #0006,0 0 0 12px #fff">`

// Rendered device with a real game screen laid onto its glass.
function device(kind, pose, screen, x, y, width, z = 2) {
  const { size: [sw, sh], corners } = JSON.parse(fs.readFileSync(art(`${kind}_${pose}.json`)))
  const [w, h] = SCREEN[kind]
  const scale = width / sw
  return `<div style="left:${x - width / 2}px;top:${y - (sh * scale) / 2}px;width:${sw}px;height:${sh}px;transform-origin:0 0;transform:scale(${scale});z-index:${z};filter:drop-shadow(0 ${60 / scale}px ${45 / scale}px #0006)">
    <img src="${url(art(`${kind}_${pose}.webp`))}"><img src="${url(screen)}" style="left:0;top:0;width:${w}px;height:${h}px;border-radius:${w * (kind === 'phone' ? 0.119 : 0.04)}px;transform-origin:0 0;transform:matrix3d(${onto(w, h, corners)})"></div>`
}

// Lines under each other from y, centred on x.
function headline(lines, x, y, max, k = 1) {
  return lines.map(([text, colour, size, gap = 0]) => {
    const line = `<b data-max="${max}" style="left:${x}px;top:${y}px;font-size:${size * k}px;color:${colour};z-index:3;translate:-50% 0">${text}</b>`
    y += (size * 0.9 + gap) * k
    return line
  }).join('')
}
const FIT = `document.querySelectorAll('[data-max]').forEach((b) => { const w = b.offsetWidth; if (w > b.dataset.max) { const s = parseFloat(b.style.fontSize), n = s * b.dataset.max / w; b.style.fontSize = n + 'px'; b.style.top = parseFloat(b.style.top) + (s - n) / 2 + 'px' } })`

// Faint eggs around a point, as the background's pattern.
const eggs = (x, y, r) => [1, 1.55].map((k) => `<path transform="translate(${x} ${y}) scale(${r * k})" vector-effect="non-scaling-stroke" d="M0-1.25C.6-1.25 1-.3 1 .25A1 .95 0 0 1-1 .25C-1-.3-.6-1.25 0-1.25Z"/>`).join('')

// All eight frames as one long picture, so things can lie across two frames. W is the width of a frame.
function wall(W, kind, lang, shots, board) {
  const mid = (i) => W * (i + 0.5), seam = (i) => W * i
  const phone = kind === 'phone'
  const wide = (W - 1320) / 2 // room a wider frame has on each side
  const k = phone ? 1 : 1.2, spread = 1 + wide / 660 // small things grow a little and move apart on a wide frame
  const show = (i, pose, dx, y, width, scene = SCENES[i], z = 2) => device(kind, pose, path.join(shots, `${scene}_${lang}.png`), mid(i) + dx * spread, y, width * (phone ? 1 : 1.5), z)
  const put = (name, i, dx, y, width, turn, z) => thing(name, mid(i) + dx * spread, y, width * k, turn, z)
  return PAPER.map((c, i) => /* moved by transform: left is rounded to whole pixels */ `<i style="left:0;top:0;width:${W + 2}px;height:${H}px;background:${c};transform:translateX(${seam(i)}px)"></i>`).join('') +
    `<svg width="${W * 8}" height="${H}" fill="none" stroke="#fff" stroke-width="22" opacity=".18">${[1, 3, 5, 7].map((i) => eggs(seam(i), 1650, 720)).join('')}</svg>` +
    HEADS[lang].map((lines, i) => headline(lines, mid(i), 190, 1150 + wide)).join('') +
    // 1: the duel
    show(0, 'a', 130, 1790, 1000) + put('hero', 0, -170, 2390, 1000, -4, 5) + thing('egg', seam(1) - 60, 2640, 560 * k, 6, 6) +
    // 2: blocking with eggs
    put('bully', 1, 60, 1840, 1080, 3, 3) + `<div class="say" style="left:${mid(1) - 560 * spread}px;top:830px;font-size:104px;transform:rotate(-5deg);z-index:7">${BUBBLE[lang]}</div>` +
    card(board, mid(1) + 20, 2440, 1010 * k, -4, 40, 5) +
    // 3: a boss
    show(2, 'b', 60, 1790, 1010) + put('bull', 2, -230, 2350, 850, -3, 5) + thing('bale', seam(3) - 90, 2650, 560 * k, 5, 6) +
    // 4: powers
    show(3, 'c', 60, 1760, 1010) + put('shield', 3, -390, 2370, 520, -10, 5) + put('wings', 3, 130, 2590, 760, 3, 6) + thing('corn', seam(4) - 90, 2060, 330 * k, 16, 6) +
    // 5: clothes
    show(4, 'a', 20, 1730, 960) + put('viking', 4, -380, 2370, 560, -3, 5) + put('wizard', 4, 340, 2380, 570, 3, 5) +
    // 6: friends
    show(5, 'b', 0, 1690, 930) + put('punk', 5, -370, 2370, 560, -4, 5) + put('pirate', 5, 360, 2380, 570, 4, 5) +
    // 7: themes
    show(6, 'a', -230, 1680, 800) + show(6, 'b', 270, 1980, 800, 'lotus', 3) + put('frog', 6, -330, 2520, 660, -4, 5) +
    // 8: the winner
    show(7, 'c', 20, 1740, 980) + put('champion', 7, -110, 2380, 1000, -2, 5) + thing('crown', seam(8) - 190, 2650, 380 * k, 12, 6)
}

// Wide key art: slogan and chicken inside the safe area, the rest may be cropped.
function poster(w, h, [x, y, sw, sh], lang, shots) {
  const cut = x + sw * 0.5
  const u = Math.min(sh / 960, sw / 2300) // the slogan's scale
  const pw = h * 0.45, left = x - w * 0.02 - pw / 2, right = x + sw + w * 0.02 + pw / 2 // the phones, beside the safe area
  return `<i style="left:0;top:0;width:${w}px;height:${h}px;background:linear-gradient(100deg,${PAPER[0]} ${(cut / w) * 100}%,${PAPER[1]} 0)"></i>
    <svg width="${w}" height="${h}" fill="none" stroke="#fff" stroke-width="${h * 0.008}" opacity=".18">${eggs(cut, h / 2, h * 0.27)}</svg>` +
    headline(HEADS[lang][0], x + sw * 0.25, y + sh / 2 - (lang === 'tr' ? 375 : 330) * u, sw * 0.5, u * 1.12) +
    thing('hero', x + sw * 0.75, y + sh * 0.5, Math.min(sw * 0.49, sh * 1.1), -3, 5) +
    device('phone', 'a', path.join(shots, `hit_${lang}.png`), right, h * 0.58, pw, 3) +
    thing('rival', right + pw * (left > 0 ? -0.42 : 0.3), h * 0.85, h * 0.27, 4, 4) + thing('crown', x + sw * 0.93, h * 0.11, h * 0.19, 10, 4) +
    thing('egg', cut, h * 0.94, h * 0.25, 0, 4) +
    (left > 0 ? device('phone', 'b', path.join(shots, `bull_${lang}.png`), left, h * 0.58, pw, 3) + thing('bull', left + pw * 0.45, h * 0.86, h * 0.33, -3, 4) + thing('wings', x + sw * 0.1, h * 0.11, h * 0.3, -8, 4) : '')
}

// Saves one w × h picture per file, moving right along the body.
async function draw(browser, w, h, scale, body, files) {
  const tab = await browser.newPage({ viewport: { width: w, height: h } })
  const html = path.join(temp, 'page.html')
  fs.writeFileSync(html, `<!doctype html><meta charset="utf-8"><style>${STYLE}body{width:${w}px;height:${h}px}</style><div id="all" style="transform:scale(${scale})">${body}</div>`)
  await tab.goto(url(html))
  await tab.evaluate('document.fonts.ready')
  await tab.evaluate(FIT)
  for (const [i, file] of files.entries()) {
    await tab.evaluate(`all.style.left = -${i * w} + 'px'`)
    fs.mkdirSync(path.dirname(file), { recursive: true })
    await tab.screenshot({ path: file, ...(file.endsWith('jpg') ? { type: 'jpeg', quality: 93 } : {}) })
  }
  await tab.close()
}

async function main() {
  const wanted = (table) => Object.entries(table).filter(([name]) => !only || name.includes(only))
  if (!fs.existsSync(path.join(temp, 'props'))) {
    fs.mkdirSync(path.join(temp, 'props'))
    await game('props.gd', path.join(temp, 'props'), 640, 640, '')
  }
  const browser = await chromium.launch()
  for (const [name, { w, h }] of wanted(PLAIN)) {
    const shots = await shoot(w, h)
    for (const lang of ['tr', 'en'])
      for (const [i, scene] of SCENES.entries())
        await draw(browser, w, h, 1, `<img src="${url(path.join(shots, `${scene}_${lang}.png`))}">`, [path.join(out, name, lang, `${i + 1}-${NAMES[i]}.jpg`)])
  }
  const phone = await shoot(...SCREEN.phone)
  for (const lang of ['tr', 'en']) {
    const board = path.join(temp, `board_${lang}.png`)
    execFileSync('convert', [path.join(phone, `eggs_${lang}.png`), '-crop', `${BOARD[2]}x${BOARD[3]}+${BOARD[0]}+${BOARD[1]}`, '+repage', board])
    for (const [name, { w, h, device: kind }] of wanted(FRAMES))
      await draw(browser, w, h, h / H, wall((w * H) / h, kind, lang, await shoot(...SCREEN[kind]), board),
        NAMES.map((n, i) => path.join(out, name, lang, `${i + 1}-${n}.jpg`)))
    for (const [name, { w, h, safe }] of wanted(ARTS))
      await draw(browser, w, h, 1, poster(w, h, safe, lang, phone), [path.join(out, name, `${lang}.png`)])
  }
  await browser.close()
  if (!process.env.SHOTS) fs.rmSync(temp, { recursive: true })
}
main().catch((e) => { console.error(e); process.exit(1) })
