# move mode `gg` / `G`（文件级跳转）实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (if a subagent tool is available) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal：** 给自制 move mode 补 vim 的 `gg`（文件开头）与 `G`（文件结尾），计数当行号用。

**Architecture：** `G` 走新 decision 值 `'goto`（单按即走）；`g` 走新 decision 值 `'pending` ——
用 `set-transient-map` 挂一张**只含第二个 `g`** 的一次性表（`overriding-terminal-local-map`，与已有的
`'prefix` 分支同一手法）。两条新判定都接在 `my-move--decision`「原绑定是 nil 或 `self-insert-command`」
那一支里，与已有的 `'motion` / `'open` 同层，所以豁免缓冲区、真实命令绑定、前缀 keymap 三种让路照旧优先。
`my-move-mode-map` **不改**（a–z / A–Z / `$` / `%` 早已全部接进派发 lambda，`g` 与 `G` 本来就在里面）。
跳转保列复用 `o`/`O` 那层已写好的 `my-move--goto-line-preserved`。

**Tech Stack：** 纯 Emacs Lisp，无新包。Org-babel 单文件 `plugins/move.org`（`init.el` 的 `load-org` tangle 出 `plugins/move.el`，生成物不入库）。
测试：批处理探针 `/tmp/move-check.el` + 真终端探针 `/tmp/ptydrive.py`。

**关键约束（spec §2、§6）：**
- mode OFF 时 `g` / `G` 完全照旧（自插；magit `g` 刷新、dired `G` 改组不受影响）。
- mode ON 时 `g` / `G` 若在当前 buffer 有真实命令、在豁免缓冲区、或是前缀 keymap —— 让路，不劫持。
- 不新增 C- / M- / `<f8>` / `C-c` 绑定；`M-g g`（goto-line）照旧。

**源文件只有一个：`~/.emacs.d/plugins/move.org`。** 每个 Task 的 commit 只 `git add plugins/move.org` 或文档文件。

## 实测基线（2026-12-14，写探针前先跑；期望值全部来自实测）

计划作者已经把本计划的**探针代码**与**实现代码**各跑过一遍（一次性文件 `/tmp/gg-probe-verify.el`、
`/tmp/gg-impl-spike.el`）：
- 只跑探针（当前代码）：**FAIL=4**（`gg-tables-exist`、`decision-pending-g`、`decision-goto-bigG`、`pending-map-only-g`）、**PASS=126**（旧 118 + 新 8）✓ 探针会红。
- 探针 + spike 实现：**FAIL=1 PASS=143**（新区块 26 条全 PASS）；唯一 FAIL 是 `warnings-zero`（spike 文件缺 `lexical-binding` cookie，真实现不会有）✓ 探针能绿。
- 新增的 4 条 FAIL 之外，其余新断言被 `fboundp` 守卫，RED 阶段不执行（既有套件风格）。
- spike 实现 + 旧的 118 条套件：**FAIL=1 PASS=117**，唯一 FAIL 是 `warnings-zero`，原因是那个一次性 spike 文件缺
  `lexical-binding` cookie（`plugins/move.org` 的代码块都有 cookie，不会有这问题）→ 实现不破坏旧断言。

| 事实 | 实测值 |
|---|---|
| 旧批处理套件 `/tmp/move-check.el` | **FAIL=0 PASS=118** |
| `my-move-motion-alist` | 8 个键 `?h ?l ?j ?k ?w ?e ?$ ?%`（**不许加东西**，已有断言/文档依赖） |
| `my-move-open-alist` | `((?o . my-move-open-below) (?O . my-move-open-above))` |
| 已存在可复用 | `my-move--goto-line-preserved`、`my-move--count`、`my-move--target-line`、`my-move--block` |
| c-mode 里 `g` / `G`（mode ON） | 原绑定都是 `self-insert-command` |
| `lookup-key` dired `g` / `G` | `revert-buffer` / `dired-do-chgrp` |
| `lookup-key` magit-status `g` / `G` | `magit-refresh` / `magit-refresh-all` |
| `lookup-key` treemacs `g` | keymap（前缀） |
| `lookup-key` ibuffer `g` | `ibuffer-update-filter` |
| `my-move-mode-map` 绑定的键集 | `(number-sequence ?a ?z)` + `(number-sequence ?A ?Z)` + `?$ ?%` + `C-q` |
| `my-move--count` 无计数时 | `1` |
| 11 行（10 个文本行 + trailing newline）buffer 里 `point-max` | 第 11 行（假空行）—— 所以 `G` 不能直接用 `point-max` |

**计划作者踩过的两个坑（别再踩）**：
1. `G` 的落点断言写成 `(eobp)` 是错的 —— 保列落在末行第 0 列，`eobp` 为 nil。断言只查 `line-number-at-pos`。
2. 测试里 `(let ((current-prefix-arg 3)) (call-interactively ...))` 不可靠 —— `call-interactively` 会自己重算
   `current-prefix-arg`。所以两个命令签名定成 `(&optional n)` + `(interactive "P")`，测试直接 `(my-move-goto-bottom 3)`。

## 文件结构

| 文件 | 动作 |
|---|---|
| `/tmp/move-check.el` | 改：末哨兵 `(mycheck "probe-completed" t)` 之前追加「gg / G」区块（24 条） |
| `/tmp/move-gg-pty-common.el`、`/tmp/move-gg-pty-<N>.el` | 建：真终端探针（7 轮） |
| `~/.emacs.d/plugins/move.org` | 改：跳转层 + 两张表 + decision 两条判定 + dispatch 两个分支 + pending 三件套 |
| `~/.emacs.d/shortcut.md` | 改：第 14 节 |
| `~/.emacs.d/.superpowers/sdd/2026-12-04-move-mode/progress.md` | 追加 ledger 行 |

---

## Task 1: 批处理探针先行（红）

**Files:** Modify `/tmp/move-check.el`

- [ ] **Step 1: 追加失败断言**（插在文件末 `(mycheck "probe-completed" t)` 之前，整段照抄；
代码已在 `/tmp/gg-probe-verify.el` 里跑过，RED/GREEN 都验证过）

```elisp
(require 'dired)
(require 'ibuffer)

(when (fboundp 'my-move--decision)
  (mycheck "gg-tables-exist"
           (and (boundp 'my-move-goto-alist) (boundp 'my-move-pending-alist)))
  (mycheck "decision-pending-g"
           (with-temp-buffer (c-mode) (my-move-mode 1) (eq (my-move--decision ?g) 'pending)))
  (mycheck "decision-goto-bigG"
           (with-temp-buffer (c-mode) (my-move-mode 1) (eq (my-move--decision ?G) 'goto)))
  (mycheck "decision-through-dired-g"
           (with-temp-buffer (dired-mode "/tmp") (eq (my-move--decision ?g) 'through)))
  (mycheck "decision-through-dired-bigG"
           (with-temp-buffer (dired-mode "/tmp") (eq (my-move--decision ?G) 'through)))
  (mycheck "decision-commandp-G-yields"
           (with-temp-buffer
             (define-derived-mode gg-fake-mode special-mode "GG" "test mode")
             (define-key gg-fake-mode-map (vector ?G) #'ignore)
             (gg-fake-mode)
             (my-move-mode 1)
             (eq (my-move--decision ?G) 'through)))
  (mycheck "decision-through-ibuffer-g"
           (with-temp-buffer (ibuffer-mode) (eq (my-move--decision ?g) 'through)))
  (mycheck "decision-prefix-keymap-g"
           (with-temp-buffer
             (define-derived-mode gg-prefix-mode special-mode "GP" "test mode")
             (define-key gg-prefix-mode-map (vector ?g) (let ((m (make-sparse-keymap)))
                                                          (define-key m (vector ?x) #'ignore) m))
             (gg-prefix-mode) (my-move-mode 1)
             (eq (my-move--decision ?g) 'prefix)))
  (mycheck "pending-map-only-g"
           (and (fboundp 'my-move--pending-map)
                (let ((map (my-move--pending-map)))
                  (and (keymapp map)
                       (commandp (lookup-key map (vector ?g)))
                       (null (lookup-key map (vector ?w)))
                       (null (lookup-key map (vector ?x)))
                       (null (lookup-key map (vector ?%)))))))
  (mycheck "mode-off-does-not-claim-g"
           (progn (my-move-mode 0)
                  (let ((b (lookup-key (or (current-local-map) global-map) (vector ?g))))
                    (or (eq b 'self-insert-command) (null b)))))
  (mycheck "motion-alist-still-8" (equal (mapcar #'car my-move-motion-alist)
                                         '(?h ?l ?j ?k ?w ?e ?$ ?%))))

(with-temp-buffer
  (insert "line one\n  line two\nline three\n\nlast text line\n")
  (c-mode) (my-move-mode 1)
  (goto-char (point-min)) (forward-line 2) (forward-char 4)
  (mycheck "gg-before-goto" (equal (list (line-number-at-pos) (current-column)) '(3 4)))
  (when (fboundp 'my-move-goto-top)
    (my-move-goto-top 2)
    (mycheck "gg-to-first-line-preserves-column"
             (equal (list (line-number-at-pos) (current-column)) '(2 4)))
    (goto-char (point-min)) (forward-line 2) (forward-char 4)
    (my-move-goto-top 3)
    (mycheck "count-gg-to-line-3" (equal (list (line-number-at-pos) (current-column)) '(3 4)))
    (goto-char (point-min)) (forward-line 4)
    (my-move-goto-top)
    (mycheck "gg-no-count-to-line-1" (equal (list (line-number-at-pos) (current-column)) '(1 0)))))

(when (fboundp 'my-move-goto-bottom)
  (with-temp-buffer
    (insert "aaaa\nbbbb\ncccc\ndddd\neeee\nffff\ngggg\nhhhh\niiii\njjjj\n")
    (c-mode)
    (goto-char (point-max))
    (my-move-goto-bottom)
    (mycheck "G-lands-on-last-text-line" (= (line-number-at-pos) 10))
    (mycheck "G-not-on-phantom-line" (not (eobp)))
    (goto-char (point-min)) (forward-char 3)
    (my-move-goto-bottom 3)
    (mycheck "G-with-count-works-like-goto-line"
             (equal (list (line-number-at-pos) (current-column)) '(3 3)))))

(when (and (fboundp 'my-move-goto-top) (fboundp 'my-move-goto-bottom))
  (with-temp-buffer
    (c-mode)
    (mycheck "goto-empty-buffer-no-error"
             (null (condition-case e
                       (progn (my-move-goto-top) (my-move-goto-bottom) nil)
                     (error e))))))

(when (fboundp 'my-move-goto-bottom)
  (with-temp-buffer
    (insert "aaaa\nbbbb\ncccc\ndddd\n")
    (c-mode) (my-move-mode 1)
    (goto-char (point-min)) (forward-line 1) (forward-char 2)
    (my-move--dispatch ?G)
    (mycheck "dispatch-G-goto-works" (= (line-number-at-pos) 4))
    (mycheck "goto-does-not-exit-move-mode" my-move-mode)))

(when (fboundp 'my-move--pending)
  (with-temp-buffer
    (insert "aaa bbb ccc\nddd\n")
    (c-mode) (my-move-mode 1)
    (goto-char (point-min))
    (mycheck "pending-cleared-by-next-motion"
             (progn (my-move--dispatch ?g)
                    (my-move--dispatch ?w)
                    (and (null my-move--pending)
                         (equal (list (line-number-at-pos) (current-column)) '(1 4)))))
    (mycheck "dispatch-g-sets-pending"
             (progn (my-move--dispatch ?g) (equal my-move--pending (list ?g 'my-move-goto-top 1))))
    (goto-char (point-min)) (forward-line 1) (forward-char 3)       ; 2:3
    (mycheck "pending-goto-executes"
             (progn (my-move--pending-goto ?g) (equal (list (line-number-at-pos) (current-column)) '(1 3))))
    (mycheck "pending-cleared-after-hit" (null my-move--pending))
    (goto-char (point-min)) (forward-line 1) (forward-char 3)
    (mycheck "pending-goto-miss-blocks"
            (progn (my-move--dispatch ?g)
                   (let ((inhibit-message t)) (my-move--pending-goto ?x))
                   (and (null my-move--pending)
                        (equal (list (line-number-at-pos) (current-column)) '(2 3)))))))
```

- [ ] **Step 2: 跑，确认新增断言变红、旧断言不动**

```bash
cd ~/.emacs.d && ~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/move-check.el > /tmp/move-check-out.txt 2>&1
grep -a '^FAIL' /tmp/move-check-out.txt          # 期望恰好 4 条：gg-tables-exist / decision-pending-g / decision-goto-bigG / pending-map-only-g
grep -ac '^PASS' /tmp/move-check-out.txt         # 实测 126（旧 118 + 新 8）
```
Expected: 上述 4 条 FAIL（其余新断言被 `fboundp` 守卫，此时不执行 —— 这是既有套件的风格，防止中途报错被误读）。

- [ ] **Step 3: commit（计划与 spec 文档）**

```bash
cd ~/.emacs.d && git add docs/superpowers/specs/2026-12-04-move-mode-gg-design.md docs/superpowers/plans/2026-12-04-move-mode-gg.md
git commit -m "plans+specs: gg/G 定稿（沿用 o/O 的表与计数约定，goto/pending 两个 decision 值；探针与实现先跑过 RED/GREEN）"
```

---

## Task 2: 实现（绿）

**Files:** Modify `~/.emacs.d/plugins/move.org`

- [ ] **Step 1: 跳转层**（放在 `my-move-open-above` 那个 `defun` 之后，同一个 `#+begin_src emacs-lisp` 块内或新开一块皆可；
代码逐字照抄 `/tmp/gg-impl-spike.el`）

```elisp
  (defun my-move--last-text-line ()
    "最后一个文本行的行号。point-max 落在 trailing newline 之后时退回上一行 ——
这是 vim 的 `G` 和「直接 goto point-max」的区别：实测 10 行 buffer 里 point-max 是第 11 行（假空行）。"
    (save-excursion
      (goto-char (point-max))
      (when (and (> (point) (point-min)) (bolp)) (backward-char 1))
      (line-number-at-pos)))

  (defun my-move--goto-target (n default)
    "N 是 raw prefix arg：正整数当行号；nil / 0 / 负数（`C--`）用 DEFAULT。与 `my-move--target-line` 同规矩。"
    (if (and (integerp n) (> n 0)) n default))

  (defun my-move-goto-top (&optional n)
    "vim 的 `gg`：第一行（有计数时是第 N 行），保列。"
    (interactive "P")
    (my-move--goto-line-preserved (my-move--goto-target n 1)))

  (defun my-move-goto-bottom (&optional n)
    "vim 的 `G`：最后一个文本行（有计数时是第 N 行），保列。"
    (interactive "P")
    (my-move--goto-line-preserved (my-move--goto-target n (my-move--last-text-line))))
```

- [ ] **Step 2: 两张表 + 两个查找函数**（紧接现有锚点 `my-move--open-for` 之后）

锚点（照抄，勿改缩进）：

```elisp
  (defun my-move--open-for (key)
    (cdr (assq key my-move-open-alist)))
```

新增：

```elisp
  (defconst my-move-goto-alist
    '((?G . my-move-goto-bottom))
    "单按即走的文件级跳转：字符码 → 命令。与 `my-move-open-alist` 同理，不塞进 motion 表。")

  (defconst my-move-pending-alist
    '((?g . my-move-goto-top))
    "需要连按两次的跳转：第一个键挂一次性的表，第二个键命中才执行（vim 的 `gg`）。")

  (defun my-move--goto-for (key)
    (cdr (assq key my-move-goto-alist)))

  (defun my-move--pending-for (key)
    (cdr (assq key my-move-pending-alist)))
```

- [ ] **Step 3: `my-move--decision` 加两条判定**

锚点：

```elisp
       ((or (null orig) (eq orig 'self-insert-command))
        (cond
         ((my-move--motion-for key) 'motion)
         ((my-move--open-for key) 'open)
         ((eq key ?i) 'exit)
         (t 'block)))
```

改成（只加两行，位置在 `'open` 之后、`'exit` 之前）：

```elisp
       ((or (null orig) (eq orig 'self-insert-command))
        (cond
         ((my-move--motion-for key) 'motion)
         ((my-move--open-for key) 'open)
         ((my-move--goto-for key) 'goto)
         ((my-move--pending-for key) 'pending)
         ((eq key ?i) 'exit)
         (t 'block)))
```

同一次编辑里把该 `defun` docstring 的
「返回 'motion / 'open / 'block / 'exit / 'through / 'prefix」
改成「返回 'motion / 'open / 'goto / 'pending / 'block / 'exit / 'through / 'prefix」。

- [ ] **Step 4: pending 三件套**（放在 `my-move--block` 之后、`my-move-exit` 之前）

```elisp
  (defvar my-move--pending nil
    "第一个 `g` 记下的待完成跳转：(原始键 命令 计数)。`my-move--pending-goto` 消费它。")

  (defun my-move--pending (key)
    "记下这一跳并挂一次性的表。计数必须在这里捕获 —— 第二个键上没有 prefix arg。"
    (setq my-move--pending (list key (my-move--pending-for key) (my-move--count)))
    (set-transient-map (my-move--pending-map) t))

  (defun my-move--pending-map ()
    "一次性的表：**只含** `my-move-pending-alist` 的第二个键（这里就是 `g`）。
绝不把 `w`/`e` 之类塞进来「复用」—— 那会劫走 dired / magit 的 `gw`、`ge` 前缀（实测 spike 确认不命中的键照旧走 normal 查找链）。"
    (let ((map (make-sparse-keymap)))
      (dolist (cell my-move-pending-alist)
        (let ((k (car cell)))
          (define-key map (vector k) (lambda () (interactive) (my-move--pending-goto k)))))
      map))

  (defun my-move--pending-goto (key)
    "消费 pending：键对上就跳转（计数当行号），对不上封锁并清 pending。"
    (interactive "c")
    (let ((cell my-move--pending))
      (setq my-move--pending nil)
      (if (and cell (eq (car cell) key))
          (funcall (nth 1 cell) (nth 2 cell))
        (my-move--block key))))
```

- [ ] **Step 5: dispatch 加两个分支**

锚点：

```elisp
  (defun my-move--dispatch (key)
    "按 `my-move--decision` 的判定行动。"
    (let ((decision (my-move--decision key)))
```

改成（一行守卫 + 两个分支）：

```elisp
  (defun my-move--dispatch (key)
    "按 `my-move--decision` 的判定行动。"
    (setq my-move--pending nil)   ; 上一轮的 pending 必须作废：一次性的表已随任意一键消失
    (let ((decision (my-move--decision key)))
```

并在 `((eq decision 'open) ...)` 之后加两行：

```elisp
       ((eq decision 'goto) (call-interactively (my-move--goto-for key)))
       ((eq decision 'pending) (my-move--pending key))
```

- [ ] **Step 6: tangle 并跑批处理**

```bash
cd ~/.emacs.d && ~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/move-check.el > /tmp/move-check-out.txt 2>&1
grep -ac '^FAIL' /tmp/move-check-out.txt   # 期望 0
grep -ac '^PASS' /tmp/move-check-out.txt   # 实测 143（旧 118 + 新 26 - 1 条哨兵重算）
```
（若条数与 143 不符，以实测为准并在 ledger 记实际数字，别改断言去凑数。）

- [ ] **Step 7: 让路绑定未被改动（spec §6 的另一半；decision 那半由 Step 1 的 `decision-through-*` 守住）**

```bash
cd ~/.emacs.d && ~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --eval '
(progn (require (quote magit)) (require (quote treemacs))
  (princ (list :dired-g (lookup-key (symbol-function (quote dired-mode-map)) (vector ?g))
               :dired-G (lookup-key (symbol-function (quote dired-mode-map)) (vector ?G))
               :magit-g (lookup-key (symbol-function (quote magit-status-mode-map)) (vector ?g))
               :magit-G (lookup-key (symbol-function (quote magit-status-mode-map)) (vector ?G))
               :treemacs-g-keymapp (keymapp (lookup-key (symbol-function (quote treemacs-mode-map)) (vector ?g)))
               :M-g-g (lookup-key global-map (kbd "M-g g")))))'
```
Expected: `revert-buffer`、`dired-do-chgrp`、`magit-refresh`、`magit-refresh-all`、`t`、`goto-line` —— 与「实测基线」那张表逐项对齐。

- [ ] **Step 8: commit**

```bash
cd ~/.emacs.d && git add plugins/move.org
git commit -m "plugins/move: 文件级跳转 gg / G（'goto 单按即走、'pending 一次性表只接第二个 g；豁免与前缀让路不变）"
```
期望 `1 file changed`。若出现 2 files（`plugins/move.el` 被 track），`git rm --cached plugins/move.el` 并 amend。

---

## Task 3: 真终端实测（本 mode 的全部验证都在真终端做过，批处理不够）

**Files:** Create `/tmp/move-gg-pty-common.el`、`/tmp/move-gg-pty-<N>.el`

骨架照抄 `/tmp/move-open-pty-common.el`（顶层求值；读 `mm-round`；建本轮 buffer；`mm-report` 往
`/tmp/move-gg-pty-report.txt` 追加 `PASS`/`FAIL`，只打印名字与数字/布尔；就绪后
`(touch "/tmp/move-gg-pty-ready.txt")`；`(run-at-time 4 nil #'mm-report)`），并且 `mm-report` 之后
打印三行 `POS l c pending` 供 Python 核对落点。

样本 buffer `*mm-gg*`（c-mode，固定 10 行）：

```
alpha bravo charlie
  delta echo
foxtrot golf hotel
india juliett
kilo lima mike
november oscar papa quebec
romeo sierra
tango uniform
victor whiskey
xray yankee zulu
```

- 轮 1–5 用 `*mm-gg*`，起点统一 `(goto-char (point-min)) (forward-line 4) (forward-char 5)` → 第 5 行、列 5。
- 轮 6 用 `*mm-gg-dired*`：先 `(write-region "x\n" nil "/tmp/mm-gg-target.txt")`，再 `(dired "/tmp")`。
- 轮 7 用 magit：`(make-directory "/tmp/mm-gg-repo" t)`、`(call-process "git" nil nil nil "init" "-q" "/tmp/mm-gg-repo")`、
  `(magit-status-setup-buffer "/tmp/mm-gg-repo")`。

| 轮 | 缓冲区 | 喂键（`\|` 分段） | 断言 | 期望（由批处理基线推出，不是猜的） |
|---|---|---|---|---|
| 1 | `*mm-gg*` 5:6 | `\eh\|g\|g` | `pty-gg-to-top` | `(1 4)`（`\eh` 顺带向左一格 → 5:5，保列 4） |
| | | | `pty-gg-keeps-mode-on` | `my-move-mode` 仍非 nil（motion 与跳转都不退出 mode，只有 `i` 与 o/O 退） |
| 2 | 同上 | `\eh\|G` | `pty-G-to-last-text-line` | `(10 4)`（第 10 行、保列；不是 trailing newline 之后的假空行） |
| 3 | 同上 | `\eh\|3\|G` | `pty-count-G-to-line-3` | `(3 4)`（数字键不在我们 keymap 里 → 照旧 `digit-argument`） |
| 4 | 同上 | `\eh\|2\|g\|g` | `pty-count-gg-to-line-2` | `(2 4)`（计数由第一个 `g` 捕获、转交给第二个） |
| 5 | 同上 | `\eh\|g\|x` | `pty-g-then-x-blocked-point` | point 仍 `(5 4)`（实测批处理：mode ON 的 c-mode 里 `x` 是 `self-insert-command` → decision `'block`，不插入也不删） |
| | | | `pty-g-then-x-buffer-unchanged` | buffer 与喂键前逐字相同；`my-move--pending` 为 nil |
| 6 | `*mm-gg-dired*` | `\eh\|g` | `pty-dired-g-not-hijacked` | 轮末 buffer 名仍是 `*mm-gg-dired*`、`last-command` 是 `revert-buffer`、`my-move--pending` 为 nil、point 未跳到 buffer 首尾 |
| 7 | magit status | `\eh\|G` | `pty-magit-G-not-hijacked` | `last-command` 是 `magit-refresh-all`（实测基线：magit `G` = `magit-refresh-all`）、point 未移到 buffer 末尾、pending 为 nil |
| 8 | `*mm-gg*` 5:6 | `\eh\|g\|w` | `pty-g-then-w-still-motion` | point 从 `(5 4)` 到 `(5 5)`（实测：`my-move-left` 后在 `(5 4)`（`kilo lima mike` 的空格），`my-move-word-forward` 落 `(5 5)` = "lima" 开头）—— 被吞的 `g` 不影响第二个键的 motion 语义 |

轮 6 / 7 里 `\eh` 本身：dired 与 magit 的 mode-map 都没绑 `M-h`，所以它仍会走到全局入口 `my-move-latch-left`
（进 mode 并左移一格）—— 这不影响断言，断言只查「`g` / `G` 本身有没有被劫走」（实测：`decision-through-*` 已为绿）。
`last-command` 用轮脚本里的 `post-command-hook` 记录（照 `/tmp/move-open-pty-common.el` 现成的钩子写法）。

- [ ] **Step 1: 写公共脚本** `/tmp/move-gg-pty-common.el`

- [ ] **Step 2: 逐轮跑**

```bash
cd ~/.emacs.d && for r in 1 2 3 4 5 6 7 8; do
  rm -f /tmp/move-gg-pty-ready.txt /tmp/move-gg-pty-out.txt
  printf '(defconst mm-round %d)\n(load "/tmp/move-gg-pty-common.el")\n' $r > /tmp/move-gg-pty-$r.el
  case $r in
    1) keys='\eh|g|g';; 2) keys='\eh|G';; 3) keys='\eh|3|G';; 4) keys='\eh|2|g|g';;
    5) keys='\eh|g|x';; 6) keys='\eh|g';; 7) keys='\eh|G';; 8) keys='\eh|g|w';;
  esac
  timeout 60 python3 /tmp/ptydrive.py "/tmp/move-gg-pty-$r.el" "$keys" /tmp/move-gg-pty-out.txt || true
done
grep -ac '^PASS' /tmp/move-gg-pty-report.txt; grep -a '^FAIL' /tmp/move-gg-pty-report.txt
```
Expected: `FAIL` 全空。任何 FAIL → superpowers:systematic-debugging 查因后修 `plugins/move.org`，单独 commit。

- [ ] **Step 3: 旧的全量回归照跑**

```bash
cd ~/.emacs.d
~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/move-check.el 2>&1 | grep -ac '^PASS'
```
move-mode pty 轮 1–10（`/tmp/move-pty-common.el`，轮次表见 `docs/superpowers/plans/2026-12-04-move-mode.md` Task 5）
与 open-line pty 轮 1–8（`/tmp/move-open-pty-common.el`，见 `2026-12-11-move-mode-open-line.md` Task 3）按各自表格重跑，
期望 **FAIL 全空**。若 `/tmp` 里的旧探针已被清理，在 ledger 记一句「旧 pty 探针不在 /tmp，本轮由新断言承担」，不要静默跳过。

- [ ] **Step 4: ledger**

```bash
cd ~/.emacs.d && printf '%s\n' "Task 3(gg): complete (commits <BASE>..<HEAD>, tests: <命令> → 实测 PASS=<数字>)" >> .superpowers/sdd/2026-12-04-move-mode/progress.md
```

---

## Task 4: 文档

**Files:** Modify `~/.emacs.d/shortcut.md`

- [ ] **Step 1: 第 14 节 motion 表补两行**

锚点（现状）：

```markdown
| `o` `O` | 在下/上一行开一新行，自动缩进；计数当行号（`5o` 在第 5 行下面开） |
```

在其后加：

```markdown
| `g` `g` | 到文件第一行（`3` `g` `g` 到第 3 行），保列 |
| `G` | 到最后一个文本行（`3` `G` 到第 3 行），保列 |
```

- [ ] **Step 2: 同一节补「单按 `g`」的说明**

在该节「让路」相关条目后加：

```markdown
- mode ON 的普通文本 buffer 里**单按 `g` 不再自插 `g`**（vim 里单 `g` 也不是自插）：`g` 加别的键照原来该干嘛
  （实测 dired 的 `g`、magit 的 `g`/`G`、treemacs 的 `g` 前缀都不受影响）。要真插一个 `g`：`C-q` `g`。
```

- [ ] **Step 3: 自检整条链**

```bash
cd ~/.emacs.d && ~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el 2>&1 | grep -ac 'Error:'   # 期望 0
```

- [ ] **Step 4: commit**

```bash
cd ~/.emacs.d && git add shortcut.md
git commit -m "move mode：补 gg / G 文件级跳转（shortcut.md 第 14 节）"
```
