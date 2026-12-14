# move mode 补文件级跳转：`gg` / `G`

日期：2026-12-04（2026-12-14 修订：改为沿用 `o`/`O` 已有的表与计数约定，见 §3、§5）
分支：`v7`
前置：`2026-09-16-vim-motions-idea.md`、`2026-12-03-move-mode-design.md`

## 1 问题

move mode 现在只认 8 个键：`h j k l w e $ %`，外加后加的 `o` / `O`（开新行）。
用户要文件级跳转 —— vim 的 `gg`（文件开头）与 `G`（文件结尾）。

## 2 边界（已与用户确认，2026-12-04）

**只在 move mode 内生效。** mode OFF 时 `g` / `G` 一切照旧：`g` 自插、`G` 自插，
magit / dired / treemacs / ibuffer 的 `g`（刷新）与 `G`（改组）不受影响。
不占用 C-、M-、`<f8>`、`C-c` 任何格。

## 3 语义（vim 对齐）

| 键 | 行为 |
|---|---|
| `g` `g` | 文件第一行，保列 |
| `G` | 最后一个**文本行**，保列（不落到 trailing newline 之后的假空行） |
| `M-N` `G`（或 `C-u G`） | 第 N 行，保列（vim 的 `5G`；**Emacs 里计数是 Meta 数字 / `C-u`**） |
| `M-N` `g` `g` | 第 N 行，保列（vim 的 `5gg`） |
| `g` + 其它键 | 第一个 `g` **被吞**（不自插）；第二个键照正常查找链走，也就是**照 move mode 的规矩**：`g` `w` 仍是前进一个词、`g` `j` 仍是下一行，`g` `x` 被封锁并提示 |

「保列」沿用 `o`/`O` 那一层已经写好的 `my-move--goto-line-preserved`（`forward-line`
换行 + `move-to-column` 保列），不另写一套。

**计数当行号**：与本 mode 的 `o`/`O` 一致。无计数时
`gg` = 第 1 行、`G` = 末行；计数为 0 或负数（`C--`）时按无计数处理，照 `my-move--target-line` 的规矩。

**计数的写法（2026-12-14 真终端实测修正）**：计数只能是 `M-N` / `C-u`。普通数字在文本 buffer 里
归该 mode 的 local map，实测是 `self-insert-command`（喂 `3` 得到一个插进去的 `3`，列号被顶一位），
终端字节 `0x80|'3'` 则被解码成 `³` 同样自插 —— 两者都不是计数。实测可用：`ESC 3`（= `M-3` →
`digit-argument`）与 `C-u`。副作用：计数与 `G` 之间隔着 move mode 的键链仍正常工作（实测 `M-3 G` 落第 3 行）。

**刻意不做**：`3w` 这类数字计数、visual row（`gk` / `gj`）、`g0` / `g$`、`ge` / `gE`、operator。

## 4 关键难点：`g` 是别人的键

实测本机绑定：

| 模式 | `g` | `G` |
|---|---|---|
| dired | `revert-buffer` | `dired-do-chgrp` |
| magit | `magit-refresh` | `magit-refresh-all` |
| treemacs | `treemacs-refresh` | `treemacs-stash-buffer`（有 `g` 前缀 keymap） |
| ibuffer | `ibuffer-update-filter` | nil |

所以**不能把 `g` 绑成 `my-move-mode-map` 里的普通前缀 keymap** —— 那样这些模式里的 `g`
会被吃掉，「让路」做不成。也不能给 `my-move-mode-map` 直接绑 `G`：绑了就无条件接管，
dired / magit 的 `G` 全废。

本 mode 早就有解这题的架构：`my-move-mode-map` 把 a–z / A–Z **全部**接到
`my-move--dispatch` 的 lambda（`o`/`O` 就是这么接进来的），由 `my-move--decision` 逐键判定
让路还是接管。`g` 与 `G` 已经在 lambda 覆盖的键里 —— **keymap 一个字节都不用改** ✓
只需要在 decision 表里加两条判定。

## 5 方案（沿用 `o`/`O` 的写法）

派发层新增两张表 + 两个 decision 值，与 `my-move-open-alist` / `'open` 平级：

```
my-move-goto-alist    '((?G . my-move-goto-bottom))        ; 单按即走 → decision 'goto
my-move-pending-alist '((?g . my-move-goto-top))           ; 要连按两次 → decision 'pending
```

- `'goto`：`call-interactively` 调用命令（和 `'open` 一样，让命令自己读 `current-prefix-arg`
  当行号，而不是 `'motion` 那样把计数当参数传）。
- `'pending`：记住计数，用 `set-transient-map` 挂一张**只含第二个 `g`** 的一次性表
  （`my-move--pending-map`），命中就跳转，没命中表自己消失、那一键照原来的路走。
- 一次性的表**只含 `g`**，不含别的 —— 实测（spike `/tmp/mm-spike-gg.el`）：挂表后按不命中的
  键，那个键仍然走正常的 local / global 查找链，不受 transient map 干扰。
  （若把 `w`、`e` 也塞进这张表想「复用」，会把 dired / magit 的 `gw`、`ge` 前缀整个劫走 ——
  treemacs 的 `g` 本身就是前缀 keymap，decision 早就判成 `'prefix`，不进这条分支。）

新增函数：`my-move--last-text-line`（末文本行行号）、`my-move-goto-top`、
`my-move-goto-bottom`、`my-move--pending-goto`；复用 `my-move--goto-line-preserved`、
`my-move--count`。

**已知的小不一致**：mode ON 的文本 buffer 里单按 `g` 不会自插 `g`（被 pending 吞掉），想插一个真的 `g` 用 `C-q` `g` 或先按 `i` 退出。与 vim 一致（vim 里单 `g` 也不自插）。
豁免缓冲区（dired 的 `g`、magit 的 `g`/`G`）与有真实命令绑定的 buffer 走的是更早的 `'through`，`g` 照原样执行，不进 pending。

## 6 安全性依据

`my-move--decision` 的判定顺序保证让路优先，新加的 `'goto` / `'pending` 只在
「原绑定是 nil 或 `self-insert-command`」这一支里判定（与 `'motion` / `'open` 同层），
所以：

- 豁免缓冲区（magit / dired / helm / minibuffer / isearch / corfu / special / help …）→ 更早的 `'through` ✓
- 原绑定是真实命令（treemacs `G`、org `g`）→ 更早的 `'through` ✓
- 原绑定是前缀 keymap（treemacs 的 `g`）→ 更早的 `'prefix` ✓
- mode OFF → 我们的 lambda 根本不在查找链里 ✓

## 7 测试策略

**批处理**（`/tmp/move-check.el` 追加，现 118 PASS）：decision 层判定（`g` → pending、
`G` → goto、dired `g`/`G` → through、magit `G` → through、treemacs `g` → prefix、
mode OFF 不接管、pending 表只含 `g`）＋ 行为层（`gg` 到第 1 行保列、`G` 到末文本行且不是
假空行、`3G` / `3gg` 到第 3 行、空 buffer 不报错、pending 表不命中时 point 不动）＋
「`my-move-motion-alist` 仍是那 8 个键」不变。

**真终端**（`/tmp/ptydrive.py` + 新 common，沿用已建好的机制：等 READY 文件、按 `|` 分段喂键）：
`ESC` 进 mode 后 `g g` 到顶、`G` 到底、`3 G` 到第 3 行、`g x` 让路（`x` 删字符、不进 goto）、
**dired 里 `g` 真的 `revert-buffer`**、**magit 里 `G` 真的 `magit-refresh-all`**。
最后旧的全量回归照跑（批处理 + move-mode pty 轮 1–10 + open-line pty 轮 1–8）。

## 8 风险与成本

- 新增一次按键的**一次性**拦截（第二个键位）：mode ON 且不在豁免表、且该 buffer 的 `g` 不是真实命令时，
  按 `g` 再按别的键，那一键延迟 0.1 秒走原来的路（实测无副作用）。
- 用户 muscle memory：mode ON 的文本 buffer 里单按 `g` 不再自插 `g`（vim 里单 `g` 也不是自插）。
  要写进 `shortcut.md` 第 14 节。逃生口照旧 `C-q`（下一键让路）与 `i`（退出）。
- 不新增第三方包，不碰 `emulation-mode-map-alists` 的优先级，不改 keymap 绑定集。
