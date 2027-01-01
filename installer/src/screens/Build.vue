<script setup lang="ts">
import { computed, nextTick, ref, watch } from 'vue'
import Gate from '../components/Gate.vue'
import Icon from '../components/Icon.vue'
import { build, nowSteps, setup, span, stop } from '../setup'
import * as shell from '../shell'

const list = ref<HTMLOListElement | null>(null)
const lights = computed(() => Math.min(7, Math.floor(setup.share * 7 + 0.001)))
const done = computed(() => setup.steps.filter((s) => s.state === 'done').length)
/** Between two steps nothing runs for a moment: the words of the last one stay. */
const last = ref('')
watch(() => nowSteps.value[0]?.title, (t) => { if (t) last.value = t })
const stopped = computed(() => !setup.working)
const head = computed(() => (setup.problem ? 'The build stopped' : stopped.value ? 'Stopped' : setup.working === 'stopping' ? 'Stopping' : nowSteps.value[0]?.title ?? (last.value || 'Getting ready')))
watch(() => nowSteps.value[0]?.name, async () => {
  await nextTick()
  const c = list.value
  const e = c?.querySelector<HTMLElement>('.now')
  if (c && e) c.scrollTo({ top: e.offsetTop - c.clientHeight / 2 + 20, behavior: 'smooth' })
})
</script>

<template>
  <section>
    <Gate class="ring" :lights="lights" :dialling="setup.working === 'build'">
      <strong class="share">{{ Math.floor(setup.share * 100) }}<small>%</small></strong>
      <span v-if="setup.left !== null && !stopped" class="left">{{ setup.left < 30 ? 'a little longer' : `about ${span(setup.left)} left` }}</span>
    </Gate>
    <div class="panel side">
      <p class="eyebrow">{{ stopped ? 'Waiting for you' : 'Step 4 of 4, building' }}</p>
      <h2>{{ head }}</h2>
      <div class="bar" role="progressbar" aria-label="Building" :aria-valuenow="Math.floor(setup.share * 100)" aria-valuemin="0" aria-valuemax="100"><i :style="{ width: `${setup.share * 100}%` }" /></div>
      <p v-if="setup.problem" class="bad" role="alert"><Icon name="warn" /> {{ setup.problem }}</p>
      <p v-if="setup.again" class="note" role="status">Trying again in {{ setup.again }} seconds.</p>
      <p v-else-if="setup.note && !setup.problem" class="note" role="status">{{ setup.note }}</p>
      <p v-else-if="stopped && !setup.problem" class="note">What is finished stays. It goes on from there.</p>
      <p v-else-if="!stopped" class="note">You can use the computer meanwhile. It stays awake until this is done.</p>
      <ol ref="list" class="steps">
        <li v-for="s in setup.steps" :key="s.name" :class="s.state">
          <span class="mark"><Icon v-if="s.state === 'done'" name="check" /><Icon v-else-if="s.state === 'failed'" name="cross" /><span v-else-if="s.state === 'now' && !stopped" class="spin" /></span>{{ s.title }}
        </li>
      </ol>
      <div class="row">
        <span v-if="setup.steps.length" class="count left" :class="{ stopped }">{{ done }} of {{ setup.steps.length }} done</span>
        <template v-if="stopped">
          <button v-if="setup.problem" type="button" class="btn" @click="shell.show(setup.home!.path, true)"><Icon name="folder" /> Logs</button>
          <button type="button" class="btn" @click="setup.problem = ''; setup.again = 0; setup.screen = 'quality'">Back</button>
          <button type="button" class="btn primary" @click="build()"><Icon name="play" /> {{ setup.problem ? 'Try again' : 'Go on' }}</button>
        </template>
        <button v-else type="button" class="btn" :disabled="setup.working === 'stopping'" @click="stop"><span v-if="setup.working === 'stopping'" class="spin" /><Icon v-else name="stop" /> Stop</button>
      </div>
    </div>
  </section>
</template>

<style scoped>
section { display: grid; grid-template-columns: minmax(0, 1fr) minmax(360px, 430px); gap: clamp(24px, 5vw, 72px); align-items: center; width: 100%; max-width: 1240px; justify-self: center; }
.ring { width: min(100%, 62vh, 560px); justify-self: center; }
.share { font-size: clamp(54px, 9vh, 92px); font-weight: 800; letter-spacing: -.05em; line-height: 1; font-variant-numeric: tabular-nums; text-shadow: 0 0 40px rgba(108, 184, 255, .7); }
.share small { font-size: .42em; font-weight: 600; color: var(--muted); letter-spacing: 0; }
.left { margin-top: 8px; color: #d5deea; }
.side { display: grid; gap: 14px; padding: 24px; }
.side h2 { font-size: 23px; line-height: 1.2; letter-spacing: -.02em; min-height: 2.4em; display: flex; align-items: center; }
.note { font-size: 14px; color: var(--muted); }
.steps { position: relative; display: grid; gap: 2px; max-height: 26vh; margin: 0; padding: 0; overflow: auto; list-style: none; font-size: 14px; mask-image: linear-gradient(transparent, #000 14px, #000 calc(100% - 14px), transparent); padding-block: 12px; }
.steps li { display: flex; gap: 10px; padding: 4px 0; color: var(--muted-2); }
.steps li.done { color: var(--muted); }
.steps li.now { color: var(--text); font-weight: 600; }
.steps li.failed { color: var(--red); }
.mark { display: grid; place-items: center; width: 18px; height: 21px; flex: none; }
.mark:empty::before { content: ''; width: 5px; height: 5px; border-radius: 50%; background: currentColor; opacity: .6; }
.done .mark { color: var(--green); }
.mark svg { width: 15px; height: 15px; }
.count.stopped { flex-basis: 100%; }
.count { font-size: 13px; color: var(--muted-2); }
</style>
