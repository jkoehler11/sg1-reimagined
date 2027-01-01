<script setup lang="ts">
import { computed } from 'vue'
import Icon from '../components/Icon.vue'
import { MISSIONS, START } from '../missions'
import { build, setup, span, sum } from '../setup'

const all = MISSIONS.map((m) => m.number)
const cost = computed(() => sum(setup.level, setup.chosen))
const parts = computed(() => setup.costs[setup.level]?.missions ?? {})
const there = (n: number) => setup.have.includes(n)
const every = computed(() => setup.chosen.length === all.length)
const nothing = computed(() => (cost.value?.seconds ?? 99) < 1)
// build.py counts what is there already; the first time, this is all of it. An older build needs less, so this only warns then.
const tight = computed(() => (cost.value && setup.home && !setup.home.level && setup.home.free < cost.value.peak + 2 ? Math.ceil(cost.value.peak + 2) : 0))
function toggle(n: number): void {
  if (!there(n)) setup.chosen = setup.chosen.includes(n) ? setup.chosen.filter((x) => x !== n) : [...setup.chosen, n]
}
</script>

<template>
  <section>
    <div class="head">
      <p class="eyebrow">Step 3 of 4</p>
      <h2>Which missions do you want?</h2>
      <p>The start of the story is always built, because the others need its people and places. You can add the others here whenever you like.</p>
    </div>
    <p class="start"><b>Always there</b><span v-for="s in START" :key="s"><Icon name="check" /> {{ s }}</span></p>
    <div class="missions" role="group" aria-label="Missions">
      <button
        v-for="m in MISSIONS" :key="m.number" type="button" role="checkbox" class="mission" :aria-checked="setup.chosen.includes(m.number)" :disabled="there(m.number)" :title="m.text"
        @click="toggle(m.number)"
      >
        <i>{{ m.number }}</i>
        <span><strong>{{ m.name }}</strong><small>{{ there(m.number) ? 'Is there already' : parts[m.number] ? `+ ${span(parts[m.number].seconds)}` : 'Built together with the rest' }}</small></span>
        <em><Icon v-if="setup.chosen.includes(m.number)" name="check" /></em>
      </button>
    </div>
    <p v-if="tight" class="bad" role="alert"><Icon name="warn" /> This needs {{ tight }} GB of free space, and {{ Math.floor(setup.home!.free) }} GB are free.</p>
    <p v-if="setup.problem" class="bad" role="alert"><Icon name="warn" /> {{ setup.problem }}</p>
    <div class="row end">
      <button type="button" class="btn ghost" @click="setup.screen = 'quality'"><Icon name="back" /> Back</button>
      <button type="button" class="btn ghost left" @click="setup.chosen = every ? [...setup.have] : [...all]">{{ every ? 'Only the start' : 'All missions' }}</button>
      <p v-if="cost && cost.seconds !== null && !nothing" class="cost" aria-live="polite"><b>about {{ span(cost.seconds) }}</b><small>{{ cost.gb }} GB, {{ cost.peak }} GB while it builds</small></p>
      <button type="button" class="btn primary big" :disabled="!cost || tight > 0" @click="build()">{{ nothing ? 'Finish' : 'Build the game' }} <Icon name="next" /></button>
    </div>
  </section>
</template>

<style scoped>
section { width: 100%; max-width: 1080px; justify-self: center; padding: 10px 0; }
.start { display: flex; flex-wrap: wrap; gap: 6px 18px; margin-bottom: 14px; font-size: 13px; color: var(--muted); }
.start b { color: var(--text); }
.start span { display: flex; align-items: center; gap: 6px; }
.start svg { width: 14px; height: 14px; color: var(--cyan); }
.missions { display: grid; grid-template-columns: repeat(auto-fill, minmax(238px, 1fr)); gap: 9px; margin-bottom: 14px; }
.mission {
  display: flex; align-items: center; gap: 12px; padding: 9px 12px; border: 1px solid var(--line); border-radius: 12px; background: var(--panel); text-align: left; cursor: pointer;
  transition: border-color .15s, background .15s;
}
.mission:hover:not(:disabled) { border-color: var(--line-strong); }
.mission[aria-checked='true'] { border-color: color-mix(in srgb, var(--cyan) 55%, transparent); background: rgba(20, 52, 66, .72); }
.mission:disabled { cursor: default; }
.mission > i { width: 26px; flex: none; font: 700 19px var(--mono); font-style: normal; text-align: right; color: var(--muted-2); }
.mission[aria-checked='true'] > i { color: var(--cyan); }
.mission > span { flex: 1; min-width: 0; display: grid; }
.mission strong { font-size: 14px; font-weight: 650; line-height: 1.3; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.mission small, .cost small { font-size: 12px; color: var(--muted); }
.mission em { display: grid; place-items: center; width: 20px; height: 20px; flex: none; border-radius: 6px; border: 2px solid var(--line-strong); }
.mission[aria-checked='true'] em { border-color: var(--cyan); background: var(--cyan); color: var(--on-accent); }
.mission em svg { width: 12px; height: 12px; stroke-width: 3.5; }
.cost { display: grid; text-align: right; line-height: 1.35; }
.cost b { font-size: 18px; }
.bad { margin-top: 12px; }
</style>
