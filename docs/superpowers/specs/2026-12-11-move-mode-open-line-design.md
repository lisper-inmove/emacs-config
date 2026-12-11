# move mode 的 `o` / `O`（开新行并打字）设计

日期：2026-12-11
状态：已与用户确认（2026-12-11），已实施（计划 `docs/superpowers/plans/2026-12-11-move-mode-open-line.md`）
延伸：`docs/superpowers/specs/2026-12-03-move-mode-design.md`（本设计不改动它已确认的任何取舍）

## 意图与为什么

move mode 目前有 8 个纯移动键，移动到位之后要写东西，只能先按 `i` 退出、再靠 Emacs 的
换行与缩进。vim 用户在 normal 态习惯的是 `o`：一行在下面摊开、光标停在可写位置、直接打字。
本次给 move mode 补上这个键（以及对称的 `O`），让「移动到某处 → 开一行写」成为一次按键。

## 目标

1. move mode ON 时按 `o`：在**当前逻辑行下方**开一行，光标落在新行的缩进处，然后 move mode
   关闭（= vim 进 insert 的对应物），可以直接打字。
2. move mode ON 时按 `O`：在**当前逻辑行上方**开一行，其余同上。
3. 缩进取法：**抄当前行的前导空白**（vim 的 `autoindent`），原样复制空白字符本身。

## 非目标

- operator / visual / search / `d` `c` `x` / 寄存器 —— 仍然不做（move mode 的立身之本不变）。
- mode OFF 时的 `o` / `O`：照旧打出字母 `o` / `O`，行为零改动。
- 不加 `ESC o` 入口、不占用第 9 个 Meta 格：`o` 只在 mode ON 时有意义。
- 不改现有 8 个 motion 的语义、不改豁免表、不改那 8 个永久让位的 Meta 组合。

## 反目标（什么算失败）

- `o` 之后还得再按一次 `i` 才能打字（那就退化成了「开一行」工具，不是 vim 的 `o`）。
- 在代码 buffer 里 `o` 把行首空白弄成模式自己不认的样子，或把**上一行**的缩进改坏。
- 在 dired / treemacs / magit / minibuffer / isearch / corfu 补全里 `o` 被劫走。

## 约束（继承 move-mode spec 的硬约束）

- 不新增任何第三方包；只改 `plugins/move.org`（tangle 产物 `plugins/move.el` 自动跟上，`init.el` 不动）。
- keymap 仍挂 `emulation-mode-map-alists` 末尾；派发规则仍是「原绑定是真实命令就让路」。
- 现有键表一律不动：`i` 仍是退出键、`C-q` 仍是逃生口、数字仍是 prefix argument。

## 方案：三条路里选了哪条

| 方案 | 内容 | 取舍 |
|---|---|---|
| A | 开新行 + 退出 mode；缩进交给 major mode（`newline-and-indent`，实测 c-mode 会把新行缩到 4 空格） | 代码模式里最"正确"，但 org / 纯文本里它不加缩进，跟 vim 手感差得最远 |
| B | 开新行但**留在** move mode | 与 vim 的 `o` 语义相反，每次多一步 `i`；否掉 |
| **C（已选）** | 开新行 + 退出 mode；缩进 = **抄当前行的前导空白**（`autoindent`） | 手感与 vim 一致、跨 mode 行为可预测；代价是代码模式里不跟着模式的缩进规则走 |

**C 的已知代价（明说）**：在 c-mode 里，光标停在 `}` 行按 `o`，新行会抄到 `}` 的缩进而不是模式想要的更深一级 —— vim 的 `autoindent` 也正是这样，所以这是忠实而非缺陷；要模式感知缩进时按 `RET` 或走 mode 自己的缩进即可。

## 怎么做（已定的部分）

### 语义

| 键 | 行为 |
|---|---|
| `o` | 当前逻辑行末尾插入换行 → 新行写入当前行的前导空白 → point 落在空白之后 → `my-move-mode 0` |
| `O` | 当前逻辑行行首插入「前导空白 + 换行」（原行整体下移、原行缩进不变）→ point 落在新行空白之后 → `my-move-mode 0` |
| 计数 | 照 vim normal `o` 的文档语义，**当行号用**：无 prefix arg → 当前行；`5o` → 先把光标放到第 5 行（保留列），再在其下开一行；`5O` 同理在其上。`C-u o` = 第 4 行。负数或 0 按 1 处理 |
| 空行 / 全空白行 | 抄该行前导空白（全空行 → 新行无缩进），与 vim `autoindent` 一致 |
| 文件末行无末尾换行 | 照 vim：`o` 补上换行符，新行出现在文件末尾 |
| 只读 buffer | 交给 Emacs 自己报 "Buffer is read-only"，不吞错 |

### 派发层改动

`my-move--decision` 增加一类判定（`'open`）：在「原绑定是 `self-insert-command` 或 nil、且非豁免」
这条分支里，`o` → 下方开新行、`O` → 上方开新行；判定表其余不变。`my-move--dispatch` 对 `'open`
走 `call-interactively`（不走现有 motion 那条「统一传计数」的通路，因为这里的计数是行号不是次数；
`my-move-jump-matching` 已经是忽略计数的先例）。

motion 层不动 —— 新命令与 8 个 motion 分开放，保持 motion 层「纯移动」。

### 豁免

沿用现有 `my-move--exempt-p`：minibuffer / isearch / corfu（`completion-in-region-mode`）/
treemacs / magit / dired / helm / ibuffer / special-mode / help-mode 里 `o` `O` 交回原绑定。
实测确认过 `o` `O` 在 fundamental / text / org / c / python / rust / sh 里都是 `self-insert-command`，
接管它们不抢任何真实命令；dired 的 `o`（`dired-find-file-other-window`）与 `O`（`dired-do-chown`）
本来就在豁免表 + 「真实命令让路」双保险之内。

## 留给 builder 的部分（实施后回填的实测结论，2026-12-11）

- **插换行的原语**：单次 `insert` —— `o` 用 `(insert "\n" indent)`，`O` 用 `(insert (concat indent "\n"))`。
  本机 `electric-indent-mode` 为 t，实测三种写法（`insert`；`(newline)` + insert；把 `electric-indent-chars`
  置 nil 再 `newline` + insert）在 c-mode 与 text-mode 上**逐字节相同** → 不需要 electric-indent 兜子。
- **前导空白的取法**：`(buffer-substring-no-properties (line-beginning-position) (save-excursion
  (back-to-indentation) (point)))`，照抄原字符，不做 tab↔空格换算。实测 c-mode 里
  `\tindented\tline` 开出的新行就是一个 TAB，上一行不动。
- **踩过的坑（已钉成断言）**：`O` 必须先 `(goto-char (line-beginning-position))` 再插入，否则会把当前行
  切开（错过一次实测得到 `int m<NL>ain(void) {`）→ 断言 `o-O-at-mid-line-no-slice`。
- **目标行与取缩进的顺序**：先移到目标行、再取前导空白，反了就抄错行；实现上抽成一个共用 helper，
  两个命令共用（坑只踩一次）。
- **验证脚本**：batch 探针 `/tmp/open-check.el`（62 条断言）+ 真终端 `/tmp/ptydrive.py` 7 轮 10 条
  （`/tmp/move-open-pty-common.el`）。全部期望值见 `docs/superpowers/plans/2026-12-11-move-mode-open-line.md`
  的「实测基线」表。

## 验证策略

batch 层（`emacs -Q --batch --load init.el --eval …`）：

- 启动仍 0 error / 0 warning；`featurep 'evil` 仍为 nil。
- 现有 8 个 motion、`i` 退出、`C-q`、那 8 个 Meta 格绑定、`C-s`/`C-f b`/`<f8>`/`C-c p`/`C-n`/`C-p`/`C-w`
  回归全部照旧（跑既有断言集）。
- `o` 的落点断言（固定样本 buffer，逐格核对）：普通行 / 缩进行 / 空行 / 全空白行 / 行中间 /
  文件末行无换行 / 只读 buffer。
- `O` 同样的落点断言，并额外断言**上一行内容未变**。
- 计数断言：`5o` 落在第 5 行下方；`C-u o` 落在第 4 行下方；无 arg 时落在当前行下方。
- mode 状态断言：`o` 之后 `my-move-mode` 为 nil、modeline lighter 消失。
- 豁免断言：minibuffer / dired / treemacs 里 `o` 不触发开新行。

真实 pty 层（`/tmp/ptydrive.py`）：

- `ESC j` 进 mode → 按 `o` → mode OFF，缓冲区多出一行、缩进与上一行一致、随后按字母能写入。
- mode OFF 时按 `o` → 缓冲区出现字母 `o`（证明没有把打字改掉）。
- `O` 同上（开在上方）。
- mode ON 时按 `o` 之前先 `5` 计数：`ESC j` → `5o` → 落点在第 5 行下方。

## 风险

| 风险 | 缓解 |
|---|---|
| `electric-indent-mode` 把抄来的缩进重排，或改动上一行 | 三种写法实测后选一并把结论写回本文档 |
| 某些 major mode 的 `o`/`O` 是真实命令，接管后砸功能 | 派发规则「真实命令让路」+ 实测 magit / dired / org（org 的 `o` 实测是 self-insert） |
| 计数当行号，用户以为是重复次数（`5o` ≠ 开 5 行） | 文档明示；与 vim normal `o` 的文档语义一致 |
| `o` 关 mode 后用户以为还在移动态 | modeline `<M>` 消失即是反馈；本机无 DECSCUSR，靠标签 |

## 文档同步

`shortcut.md`：第 14 节 14.2 的按键表加 `o` / `O` 两行、14.3 语义表加 `o` / `O`（含计数当行号的说明）、
1.1 节那句「只提供移动，不提供 operator / visual / search」补一句：另有 `o`/`O` 开新行并回到打字态。
第 1 节与「永久让位的 8 个 Meta 组合」不变。
