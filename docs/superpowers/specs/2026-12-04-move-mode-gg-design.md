# move mode 补 `gg` / `G`（文件级跳转）设计

日期：2026-12-04　父设计：`2026-12-03-move-mode-design.md`（本文件只补一小块，不改父设计的任何裁定）

## 意图与 why

move mode 现在只有行内/词内移动（`h j k l w e $ %`），跳到头/尾还得退出模式。
补上 vim 的两个文件级跳转：`gg`（文件头）、`G`（文件尾）。
（why 是我的推断：读代码时快速到文件首/尾。你认可了默认判断，没有另说用途。）

## 目标

- mode ON 时 `g g` 到第 N 行（默认第 1 行）；`G` 到第 N 行（默认最后一个**文本行**）。
- 两者保留当前列（列超出该行长度时贴到行尾）。
- 计数照常：`3G`、`3g g` 都是到第 3 行。
- 豁免缓冲区（magit / dired / treemacs / ibuffer / helm / special / help、minibuffer、isearch、corfu）里 `g` / `G` 照原样：
  magit `g`=refresh、`G`=refresh-all；dired `g`=revert-buffer、`G`=dired-do-chgrp；treemacs `g`=refresh；ibuffer `g`=update。
- 缓冲区里 `g`/`G` 本来被绑成真实命令（不是自插）时，让路给那个命令，不抢。

## 非目标

- `0`、`^`、`g0`、`g$`、`f`/`t`、search、operator、visual state —— 仍按父设计不做。
- 不新增全局按键、不新增 Meta 格占用：`M-g` 前缀（`goto-line`/`imenu`/`next-error`…）必须保住，`M-g g` 仍是 `goto-line`。
- mode OFF 时 `g`/`G` 仍是普通自插字符。

## 约束

- 无新第三方包；实现只在 `plugins/move.org` 里加代码。
- `my-move-mode-map` 里 `g` **不能**绑成前缀 keymap：那样字母会在 keymap 查找阶段被吃掉，豁免与让路规则全部失效。
- 现有派发优先级不变：原生前缀 keymap > 豁免 > 原生真实命令 > 我们的 motion / 封锁。

## 方案（三条，选 B）

- **A. `g` 在 `my-move-mode-map` 里绑成前缀 keymap。** 最省事，但直接撞上面那条约束：magit/dired/treemacs/ibuffer 的 `g`、`G` 全部被截走。否。
- **B. 一次性前缀（transient map）。** `g` 仍然绑在派发 lambda 上；`my-move--decision` 判定为新的 `'pending`；`my-move--pending` 用 `set-transient-map` 挂一张只含 `g → my-move-goto-top` 的临时表。豁免与「原生命令让路」在判定阶段就走掉了，`g` 单按在 magit 里仍是 refresh。which-key 能提示出 `gg`。选它。
- **C. 另开全局组合（`C-c g` 之类）让 mode OFF 也能跳。** 是另一件事：违背「只占 8 个 Meta 格」的约束，且 `C-c` 前缀属于别的包的地盘。不做（你要的话另开一轮）。

## 已定的 how（我的裁定）

- 新命令：`my-move-goto-top (n)`、`my-move-goto-bottom (n)`，都 `(interactive "p")`。
- 「最后一个文本行」：缓冲区以换行结尾时 `G` 不落到那个幻影空行，落回最后一个有内容的行。
- 计数捕获：`current-prefix-arg` 会被第一条命令（`g` 的派发 lambda）消耗掉，所以在 `'pending` 时把 `(my-move--count)` 存进 `my-move--pending-count`，第二个 `g` 用它。
- `G` 进 `my-move-motion-alist`（变成 9 项）；`g` 进新表 `my-move-prefix-commands`。
- `'pending` 是决策函数新增的第 6 种返回值；父设计的派发表要加一行。

## 留给实现者的

函数体内的具体写法、探针断言的具体坐标（在计划里钉）。
