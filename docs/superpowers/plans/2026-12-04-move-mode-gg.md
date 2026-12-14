# move mode `gg` / `G`（文件级跳转）实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在 `my-move-mode` 里加 vim 的 `gg`（到文件头）与 `G`（到最后一个文本行），不新增全局按键、不动豁免缓冲区。

**Architecture:** 沿用现有派发层：字母仍然全部绑在 `my-move-mode-map` 的派发 lambda 上，`my-move--decision` 增加第 6 种判定 `'pending`，`my-move--pending` 用 `set-transient-map` 挂一张只含同名键的一次性前缀表。豁免与「原生命令让路」在判定阶段就分流，`g` 绝不在 keymap 层面变成前缀 keymap。

**Tech Stack:** Emacs Lisp（Emacs 31.1），配置仓库 `~/.emacs.d`（org  literate：`plugins/move.org` → `load-org` 生成 `plugins/move.el`）；测试是批处理探针 `/tmp/move-check.el`（累积）+ 真终端 pty 驱动 `/tmp/ptydrive.py`、`/tmp/move-pty-common.el`。

**Spec:** `docs/superpowers/specs/2026-12-04-move-mode-gg-design.md`（父设计 `docs/superpowers/specs/2026-12-03-move-mode-design.md`）

## Global Constraints

- 不引入任何第三方包；只改 `plugins/move.org`（生成的 `plugins/*.el` 不提交）。
- 不新增全局键、不新增 Meta 格占用：`M-g` 前缀必须保住（已有批处理断言 `meta-M-g-prefix`），`M-g g` 仍是 `goto-line`。
- mode OFF 时 `g` / `G` 仍是普通自插字符（已有断言 `meta-keeps-*` / `map-keeps-prefix-keys` 不许退化）。
- 豁免清单不变：minibuffer、`isearch-mode`、`completion-in-region-mode`、`treemacs-mode`、`magit-mode`、`dired-mode`、`helm-major-mode`、`ibuffer-mode`、`special-mode`、`help-mode`。
- 派发优先级不变：原生前缀 keymap > 豁免 > 原生真实命令 > 我们的 motion / pending / 封锁。
- `interactive` 约定：新命令用 `(interactive "p")`（`goto-top`）与 `(interactive "P")` + `&optional`（`goto-bottom`，因为「无计数」对 `G` 有意义）。
- 本版**不做** `gg`/`G` 的计数（`3G` 不做）：跳第 N 行已经有 `M-g g` = `goto-line`。派发器统一传计数，所以两个命令都接一个被忽略的参数（与 `my-move-jump-matching` 同一先例）。
- 测试命令（每次跑完必须两条都为真）：
  `~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/move-check.el` → `grep -ac '^FAIL'` = 0 且 `probe-completed` 为 PASS。

## Review Focus

- **豁免缓冲区里的 `g`/`G`**：magit `g`=refresh、dired `g`=revert-buffer、`G`=chgrp、treemacs `g`=refresh、ibuffer `g`=update 必须照原样 —— 批处理 `decision-through-g-dired` / `decision-through-G-dired` + pty 轮 12 钉住。
- **非豁免但真的把 `g` 绑成命令的缓冲区**：让路给那个命令，不抢 —— 批处理 `decision-yields-to-command-g` 钉住。
- **幻影末行**：Emacs 里以换行结尾的缓冲区，`point-max` 落在一个空「第 N+1 行」上；`G` 要落回最后一个有内容的行 —— 批处理 `goto-bottom-avoids-phantom-line` 与 pty 轮 11 钉住。
- **列保持与夹取**：目标行比当前列短时贴行尾，不报错 —— 批处理 `goto-top-preserves-column` / `goto-bottom-clamps-column` 钉住。
- **单按 `g` 不写字符、不动光标**（它是前缀，不是自插）—— 批处理 `dispatch-g-writes-nothing` + pty 轮 11 钉住。

---

## 预实测（写计划前的一次性试探，不是实现）

`/tmp/mm-spike-gg.el` + pty：挂一张只认 `g` 的 transient map，喂 `\ej|gg|G` 后实测：
`g` 命中临时表（goto-top 跑了），`G` **没被临时表吃掉**，落回正常查找链并自插进 buffer
（`line1G234567890`）——「一次性前缀 + 不认识的键照常」这条机制在真终端里成立。
副产品：`KEEP=t` 时 `g g g` 会重复执行 goto-top（无害）。喂键必须按 `|` 分段。

---

### Task 1: 两个跳转命令 + `'pending` 派发路

**Files:**
- Modify: `~/.emacs.d/plugins/move.org`（motion 层加两个命令；派发层加 `my-move-prefix-commands`、`my-move--pending`、`my-move--decision` 的新分支）
- Test: `/tmp/move-check.el`（追探针，包在 `(when (fboundp 'my-move-goto-top) ...)` 里）
- Modify: `~/.emacs.d/docs/superpowers/specs/2026-12-03-move-mode-design.md`（motion 表加 `G` 与 `g g` 两行；派发表加 `'pending`）

**Interfaces:**
- Consumes: `my-move--decision`（现有 5 值：motion/block/exit/through/prefix）、`my-move--dispatch`、`my-move-motion-alist`（键序 `?h ?l ?j ?k ?w ?e ?$ ?%`）、`my-move--exempt-p`、`my-move--original-binding`。
- Produces:
  - `my-move-goto-top (&optional _n)` — `(interactive "p")`，到第 1 行，保留列。
  - `my-move-goto-bottom (&optional _n)` — `(interactive "P")`，到最后一个文本行，保留列。
  - `my-move-motion-alist` 追加 `(?G . my-move-goto-bottom)`（共 9 项）。
  - `my-move-prefix-commands` — `defconst '((?g . my-move-goto-top))`，「单键不成事、再按同一个键才成事」的表。
  - `my-move--pending (key)` — 安装一次性前缀表并返回该 keymap（探针直接查它）。
  - `my-move--decision` 新增返回值 `'pending`。

- [ ] **Step 1: 写失败探针** — 追加到 `/tmp/move-check.el`（放在 `probe-completed` 哨兵之前）：

```elisp
;; ==== gg / G：文件级跳转 ====
(mycheck "goto-defined" (and (fboundp 'my-move-goto-top) (fboundp 'my-move-goto-bottom)))
(when (fboundp 'my-move-goto-top)
  (defconst mm-gg-sample
    "foo(bar)[baz]{qux}\nint main(void) {\n    return 0;\n}\na\nb\nc\nd\ne\n"
    "9 行样本，带行尾换行。")
  (mycheck "goto-top-preserves-column"
           (with-temp-buffer (insert mm-gg-sample) (c-mode)
             (forward-line 1) (forward-char 5)                  ; 2:5
             (my-move-goto-top) (list (line-number-at-pos) (current-column)))
           '(1 5))
  (mycheck "goto-bottom-avoids-phantom-line"
           (with-temp-buffer (insert mm-gg-sample) (c-mode)
             (my-move-goto-bottom) (list (line-number-at-pos) (current-column)))
           '(9 0))
  (mycheck "goto-bottom-clamps-column"
           (with-temp-buffer (insert mm-gg-sample) (c-mode)
             (forward-char 12)                                  ; 1:12
             (my-move-goto-bottom) (list (line-number-at-pos) (current-column)))
           '(9 1))
  (mycheck "goto-bottom-no-trailing-newline"
           (with-temp-buffer (insert (substring mm-gg-sample 0 -1)) (c-mode)
             (forward-char 3)                                   ; 1:3
             (my-move-goto-bottom) (list (line-number-at-pos) (current-column)))
           '(9 3))
  (mycheck "prefix-commands-table" (equal my-move-prefix-commands '((?g . my-move-goto-top))))
  (with-temp-buffer
    (insert mm-gg-sample) (c-mode) (my-move-mode 1) (goto-char (point-min)) (forward-line 1)
    (mycheck "decision-pending-g" (eq (my-move--decision ?g) 'pending))
    (mycheck "decision-motion-G" (eq (my-move--decision ?G) 'motion))
    (mycheck "dispatch-g-writes-nothing"
             (let ((before (buffer-string)) (pos (point)))
               (my-move--dispatch ?g)
               (and (equal (buffer-string) before) (= (point) pos)))))
    (mycheck "pending-installs-keymap-with-g"
             (let ((map (my-move--pending ?g)))
               (and (keymapp map) (commandp (lookup-key map (vector ?g)))))))
  (mycheck "decision-through-g-dired"
           (with-temp-buffer (dired-mode "/tmp") (eq (my-move--decision ?g) 'through)))
  (mycheck "decision-through-G-dired"
           (with-temp-buffer (dired-mode "/tmp") (eq (my-move--decision ?G) 'through)))
  (mycheck "decision-yields-to-command-g"
           (with-temp-buffer
             (insert "abc") (c-mode) (my-move-mode 1)
             (use-local-map (let ((m (make-sparse-keymap)))
                              (define-key m (vector ?g) #'previous-line) m))
             (eq (my-move--decision ?g) 'through))))
```

两条注意：
1. 已有的 `motion-alist` 断言（`/tmp/move-check.el` 里那句 `'( ?h ?l ?j ?k ?w ?e ?$ ?%)`，实际写法没有空格）
   要就地改成 9 项含 `?G` —— 它本身就是「G 进了 motion 表」的守卫，不要再加一条重复的。
2. `dired-mode-map` 要先 `(require 'dired)` —— 探针开头已经有了。

- [ ] **Step 2: 跑探针确认失败**

Run: `~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/move-check.el 2>&1 | tee /tmp/move-check-out.txt | grep -a '^FAIL'`
Expected: `FAIL goto-defined`，其余 `gg` 相关行不出现（被 `when` 守卫掉）。

- [ ] **Step 3: 实现命令**（motion 层那个源块里，紧跟 `my-move-jump-matching` 之后）

```elisp
  (defun my-move-goto-top (&optional _n)
    "vim 的 gg：到第 1 行，保留当前列。计数无意义（跳第 N 行用 M-g g）。"
    (interactive "p")
    (let ((col (current-column)))
      (goto-char (point-min))
      (move-to-column col)))

  (defun my-move-goto-bottom (&optional _n)
    "vim 的 G：到最后一个**文本行**，保留当前列。
以换行结尾的缓冲区里 `point-max` 是那个幻影空行，要退回到最后一个有内容的行。"
    (interactive "P")
    (let ((col (current-column)))
      (goto-char (point-max))
      (when (bolp) (backward-char 1))
      (forward-line 0)
      (move-to-column col)))
```

`my-move-motion-alist` 追加 `(?G . my-move-goto-bottom)`。

- [ ] **Step 4: 实现 `'pending` 派发路**（派发层源块）

```elisp
  (defconst my-move-prefix-commands '((?g . my-move-goto-top))
    "再按同一个键才成事的键：字符码 → 命令。")

  (defun my-move--pending (key)
    "把 KEY 挂成一次性前缀（transient map），返回那张临时 keymap。
`g` 自己仍然绑在派发 lambda 上：这样豁免缓冲区与「原生真实命令让路」都在
`my-move--decision` 阶段分流，不会在 keymap 层面把字母吃掉。"
    (let ((cmd (cdr (assq key my-move-prefix-commands)))
          (map (make-sparse-keymap)))
      (when cmd
        (define-key map (vector key) cmd)
        (set-transient-map map t))))

  (defun my-move--pending-p (key)
    (and (assq key my-move-prefix-commands) t))
```

`my-move--decision` 的「字母只是自插」分支里，在 `my-move--motion-for` 之后、`?i` 之前加：

```elisp
         ((my-move--pending-p key) 'pending)
```

`my-move--dispatch` 加一条：

```elisp
       ((eq decision 'pending) (my-move--pending key))
```

- [ ] **Step 5: 跑探针确认通过**

Run: 同 Step 2 的完整命令
Expected: `grep -ac '^FAIL'` = `0`；`grep -ac '^PASS'` = 118 + 14 = 132 左右（以实际断言数为准，写进 ledger）；`probe-completed` PASS。

- [ ] **Step 6: 更正父设计的表**

`docs/superpowers/specs/2026-12-03-move-mode-design.md`：motion 表加两行（`G` = 最后一个文本行；`g g` = 第 1 行），派发表加 `'pending`（一次性前缀）一行；「不做」清单里 `g$`/`g0` 保留，注明 `gg`/`G` 已做。

- [ ] **Step 7: 提交**

```bash
cd ~/.emacs.d && git add plugins/move.org docs/superpowers/specs/2026-12-03-move-mode-design.md && git commit -m "plugins/move: gg / G 文件级跳转（一次性前缀，豁免与让路不变）"
```

---

### Task 2: 真终端端到端 + 全量回归 + `shortcut.md`

**Files:**
- Modify: `/tmp/move-pty-common.el`（加轮 11、轮 12 的 buffer 起点与断言）
- Test: `/tmp/move-check.el`（Task 1–5 累积批处理探针）
- Modify: `~/.emacs.d/shortcut.md`（14.2 / 14.3 两处按键表补 `g g` 与 `G`）

**Interfaces:**
- Consumes: Task 1 的 `my-move-prefix-commands`、`'pending` 判定、`my-move-goto-top` / `my-move-goto-bottom`；既有 pty 框架（`mm-round`、`mm-points` 记录 `(point line col command)`、`mm-check`、`/tmp/ptydrive.py` 的 `|` 分段喂键）。
- Produces: 无新代码接口；产出 pty 轮 11 / 轮 12 的实测结论与文档。

- [ ] **Step 1: 加 pty 轮次**

`/tmp/move-pty-common.el` 的 `mm-setup-buffer` 里，轮 11 用 `*mm-motion*` 且起点 `1:6 → (forward-line 1) (forward-char 6)`（即 2:6）；轮 12 用 `(dired "/tmp")` 且 `(forward-line 2)`。`mm-report` 的 `pcase` 里加：

```elisp
        (11 (let ((seq (mapcar (lambda (e) (list (nth 1 e) (nth 2 e))) mm-points)))
              (mm-check "gg-jumps-to-top" (member '(1 5) seq))
              (mm-check "g-alone-no-move" (= (count '(2 5) seq) 2))
              (mm-check "G-jumps-to-last-text-line" (equal (mm-pos) '(9 1)))
              (mm-check "gg-G-buffer-unchanged" (equal (buffer-string) (concat mm-sample "\n")))
              (mm-check "gg-mode-still-on" (and my-move-mode t)))
        (12 (let ((cmds (mapcar (lambda (e) (nth 3 e)) mm-points)))
              (mm-check "dired-g-still-reverts" (memq 'revert-buffer cmds))
              (mm-check "dired-g-still-dired" (eq major-mode 'dired-mode))
              (mm-check "dired-g-mode-still-on" (and my-move-mode t))))
```

轮 11 喂键：`'\eh|gg|G'`（起点 2:6，`ESC h` 先左移一格到 2:5）
轮 12 喂键：`'\eh|g'`

- [ ] **Step 2: 跑这两轮并核对**

```bash
cd /tmp && rm -f /tmp/move-pty-report.txt /tmp/move-pty-diag.txt
for r in 11 12; do printf ';;; -*- lexical-binding: t; -*-\n(defconst mm-round %d)\n(load "/tmp/move-pty-common.el")\n' $r > /tmp/move-pty-$r.el; done
timeout 120 python3 /tmp/ptydrive.py /tmp/move-pty-11.el '\eh|gg|G' >/dev/null 2>&1
timeout 120 python3 /tmp/ptydrive.py /tmp/move-pty-12.el '\eh|g'  >/dev/null 2>&1
grep -aE '^(PASS|FAIL)' /tmp/move-pty-report.txt
```
Expected: 8 条断言全 PASS，`FAIL` 计数 0。任何 FAIL → superpowers:systematic-debugging 找根因；改断言必须记 Ruling。

- [ ] **Step 3: 跑全量 pty 回归（轮 1–8、10）+ 批处理回归**

```bash
cd /tmp && rm -f /tmp/move-pty-report.txt
declare -A K=( [1]='\ehjjllwe$%' [2]='\ehquz' [3]='\ehix' [4]='\eb' [5]='\ehj$' [6]='\eh|\C-sabc|\C-g|\Coabc|\C-g' [7]='\ehw' [8]='\eljj' [10]='\ex|\C-g' [11]='\eh|gg|G' [12]='\eh|g' )
for r in 1 2 3 4 5 6 7 8 10 11 12; do timeout 120 python3 /tmp/ptydrive.py /tmp/move-pty-$r.el "${K[$r]}" >/dev/null 2>&1; done
grep -ac '^PASS' /tmp/move-pty-report.txt; grep -ac '^FAIL' /tmp/move-pty-report.txt
~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/move-check.el 2>&1 | grep -acE '^FAIL'
```
Expected: pty FAIL=0（19 + 8 = 27 条 PASS）；批处理 FAIL=0。计数写进 ledger。

- [ ] **Step 4: 写 `shortcut.md`**

14.2 的表里把「其它 `a–z` / `A–Z`」那行改成不含 `g`，并加两行：
`g` = 一次性前缀（再按 `g` 才动；单按不动也不写入）；`G` = 到最后一个文本行。
14.3 的 motion 表加 `gg` 与 `G` 两行语义；14.5 让路清单补一句：magit / dired / treemacs / ibuffer 里的 `g`、`G` 照原样（实测 dired `g` 仍是 `revert-buffer`）。

- [ ] **Step 5: 提交**

```bash
cd ~/.emacs.d && git add shortcut.md && git commit -m "move mode：gg / G 真终端实测与按键文档"
```

---

## 遗留（不在本计划内）

- `gg`/`G` 的计数（`3G`）：不做，跳第 N 行用 `M-g g`（`goto-line`）。
- `0`、`^`、`g0`、`g$`、`f`/`t`、search、operator、visual state —— 父设计已排除。
- mode OFF 的文件级跳转（`C-c g` 之类）—— 要另开一轮讨论（会新增全局键）。
