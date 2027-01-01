<script setup lang="ts">
/** The game's pictures behind everything: each drifts slowly and gives way to the next. Dust floats before them. */
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { at, SHOTS } from '../shots'

const props = defineProps<{ /** 0 to 1: how dark it is, for the screens with much to read. */ dim: number }>()
const emit = defineEmits<{ shot: [index: number] }>()
const EVERY = 11000
const now = ref(0)
const still = matchMedia('(prefers-reduced-motion: reduce)').matches
const dust = ref<HTMLCanvasElement | null>(null)
let turn = 0
let frame = 0

function next(): void {
  const n = (now.value + 1) % SHOTS.length
  const image = new Image()
  image.src = at(SHOTS[n].file)
  // Shown only when it is read, or the change would begin with nothing.
  image.decode().catch(() => {}).then(() => { now.value = n })
}
watch(now, (n) => emit('shot', n))

function float(): void {
  const c = dust.value
  const g = c?.getContext('2d')
  if (!c || !g || still) return
  const motes = Array.from({ length: 70 }, () => ({ x: Math.random(), y: Math.random(), z: 0.25 + Math.random() * 0.75, p: Math.random() * 7 }))
  let last = 0
  const draw = (t: number) => {
    frame = requestAnimationFrame(draw)
    if (t - last < 33) return
    last = t
    if (c.width !== c.clientWidth || c.height !== c.clientHeight) [c.width, c.height] = [c.clientWidth, c.clientHeight]
    g.clearRect(0, 0, c.width, c.height)
    for (const m of motes) {
      const x = (((m.x + t * 0.000006 * m.z) % 1) * 1.1 - 0.05) * c.width
      const y = (((m.y - t * 0.000009 * m.z) % 1) + 1) % 1 * c.height
      g.globalAlpha = (0.12 + 0.4 * m.z) * (0.6 + 0.4 * Math.sin(t * 0.0011 + m.p))
      g.fillStyle = '#bfe6ff'
      g.beginPath()
      g.arc(x, y, m.z * 1.5, 0, 7)
      g.fill()
    }
  }
  frame = requestAnimationFrame(draw)
}

onMounted(() => {
  turn = window.setInterval(() => { if (!document.hidden) next() }, EVERY)
  float()
})
onBeforeUnmount(() => {
  clearInterval(turn)
  cancelAnimationFrame(frame)
})
defineExpose({ go: (n: number) => { now.value = n } })
</script>

<template>
  <div class="backdrop" aria-hidden="true">
    <TransitionGroup name="fade">
      <div v-for="(shot, n) in SHOTS" v-show="n === now" :key="shot.file" class="shot" :class="{ still, back: n % 2 }" :style="{ backgroundImage: n === now || n === (now + SHOTS.length - 1) % SHOTS.length ? `url(${at(shot.file)})` : undefined }" />
    </TransitionGroup>
    <div class="shade" :style="{ opacity: 0.78 + 0.22 * props.dim }" />
    <div class="flat" :style="{ opacity: 0.72 * props.dim }" />
    <canvas ref="dust" />
  </div>
</template>

<style scoped>
.backdrop, .backdrop > *, .shot { position: absolute; inset: 0; }
.backdrop { overflow: hidden; background: var(--bg-soft); }
.shot { background-size: cover; background-position: center; animation: drift 24s ease-out both; will-change: transform; }
.shot.back { animation-name: drift-back; }
.shot.still { animation: none; }
canvas { width: 100%; height: 100%; }
.shade {
  background:
    linear-gradient(90deg, rgba(5, 10, 20, .94) 0%, rgba(5, 10, 20, .62) 38%, rgba(5, 10, 20, .08) 72%),
    linear-gradient(0deg, rgba(5, 10, 20, .92) 0%, transparent 38%, transparent 78%, rgba(5, 10, 20, .7) 100%);
  transition: opacity .8s;
}
.flat { background: var(--bg-soft); transition: opacity .8s; }
@keyframes drift { from { transform: scale(1.02); } to { transform: scale(1.12) translate(-1.4%, -1%); } }
@keyframes drift-back { from { transform: scale(1.12) translate(1.4%, 0); } to { transform: scale(1.03); } }
.fade-enter-active, .fade-leave-active { transition: opacity 1.8s ease; }
.fade-enter-from, .fade-leave-to { opacity: 0; }
</style>
