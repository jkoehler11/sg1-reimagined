<script setup lang="ts">
import { computed } from 'vue'
import Icon from '../components/Icon.vue'
import { isThere, LEVELS, setup, span, sum } from '../setup'
import { MISSIONS } from '../missions'
import type { Level } from '../shell'

const ABOUT: Record<Level, { name: string; text: string }> = {
  quick: { name: 'Quick', text: 'Textures are only enlarged. Softer from near, for playing soon.' },
  high: { name: 'High', text: 'An AI model on your graphics card paints every texture finer.' },
  full: { name: 'Full', text: 'High, and whatever you see close up in 4K. Best left to run overnight.' },
}
const cost = computed(() => setup.costs[setup.level])
const all = MISSIONS.map((m) => m.number)
const cannot = (l: Level) => setup.costs[l]?.seconds === null
</script>

<template>
  <section>
    <div class="head">
      <p class="eyebrow">Step 2 of 4</p>
      <h2>How fine should the textures be?</h2>
      <p>The times are measured on this computer. Next you choose the missions; fewer of them are ready sooner.</p>
    </div>
    <div class="levels" role="radiogroup" aria-label="Textures">
      <button
        v-for="l in LEVELS" :key="l" type="button" role="radio" class="panel level" :aria-checked="setup.level === l" :disabled="cannot(l)"
        @click="setup.level = l"
      >
        <span class="view" :style="{ backgroundImage: `url(/shots/level-${l}.jpg)` }"><b v-if="l === 'high'">Suggested</b></span>
        <span class="words">
          <strong>{{ ABOUT[l].name }}<i><Icon v-if="setup.level === l" name="check" /></i></strong>
          <span class="about">{{ ABOUT[l].text }}</span>
          <span v-if="cannot(l)" class="fact warn"><Icon name="warn" /> Needs a graphics card with Vulkan</span>
          <span v-else-if="isThere(l) && !Object.keys(setup.costs[l]!.missions).length" class="fact"><Icon name="check" /> Is there already</span>
          <template v-else-if="setup.costs[l]">
            <span class="fact time"><Icon name="clock" /> about {{ span(sum(l, all)!.seconds!) }} for all missions</span>
            <span class="fact"><Icon name="disk" /> {{ sum(l, all)!.gb }} GB, {{ sum(l, all)!.peak }} GB while it builds</span>
          </template>
          <span v-else-if="setup.measuring" class="fact"><span class="spin" /> Measuring this computer</span>
        </span>
      </button>
    </div>
    <label class="check"><input v-model="setup.keep" type="checkbox" /> Keep source pictures for faster updates (4 to 18 GB more)</label>
    <p v-if="setup.problem" class="bad" role="alert"><Icon name="warn" /> {{ setup.problem }}</p>
    <div class="row end">
      <button type="button" class="btn ghost left" :disabled="setup.measuring" @click="setup.screen = 'folders'"><Icon name="back" /> Back</button>
      <button type="button" class="btn primary big" :disabled="setup.measuring || !cost || cannot(setup.level)" @click="setup.screen = 'missions'">Choose missions <Icon name="next" /></button>
    </div>
  </section>
</template>

<style scoped>
section { width: 100%; max-width: 1080px; justify-self: center; }
.levels { display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px; margin-bottom: 18px; }
.level { display: flex; flex-direction: column; padding: 0; overflow: hidden; text-align: left; cursor: pointer; transition: border-color .2s, transform .2s, box-shadow .2s; }
.level:hover:not(:disabled) { transform: translateY(-3px); border-color: var(--line-strong); }
.level[aria-checked='true'] { border-color: var(--cyan); box-shadow: 0 0 0 1px var(--cyan), 0 14px 50px rgba(52, 242, 232, .16); }
.level:disabled { opacity: .5; cursor: default; }
.level:focus-visible { border-radius: 14px; }
.view { position: relative; height: clamp(120px, 22vh, 210px); background: var(--panel-3) center / cover; }
.view b { position: absolute; top: 12px; left: 12px; padding: 3px 11px; border-radius: 99px; font-size: 12px; background: var(--cyan); color: var(--on-accent); }
.words { display: grid; gap: 8px; padding: 16px 18px 18px; }
.words strong { display: flex; justify-content: space-between; align-items: center; font-size: 19px; }
.words strong i { display: grid; place-items: center; width: 24px; height: 24px; border-radius: 50%; border: 2px solid var(--line-strong); }
.level[aria-checked='true'] i { border-color: var(--cyan); background: var(--cyan); color: var(--on-accent); }
.words strong svg { width: 14px; height: 14px; stroke-width: 3.5; }
.words { grid-template-rows: auto auto minmax(24px, auto) 20px; }
.about { min-height: 3em; color: var(--muted); font-size: 14px; }
.fact { display: flex; gap: 8px; align-items: center; font-size: 13px; color: var(--muted); }
.fact svg { width: 16px; height: 16px; color: var(--cyan); }
.fact.time { font-size: 15px; font-weight: 650; color: var(--text); }
.fact.warn svg { color: var(--amber); }
.bad { margin-top: 12px; }
</style>
