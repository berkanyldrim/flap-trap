// A round of "Yürü ya da Uç" against a bot, on the picture of the farm.
// The rules are those of internal/duel, without bosses and powers.
const SIZE = 6, CELLS = 36
const row = (c) => Math.floor(c / SIZE), col = (c) => c % SIZE
const gap = (a, b) => [Math.abs(col(a) - col(b)), Math.abs(row(a) - row(b))]
const REACH = Array.from({ length: CELLS }, (_, a) => Array.from({ length: CELLS }, (_, b) => b).filter((b) => {
  const [x, y] = gap(a, b)
  return Math.max(x, y) === 1 || (x * y === 0 && x + y === 3)
}))
const any = (list) => list[Math.floor(Math.random() * list.length)]
const free = (at, gone) => REACH[at].filter((c) => !gone.has(c))

// Four bales, two of them opposite the other two, and two chickens opposite each other.
function deal() {
  for (;;) {
    const a = any([...Array(CELLS).keys()]), b = any([...Array(CELLS).keys()]), me = any([...Array(CELLS).keys()])
    const bales = new Set([a, b, 35 - a, 35 - b])
    if (bales.size === 4 && REACH.every((r) => r.filter((c) => !bales.has(c)).length > 2) && !bales.has(me) && row(me) > 2 && !REACH[me].includes(35 - me))
      return { bales, gone: new Set(bales), pos: [me, 35 - me], turn: 0 }
  }
}

// The bot looks at its move and at the answer to it.
function choose({ gone, pos: [me, bot] }) {
  const moves = free(bot, gone)
  if (moves.includes(me)) return me
  const left = new Set(gone).add(bot)
  let best = -Infinity, pick = []
  for (const to of moves) {
    const answers = free(me, left)
    const worth = answers.includes(to) ? -1000 : answers.length ? Math.min(...answers.map((c) => free(to, new Set(left).add(me)).length - free(c, new Set(left).add(me)).length)) : 1000
    if (worth > best) { best = worth; pick = [] }
    if (worth === best) pick.push(to)
  }
  return any(pick)
}

const board = document.getElementById('board'), say = document.getElementById('say'), again = document.getElementById('again')
const narrow = matchMedia('(max-width:900px)'), still = matchMedia('(prefers-reduced-motion:reduce)')
let round, birds, busy, eggs = 0

// The four corners of a tile in % of the picture, its middle and its width.
function tile(c) {
  const all = CORNERS[narrow.matches ? 'tall' : 'wide'], i = row(c) * 7 + col(c)
  const at = [i, i + 1, i + 8, i + 7].map((k) => all[k].map((v) => v / 10))
  const x = at.reduce((s, p) => s + p[0], 0) / 4, y = at.reduce((s, p) => s + p[1], 0) / 4
  return { at, x, y, w: (at[1][0] - at[0][0] + at[2][0] - at[3][0]) / 2 }
}

const place = (c) => { const { x, y, w } = tile(c); return { left: x + '%', top: y + '%', width: w * 2.4 + '%' } }

function add(kind, c) {
  const it = document.createElement('div')
  it.className = 'thing ' + kind
  it.append(document.createElement('i'))
  it.cell = c
  Object.assign(it.style, place(c), { zIndex: row(c) * 2 + 2 })
  board.append(it)
  return it
}

// Which of the eight pictures looks from a to b; 0 looks at the player.
function turn(bird, a, b, fly) {
  const n = Math.round(Math.atan2(Math.sign(col(b) - col(a)), Math.sign(row(b) - row(a))) / (Math.PI / 4)) & 7
  bird.firstChild.style.backgroundPosition = `${(n / 7) * 100}% ${fly ? 100 : 0}%`
}

const spot = (c) => `${row(c) + 1}. sıra ${col(c) + 1}. kare`

function mark() {
  const [me, bot] = round.pos
  for (const c of free(me, round.gone)) {
    const b = document.createElement('button'), { at, x, y, w } = tile(c)
    const hit = c === bot, fly = Math.max(...gap(me, c)) === 3
    b.type = 'button'
    b.className = 'cell' + (hit ? ' hit' : fly ? ' fly' : '')
    b.setAttribute('aria-label', hit ? 'Rakibin tepesine kon' : `${fly ? 'Uç' : 'Yürü'}: ${spot(c)}`)
    const xs = at.map((p) => p[0]), ys = at.map((p) => p[1])
    const box = { l: Math.min(...xs), t: ys[0], w: Math.max(...xs) - Math.min(...xs), h: ys[2] - ys[0] }
    if (hit) { box.t -= box.h * 1.3; box.h *= 2.3 } // its body can be tapped too
    else b.style.clipPath = `polygon(${at.map((p) => [x + (p[0] - x) * .9, y + (p[1] - y) * .88]).map((p) => `${((p[0] - box.l) / box.w) * 100}% ${((p[1] - box.t) / box.h) * 100}%`)})`
    Object.assign(b.style, { left: box.l + '%', top: box.t + '%', width: box.w + '%', height: box.h + '%', zIndex: hit ? 50 : 1 })
    const icon = new Image()
    icon.src = `/site/${hit ? 'hit' : fly ? 'wing' : 'foot'}.svg`
    icon.alt = ''
    b.append(icon)
    b.onclick = () => go(c)
    board.append(b)
  }
}

const unmark = () => board.querySelectorAll('.cell').forEach((b) => b.remove())

async function move(seat, to) {
  const from = round.pos[seat], bird = birds[seat], fly = Math.max(...gap(from, to)) === 3
  turn(bird, from, to, fly)
  const egg = add('egg', from)
  const time = still.matches ? 0 : fly ? 620 : 340
  egg.firstChild.animate([{ transform: 'scale(0)' }, { transform: 'scale(1)' }], { duration: time && 260, easing: 'ease-out' })
  bird.style.zIndex = Math.max(row(from), row(to)) * 2 + 3
  const height = fly ? '-38%' : '-13%'
  bird.firstChild.animate([{ transform: 'none', easing: 'ease-out' }, { transform: `translateY(${height})`, easing: 'ease-in' }, { transform: 'none' }], time)
  await bird.animate([place(from), place(to)], { duration: time, easing: 'ease-in-out' }).finished
  Object.assign(bird.style, place(to))
  bird.cell = to
  bird.style.zIndex = row(to) * 2 + 3
  turn(bird, from, to, false)
  round.gone.add(from)
  round.pos[seat] = to
}

function end(winner, words, hit) {
  if (hit) {
    const boom = document.createElement('div'), { x, y } = tile(round.pos[0])
    boom.className = 'boom'
    boom.textContent = 'GÜM!'
    Object.assign(boom.style, { left: Math.min(x, narrow.matches ? 66 : 80) + '%', top: y - 21 + '%' })
    board.append(boom)
    if (narrow.matches && x < 34) boom.style.left = '34%'
    if (!still.matches) boom.animate([{ scale: .2 }, { scale: 1.2 }, { scale: 1 }], { duration: 300 })
    const side = winner ? -1 : 1
    birds[1 - winner].animate([{ transform: 'translate(-50%,-71%)' }, { transform: `translate(${-50 + side * 160}%,-190%) rotate(${side * 300}deg)`, opacity: 0 }], { duration: still.matches ? 0 : 700, easing: 'ease-out', fill: 'forwards' })
  }
  say.textContent = words
  again.hidden = false
}

async function go(to) {
  if (busy) return
  busy = true
  const keys = board.contains(document.activeElement) && document.activeElement.matches(':focus-visible')
  unmark()
  const mine = round
  await move(0, to)
  if (to === round.pos[1]) return end(0, 'Tepesine kondun, raunt senin!', true)
  if (!free(round.pos[1], round.gone).length) return end(0, 'Rakibinin gidecek karesi kalmadı, raunt senin!')
  await new Promise((r) => setTimeout(r, still.matches ? 0 : 380))
  const answer = choose(round)
  await move(1, answer)
  if (answer === mine.pos[0]) return end(1, 'Rakip tepene kondu. Rövanş?', true)
  const open = free(mine.pos[0], mine.gone)
  if (!open.length) return end(1, 'Gidecek karen kalmadı. Rövanş?')
  say.textContent = open.includes(answer) ? 'Rakip menzilinde. Dokun, tepesine kon!' : eggs++ < 2 ? 'Kalktığın karede yumurta kaldı. Oraya artık kimse basamaz.' : 'Sıra sende.'
  busy = false
  mark()
  if (keys) board.querySelector('.cell').focus()
}

function start() {
  board.replaceChildren()
  round = deal()
  for (const c of round.bales) add('bale', c)
  birds = ['red', 'blue'].map((k, i) => add('bird ' + k, round.pos[i]))
  turn(birds[0], ...round.pos)
  turn(birds[1], 0, SIZE)
  busy = false
  again.hidden = true
  mark()
}

again.onclick = () => {
  say.textContent = 'Mavi kareye yürü ya da sarı kareye uç.'
  start()
  board.querySelector('.cell').focus({ preventScroll: true })
}
narrow.onchange = () => { // the other picture has its tiles elsewhere
  board.querySelectorAll('.thing').forEach((it) => Object.assign(it.style, place(it.cell)))
  if (!busy) { unmark(); mark() }
}
start()
