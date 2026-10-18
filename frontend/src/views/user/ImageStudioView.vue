<template>
  <AppLayout>
    <div class="image-studio-page space-y-6">
      <section class="studio-hero rounded-2xl border border-primary-100 bg-gradient-to-br from-primary-50 via-white to-sky-50 p-6 dark:border-dark-700 dark:from-dark-800 dark:via-dark-900 dark:to-slate-900 sm:p-8">
        <div class="max-w-3xl">
          <div class="mb-3 flex items-center gap-2 text-sm font-medium text-primary-600 dark:text-primary-300">
            <span class="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-primary-600 text-white shadow-sm">*</span>
            {{ t('imageStudio.eyebrow') }}
          </div>
          <h1 class="text-3xl font-bold tracking-tight text-gray-900 dark:text-white sm:text-4xl">{{ t('imageStudio.title') }}</h1>
          <p class="mt-3 max-w-2xl text-sm leading-6 text-gray-600 dark:text-gray-300 sm:text-base">{{ t('imageStudio.description') }}</p>
        </div>
      </section>

      <div class="grid grid-cols-1 gap-6 xl:grid-cols-[minmax(320px,390px)_minmax(0,1fr)]">
        <section class="rounded-2xl border border-gray-200 bg-white p-5 shadow-sm dark:border-dark-700 dark:bg-dark-800">
          <div class="mb-5 flex items-center justify-between">
            <div>
              <h2 class="text-base font-semibold text-gray-900 dark:text-white">{{ t('imageStudio.controls') }}</h2>
              <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ t('imageStudio.controlsHint') }}</p>
            </div>
            <button class="btn btn-secondary px-2" :title="t('common.refresh')" :disabled="loadingKeys" @click="loadKeys">
              <Icon name="refresh" size="sm" :class="loadingKeys ? 'animate-spin' : ''" />
            </button>
          </div>

          <div class="space-y-4">
            <div>
              <label class="input-label" for="image-studio-preset">{{ t('imageStudio.preset') }}</label>
              <select id="image-studio-preset" v-model="selectedPresetId" class="input mt-1 w-full" @change="applyPreset(selectedPresetId)">
                <option value="">{{ t('imageStudio.presetNone') }}</option>
                <option v-for="preset in imagePresets" :key="preset.id" :value="preset.id">{{ preset.label }} · {{ preset.hint }}</option>
              </select>
              <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ t('imageStudio.presetHint') }}</p>
            </div>
            <div class="grid grid-cols-2 gap-1 rounded-lg bg-gray-100 p-1 dark:bg-dark-900" role="tablist" :aria-label="t('imageStudio.mode')">
              <button
                type="button"
                role="tab"
                :aria-selected="generationMode === 'text'"
                class="flex min-h-9 items-center justify-center gap-2 rounded-md px-3 text-sm font-medium transition-colors"
                :class="generationMode === 'text' ? 'bg-white text-gray-900 shadow-sm dark:bg-dark-700 dark:text-white' : 'text-gray-500 hover:text-gray-800 dark:text-gray-400 dark:hover:text-gray-200'"
                @click="setGenerationMode('text')"
              >
                <Icon name="sparkles" size="sm" />
                {{ t('imageStudio.textToImage') }}
              </button>
              <button
                type="button"
                role="tab"
                :aria-selected="generationMode === 'edit'"
                class="flex min-h-9 items-center justify-center gap-2 rounded-md px-3 text-sm font-medium transition-colors"
                :class="generationMode === 'edit' ? 'bg-white text-gray-900 shadow-sm dark:bg-dark-700 dark:text-white' : 'text-gray-500 hover:text-gray-800 dark:text-gray-400 dark:hover:text-gray-200'"
                @click="setGenerationMode('edit')"
              >
                <Icon name="edit" size="sm" />
                {{ t('imageStudio.referenceToImage') }}
              </button>
            </div>

            <div>
              <label class="input-label" for="image-studio-key">{{ t('imageStudio.apiKey') }}</label>
              <select id="image-studio-key" v-model="selectedKeyId" class="input mt-1 w-full" :disabled="loadingKeys || !imageKeys.length">
                <option v-if="loadingKeys" value="">{{ t('imageStudio.loadingKeys') }}</option>
                <option v-else-if="!imageKeys.length" value="">{{ t('imageStudio.noKeys') }}</option>
                <option v-for="key in imageKeys" :key="key.id" :value="String(key.id)">{{ key.name }} · {{ maskKey(key.key) }}</option>
              </select>
            </div>

            <div v-if="generationMode === 'edit'">
              <label class="input-label" for="image-studio-reference">{{ t('imageStudio.referenceImage') }}</label>
              <input
                id="image-studio-reference"
                ref="referenceImageInput"
                class="sr-only"
                type="file"
                accept="image/png,image/jpeg,image/webp"
                @change="selectReferenceImage"
              />
              <div v-if="referenceImagePreview" class="overflow-hidden rounded-lg border border-gray-200 bg-gray-50 dark:border-dark-700 dark:bg-dark-900">
                <div class="relative aspect-[4/3] overflow-hidden bg-gray-100 dark:bg-dark-700">
                  <img :src="referenceImagePreview" :alt="t('imageStudio.referenceImagePreview')" class="h-full w-full object-contain" />
                  <button type="button" class="btn btn-secondary absolute right-2 top-2 h-9 w-9 rounded-full p-0" :title="t('imageStudio.removeReferenceImage')" @click="clearReferenceImage">
                    <Icon name="x" size="sm" />
                  </button>
                </div>
                <div class="flex items-center justify-between gap-3 px-3 py-2 text-xs text-gray-500 dark:text-gray-400">
                  <span class="min-w-0 truncate">{{ referenceImage?.name }}</span>
                  <button type="button" class="shrink-0 font-medium text-primary-600 hover:text-primary-700 dark:text-primary-300 dark:hover:text-primary-200" @click="openReferenceImagePicker">{{ t('imageStudio.replaceReferenceImage') }}</button>
                </div>
              </div>
              <button v-else type="button" class="flex min-h-32 w-full flex-col items-center justify-center rounded-lg border border-dashed border-gray-300 bg-gray-50 px-4 py-5 text-center transition-colors hover:border-primary-400 hover:bg-primary-50/50 dark:border-dark-600 dark:bg-dark-900/50 dark:hover:border-primary-500 dark:hover:bg-primary-900/10" @click="openReferenceImagePicker">
                <Icon name="upload" size="lg" class="mb-2 text-primary-600 dark:text-primary-300" />
                <span class="text-sm font-medium text-gray-800 dark:text-gray-200">{{ t('imageStudio.uploadReferenceImage') }}</span>
                <span class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ t('imageStudio.referenceImageHint') }}</span>
              </button>
            </div>

            <div>
              <label class="input-label" for="image-studio-prompt">{{ generationMode === 'edit' ? t('imageStudio.editPrompt') : t('imageStudio.prompt') }}</label>
              <textarea id="image-studio-prompt" v-model="prompt" class="input mt-1 min-h-32 w-full resize-y" :placeholder="generationMode === 'edit' ? t('imageStudio.editPromptPlaceholder') : t('imageStudio.promptPlaceholder')" maxlength="4000" />
              <div class="mt-1 text-right text-xs text-gray-400">{{ prompt.length }}/4000</div>
            </div>

            <div class="grid grid-cols-2 gap-3">
              <div>
                <label class="input-label" for="image-studio-size">{{ t('imageStudio.size') }}</label>
                <select id="image-studio-size" v-model="size" class="input mt-1 w-full">
                  <option value="auto">{{ t('imageStudio.sizeAuto') }}</option>
                  <option value="1024x1024">1024 × 1024</option>
                  <option value="1536x1024">1536 × 1024</option>
                  <option value="1024x1536">1024 × 1536</option>
                </select>
              </div>
              <div>
                <label class="input-label" for="image-studio-quality">{{ t('imageStudio.quality') }}</label>
                <select id="image-studio-quality" v-model="quality" class="input mt-1 w-full">
                  <option value="auto">{{ t('imageStudio.qualityAuto') }}</option>
                  <option value="low">{{ t('imageStudio.qualityLow') }}</option>
                  <option value="medium">{{ t('imageStudio.qualityMedium') }}</option>
                  <option value="high">{{ t('imageStudio.qualityHigh') }}</option>
                </select>
              </div>
            </div>

            <div>
              <label class="input-label" for="image-studio-count">{{ t('imageStudio.count') }}</label>
              <select id="image-studio-count" v-model.number="count" class="input mt-1 w-full">
                <option :value="1">1</option>
                <option :value="2">2</option>
                <option :value="3">3</option>
                <option :value="4">4</option>
              </select>
            </div>
            <div>
              <label class="input-label" for="image-studio-style">{{ t('imageStudio.style') }}</label>
              <select id="image-studio-style" v-model="selectedStyleId" class="input mt-1 w-full" @change="applyStyle(selectedStyleId)">
                <option value="">{{ t('imageStudio.styleNone') }}</option>
                <option v-for="style in imageStyles" :key="style.id" :value="style.id">{{ style.label }}</option>
              </select>
            </div>

            <p v-if="errorMessage" class="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-600 dark:border-red-900/60 dark:bg-red-950/30 dark:text-red-300">{{ errorMessage }}</p>
            <button class="btn btn-primary w-full justify-center" :disabled="generating || !canGenerate" @click="generateImages">
              <Icon name="sparkles" size="md" class="mr-2" :class="generating ? 'animate-pulse' : ''" />
              {{ generating ? t('imageStudio.generating') : generationMode === 'edit' ? t('imageStudio.editGenerate') : t('imageStudio.generate') }}
            </button>
            <p class="text-xs leading-5 text-gray-500 dark:text-gray-400">{{ t('imageStudio.billingHint') }}</p>
          </div>
        </section>

        <div class="space-y-6">
          <section class="min-h-[400px] rounded-2xl border border-gray-200 bg-gray-50/70 p-5 dark:border-dark-700 dark:bg-dark-900/60 sm:p-6">
            <div class="mb-5 flex items-center justify-between gap-3">
              <div>
                <h2 class="text-base font-semibold text-gray-900 dark:text-white">{{ t('imageStudio.results') }}</h2>
                <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ results.length ? t('imageStudio.resultCount', { count: results.length }) : t('imageStudio.resultsHint') }}</p>
              </div>
              <button v-if="results.length" class="btn btn-secondary px-3 text-xs" @click="clearResults">{{ t('imageStudio.clear') }}</button>
            </div>
            <div v-if="generating" class="grid grid-cols-1 gap-4 sm:grid-cols-2"><div v-for="slot in count" :key="slot" class="aspect-square animate-pulse rounded-xl bg-gray-200 dark:bg-dark-700" /></div>
            <div v-else-if="!results.length" class="flex min-h-[280px] flex-col items-center justify-center rounded-xl border border-dashed border-gray-300 bg-white/70 px-6 text-center dark:border-dark-600 dark:bg-dark-800/50">
              <div class="mb-4 flex h-14 w-14 items-center justify-center rounded-2xl bg-primary-100 text-2xl text-primary-600 dark:bg-primary-900/40 dark:text-primary-300">*</div>
              <p class="font-medium text-gray-800 dark:text-gray-200">{{ t('imageStudio.emptyTitle') }}</p>
              <p class="mt-2 max-w-sm text-sm leading-6 text-gray-500 dark:text-gray-400">{{ t('imageStudio.emptyHint') }}</p>
            </div>
            <div v-else class="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <figure v-for="(image, index) in results" :key="image.id" class="group overflow-hidden rounded-xl border border-gray-200 bg-white shadow-sm dark:border-dark-700 dark:bg-dark-800">
                <button type="button" class="block aspect-square w-full overflow-hidden bg-gray-100 dark:bg-dark-700" @click="openPreview(image.src, t('imageStudio.resultAlt', { index: index + 1 }))"><img :src="image.src" :alt="t('imageStudio.resultAlt', { index: index + 1 })" class="h-full w-full object-cover transition duration-300 group-hover:scale-[1.02]" /></button>
                <figcaption class="space-y-2 p-3"><span class="block truncate text-xs text-gray-500 dark:text-gray-400">{{ image.revisedPrompt || prompt }}</span><div class="flex flex-wrap gap-2"><button class="btn btn-secondary flex-1 px-2 text-xs" type="button" @click="useImageAsReference(image.src)"><Icon name="edit" size="sm" class="mr-1" />{{ t('imageStudio.continueEdit') }}</button><a class="btn btn-secondary shrink-0 px-2" :href="image.src" :download="'image-' + (index + 1) + '.png'" :title="t('imageStudio.download')"><Icon name="download" size="sm" /></a></div></figcaption>
              </figure>
            </div>
          </section>

          <section class="rounded-2xl border border-amber-200 bg-white p-5 shadow-sm dark:border-amber-900/50 dark:bg-dark-800 sm:p-6">
            <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
              <div>
                <h2 class="text-base font-semibold text-gray-900 dark:text-white">{{ t('imageStudio.history') }}</h2>
                <p class="mt-1 text-sm leading-6 text-amber-700 dark:text-amber-300">{{ t('imageStudio.historyHint', { limit: historyLimit }) }}</p>
              </div>
              <button class="btn btn-secondary w-fit px-2" :title="t('common.refresh')" :disabled="historyLoading" @click="loadHistory"><Icon name="refresh" size="sm" :class="historyLoading ? 'animate-spin' : ''" /></button>
            </div>
            <p v-if="historyError" class="mt-4 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-sm text-amber-800 dark:border-amber-900/50 dark:bg-amber-950/30 dark:text-amber-200">{{ historyError }}</p>
            <div v-else-if="historyLoading" class="mt-5 grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-5"><div v-for="slot in historyLimit" :key="slot" class="aspect-square animate-pulse rounded-lg bg-gray-100 dark:bg-dark-700" /></div>
            <p v-else-if="!historyEntries.length" class="mt-5 text-sm text-gray-500 dark:text-gray-400">{{ t('imageStudio.historyEmpty') }}</p>
            <div v-else class="mt-5 space-y-4">
              <article v-for="entry in historyEntries" :key="entry.id" class="rounded-lg border border-gray-200 bg-white p-3 dark:border-dark-700 dark:bg-dark-900">
                <div class="mb-3 flex items-start justify-between gap-3"><p class="min-w-0 truncate text-sm text-gray-600 dark:text-gray-300" :title="entry.prompt">{{ entry.prompt || t('imageStudio.historyUntitled') }}</p><div class="flex shrink-0 items-center gap-2"><button type="button" class="btn btn-secondary px-2 py-1 text-xs" @click="reuseHistoryPrompt(entry)"><Icon name="refresh" size="sm" class="mr-1" />{{ t('imageStudio.useSettings') }}</button><span class="text-xs text-gray-400">{{ entry.images.length }} {{ t('imageStudio.historyImages') }}</span></div></div>
                <div class="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
                  <figure v-for="image in entry.images" :key="image.id" class="overflow-hidden rounded-md border border-gray-200 dark:border-dark-700">
                    <button type="button" class="block aspect-square w-full bg-gray-100 dark:bg-dark-700" :disabled="!image.src" @click="image.src && openPreview(image.src, entry.prompt || t('imageStudio.historyImageAlt'))"><img v-if="image.src" :src="image.src" :alt="entry.prompt || t('imageStudio.historyImageAlt')" class="h-full w-full object-cover" /><div v-else class="flex h-full items-center justify-center px-3 text-center text-xs text-gray-500 dark:text-gray-400">{{ t('imageStudio.historyPreviewError') }}</div></button>
                    <div class="flex gap-2 p-2"><button class="btn btn-secondary min-w-0 flex-1 justify-center px-2 py-1 text-xs" type="button" :disabled="!image.src" @click="image.src && useImageAsReference(image.src)"><Icon name="edit" size="sm" class="mr-1" />{{ t('imageStudio.continueEdit') }}</button><button class="btn btn-secondary min-w-0 flex-1 justify-center px-2 py-1 text-xs" :disabled="isHistoryImageDownloading(entry, image)" :title="isHistoryImageDownloading(entry, image) ? t('imageStudio.historyDownloading') : t('imageStudio.download')" @click="downloadHistoryItem(entry, image)"><Icon :name="isHistoryImageDownloading(entry, image) ? 'refresh' : 'download'" size="sm" class="mr-1" :class="isHistoryImageDownloading(entry, image) ? 'animate-spin' : ''" />{{ isHistoryImageDownloading(entry, image) ? t('imageStudio.historyDownloading') : t('imageStudio.download') }}</button></div>
                  </figure>
                </div>
              </article>
            </div>
          </section>
        </div>
      </div>
    </div>
    <BaseDialog :show="Boolean(previewSource)" :title="previewTitle" width="wide" @close="closePreview">
      <div class="flex max-h-[75vh] items-center justify-center bg-gray-100 p-2 dark:bg-dark-900">
        <img v-if="previewSource" :src="previewSource" :alt="previewTitle" class="max-h-[70vh] max-w-full object-contain" />
      </div>
      <template #footer>
        <a v-if="previewSource" class="btn btn-primary" :href="previewSource" download="generated-image.png"><Icon name="download" size="sm" class="mr-1" />{{ t('imageStudio.download') }}</a>
        <button type="button" class="btn btn-secondary" @click="closePreview">{{ t('common.close') }}</button>
      </template>
    </BaseDialog>
  </AppLayout>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import AppLayout from '@/components/layout/AppLayout.vue'
import Icon from '@/components/icons/Icon.vue'
import BaseDialog from '@/components/common/BaseDialog.vue'
import { apiClient, keysAPI, userAPI, type ImageHistoryImage, type ImageHistoryItem } from '@/api'
import { buildGatewayUrl } from '@/api/client'
import type { ApiKey } from '@/types'
import { imagePresets, imageStyles, readImageDraft, writeImageDraft } from './studioPresets'

type GeneratedImage = { id: string; src: string; revisedPrompt?: string }
type HistoryImage = ImageHistoryImage & { src?: string }
type HistoryEntry = Omit<ImageHistoryItem, 'images'> & { images: HistoryImage[] }

const imageGenerationGroupName = '生图专用-GPT-image2'
type GenerationMode = 'text' | 'edit'
const supportedReferenceImageTypes = new Set(['image/png', 'image/jpeg', 'image/webp'])
const maxReferenceImageBytes = 20 * 1024 * 1024

const { t } = useI18n()
const keys = ref<ApiKey[]>([])
const selectedKeyId = ref('')
const generationMode = ref<GenerationMode>('text')
const prompt = ref('')
const size = ref('auto')
const quality = ref('high')
const count = ref(1)
const selectedPresetId = ref('')
const selectedStyleId = ref('')
const previewSource = ref('')
const previewTitle = ref('')
const referenceImageInput = ref<HTMLInputElement | null>(null)
const referenceImage = ref<File | null>(null)
const referenceImagePreview = ref('')
const loadingKeys = ref(false)
const generating = ref(false)
const errorMessage = ref('')
const results = ref<GeneratedImage[]>([])
const historyEntries = ref<HistoryEntry[]>([])
const historyLoading = ref(false)
const historyError = ref('')
const historyLimit = ref(10)
const downloadingHistoryImageIDs = ref(new Set<string>())
let historyObjectURLs: string[] = []

const imageKeys = computed(() => keys.value.filter((key) => {
  const groupName = key.group?.name?.trim() || ''
  return groupName === imageGenerationGroupName
}))
const selectedKey = computed(() => imageKeys.value.find((key) => String(key.id) === selectedKeyId.value))
const canGenerate = computed(() => Boolean(prompt.value.trim() && selectedKeyId.value && (generationMode.value === 'text' || referenceImage.value)))

function maskKey(value?: string): string { return !value ? '••••••••' : value.length > 12 ? value.slice(0, 5) + '••••' + value.slice(-4) : '••••••••' }
function releaseHistoryObjectURLs() { historyObjectURLs.forEach((url) => URL.revokeObjectURL(url)); historyObjectURLs = [] }
function releaseReferenceImagePreview() { if (referenceImagePreview.value) URL.revokeObjectURL(referenceImagePreview.value); referenceImagePreview.value = '' }
function clearReferenceImage() { releaseReferenceImagePreview(); referenceImage.value = null; if (referenceImageInput.value) referenceImageInput.value.value = '' }
function openReferenceImagePicker() { referenceImageInput.value?.click() }
function selectReferenceImage(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  if (!supportedReferenceImageTypes.has(file.type)) { errorMessage.value = t('imageStudio.referenceImageTypeError'); input.value = ''; return }
  if (file.size > maxReferenceImageBytes) { errorMessage.value = t('imageStudio.referenceImageSizeError'); input.value = ''; return }
  errorMessage.value = ''
  releaseReferenceImagePreview()
  referenceImage.value = file
  referenceImagePreview.value = URL.createObjectURL(file)
}
function setGenerationMode(mode: GenerationMode) { generationMode.value = mode; errorMessage.value = '' }
function applyPreset(presetId: string) {
  const preset = imagePresets.find((item) => item.id === presetId)
  if (!preset) return
  selectedPresetId.value = preset.id
  generationMode.value = preset.mode
  prompt.value = preset.prompt
  clearReferenceImage()
  errorMessage.value = ''
}
function applyStyle(styleId: string) {
  selectedStyleId.value = styleId
  const style = imageStyles.find((item) => item.id === styleId)
  if (!style) return
  const current = prompt.value.trim()
  if (!current) prompt.value = style.suffix
  else if (!current.includes(style.suffix)) prompt.value = current + '，' + style.suffix
}
function openPreview(source: string, title: string) { previewSource.value = source; previewTitle.value = title }
function closePreview() { previewSource.value = ''; previewTitle.value = '' }
async function useImageAsReference(source: string) {
  try {
    const response = await fetch(source)
    if (!response.ok) throw new Error('image fetch failed')
    const blob = await response.blob()
    const type = supportedReferenceImageTypes.has(blob.type) ? blob.type : 'image/png'
    const file = new File([blob], 'generated-reference.png', { type })
    if (file.size > maxReferenceImageBytes) throw new Error('image too large')
    releaseReferenceImagePreview()
    referenceImage.value = file
    referenceImagePreview.value = URL.createObjectURL(file)
    generationMode.value = 'edit'
    errorMessage.value = ''
    window.scrollTo({ top: 0, behavior: 'smooth' })
  } catch (error) {
    console.error('Failed to reuse generated image:', error)
    errorMessage.value = t('imageStudio.reuseImageError')
  }
}
function historyImageKey(entry: HistoryEntry, image: HistoryImage): string { return entry.id + ':' + image.id }
function reuseHistoryPrompt(entry: HistoryEntry) {
  prompt.value = entry.prompt || ''
  generationMode.value = 'text'
  clearReferenceImage()
  errorMessage.value = ''
  window.scrollTo({ top: 0, behavior: 'smooth' })
}
function isHistoryImageDownloading(entry: HistoryEntry, image: HistoryImage): boolean { return downloadingHistoryImageIDs.value.has(historyImageKey(entry, image)) }
function setHistoryImageDownloading(entry: HistoryEntry, image: HistoryImage, downloading: boolean) { const next = new Set(downloadingHistoryImageIDs.value); const key = historyImageKey(entry, image); if (downloading) next.add(key); else next.delete(key); downloadingHistoryImageIDs.value = next }

async function loadKeys() {
  loadingKeys.value = true; errorMessage.value = ''
  try {
    const allKeys: ApiKey[] = []
    let page = 1
    let total = 0
    do {
      const response = await keysAPI.list(page, 100, { status: 'active' })
      allKeys.push(...(response.items || []))
      total = response.total || 0
      page += 1
      if (!response.items?.length) break
    } while (allKeys.length < total)
    keys.value = allKeys
    if (!selectedKeyId.value && imageKeys.value.length) selectedKeyId.value = String(imageKeys.value[0].id)
    if (selectedKeyId.value && !imageKeys.value.some((key) => String(key.id) === selectedKeyId.value)) selectedKeyId.value = imageKeys.value.length ? String(imageKeys.value[0].id) : ''
  }
  catch (error) { console.error('Failed to load image studio API keys:', error); errorMessage.value = t('imageStudio.loadKeysError') }
  finally { loadingKeys.value = false }
}

function decodeImage(item: { b64_json?: string; url?: string; revised_prompt?: string }, index: number): GeneratedImage | null { if (item.url) return { id: String(Date.now()) + '-' + index, src: item.url, revisedPrompt: item.revised_prompt }; if (item.b64_json) return { id: String(Date.now()) + '-' + index, src: 'data:image/png;base64,' + item.b64_json, revisedPrompt: item.revised_prompt }; return null }
function blobToDataURL(blob: Blob): Promise<string> { return new Promise((resolve, reject) => { const reader = new FileReader(); reader.onerror = () => reject(reader.error || new Error('Unable to read generated image')); reader.onload = () => typeof reader.result === 'string' ? resolve(reader.result) : reject(new Error('Unable to read generated image')); reader.readAsDataURL(blob) }) }
async function imageSourceToDataURL(source: string): Promise<string> { if (source.startsWith('data:image/')) return source; const response = await fetch(source); if (!response.ok) throw new Error('Unable to save this generated image'); const blob = await response.blob(); if (!blob.type.startsWith('image/')) throw new Error('Generated response did not contain an image'); return blobToDataURL(blob) }

async function loadHistory() {
  historyLoading.value = true; historyError.value = ''; releaseHistoryObjectURLs()
  try {
    const history = await userAPI.getImageHistory(); historyLimit.value = history.limit || 10
    historyEntries.value = await Promise.all(history.items.map(async (entry): Promise<HistoryEntry> => ({ ...entry, images: await Promise.all(entry.images.map(async (image): Promise<HistoryImage> => { try { const { data } = await apiClient.get<Blob>('/user/image-history/' + entry.id + '/' + image.id, { responseType: 'blob' }); const src = URL.createObjectURL(data); historyObjectURLs.push(src); return { ...image, src } } catch (error) { console.warn('Failed to load image history preview:', entry.id, image.id, error); return { ...image } } })) })))
  } catch (error) { console.error('Failed to load image history:', error); historyError.value = t('imageStudio.historyLoadError') }
  finally { historyLoading.value = false }
}

async function persistGeneratedImages(images: GeneratedImage[]) { const uploads = await Promise.all(images.map(async (image) => ({ data_url: await imageSourceToDataURL(image.src) }))); await userAPI.saveImageHistory(images[0]?.revisedPrompt || prompt.value.trim(), uploads); await loadHistory() }
function filenameExtension(mimeType: string): string { return mimeType === 'image/jpeg' ? '.jpg' : mimeType === 'image/webp' ? '.webp' : '.png' }
async function downloadHistoryItem(entry: HistoryEntry, image: HistoryImage) {
  if (isHistoryImageDownloading(entry, image)) return
  setHistoryImageDownloading(entry, image, true)
  try {
    const { data } = await apiClient.get<Blob>('/user/image-history/' + entry.id + '/' + image.id, { responseType: 'blob' })
    const url = URL.createObjectURL(data)
    const anchor = document.createElement('a')
    anchor.href = url
    anchor.download = 'generated-' + entry.id + '-' + image.id + filenameExtension(image.mime_type)
    document.body.appendChild(anchor)
    anchor.click()
    anchor.remove()
    window.setTimeout(() => URL.revokeObjectURL(url), 60_000)
  } catch (error) {
    console.error('Failed to download image history item:', error)
    historyError.value = t('imageStudio.historyDownloadError')
  } finally {
    setHistoryImageDownloading(entry, image, false)
  }
}

async function generateImages() {
  const apiKey = selectedKey.value?.key
  if (!apiKey || !prompt.value.trim() || (generationMode.value === 'edit' && !referenceImage.value)) return
  generating.value = true; errorMessage.value = ''; results.value = []
  writeImageDraft({ prompt: prompt.value.trim(), mode: generationMode.value, size: size.value, quality: quality.value, count: count.value, styleId: selectedStyleId.value })
  try {
    // Leave the model unset so the gateway follows the admin-configured image
    // model priority (for example gpt-image-2.5 first, then gpt-image-2).
    const requestBody: Record<string, unknown> = { prompt: prompt.value.trim(), quality: quality.value, n: count.value, output_format: 'png' }
    if (size.value !== 'auto') requestBody.size = size.value

    const isEdit = generationMode.value === 'edit'
    const response = isEdit
      ? await fetch(buildGatewayUrl('/v1/images/edits'), {
          method: 'POST',
          headers: { Authorization: 'Bearer ' + apiKey },
          body: createImageEditFormData(requestBody, referenceImage.value as File)
        })
      : await fetch(buildGatewayUrl('/v1/images/generations'), {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + apiKey },
          body: JSON.stringify(requestBody)
        })
    const payload = await response.json().catch(() => ({}))
    if (!response.ok) throw new Error(payload?.error?.message || payload?.message || 'HTTP ' + response.status)
    const generated = (payload.data || []).map(decodeImage).filter(Boolean) as GeneratedImage[]
    if (!generated.length) throw new Error(t('imageStudio.emptyResponse'))
    results.value = generated
    try { await persistGeneratedImages(generated) } catch (saveError) { console.error('Failed to save generated images to history:', saveError); historyError.value = t('imageStudio.historySaveError') }
  }
  catch (error) { console.error('Image generation failed:', error); errorMessage.value = error instanceof Error ? error.message : t('imageStudio.generateError') }
  finally { generating.value = false }
}

function createImageEditFormData(requestBody: Record<string, unknown>, image: File): FormData {
  const formData = new FormData()
  formData.append('image', image, image.name)
  Object.entries(requestBody).forEach(([key, value]) => formData.append(key, String(value)))
  return formData
}

function clearResults() { results.value = [] }
onMounted(() => {
  const draft = readImageDraft()
  if (typeof draft.prompt === 'string') prompt.value = draft.prompt
  if (draft.mode === 'text' || draft.mode === 'edit') generationMode.value = draft.mode
  if (typeof draft.size === 'string') size.value = draft.size
  if (typeof draft.quality === 'string') quality.value = draft.quality
  if (typeof draft.count === 'number' && draft.count >= 1 && draft.count <= 4) count.value = draft.count
  if (typeof draft.styleId === 'string') selectedStyleId.value = draft.styleId
  loadKeys(); loadHistory()
})
onBeforeUnmount(() => { releaseHistoryObjectURLs(); releaseReferenceImagePreview() })
</script>
