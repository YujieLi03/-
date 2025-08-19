<template>
  <div class="container">
    <h1>数织游戏 - Vue Nonogram</h1>
    <div class="toolbar">
      <label>
        尺寸：
        <select v-model.number="selectedSize" @change="newRandom">
          <option v-for="s in sizes" :key="s" :value="s">{{ s }}x{{ s }}</option>
        </select>
      </label>
      <span>计时：{{ elapsedText }}</span>
      <button @click="newRandom">新题目</button>
      <button @click="reset">重置</button>
      <button class="primary" @click="autoCheck">检查</button>
      <span class="status" v-if="message">{{ message }}</span>
    </div>

    <div class="board-center">
      <div class="game-board">
      <!-- 顶部提示 -->
      <div class="top-hints">
        <div class="empty-corner" :style="{ height: topHeightPx + 'px', width: rowHintWidthPx + 'px' }"></div>
        <div v-for="(hints, c) in topHints" :key="'col-'+c" class="col-hint" :style="{ height: topHeightPx + 'px' }">
          <div v-for="(hint, i) in hints" :key="'th-'+c+'-'+i" class="hint-number">{{ hint }}</div>
        </div>
      </div>

      <!-- 主要游戏区域 -->
      <div v-for="(row, r) in size" :key="'row-'+r" class="game-row">
        <!-- 左侧提示 -->
        <div class="row-hint" :style="{ width: rowHintWidthPx + 'px' }">
          <span v-for="(hint, i) in leftHints[r]" :key="'rh-'+r+'-'+i" class="hint-number">{{ hint }}</span>
        </div>
        
        <!-- 游戏格子 -->
        <div 
          v-for="(col, c) in size" 
          :key="'cell-'+r+'-'+c"
          class="cell"
          :class="getCellClass(r, c)"
          @mousedown="startPaint($event, r, c)"
          @mouseenter="dragPaint(r, c)"
          @mouseup="stopPaint"
          @dblclick.prevent.stop="onDblClick(r, c)"
          @contextmenu.prevent
        >
          <span v-if="board[r] && board[r][c] === 2" class="x-mark">✕</span>
        </div>
      </div>
      </div>
    </div>

    <p class="instructions">左击涂黑，右击打叉；按住并拖动可连续标记；双击取消。</p>

    <div class="rules">
      <h2>游戏规则</h2>
      <ol>
        <li>每一行与每一列左/上方的数字，表示该行/列需要涂黑的连续方块组数及长度。</li>
        <li>同一行（或列）中相邻的两组黑块之间，至少有一个空白格隔开。</li>
        <li>根据提示推理，涂黑或打叉，直到所有行列都满足提示条件即完成。</li>
        <li>支持鼠标操作：左击涂黑、右击打叉、拖动可连续标记、双击单格可取消。</li>
      </ol>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'

type CellState = 0 | 1 | 2 // 0=空,1=黑,2=X

const sizes = [5, 10, 15]
const selectedSize = ref<number>(5)
const size = computed(() => selectedSize.value)
const board = reactive<CellState[][]>([])
const answer = ref<number[][]>([])
const message = ref('')
const rowMismatch = reactive<boolean[]>([])
const colMismatch = reactive<boolean[]>([])

// 计时器
const elapsed = ref(0)
let timerId: number | null = null
const elapsedText = computed(() => {
  const s = elapsed.value % 60
  const m = Math.floor(elapsed.value / 60) % 60
  const h = Math.floor(elapsed.value / 3600)
  const pad = (n: number) => String(n).padStart(2, '0')
  return h > 0 ? `${h}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`
})
function startTimer() {
  if (timerId) clearInterval(timerId)
  elapsed.value = 0
  timerId = window.setInterval(() => { elapsed.value++ }, 1000)
}
function stopTimer() {
  if (timerId) { clearInterval(timerId); timerId = null }
}

// 创建空棋盘
function createEmptyBoard(n: number): CellState[][] {
  return Array.from({ length: n }, () => Array.from({ length: n }, () => 0 as CellState))
}

// 生成随机谜题
function generateRandomMatrix(n: number): number[][] {
  // 控制黑格密度（不同尺寸适当调整）
  const density = n === 5 ? 0.45 : n === 10 ? 0.42 : 0.38
  const matrix: number[][] = Array.from({ length: n }, () => Array.from({ length: n }, () => 0))
  for (let r = 0; r < n; r++) {
    for (let c = 0; c < n; c++) {
      matrix[r][c] = Math.random() < density ? 1 : 0
    }
  }
  return matrix
}

function newRandom() {
  const n = size.value
  answer.value = generateRandomMatrix(n)
  reset()
  startTimer()
}

// 重置棋盘
function reset() {
  board.splice(0, board.length, ...createEmptyBoard(size.value))
  message.value = ''
  rowMismatch.splice(0, rowMismatch.length)
  colMismatch.splice(0, colMismatch.length)
}

// 生成提示数字
function buildHints(matrix: number[][]) {
  const n = matrix.length
  const left: number[][] = []
  const top: number[][] = []
  
  // 行提示
  for (let r = 0; r < n; r++) {
    const row = matrix[r]
    const groups: number[] = []
    let count = 0
    for (let c = 0; c < n; c++) {
      if (row[c] === 1) {
        count++
      } else if (count > 0) {
        groups.push(count)
        count = 0
      }
    }
    if (count > 0) groups.push(count)
    left.push(groups.length ? groups : [0])
  }
  
  // 列提示
  for (let c = 0; c < n; c++) {
    const groups: number[] = []
    let count = 0
    for (let r = 0; r < n; r++) {
      if (matrix[r][c] === 1) {
        count++
      } else if (count > 0) {
        groups.push(count)
        count = 0
      }
    }
    if (count > 0) groups.push(count)
    top.push(groups.length ? groups : [0])
  }
  
  return { left, top }
}

const topHints = computed(() => buildHints(answer.value).top)
const leftHints = computed(() => buildHints(answer.value).left)

// 根据提示长度动态设置顶栏高度和左栏宽度
const maxTopLen = computed(() => Math.max(1, ...topHints.value.map(a => a.length)))
const maxLeftLen = computed(() => Math.max(1, ...leftHints.value.map(a => a.length)))
const topHeightPx = computed(() => maxTopLen.value * 16 + 8) // 每行16px，外加内边距
const rowHintWidthPx = computed(() => maxLeftLen.value * 18 + 20) // 每个数字约18px，另加边距

// 绘制状态
const painting = reactive({ active: false, mode: 1 as CellState })

function startPaint(ev: MouseEvent, r: number, c: number) {
  painting.active = true
  painting.mode = ev.button === 2 ? 2 : 1
  setCell(r, c, painting.mode)
}

function dragPaint(r: number, c: number) {
  if (!painting.active) return
  setCell(r, c, painting.mode)
}

function stopPaint() {
  painting.active = false
}

function setCell(r: number, c: number, state: CellState) {
  if (board[r] && board[r][c] !== undefined) {
    board[r][c] = state
  }
}

function getCellClass(r: number, c: number) {
  const state = board[r]?.[c] || 0
  return {
    'cell-black': state === 1,
    'cell-x': state === 2,
    'cell-row-mismatch': !!rowMismatch[r],
    'cell-col-mismatch': !!colMismatch[c]
  }
}

function onDblClick(r: number, c: number) {
  if (board[r]?.[c] !== undefined) {
    board[r][c] = 0
  }
  painting.active = false
}

// 检查完成
function autoCheck() {
  const n = size.value
  // 构造玩家矩阵
  const player: number[][] = Array.from({ length: n }, (_, r) =>
    Array.from({ length: n }, (_, c) => (board[r]?.[c] === 1 ? 1 : 0))
  )

  // 依据提示进行校验（而非与唯一答案逐格比对）
  const playerHints = buildHints(player)
  const ansHints = buildHints(answer.value)

  // 重置高亮
  rowMismatch.splice(0, rowMismatch.length, ...Array.from({ length: n }, () => false))
  colMismatch.splice(0, colMismatch.length, ...Array.from({ length: n }, () => false))

  const equalArr = (a: number[], b: number[]) => a.length === b.length && a.every((v, i) => v === b[i])

  let ok = true
  for (let r = 0; r < n; r++) {
    if (!equalArr(playerHints.left[r], ansHints.left[r])) { rowMismatch[r] = true; ok = false }
  }
  for (let c = 0; c < n; c++) {
    if (!equalArr(playerHints.top[c], ansHints.top[c])) { colMismatch[c] = true; ok = false }
  }

  if (!ok) {
    message.value = '还未完成，加油！(高亮行/列不匹配)'
    return
  }

  message.value = '太棒了，全部正确！🎉'
  stopTimer()
}

onMounted(() => {
  newRandom()
  // 防止拖动时选中文本
  window.addEventListener('mouseup', stopPaint)
  document.addEventListener('selectstart', (e) => e.preventDefault())
})
</script>

<style scoped>
.container {
  --cell-size: 40px; /* 放大单元格尺寸 */
  max-width: 980px;
  margin: 0 auto;
  padding: 20px 20px 40px;
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
}

h1 {
  text-align: center;
  color: #333;
  margin-bottom: 20px;
}

.toolbar {
  display: flex;
  gap: 15px;
  align-items: center;
  flex-wrap: wrap;
  margin-bottom: 20px;
  padding: 15px;
  background: #f5f5f5;
  border-radius: 8px;
}

.toolbar select, .toolbar button {
  padding: 8px 12px;
  border: 1px solid #ddd;
  border-radius: 4px;
  background: white;
  cursor: pointer;
}

.toolbar button.primary {
  background: #007bff;
  color: white;
  border-color: #007bff;
}

.toolbar button:hover {
  background: #e9ecef;
}

.toolbar button.primary:hover {
  background: #0056b3;
}

.status {
  font-weight: bold;
  color: #28a745;
}

.board-center {
  display: flex;
  justify-content: center;
  margin-bottom: 12px;
}

.game-board {
  display: inline-block;
  border: 2px solid #333;
  background: white;
  user-select: none;
}

.top-hints {
  display: flex;
  border-bottom: 1px solid #333;
}

.empty-corner {
  width: 80px;
  height: 60px;
  border-right: 1px solid #333;
  background: #f8f9fa;
}

.col-hint {
  width: var(--cell-size);
  height: 60px;
  border-right: 1px solid #ccc;
  display: flex;
  flex-direction: column;
  justify-content: flex-end;
  align-items: center;
  padding: 2px;
  background: #f8f9fa;
}

.game-row {
  display: flex;
  border-bottom: 1px solid #ccc;
}

.row-hint {
  width: 80px;
  height: var(--cell-size);
  border-right: 1px solid #333;
  display: flex;
  align-items: center;
  justify-content: flex-end;
  padding: 0 5px;
  gap: 3px;
  background: #f8f9fa;
}

.hint-number {
  font-size: 12px;
  font-weight: bold;
  color: #666;
  min-height: 14px;
  line-height: 14px;
}

.cell {
  width: var(--cell-size);
  height: var(--cell-size);
  border-right: 1px solid #ccc;
  border-bottom: 1px solid #ccc;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  position: relative;
}

.cell:hover {
  background: #e9ecef;
}

.cell-black {
  background: #333 !important;
}

.cell-x {
  background: #fff;
}

.cell-row-mismatch { outline: 2px solid rgba(220, 53, 69, .35); }
.cell-col-mismatch { box-shadow: inset 0 0 0 2px rgba(255, 193, 7, .35); }

.x-mark {
  color: #dc3545;
  font-size: 18px;
  font-weight: bold;
}

.instructions {
  margin-top: 20px;
  padding: 10px;
  background: #e7f3ff;
  border-radius: 4px;
  color: #0066cc;
}

.rules {
  margin-top: 14px;
  padding: 12px 14px;
  background: #f8f9fa;
  border: 1px solid #e5e7eb;
  border-radius: 6px;
  color: #444;
}
.rules h2 {
  margin: 0 0 8px 0;
  font-size: 16px;
  color: #333;
}
.rules ol {
  margin: 0;
  padding-left: 18px;
}
.rules li { line-height: 1.7; }
</style>