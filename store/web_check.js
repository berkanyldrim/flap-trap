// Plays rounds on the website's board, to the end: node store/web_check.js http://localhost:8080/
const { chromium } = require('playwright')
;(async () => {
  const browser = await chromium.launch()
  const page = await browser.newPage({ reducedMotion: 'reduce' })
  const broken = []
  page.on('pageerror', (e) => broken.push(e.message))
  page.on('console', (m) => m.type() === 'error' && broken.push(m.text()))
  await page.goto(process.argv[2])
  const ends = {}
  for (let i = 0; i < 30; i++) {
    const words = await page.evaluate(async () => {
      for (let n = 0; n < 40 && again.hidden; n++) {
        const [me, bot] = round.pos, open = free(me, round.gone), shown = board.querySelectorAll('.cell')
        if (!shown.length || shown.length !== open.length || round.gone.has(me) || round.gone.has(bot)) throw new Error('wrong marks: ' + JSON.stringify(round.pos))
        const best = [...shown][open.indexOf(choose({ gone: round.gone, pos: [bot, me] }))]
        ;(n % 3 ? best : any([...shown])).click()
        for (let t = 0; t < 200 && busy && again.hidden; t++) await new Promise((r) => setTimeout(r, 5))
      }
      const said = say.textContent
      again.click()
      return said
    })
    ends[words] = (ends[words] || 0) + 1
  }
  console.log(ends)
  await browser.close()
  if (broken.length || Object.keys(ends).some((w) => !/raunt|Rövanş/.test(w))) throw new Error('FAILED ' + broken)
})().catch((e) => { console.error(e); process.exit(1) })
