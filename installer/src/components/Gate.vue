<script setup lang="ts">
/**
 * The gate, drawn from nothing like the game's icon (tools/icon.py): it dials while the game is built, one light for each seventh of the work,
 * and opens at the end. The ring and the lights are drawn once and only turned; the water is a small picture made large.
 */
import { onBeforeUnmount, onMounted, ref } from 'vue'

const props = defineProps<{ /** 0 to 7 */ lights: number; dialling?: boolean; open?: boolean }>()
const canvas = ref<HTMLCanvasElement | null>(null)
const still = matchMedia('(prefers-reduced-motion: reduce)').matches
const SIGNS = 39
/** The seven that light, in the order they do; the two at the bottom stay dark, as with every seven signs. */
const ORDER = [1, 2, 3, 6, 7, 8, 0]
let frame = 0
let watcher: ResizeObserver | null = null

function layer(size: number, draw: (g: CanvasRenderingContext2D) => void): HTMLCanvasElement {
  const c = document.createElement('canvas')
  c.width = c.height = size
  const g = c.getContext('2d')!
  g.translate(size / 2, size / 2)
  g.scale(size / 2, size / 2)
  draw(g)
  return c
}

/** The same numbers each time. */
function dice(seed: number): () => number {
  let s = seed
  return () => (s = (s * 16807) % 2147483647) / 2147483647
}

function band(g: CanvasRenderingContext2D, lo: number, hi: number, dark: string, light: string): void {
  const fill = g.createLinearGradient(-0.7, -0.7, 0.7, 0.7)
  fill.addColorStop(0, light)
  fill.addColorStop(0.55, dark)
  fill.addColorStop(1, '#0d131d')
  g.beginPath()
  g.arc(0, 0, hi, 0, Math.PI * 2)
  g.arc(0, 0, lo, 0, Math.PI * 2, true)
  g.fillStyle = fill
  g.fill()
  g.lineWidth = 0.006
  for (const [r, c] of [[hi - 0.004, 'rgba(190,215,240,.35)'], [lo + 0.004, 'rgba(0,0,0,.6)']] as const) {
    g.strokeStyle = c
    g.beginPath()
    g.arc(0, 0, r, 0, Math.PI * 2)
    g.stroke()
  }
}

const outer = (size: number) => layer(size, (g) => {
  band(g, 0.845, 0.965, '#3a4453', '#7d8a9c')
  const r = dice(11)
  for (let i = 0; i < 90; i++) {
    const a = (i / 90) * Math.PI * 2
    g.strokeStyle = `rgba(8,12,20,${0.25 + r() * 0.3})`
    g.lineWidth = 0.004
    g.beginPath()
    g.moveTo(Math.cos(a) * 0.875, Math.sin(a) * 0.875)
    g.lineTo(Math.cos(a) * (0.91 + r() * 0.035), Math.sin(a) * (0.91 + r() * 0.035))
    g.stroke()
  }
  band(g, 0.665, 0.695, '#2f3846', '#8593a6')
})

/** Signs of our own: a few stars with lines between them. */
const inner = (size: number) => layer(size, (g) => {
  band(g, 0.695, 0.845, '#252d3a', '#566375')
  const r = dice(4711)
  for (let i = 0; i < SIGNS; i++) {
    g.save()
    g.rotate((i / SIGNS) * Math.PI * 2)
    g.strokeStyle = 'rgba(8,12,20,.85)'
    g.lineWidth = 0.006
    g.beginPath()
    g.moveTo(0, -0.7)
    g.lineTo(0, -0.84)
    g.stroke()
    g.rotate(Math.PI / SIGNS)
    const stars = Array.from({ length: 3 + Math.floor(r() * 3) }, () => [(r() - 0.5) * 0.075, -0.77 + (r() - 0.5) * 0.085])
    g.strokeStyle = g.fillStyle = 'rgba(200,218,238,.62)'
    g.lineWidth = 0.007
    g.lineJoin = 'round'
    g.beginPath()
    stars.forEach(([x, y], n) => (n ? g.lineTo(x, y) : g.moveTo(x, y)))
    g.stroke()
    for (const [x, y] of stars) {
      g.beginPath()
      g.arc(x, y, 0.0085, 0, 7)
      g.fill()
    }
    g.restore()
  }
})

function chevron(g: CanvasRenderingContext2D, on: number): void {
  const shape = (k: number) => {
    g.beginPath()
    g.moveTo(-0.085 * k, -0.985)
    g.lineTo(0.085 * k, -0.985)
    g.lineTo(0.05 * k, -0.83 + (1 - k) * -0.03)
    g.lineTo(-0.05 * k, -0.83 + (1 - k) * -0.03)
    g.closePath()
  }
  shape(1)
  g.fillStyle = '#4b5564'
  g.fill()
  g.strokeStyle = '#0a0f18'
  g.lineWidth = 0.01
  g.stroke()
  if (on > 0.01) {
    g.shadowColor = `rgba(255,140,30,${on})`
    g.shadowBlur = 26 * on
  }
  shape(0.66)
  const fill = g.createLinearGradient(0, -0.98, 0, -0.83)
  const mix = (a: number, b: number) => Math.round(a + (b - a) * on)
  fill.addColorStop(0, `rgb(${mix(74, 255)},${mix(44, 190)},${mix(30, 84)})`)
  fill.addColorStop(1, `rgb(${mix(44, 255)},${mix(26, 106)},${mix(20, 14)})`)
  g.fillStyle = fill
  g.fill()
  g.shadowBlur = 0
}

const POOL = 132
function water(g: CanvasRenderingContext2D, image: ImageData, t: number, burst: number): void {
  const d = image.data
  for (let y = 0, i = 0; y < POOL; y++) {
    for (let x = 0; x < POOL; x++, i += 4) {
      const u = (x / POOL) * 2 - 1
      const v = (y / POOL) * 2 - 1
      const r = Math.sqrt(u * u + v * v)
      const bend = Math.sin(u * 5.1 + t * 0.9) * 0.5 + Math.sin(v * 6.3 - t * 0.7) * 0.5 + Math.sin((u + v) * 9 + t * 1.3) * 0.3
      const wave = 0.5 + 0.5 * Math.sin(r * 21 - t * 2.1 + bend * 1.8)
      const fleck = Math.max(0, Math.sin(u * 17 + bend * 3 + t) * Math.sin(v * 15 - bend * 3 - t * 0.8)) ** 3
      const glow = Math.exp(-((r / 0.5) ** 2)) * (0.8 + burst)
      d[i] = 8 + 120 * glow + 34 * wave + 110 * fleck + 200 * burst
      d[i + 1] = 58 + 140 * glow + 62 * wave + 120 * fleck + 190 * burst
      d[i + 2] = 118 + 130 * glow + 66 * wave + 110 * fleck + 140 * burst
      d[i + 3] = 255
    }
  }
  g.putImageData(image, 0, 0)
}

onMounted(() => {
  const c = canvas.value!
  const g = c.getContext('2d')!
  const pool = document.createElement('canvas')
  pool.width = pool.height = POOL
  const pg = pool.getContext('2d')!
  const image = pg.createImageData(POOL, POOL)
  let size = 0
  let ring: HTMLCanvasElement
  let signs: HTMLCanvasElement
  const lit = ORDER.map(() => 0)
  let [angle, last, since, opened] = [0, 0, 0, -1]
  const fit = () => {
    const n = Math.round(Math.min(c.clientWidth, c.clientHeight) * Math.min(devicePixelRatio || 1, 2))
    if (!n || n === size) return
    size = c.width = c.height = n
    ring = outer(n)
    signs = inner(n)
    last = 0
  }
  const draw = (now: number) => {
    frame = requestAnimationFrame(draw)
    if (!size || now - last < 31) return
    const dt = last ? Math.min((now - last) / 1000, 0.1) : 0
    last = now
    since += dt
    // The ring runs, slows down at a sign, waits, and runs the other way.
    if (props.dialling && !still) {
      const beat = since % 9
      const speed = beat < 7 ? Math.sin((beat / 7) * Math.PI) : 0
      angle += speed * dt * 0.62 * (Math.floor(since / 9) % 2 ? -1 : 1)
    }
    if (props.open && opened < 0) opened = since
    if (!props.open) opened = -1
    ORDER.forEach((_, n) => {
      const to = n < props.lights ? 1 : 0
      lit[n] += (to - lit[n]) * Math.min(1, dt * 4)
    })
    g.setTransform(1, 0, 0, 1, 0, 0)
    g.clearRect(0, 0, size, size)
    g.translate(size / 2, size / 2)
    const k = size / 2
    const age = opened < 0 ? -1 : since - opened
    if (age >= 0) {
      const burst = still ? 0 : Math.max(0, 1 - age / 1.4) ** 2
      water(pg, image, still ? 1 : since, burst)
      g.save()
      g.beginPath()
      g.arc(0, 0, 0.675 * k, 0, 7)
      g.clip()
      g.imageSmoothingQuality = 'high'
      g.drawImage(pool, -0.69 * k, -0.69 * k, 1.38 * k, 1.38 * k)
      const edge = g.createRadialGradient(0, 0, 0.4 * k, 0, 0, 0.68 * k)
      edge.addColorStop(0, 'rgba(0,10,40,0)')
      edge.addColorStop(1, 'rgba(0,10,40,.62)')
      g.fillStyle = edge
      g.fillRect(-k, -k, 2 * k, 2 * k)
      g.restore()
    }
    g.drawImage(ring, -k, -k)
    g.save()
    g.rotate(angle)
    g.drawImage(signs, -k, -k)
    g.restore()
    for (let i = 0; i < 9; i++) {
      g.save()
      g.scale(k, k)
      g.rotate((i / 9) * Math.PI * 2)
      const n = ORDER.indexOf(i)
      chevron(g, n < 0 ? 0 : lit[n])
      g.restore()
    }
    if (age >= 0 && age < 1.6 && !still) {
      const out = 0.2 + 0.85 * Math.sin(Math.min(1, age / 1.1) * Math.PI * 0.5)
      const glow = g.createRadialGradient(0, 0, 0, 0, 0, out * k)
      const a = Math.max(0, 1 - age / 1.6)
      glow.addColorStop(0, `rgba(240,252,255,${a})`)
      glow.addColorStop(0.55, `rgba(130,205,255,${a * 0.7})`)
      glow.addColorStop(1, 'rgba(60,140,255,0)')
      g.fillStyle = glow
      g.fillRect(-k, -k, 2 * k, 2 * k)
    }
  }
  watcher = new ResizeObserver(fit)
  watcher.observe(c)
  fit()
  frame = requestAnimationFrame(draw)
})
onBeforeUnmount(() => {
  cancelAnimationFrame(frame)
  watcher?.disconnect()
})
</script>

<template>
  <div class="gate" :class="{ open: props.open }">
    <canvas ref="canvas" aria-hidden="true" />
    <div class="middle"><slot /></div>
  </div>
</template>

<style scoped>
.gate { position: relative; aspect-ratio: 1; }
.gate::before {
  content: ''; position: absolute; inset: 6%; border-radius: 50%;
  background: radial-gradient(closest-side, rgba(20, 60, 110, .42), rgba(5, 10, 20, .8) 78%);
}
.gate.open::after {
  content: ''; position: absolute; inset: -9%; z-index: -1; border-radius: 50%;
  background: radial-gradient(closest-side, rgba(70, 160, 255, .42), transparent); animation: breathe 4s ease-in-out infinite alternate;
}
@keyframes breathe { from { opacity: .65; } to { opacity: 1; } }
canvas { position: absolute; inset: 0; width: 100%; height: 100%; filter: drop-shadow(0 18px 40px rgba(0, 0, 0, .6)); }
.middle { position: absolute; inset: 18%; display: grid; place-content: center; text-align: center; }
@media (prefers-reduced-motion: reduce) { .gate.open::after { animation: none; } }
</style>
