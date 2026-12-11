# move mode 的 `o` / `O`（开新行并打字）实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 给 `my-move-mode` 加 vim normal 态的 `o` / `O`：在当前逻辑行下方 / 上方开一行，抄该行的前导空白，光标停在缩进之后，并关闭 move mode 以便直接打字。

**Architecture:** 全部改动落在 `~/.emacs.d/plugins/move.org`（Org 源，`init.el` 的 `load-org` 会 tangle 成 `plugins/move.el` 并加载）。新增一个「开新行层」：4 个 helper + 2 个 `interactive` 命令；派发层 `my-move--decision` 多一类判定 `'open`、`my-move--dispatch` 多一条 `call-interactively` 分支。mode keymap 已经覆盖 `a–z A–Z $ %`，`o` / `O` 已在其中，**不需要新增任何键绑定**。

**Tech Stack:** GNU Emacs 31.1（自编译，无 X，`~/.local/bin/emacs`）、Org-babel 驱动的 init、不新增第三方包、`python3` + `pty`（`/tmp/ptydrive.py`，已存在且比旧计划里的版本更新：等 ready-file、按 `|` 分段喂键）。

**Spec:** `~/.emacs.d/docs/superpowers/specs/2026-12-11-move-mode-open-line-design.md`

## Global Constraints

- 不安装任何第三方包；不动 `init.el`。
- 只改 `plugins/move.org`（`.el` 是 tangle 产物，**不要手改**）。Org 块格式沿用现有 `plugins/move.org`：`#+begin_src emacs-lisp` 块内首行 `;; -*- lexical-binding: t; -*-`。
- 现有语义一律不动：8 个 motion（`h j k l w e $ %`）、`i` 退出、`C-q` 逃生口、豁免表、8 个永久让位的 Meta 格、`C-s`/`C-n`/`C-p`/`C-w`/`C-f` 前缀/`C-c p` 前缀/`<f8>`。
- 缩进 = **抄当前行的前导空白原字符**（tab 是 tab、空格是空格，不换算、不交给 major mode 重排）。
- 计数当**行号**：`current-prefix-arg` 为正整数 → 那一行；`nil`、`0`、负数（`C--`）→ 当前行；行号超过 buffer 行数 → 停在末行、不报错。
- `o` / `O` 只在 move mode ON 时生效；OFF 时它们照旧是打字字母。不新增 `ESC o` 入口、不占第 9 个 Meta 格。
- 探针期望值一律用本计划「实测基线」表里的数字，它们已在 2026-12-11 用真配置批处理跑过（见下）；改期望值必须写 Ruling。

## 实测基线（写好的期望值，别自己重算）

样本与命名在探针里复用。列为 0-based。

| 号 | 命令 | mode / 样本 | point 起点 | 计数 | 结果 point | 结果 buffer（`<NL>`=换行、`<TAB>`=制表符） |
|---|---|---|---|---|---|---|
| 1 | `o` | c-mode S1 `int main(void) {<NL><TAB>return 0;<NL>}<NL>alpha` | 7（第 1 行中间） | 无 | `(2 0)` | `int main(void) {<NL><NL><TAB>return 0;<NL>}<NL>alpha` |
| 2 | `o` | c-mode S1 | 20（第 2 行中间） | 无 | `(3 8)` | `int main(void) {<NL><TAB>return 0;<NL><TAB><NL>}<NL>alpha` |
| 3 | `o` | c-mode S1 | 36（point-max，末行无换行） | 无 | `(5 0)` | S1 `<NL>` |
| 4 | `o` | c-mode S1 | 7 | `3` | `(4 0)` | `int main(void) {<NL><TAB>return 0;<NL>}<NL><NL>alpha` |
| 5 | `o` | c-mode S1 | 7 | `12`（超行数） | `(5 0)` | S1 `<NL>`，不报错 |
| 6 | `o` | c-mode S1 | 7 | `C-u` → `'(4)` | `(5 0)` | S1 `<NL>` |
| 7 | `o` | fundamental S2 `aaa<NL>  bbb<NL>ccc<NL` | 11（第 3 行行首） | `1` | `(2 0)` | `aaa<NL><NL>  bbb<NL>ccc<NL>`（去第 1 行下方，不是当前行） |
| 8 | `o` | fundamental S2 | 6（第 2 行中间） | `C--` → `'-` | `(3 2)` | `aaa<NL>  bbb<NL>  <NL>ccc<NL>`（当前行下方） |
| 9 | `O` | fundamental S2 | 6 | `'-` | `(2 2)` | `aaa<NL>  <NL>  bbb<NL>ccc<NL` |
| 10 | `o` | c-mode S3 `aaa<NL><NL>  bbb<NL>` | 5（空行行首） | 无 | `(3 0)` | `aaa<NL><NL><NL>  bbb<NL>` |
| 11 | `O` | c-mode S3 | 5 | 无 | `(2 0)` | `aaa<NL><NL><NL>  bbb<NL>` |
| 12 | `O` | c-mode S1 | 7（第 1 行中间） | 无 | `(1 0)` | `<NL>int main(void) {<NL><TAB>return 0;<NL>}<NL>alpha`（第 1 行**不被切开**） |
| 13 | `O` | c-mode S1 | 20（第 2 行中间） | 无 | `(2 8)` | `int main(void) {<NL><TAB><NL><TAB>return 0;<NL>}<NL>alpha` |
| 14 | `o` | c-mode S4 `<TAB>indented<TAB>line<NL>second<NL>` | 12（第 1 行中间） | 无 | `(2 8)` | `<TAB>indented<TAB>line<NL><TAB><NL>second<NL>` |
| 15 | `O` | c-mode S4 | 12 | 无 | `(1 8)` | `<TAB><NL><TAB>indented<TAB>line<NL>second<NL>` |
| 16 | `o` | org-mode S5 `* Item<NL>  - note<NL>` | 9（第 2 行行首） | 无 | `(3 2)` | `* Item<NL>  - note<NL>  <NL>` |
| 17 | `o` | text-mode `aaa<NL>  bbb<NL>` | 1 | 无 | `(2 0)` | `aaa<NL><NL>  bbb<NL>` |
| 18 | `o` | c-mode + `visual-line-mode`，单行 200 个 `x` 后接 `<NL>tail<NL>` | 100（折行中间） | 无 | `(2 0)` | 新行开在**逻辑行**末尾（与 `$` 的既有语义一致） |
| 19 | `o` / `O` | c-mode 空 buffer | 1 | 无 | `o`→`(2 0)`；`O`→`(1 0)` | 都是单个 `<NL>` |
| 20 | `o` | c-mode，`buffer-read-only t`，样本 `abc<NL>` | 1 | 无 | 报 `buffer-read-only` 错，buffer 不变，`my-move-mode` 仍为 t |
| 21 | 三种插法对比 | c-mode / text-mode，`electric-indent-mode` 为 t | — | — | `(insert "\n" indent)`、`(newline)`+`insert`、`electric-indent-chars` 置 nil 的 `newline`+`insert` **逐字节相同** → 用最简单的 `insert` |

## Review Focus

计划里的任务测试没直接覆盖、但真用起来最先撞上的输入，按最可能优先排；每行都在所属任务的步骤里钉一条断言。

1. **`O` 在行中间把当前行切开**（先插文本、后移行首是最自然的写错方式，实测踩过：结果是 `int m<NL>ain(void) {`）→ Task 1 Step 1 的 `o-O-at-mid-line-no-slice`（基线 12）。
2. **只读 / 半特殊 buffer 里按 `o`**：期望是 Emacs 照常报 `buffer-read-only`、buffer 一点没动、**move mode 仍开着**（不能静默改一半再退出 mode）→ Task 1 Step 1 的 `o-read-only-signals`。
3. **计数与 prefix arg 的各种形态**（`0o`、`C-- o`、`12o`、`C-u o`、`1 o`）：期望是「正数当行号、其余当当前行」，且**永不因越界报错** → Task 1 Step 1 的 `o-count-*` / `O-count-negative`。
4. **豁免缓冲区里的 `o` / `O` 不被劫走**：dired `o` 仍是 `dired-find-file-other-window`、minibuffer / isearch / corfu 里 `o` 仍是字母 → Task 2 Step 1 的 `decision-o-*` 三条 + Task 3 的 dired / isearch 两轮。
5. **软折行的长行**：期望「当前行」是逻辑行（和 move mode 的 `$` 一致），不是显示行 → Task 1 Step 1 的 `o-visual-line-logical`。
6. **直接 `M-x my-move-open-below`（mode OFF 时）**：期望照样开一行、不报错、不把 mode 从 OFF 变成什么奇怪状态 → Task 1 Step 1 的 `o-direct-call-when-mode-off`。

---

### Task 1: 开新行层 —— 两个命令 + 四个 helper

**Files:**
- Modify: `~/.emacs.d/plugins/move.org`（在「motion 层」块之后、「派发层」块之前插入新节 `** 开新行层：o / O`，含一个 `#+begin_src emacs-lisp` 块）
- Create: `/tmp/open-check.el`（本计划的探针，顶层求值；Task 2 往里追加）
- Test: `/tmp/open-check.el`

**Interfaces:**
- Consumes: 仓库现状 —— `my-move-mode`（全局 minor mode）与 8 个 motion 已存在可用。
- Produces（Task 2 按这些名字接线）：
  - `(my-move--indent-pos)` → integer：当前行第一个非空白字符的位置（纯函数，不动 point）
  - `(my-move--indent-string)` → string：当前行前导空白（原字符）
  - `(my-move--goto-line-preserved N)` → 无意义返回值：移到第 N 行，保留列
  - `(my-move--target-line)` → integer：目标行号（规则见 Global Constraints）
  - `my-move-open-below` / `my-move-open-above` —— 都是 `(interactive)` **无参**命令，自己读 `current-prefix-arg`；副作用：插入 + 落点 + 末尾 `(my-move-mode 0)`

- [ ] **Step 1: 写失败探针** —— 建 `/tmp/open-check.el`（期望值全部照「实测基线」表，别改字面量）：

```elisp
;;; -*- lexical-binding: t; -*-
(defun mycheck (name cond) (princ (format "%s %s\n" (if cond "PASS" "FAIL") name)))
(defun mm-open (fn mode sample pos arg)
  "在 MODE 的 SAMPLE 缓冲里把 point 放到 POS，带 ARG 调 FN，返回 (行 列 buffer-string)。"
  (with-temp-buffer
    (funcall mode) (insert sample) (goto-char pos)
    (let ((current-prefix-arg arg)) (funcall fn))
    (list (line-number-at-pos) (current-column) (buffer-string))))
(defun mm-open-both ()
  (let ((s1 "int main(void) {\n\treturn 0;\n}\nalpha")
        (s2 "aaa\n  bbb\nccc\n")
        (s3 "aaa\n\n  bbb\n")
        (s4 "\tindented\tline\nsecond\n")
        (s5 "* Item\n  - note\n"))
    (mycheck "open-defined"
             (and (fboundp 'my-move--indent-pos) (fboundp 'my-move--indent-string)
                  (fboundp 'my-move--goto-line-preserved) (fboundp 'my-move--target-line)
                  (fboundp 'my-move-open-below) (fboundp 'my-move-open-above)))
    (when (fboundp 'my-move-open-below)
      (mycheck "o-l1-below" (equal (mm-open 'my-move-open-below 'c-mode s1 7 nil)
                                   (list 2 0 "int main(void) {\n\n\treturn 0;\n}\nalpha")))
      (mycheck "o-l2-below-tab" (equal (mm-open 'my-move-open-below 'c-mode s1 20 nil)
                                       (list 3 8 "int main(void) {\n\treturn 0;\n\t\n}\nalpha")))
      (mycheck "o-last-line-no-final-nl" (equal (mm-open 'my-move-open-below 'c-mode s1 36 nil)
                                                (list 5 0 (concat s1 "\n"))))
      (mycheck "o-count-3" (equal (mm-open 'my-move-open-below 'c-mode s1 7 3)
                                  (list 4 0 "int main(void) {\n\treturn 0;\n}\n\nalpha")))
      (mycheck "o-count-beyond-eob" (equal (mm-open 'my-move-open-below 'c-mode s1 7 12)
                                           (list 5 0 (concat s1 "\n"))))
      (mycheck "o-count-C-u" (equal (mm-open 'my-move-open-below 'c-mode s1 7 '(4))
                                    (list 5 0 (concat s1 "\n"))))
      (mycheck "o-count-1-jumps-to-line1" (equal (mm-open 'my-move-open-below 'fundamental-mode s2 11 1)
                                                 (list 2 0 "aaa\n\n  bbb\nccc\n")))
      (mycheck "o-count-negative-uses-current-line"
               (equal (mm-open 'my-move-open-below 'fundamental-mode s2 6 '-)
                      (list 3 2 "aaa\n  bbb\n  \nccc\n")))
      (mycheck "O-count-negative-uses-current-line"
               (equal (mm-open 'my-move-open-above 'fundamental-mode s2 6 '-)
                      (list 2 2 "aaa\n  \n  bbb\nccc\n")))
      (mycheck "o-blank-line" (equal (mm-open 'my-move-open-below 'c-mode s3 5 nil)
                                     (list 3 0 "aaa\n\n\n  bbb\n")))
      (mycheck "O-blank-line" (equal (mm-open 'my-move-open-above 'c-mode s3 5 nil)
                                     (list 2 0 "aaa\n\n\n  bbb\n")))
      (mycheck "o-O-at-mid-line-no-slice"
               (equal (mm-open 'my-move-open-above 'c-mode s1 7 nil)
                      (list 1 0 (concat "\n" s1))))
      (mycheck "O-l2-above-tab" (equal (mm-open 'my-move-open-above 'c-mode s1 20 nil)
                                       (list 2 8 "int main(void) {\n\t\n\treturn 0;\n}\nalpha")))
      (mycheck "o-tab-indent-copied-verbatim"
               (equal (mm-open 'my-move-open-below 'c-mode s4 12 nil)
                      (list 2 8 "\tindented\tline\n\t\nsecond\n")))
      (mycheck "O-tab-indent-copied-verbatim"
               (equal (mm-open 'my-move-open-above 'c-mode s4 12 nil)
                      (list 1 8 "\t\n\tindented\tline\nsecond\n")))
      (mycheck "o-org-mode-indent-copied" (equal (mm-open 'my-move-open-below 'org-mode s5 9 nil)
                                                 (list 3 2 "* Item\n  - note\n  \n")))
      (mycheck "o-text-mode" (equal (mm-open 'my-move-open-below 'text-mode "aaa\n  bbb\n" 1 nil)
                                    (list 2 0 "aaa\n\n  bbb\n")))
      (mycheck "o-visual-line-logical"
               (equal (with-temp-buffer
                        (visual-line-mode 1) (c-mode)
                        (insert (make-string 200 ?x)) (insert "\ntail\n") (goto-char 100)
                        (let ((current-prefix-arg nil)) (my-move-open-below))
                        (list (line-number-at-pos) (current-column)))
                      (list 2 0)))
      (mycheck "o-empty-buffer"
               (equal (with-temp-buffer (c-mode) (my-move-open-below)
                        (list (line-number-at-pos) (current-column) (buffer-string)))
                      (list 2 0 "\n")))
      (mycheck "O-empty-buffer"
               (equal (with-temp-buffer (c-mode) (my-move-open-above)
                        (list (line-number-at-pos) (current-column) (buffer-string)))
                      (list 1 0 "\n")))
      (mycheck "o-read-only-signals"
               (with-current-buffer (get-buffer-create "*mm-ro*")
                 (c-mode) (erase-buffer) (insert "abc\n") (setq buffer-read-only t)
                 (goto-char (point-min)) (my-move-mode 1)
                 (let ((err (condition-case e (progn (my-move-open-below) nil) (error (car e)))))
                   (prog1 (and (eq err 'buffer-read-only) (equal (buffer-string) "abc\n")
                               (my-move-mode))
                     (setq buffer-read-only nil) (my-move-mode 0)))))
      (mycheck "o-direct-call-when-mode-off"
               (progn (my-move-mode 0)
                      (equal (mm-open 'my-move-open-below 'fundamental-mode "aaa\n" 1 nil)
                             (list 2 0 "aaa\n\n"))))
      (mycheck "o-turns-mode-off"
               (with-current-buffer (get-buffer-create "*mm-off*")
                 (c-mode) (erase-buffer) (insert "aaa\n") (goto-char (point-min))
                 (my-move-mode 1) (my-move-open-below)
                 (prog1 (not my-move-mode) (my-move-mode 0))))
      (mycheck "O-turns-mode-off"
               (with-current-buffer (get-buffer-create "*mm-off2*")
                 (c-mode) (erase-buffer) (insert "aaa\n") (goto-char (point-min))
                 (my-move-mode 1) (my-move-open-above)
                 (prog1 (not my-move-mode) (my-move-mode 0)))))))
```

- [ ] **Step 2: 跑探针确认失败**

Run: `~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/open-check.el 2>&1 | grep -aE "^(PASS|FAIL)"`
Expected: 只有 `FAIL open-defined` 一行（其余被 `when` 跳过）。若还有别的行 → 停：说明块没被 tangle 或文件写错位置。

- [ ] **Step 3: 实现开新行层** —— 新 Org 节里一个 `emacs-lisp` 块。helper 与两个命令的签名按 Interfaces 块；下面是签名与测试都定不出的两处，照抄：

```elisp
(defun my-move--target-line ()
  "正整数计数当行号；nil / 0 / 负数（C--）当当前行。"
  (let ((c (my-move--count)))
    (if (and current-prefix-arg (> c 0)) c (line-number-at-pos))))

(defun my-move--goto-line-preserved (n)
  "移到第 N 行并保留列（越界时 forward-line 自己停在 buffer 边界）。"
  (let ((col (current-column)))
    (forward-line (- n (line-number-at-pos)))
    (move-to-column col)))
```

- `my-move-open-below`：先定目标行、必要时 `my-move--goto-line-preserved`，**再**取 `my-move--indent-string`（顺序反了就抄错行）；然后 `(goto-char (line-end-position))` + `(insert "\n" indent)` —— 一次 `insert` 调用；最后 `(my-move-mode 0)`。
- `my-move-open-above`：同样先定目标行与 indent，然后 `(goto-char (line-beginning-position))`（**必须在插入之前**，否则会把当前行切开），`(let ((target (+ (line-beginning-position) (length indent)))) (insert (concat indent "\n")) (goto-char target))`；最后 `(my-move-mode 0)`。
- 两个命令都不接参数、都不动 `my-move--count` 的现有实现（`C-u` → 4 由它给出）。
- 缩进写法已实测过（基线 21）：直接用 `insert`，不要 `newline`、不需要 `electric-indent-chars` 兜子。

- [ ] **Step 4: 跑探针确认通过**

Run: `~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/open-check.el 2>&1 | grep -acE "^FAIL"`
Expected: `0`。任何 FAIL → superpowers:systematic-debugging；改期望值必须记 Ruling 并说明与 vim 语义的偏离。

- [ ] **Step 5: 提交**

```bash
cd ~/.emacs.d && git add plugins/move.org && git commit -m "plugins/move: 开新行层 my-move-open-below / my-move-open-above（抄前导空白，关 move mode）"
```

---

### Task 2: 派发层接线（`'open` 判定 + dispatch 分支）+ 全量回归

**Files:**
- Modify: `~/.emacs.d/plugins/move.org`（「派发层」块：`my-move--decision`、`my-move--dispatch`，并新增 `my-move-open-alist` / `my-move--open-for`）
- Test: `/tmp/open-check.el`（追加派发断言与既有回归断言）

**Interfaces:**
- Consumes: Task 1 的 `my-move-open-below` / `my-move-open-above`（都是无参 `interactive`）。
- Produces:
  - `my-move-open-alist` —— defconst：`'((?o . my-move-open-below) (?O . my-move-open-above))`
  - `(my-move--open-for KEY)` → 命令符号或 nil
  - `my-move--decision` 的返回符号集合扩为：`motion / open / exit / through / prefix / block`（其余不变）

- [ ] **Step 1: 追加失败探针**（接在 `/tmp/open-check.el` 末尾；`mm-decision` 需要在真实 mode buffer 里问判定）

```elisp
(mycheck "open-alist-defined"
         (and (boundp 'my-move-open-alist)
              (equal my-move-open-alist '((?o . my-move-open-below) (?O . my-move-open-above)))))
(defun mm-decision (key mode)
  (with-current-buffer (get-buffer-create "*mm-decision*")
    (funcall mode) (erase-buffer) (insert "int main(void) {\n\treturn 0;\n}")
    (my-move-mode 1)
    (prog1 (my-move--decision key) (my-move-mode 0))))
(when (boundp 'my-move-open-alist)
  (mycheck "decision-open-lower-o" (eq (mm-decision ?o 'c-mode) 'open))
  (mycheck "decision-open-upper-O" (eq (mm-decision ?O 'c-mode) 'open))
  (mycheck "decision-o-yields-to-command"
           (with-current-buffer (get-buffer-create "*mm-decision-cmd*")
             (c-mode) (erase-buffer) (insert "int main(void) {\n\treturn 0;\n}")
             (local-set-key ?o #'previous-line) (local-set-key ?O #'next-line)
             (my-move-mode 1)
             (prog1 (and (eq (my-move--decision ?o) 'through)
                         (eq (my-move--decision ?O) 'through))
               (my-move-mode 0))))
  (mycheck "decision-o-exempt-dired" (and (eq (mm-decision ?o 'dired-mode) 'through)
                                          (eq (mm-decision ?O 'dired-mode) 'through)))
  (mycheck "decision-o-still-motion-untouched"
           (and (eq (mm-decision ?h 'c-mode) 'motion) (eq (mm-decision ?l 'c-mode) 'motion)
                (eq (mm-decision ?w 'c-mode) 'motion) (eq (mm-decision ?e 'c-mode) 'motion)
                (eq (mm-decision ?$ 'c-mode) 'motion) (eq (mm-decision ?% 'c-mode) 'motion)
                (eq (mm-decision ?j 'c-mode) 'motion) (eq (mm-decision ?k 'c-mode) 'motion)))
  (mycheck "decision-exit-i-still" (eq (mm-decision ?i 'c-mode) 'exit))
  (mycheck "decision-block-untouched" (and (eq (mm-decision ?q 'c-mode) 'block)
                                           (eq (mm-decision ?u 'c-mode) 'block)))
  (mycheck "dispatch-o-opens-and-exits"
           (with-current-buffer (get-buffer-create "*mm-dispatch-o*")
             (c-mode) (erase-buffer) (insert "aaa\n") (goto-char (point-min))
             (my-move-mode 1) (my-move--dispatch ?o)
             (prog1 (and (equal (buffer-string) "aaa\n\n") (not my-move-mode))
               (my-move-mode 0))))
  (mycheck "dispatch-O-opens-and-exits"
           (with-current-buffer (get-buffer-create "*mm-dispatch-O*")
             (c-mode) (erase-buffer) (insert "aaa\n") (goto-char (point-min))
             (my-move-mode 1) (my-move--dispatch ?O)
             (prog1 (and (equal (buffer-string) "\naaa\n") (not my-move-mode))
               (my-move-mode 0)))))
;; 既有回归（Task 2 只动判定表，这些一条都不许变）
(dolist (pair '(("C-s" . swiper) ("C-n" . git-gutter:next-hunk) ("C-p" . git-gutter:previous-hunk)
                ("C-w" . kill-region) ("<f8>" . treemacs) ("C-x g" . magit-status)))
  (mycheck (format "regression-key-%s" (car pair)) (eq (lookup-key global-map (kbd (car pair))) (cdr pair))))
(dolist (pair '(("M-b" . backward-word) ("M-f" . forward-word) ("M-d" . kill-word)
                ("M-q" . fill-paragraph) ("M-v" . scroll-down-command) ("M-y" . yank-pop)
                ("M-z" . zap-to-char) ("M-h" . my-move-latch-left) ("M-l" . my-move-latch-right)
                ("M-j" . my-move-latch-down) ("M-k" . my-move-latch-up)
                ("M-w" . my-move-latch-word-forward) ("M-e" . my-move-latch-word-end)
                ("M-$" . my-move-latch-line-end) ("M-%" . my-move-latch-jump-matching)))
  (mycheck (format "regression-meta-%s" (car pair)) (eq (lookup-key global-map (kbd (car pair))) (cdr pair))))
(mycheck "regression-meta-M-x" (memq (lookup-key global-map (kbd "M-x")) '(helm-M-x execute-extended-command)))
(mycheck "regression-meta-M-g-prefix" (keymapp (lookup-key global-map (kbd "M-g"))))
(mycheck "regression-meta-M-s-prefix" (keymapp (lookup-key global-map (kbd "M-s"))))
(mycheck "regression-emulation-entry-last"
         (equal (car (last (mapcar #'car emulation-mode-map-alists))) 'my-move-mode))
(mycheck "regression-keymap-covers-o-O"
         (and (commandp (lookup-key my-move-mode-map (vector ?o)))
              (commandp (lookup-key my-move-mode-map (vector ?O)))))
(mycheck "regression-motion-semantics"
         (and (equal (let ((current-prefix-arg nil)) (with-temp-buffer (c-mode) (insert "foo(bar)[baz]{qux}")
                      (goto-char (point-min)) (my-move-word-forward 1) (1- (point)))) 3)
              (equal (let ((current-prefix-arg nil)) (with-temp-buffer (c-mode) (insert "foo(bar)[baz]{qux}")
                      (goto-char (point-min)) (my-move-word-end 1) (1- (point)))) 2)))
```

- [ ] **Step 2: 跑探针确认失败**

Run: `~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/open-check.el 2>&1 | grep -aE "^(PASS|FAIL)"`
Expected: `FAIL open-alist-defined`、`FAIL decision-open-lower-o`、`FAIL dispatch-o-opens-and-exits`（以及 `O` 版）；Task 1 那批仍全 `PASS`；`regression-*` 全 `PASS`。

- [ ] **Step 3: 接线** —— 只改派发层的 Org 块，三处：

```elisp
  (defconst my-move-open-alist
    '((?o . my-move-open-below) (?O . my-move-open-above))
    "开新行的两个键：字符码 → 命令。与 `my-move-motion-alist` 分开，motion 层保持纯移动。")

  (defun my-move--open-for (key)
    (cdr (assq key my-move-open-alist)))
```

`my-move--decision` 里，在「原绑定是 `self-insert-command` 或 nil」那条分支的 `cond` 中，`'motion` 之后、`((eq key ?i) 'exit)` 之前插 `(my-move--open-for key) 'open`；分支顺序与判定语义别动。`my-move--dispatch` 加一条 `((eq decision 'open) (call-interactively (my-move--open-for key)))` —— 走 `call-interactively` 而不是现有「统一传计数」那条，因为这里的计数是行号（Task 1 的命令自己读 `current-prefix-arg`）。

keymap **不用改**：现有 `(dolist (k (append (number-sequence ?a ?z) (number-sequence ?A ?Z) (list ?$ ?%))) ...` 已把 `o` / `O` 接进派发器。

- [ ] **Step 4: 跑探针确认通过**

Run: `~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/open-check.el 2>&1 | grep -acE "^FAIL"`
Expected: `0`。

- [ ] **Step 5: 跑旧的全量回归**（若存在；不在就在 ledger 记一句「旧探针文件已被 /tmp 清理，本轮由新断言 + Task 3 pty 承担」）

```bash
ls /tmp/move-check.el >/dev/null 2>&1 && ~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el \
  --load /tmp/move-check.el 2>&1 | grep -acE "^FAIL"
```
Expected: `0`（`/tmp/move-check.el` 不在则跳过，记进 ledger）。

- [ ] **Step 6: 提交**

```bash
cd ~/.emacs.d && git add plugins/move.org && git commit -m "plugins/move: 派发层接管 o / O（'open 判定 + call-interactively 派发）"
```

---

### Task 3: 真实终端实测 + `shortcut.md` 文档 + spec 回填

**Files:**
- Create: `/tmp/move-open-pty-common.el`、`/tmp/move-open-pty-<N>.el`（N＝轮次）
- Modify: `~/.emacs.d/shortcut.md`（1.1 节、14.2 按键表、14.3 语义表、第 13 节注意事项）
- Modify: `~/.emacs.d/docs/superpowers/specs/2026-12-11-move-mode-open-line-design.md`（「留给 builder 的部分」两节换成实测结论）
- Test: `/tmp/open-check.el`、`/tmp/ptydrive.py`（已存在：等 `/tmp/move-open-pty-ready.txt`、按 `|` 分段喂键）

**Interfaces:**
- Consumes: Task 1 的两个命令、Task 2 的 `my-move-open-alist` 与 `'open` 判定。
- Produces: 无新代码接口；产出真终端实测结论与 `shortcut.md` 的 `o` / `O` 段落。

- [ ] **Step 1: 写 pty 公共脚本** `/tmp/move-open-pty-common.el`（顶层求值；读 `mm-round`；建本轮 buffer、装钩子；`mm-report` 往 `/tmp/move-open-pty-report.txt` 追加 `PASS`/`FAIL` 行，只打印名字与数字/布尔，别打印 buffer 内容；就绪后 `(touch "/tmp/move-open-pty-ready.txt")`，再 `(run-at-time 4 nil #'mm-report)`）：
- 共用样本 buffer `*mm-open*`（c-mode，内容 5 行，轮 1–4 用；point 起点写在 `mm-round` 分支里）：

```
int main(void) {
	return 0;
}
alpha
beta
```

- 轮 5 用 `*mm-open-dired*`：`(dired "/tmp")` 前先 `(write-region "x\n" nil "/tmp/mm-open-target.txt")`，再 `(dired "/tmp")`、`(search-forward "mm-open-target.txt")` 把 point 放到那个文件名上。
- 轮 6 用 `*mm-open*`，并 `(global-set-key (kbd "C-o") 'isearch-forward)`（`C-o` 在本配置里是故意空出来的）。
- 钩子：`(add-hook 'my-move-mode-hook (lambda () (push (list (line-number-at-pos) (current-column)) mm-mode-obs)))`；`(add-hook 'isearch-mode-end-hook (lambda () (setq mm-isearch-string isearch-string)))`。

每轮命令与断言（期望值来自「实测基线」，喂键按现有 `/tmp/ptydrive.py` 的 Emacs 风格键串写）。`\eh`（`ESC h`）只用来进 mode —— 它顺带向左一格，不影响 `o` / `O` 的落点（两者都先归一到逻辑行尾 / 行首）：

| 轮 | 起点 | 喂键 | 断言名 | 期望 |
|---|---|---|---|---|
| 1 | 第 2 行 `back-to-indentation` | `'\eh|o'` | `pty-o-new-line-has-tab` | 第 3 行内容恰为一个 TAB（抄上一行缩进） |
| 1 |  |  | `pty-o-point-after-indent` | 结束时 `(list (line-number-at-pos) (current-column))` = `(3 8)` |
| 1 |  |  | `pty-mode-off-after-o` | `my-move-mode` 为 nil |
| 2 | 同上 | `'\eh|o|XYZ'` | `pty-typing-after-o` | 第 3 行内容 = `<TAB>XYZ`（`o` 之后打字直接生效，不必再按 `i`） |
| 3 | 同上 | `'\eh|\C-u|o'` | `pty-o-count-Cu-target-line` | 新空白行出现在**第 5 行**（`C-u` → 行号 4 → 其下方），结束 point 在第 5 行第 0 列 |
| 4 | 同上 | `'\eh|O'` | `pty-O-above-keeps-original` | 第 3 行内容 = `<TAB>return 0;`（原行未被切开、缩进未变），第 2 行内容 = 单个 TAB，结束 point = `(2 8)` |
| 5 | dired，point 在 `mm-open-target.txt` 上 | `'\eh|o'` | `pty-dired-o-still-other-window` | 出现第二个窗口且其 buffer  visiting `/tmp/mm-open-target.txt`；dired buffer 内容未变 |
| 5 |  |  | `pty-dired-mode-still-on` | `my-move-mode` 非 nil（豁免只让路单个键） |
| 6 | 第 2 行 | `'\eh|\Co|oabc|\C-g'` | `pty-isearch-accepts-o` | `mm-isearch-string` = `"oabc"`（mode ON 时 isearch 里 `o` 仍是字母） |
| 7 | 空 buffer `*mm-open-typing*`（`fundamental-mode`，`my-move-mode` 先显式关闭） | `'o'` | `pty-typed-o-when-mode-off` | buffer 内容 = `"o"`（打字不受影响） |

- [ ] **Step 2: 逐轮跑并核对**

```bash
cd /tmp && rm -f /tmp/move-open-pty-report.txt
for r in 1 2 3 4 5 6 7; do
  printf '(defconst mm-round %d)\n(load "/tmp/move-open-pty-common.el")\n' $r > /tmp/move-open-pty-$r.el
done
timeout 120 python3 /tmp/ptydrive.py /tmp/move-open-pty-1.el '\eh|o'      >/dev/null 2>&1
timeout 120 python3 /tmp/ptydrive.py /tmp/move-open-pty-2.el '\eh|o|XYZ' >/dev/null 2>&1
# …轮 3–7 同理，喂键按上表
grep -aE "^(PASS|FAIL)" /tmp/move-open-pty-report.txt
```
Expected: 11 条断言全 `PASS`，`FAIL` 计数 0。任何 FAIL → superpowers:systematic-debugging 找根因再改 `plugins/move.org`；改断言必须记 Ruling。

- [ ] **Step 3: 批处理全量回归收尾**

```bash
~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/open-check.el 2>&1 | grep -acE "^FAIL"
~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el --load /tmp/open-check.el 2>&1 | grep -acE "^PASS"
~/.local/bin/emacs -Q --batch --load ~/.emacs.d/init.el 2>&1 | grep -aci "^error" | head -1
```
Expected: FAIL `0`；PASS 计数（应 ≥ 30）记进 ledger；启动 0 error。

- [ ] **Step 4: 回填 spec 的「留给 builder 的部分」** —— 把两小节换成实测结论：缩进用单次 `insert`（`electric-indent-mode` 为 t 时三种写法逐字节相同，见基线 21）；前导空白用 `buffer-substring-no-properties` 取 `line-beginning-position`→`back-to-indentation` 的原字符，不做 tab↔空格换算；补一条踩过的坑：`O` 必须 `(goto-char (line-beginning-position))` 之后再插入，否则切开当前行。

- [ ] **Step 5: 写 `shortcut.md`** 四处：
  1. 1.1 节：那句「只提供移动，不提供 operator / visual / search」后面补一句 —— 另有 `o` / `O` 开新行并回到打字态。
  2. 14.2 mode ON 按键表：加 `o`（下方开新行 + 关闭模式）与 `O`（上方开新行 + 关闭模式）两行；「其它 `a–z` / `A–Z` 不写入」那行改成「除 `o` / `O` 外」。
  3. 14.3 语义表：加 `o` / `O` 两行，写明「抄当前行的前导空白（tab 是 tab、空格是空格）」、「计数当**行号**：`5o` = 先把光标放到第 5 行再在其下开一行；`C-- o` / `0o` = 当前行」、「按完 `<M>` 消失，可以直接打字」。
  4. 第 13 节注意事项：加一条 —— 只读 buffer 里按 `o` / `O` 会报 `buffer-read-only` 且模式不退出；dired 的 `o` / `O` 归 dired 自己。

- [ ] **Step 6: 提交**

```bash
cd ~/.emacs.d && git add plugins/move.org shortcut.md docs/superpowers && git commit -m "move mode: o / O 开新行 —— 真终端实测、spec 回填与按键文档"
```

---

## Ledger（执行时往下追加）

| 任务 | 批处理 FAIL/PASS 计数 | pty 断言 | 备注（Ruling、偏离、跳过） |
|---|---|---|---|
| Task 1 | | | |
| Task 2 | | | |
| Task 3 | | | |
