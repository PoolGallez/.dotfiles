;;; post-init.el --- Packages configuration for Minimal Emacs Config -*- no-byte-compile: t; lexical-binding: t; -*-

(defvar glz/platform
  (cond ((eq system-type 'windows-nt) 'windows)
        ((eq system-type 'gnu/linux)  'linux)
        ((eq system-type 'android)    'android)
        (t 'linux))
  "Current platform symbol: windows, linux, or android.")

(defvar glz/enable-org-roam
  (or (memq glz/platform '(linux))
      (and (eq glz/platform 'android)
           (fboundp 'sqlite-available-p)
           (sqlite-available-p)))
  "Org Roam's database wants Emacs's built-in SQLite. On Android the
alternative is a native module that needs a C compiler at runtime, which
isn't available, so this probes for the built-in support instead of
assuming the platform has it.")
(defvar glz/enable-org-roam-ui     (memq glz/platform '(linux)))
(defvar glz/enable-forge           (memq glz/platform '(linux)))
(defvar glz/enable-nix             (memq glz/platform '(linux)))
(defvar glz/enable-testfall        (memq glz/platform '(windows)))
(defvar glz/enable-anforderungen   (memq glz/platform '(windows)))
(defvar glz/enable-canape-par      (memq glz/platform '(windows)))
(defvar glz/enable-lsp-c           (memq glz/platform '(windows linux)))
(defvar glz/enable-latex-preview   (memq glz/platform '(windows linux)))
(defvar glz/enable-open-externally (memq glz/platform '(windows linux)))
(defvar glz/enable-magit
  (or (memq glz/platform '(windows linux))
      (and (eq glz/platform 'android) (executable-find "git")))
  "Needs the real git binary, which on Android only exists via the Termux
PATH bridge (see Pre-Early-Init) once the shared-UID setup is done. Probes
for it instead of assuming, same pattern as the Org Roam sqlite check.")
(defvar glz/enable-pdf-tools       (memq glz/platform '(windows linux)))
(defvar glz/enable-sprint          (memq glz/platform '(linux android)))

(defvar glz/org-directory
  (pcase glz/platform
    ('windows "~/PKDB/")
    ('linux   "~/PKDB/")
    ('android "/data/data/com.termux/files/home/PKDB/")) ;; from android to have normal syncthin, please run android request ... access, then create a folder under the root of the device called PKDB, the path should be then the following and should work
  "Root directory for all org files.")

(defvar glz/org-notes-directory (concat glz/org-directory "Notes/")
  "Directory for long, structured notes.")

(defvar glz/org-roam-directory (concat glz/org-directory "roam/")
  "Directory for the org-roam Zettelkasten.")

(defvar glz/org-sprint-directory (concat glz/org-directory "Athletics/Sprint/")
  "Directory of the sprint training system files (used by sprint.el when `glz/enable-sprint' is set).")

(defvar glz/org-files
  '(("Tasks.org"     . "#+title: Tasks\n\n* Tasks\n")
    ("Calendar.org"  . "#+title: Calendar\n\n")
    ("Birthdays.org" . "#+title: Birthdays\n\n")
    ("Archive.org"   . "#+title: Archive\n\n")
    ("Health.org"    . "#+title: Health\n#+STARTUP: overview\n\n* Weight\nWeekly weigh-in (SPC o c w): same scale, in the morning, after the toilet, before eating\nor drinking, in underwear.  One row per weigh-in; sprint.el reads this table.\n\n| Date | kg | Note |\n|------+----+------|\n")
    ("Keep.org"      . "#+title: Keep\n#+STARTUP: overview\n\n* Notes\nQuick notes and checklists (SPC n).  Newest first; tag :pinned: to keep one on top.\n"))
  "Org files in `glz/org-directory' with their initial content.")

(defun glz/org-file (name)
  "Return the absolute path of NAME inside `glz/org-directory'."
  (expand-file-name name glz/org-directory))

(defun glz/org-ensure-structure ()
  "Create the PKDB folders and org files if they do not exist yet."
  (dolist (dir (append (list glz/org-directory glz/org-notes-directory glz/org-roam-directory)
                      (when glz/enable-sprint (list glz/org-sprint-directory))))
    (make-directory (expand-file-name dir) t))
  (dolist (file glz/org-files)
    (let ((path (glz/org-file (car file))))
      (unless (file-exists-p path)
        (with-temp-file path (insert (cdr file)))))))

;; On Android the directory is a document-provider path that only works once
;; access was granted, so a failure here must not abort startup.
(condition-case err
    (glz/org-ensure-structure)
  (error (message "PKDB setup failed (%s): %S" glz/org-directory err)))

;; On Windows, Emacs GUI does not inherit the system PATH.  Add Git's unix
;; tools (diff, grep, find, ...) and clangd for the C/C++ LSP — adjust the
;; clangd path if your clangd.exe lives elsewhere.
(when (eq glz/platform 'windows)
  (dolist (dir '("C:/Program Files/Git/usr/bin" "C:/Tools/clangd_22.1.6/bin"))
    (when (file-directory-p dir)
      (add-to-list 'exec-path dir)
      (setenv "PATH" (concat dir ";" (getenv "PATH"))))))

(defun glz/load-local (file)
  "Load FILE from `user-emacs-directory', or warn if it is missing.
Return non-nil when it was loaded."
  (let ((f (expand-file-name file user-emacs-directory)))
    (if (file-exists-p f)
        (progn (load-file f) t)
      (message "Warning: %s not found, skipping" f)
      nil)))

(when (eq glz/platform 'android)
  (when (fboundp 'pixel-scroll-precision-mode)
    (pixel-scroll-precision-mode 1))
  ;; Point by default to the Termux home, where Syncthing puts the files.
  (setq default-directory "/data/data/com.termux/files/home/")
  (setq overriding-text-conversion-style nil)
  (setq touch-screen-precision-scroll t
        touch-screen-word-select t
        touch-screen-extend-selection t
        touch-screen-preview-select t)
  (set-face-attribute 'default nil :height 130)

  ;; ── Back ──────────────────────────────────────────────────────────────
  (defun glz/android-back ()
    "Leave the minibuffer, close a split window or go to the previous buffer.
A capture is never dropped by accident: there it only reminds of the keys."
    (interactive)
    (cond ((active-minibuffer-window) (abort-recursive-edit))
          ((bound-and-true-p org-capture-mode)
           (message "Capture: ✓ (C-c C-c) saves, ✗ (C-c C-k) aborts"))
          ((window-parameter nil 'quit-restore) (quit-window))
          ((not (one-window-p t)) (delete-window))
          (t (previous-buffer))))
  (global-set-key [XF86Back] #'glz/android-back)
  (define-key minibuffer-local-map [XF86Back] #'abort-recursive-edit)

  ;; ── Tool bar ──────────────────────────────────────────────────────────
  (defun glz/run-key (key)
    "Run what KEY (a `kbd' string) is bound to in the current buffer."
    (let ((cmd (key-binding (kbd key))))
      (if (commandp cmd) (call-interactively cmd) (message "%s does nothing here" key))))
  (defun glz/finish-key () "Finish: run C-c C-c." (interactive) (glz/run-key "C-c C-c"))
  (defun glz/abort-key () "Abort: run C-c C-k." (interactive) (glz/run-key "C-c C-k"))

  ;; Android only shows the keyboard by itself on a tap in editable text or
  ;; in the minibuffer; read-only buffers (dashboard, agenda) never get it.
  (defun glz/show-keyboard ()
    "Show the on-screen keyboard (Android Back hides it again)."
    (interactive)
    (frame-toggle-on-screen-keyboard (selected-frame) nil))
  ;; glz/toggle-map is created in the Meow section, further down.
  (with-eval-after-load 'meow
    (define-key glz/toggle-map "k" #'glz/show-keyboard)
    (with-eval-after-load 'which-key
      (which-key-add-keymap-based-replacements glz/toggle-map "k" "keyboard")))

  ;; Emacs has no keyboard icon, so this one is drawn here (# = ink), in the
  ;; same format and colours as the built-in black-and-white icons: a PBM
  ;; bitmap with the foreground and background of the `tool-bar' face.
  ;; Like the built-in icons it is computed when the bar is drawn, so it
  ;; follows the theme (loaded after this section).
  (defconst glz/keyboard-icon-rows
    '("........................"
      "........................"
      "........................"
      "........................"
      "........................"
      ".######################."
      ".#....................#."
      ".#.##.##.##.##.##.##..#."
      ".#.##.##.##.##.##.##..#."
      ".#....................#."
      ".#..##.##.##.##.##.##.#."
      ".#..##.##.##.##.##.##.#."
      ".#....................#."
      ".#.##..##########..##.#."
      ".#.##..##########..##.#."
      ".#....................#."
      ".######################."
      "........................"
      "........................"
      "........................"
      "........................"
      "........................"
      "........................"
      "........................")
    "The keyboard icon, # = ink.")

  (defun glz/keyboard-icon ()
    "The keyboard icon as a PBM image in the colours of the `tool-bar' face."
    (let ((fg (face-attribute 'tool-bar :foreground))
          (bg (face-attribute 'tool-bar :background)))
      (apply #'create-image
             (concat "P1\n24 24\n"
                     (mapconcat (lambda (row) (string-replace "." "0 " (string-replace "#" "1 " row)))
                                glz/keyboard-icon-rows "\n"))
             'pbm t
             (append (unless (eq fg 'unspecified) (list :foreground fg))
                     (unless (eq bg 'unspecified) (list :background bg))))))

  ;; The usual Emacs buttons (open, cut, copy, paste, search, ...) plus the
  ;; phone ones.  The keyboard sits next to home, so it is never cut off.
  (defconst glz/tool-bar-map
    (let ((map (make-sparse-keymap)))
      (dolist (item '(("home" glz/dashboard "Dashboard")
                      keyboard
                      ("new" org-capture "Capture")
                      ("unchecked" glz/org-todo-menu "TODO state / clock"
                       :enable (derived-mode-p 'org-mode 'org-agenda-mode))
                      ("left-arrow" glz/android-back "Back")
                      sep
                      ("open" find-file "Open or create a file")
                      ("diropen" dired "Open a folder")
                      ("close" kill-current-buffer "Close this buffer")
                      ("save" save-buffer "Save")
                      ("undo" undo "Undo")
                      sep
                      ("cut" clipboard-kill-region "Cut" :enable (use-region-p))
                      ("copy" clipboard-kill-ring-save "Copy" :enable (use-region-p))
                      ("paste" clipboard-yank "Paste")
                      ("search" isearch-forward "Search")
                      sep
                      ("checked" glz/finish-key "Finish (C-c C-c)"
                       :enable (commandp (key-binding (kbd "C-c C-c"))))
                      ("cancel" glz/abort-key "Abort (C-c C-k)"
                       :enable (commandp (key-binding (kbd "C-c C-k"))))))
        (pcase item
          ('sep (define-key-after map (vector (gensym "sep")) menu-bar-separator))
          ('keyboard (define-key-after map [glz/show-keyboard]
                       `(menu-item "Keyboard" glz/show-keyboard :help "Show the keyboard"
                                   :image (glz/keyboard-icon))))
          (`(,icon ,cmd ,help . ,props)
           (apply #'tool-bar-local-item icon cmd cmd map :help help props))))
      map)
    "Tool bar of the Android frames.")

  ;; minimal-emacs runs `minimal-emacs--setup-toolbar' right after init.el
  ;; (which loads this file) and it calls `tool-bar-setup', which would add
  ;; the desktop buttons (new, open, cut, copy, paste, isearch, ...) to the
  ;; default map, i.e. to ours.  Removing that hook from here is too late:
  ;; it is already running.  Replacing the function works, because the hook
  ;; calls it by name afterwards.
  (advice-add 'minimal-emacs--setup-toolbar :override #'ignore)
  (setq-default tool-bar-map glz/tool-bar-map)

  ;; ── Every buffer in the selected window ───────────────────────────────
  (defconst glz/android-split-buffers
    '("\\`\\*Completions\\*" "\\`\\*Org Select\\*" "\\`\\*Agenda Commands\\*"
      "\\`\\*Org Links\\*" "\\`\\*Org Attach\\*" "\\`\\*Calendar\\*"
      "\\`\\*Embark Actions\\*" "\\`\\*Warnings\\*" "\\`\\*Choices\\*")
    "Buffers that stay temporary split windows on Android.")

  (defun glz/android-full-window-p (buffer _action)
    "Non-nil if BUFFER should replace the selected window's buffer.
Hidden buffers (name starting with a space: which-key, transient, ...) and
`glz/android-split-buffers' keep their usual small window."
    (let ((name (if (stringp buffer) buffer (buffer-name buffer))))
      (not (or (string-prefix-p " " name)
               (seq-some (lambda (re) (string-match-p re name)) glz/android-split-buffers)))))

  ;; `inhibit-same-window' nil wins over a caller asking for "another
  ;; window" (pop-to-buffer t, switch-to-buffer-other-window, ...), because
  ;; this entry's alist comes first.
  (add-to-list 'display-buffer-alist
               '(glz/android-full-window-p
                 (display-buffer-reuse-window display-buffer-same-window)
                 (inhibit-same-window . nil)))

  ;; Org binds `display-buffer-alist' to nil around its own windows.
  (setq org-agenda-window-setup 'current-window
        org-agenda-restore-windows-after-quit t
        org-src-window-setup 'current-window)
  (add-hook 'org-capture-mode-hook #'delete-other-windows)

  ;; ── Minibuffer and mode line ──────────────────────────────────────────
  (with-eval-after-load 'vertico
    (vertico-mouse-mode 1))
  (setq doom-modeline-buffer-file-name-style 'buffer-name
        doom-modeline-buffer-encoding nil
        doom-modeline-minor-modes nil
        doom-modeline-workspace-name nil))

(column-number-mode 1)

(setq visible-bell t)

(setq-default tab-width 2)

(add-hook 'prog-mode-hook #'display-line-numbers-mode)

(setq initial-major-mode 'lisp-interaction-mode)
(setq initial-scratch-message
      ";; This buffer is for text that is not saved, and for Lisp evaluation.\n;; To create a file, visit it with `\\[find-file]' and enter text in its buffer.\n\n")

(defconst glz/unicode-fallbacks
  '((?→ . "->") (?← . "<-") (?↑ . "^") (?↓ . "v") (?▲ . "^") (?▾ . "v")
    (?· . ".") (?… . "...") (?• . "*") (?« . "<<") (?» . ">>")
    (?— . "-") (?– . "-") (?− . "-") (?─ . "-") (?━ . "=")
    (?× . "x") (?≈ . "~") (?≥ . ">=") (?✓ . "+") (?✗ . "x") (?📌 . "*")
    (?◉ . "*") (?○ . "o") (?● . "*"))
  "Non-ASCII symbols the config shows, with ASCII stand-ins for fonts that lack them.")

(defun glz/glyph (preferred fallback)
  "PREFERRED if a font can display it, else FALLBACK.
Before any graphical frame exists (a daemon starting up), PREFERRED."
  (if (or (not (display-graphic-p))
          (seq-every-p #'char-displayable-p preferred))
      preferred
    fallback))

(defvar glz/unicode-check-hook nil
  "Run once a graphical frame exists, to choose symbols with `glz/glyph'.")

(defvar glz/unicode-checked nil "Non-nil once `glz/unicode-check' ran on a graphical frame.")

(defun glz/unicode-check (&rest _)
  "Replace the symbols no font can display, once, on the first graphical frame."
  (when (and (not glz/unicode-checked) (display-graphic-p))
    (setq glz/unicode-checked t)
    (pcase-dolist (`(,char . ,ascii) glz/unicode-fallbacks)
      (unless (char-displayable-p char)
        (set-char-table-range glyphless-char-display char ascii)))
    (run-hooks 'glz/unicode-check-hook)))

(add-hook 'emacs-startup-hook #'glz/unicode-check)
(add-hook 'server-after-make-frame-hook #'glz/unicode-check)

;; Meow overrides select-enable-clipboard with its own variable inside meow-save.
;; Setting meow-use-clipboard is the correct way to enable clipboard sync with Meow.
(setq meow-use-clipboard t)

(global-set-key (kbd "<escape>") 'keyboard-escape-quit)

(use-package mwheel
  :ensure nil
  :custom
  (mouse-wheel-tilt-scroll t))

(use-package compile-angel
  :demand t
  :config
  (setq package-native-compile nil)
  (setq compile-angel-verbose t)

  ;; Exclude init files from compilation to avoid subtle issues
  (push "/init.el" compile-angel-excluded-files)
  (push "/early-init.el" compile-angel-excluded-files)
  (push "/pre-init.el" compile-angel-excluded-files)
  (push "/post-init.el" compile-angel-excluded-files)
  (push "/pre-early-init.el" compile-angel-excluded-files)
  (push "/post-early-init.el" compile-angel-excluded-files)

  ;; compile-angel has no option to redirect .elc output elsewhere — byte
  ;; compilation always writes next to the source. These three are small,
  ;; load-once personal modes (loaded via load-file, not use-package), so
  ;; the native-comp speedup isn't worth the .elc clutter sitting beside
  ;; them in the dotfiles-tracked directory.
  (push "/canape-par-mode.el" compile-angel-excluded-files)
  (push "/sprint.el" compile-angel-excluded-files)
  (push "/testfall-mode.el" compile-angel-excluded-files)
  (push "/anforderungen-mode.el" compile-angel-excluded-files)

  (compile-angel-on-load-mode 1))

(use-package doom-themes
  :config
  (let ((inhibit-redisplay t))
    (mapc #'disable-theme custom-enabled-themes)
    (load-theme 'doom-dracula t)))

(use-package all-the-icons
  :commands all-the-icons-install-fonts)

(use-package doom-modeline
  :hook (after-init . doom-modeline-mode)
  :custom (doom-modeline-height 15))

(use-package autorevert
  :ensure nil
  :hook (after-init . global-auto-revert-mode)
  :init
  ;; Android's storage is reached through a FUSE/SAF bridge where file-notify
  ;; support is unreliable, so global-auto-revert-mode falls back to this
  ;; poll interval on every buffer; a phone with no other process editing
  ;; the same files doesn't need 3s freshness and shouldn't wake the CPU
  ;; that often on battery.
  (setq auto-revert-interval (if (eq glz/platform 'android) 20 3)))

(use-package recentf
  :ensure nil
  :hook (after-init . recentf-mode)
  :init
  (setq recentf-auto-cleanup (if (daemonp) 300 'never))
  (setq recentf-exclude
        (list "\\.tar$" "\\.tbz2$" "\\.tbz$" "\\.tgz$" "\\.bz2$"
              "\\.bz$" "\\.gz$" "\\.gzip$" "\\.xz$" "\\.zip$"
              "\\.7z$" "\\.rar$"
              "COMMIT_EDITMSG\\'"
              "\\.\\(?:gz\\|gif\\|svg\\|png\\|jpe?g\\|bmp\\|xpm\\)$"
              "-autoloads\\.el$" "autoload\\.el$"))
  :config
  (add-hook 'kill-emacs-hook #'recentf-cleanup -90))

(use-package savehist
  :ensure nil
  :hook (after-init . savehist-mode)
  :init
  (setq savehist-autosave-interval 600))

(use-package saveplace
  :ensure nil
  :hook (after-init . save-place-mode)
  :init
  (setq save-place-limit 400))

(use-package winner
  :ensure nil
  :hook (after-init . winner-mode))

(use-package hl-line
  :ensure nil
  :hook (after-init . global-hl-line-mode))

(defun glz/cleanup-stale-auto-saves ()
  "Delete auto-save files older than 14 days from `auto-save-list-file-prefix'."
  (let* ((dir (file-name-directory auto-save-list-file-prefix))
         (cutoff (- (float-time) (* 14 24 60 60))))
    (when (file-directory-p dir)
      (dolist (file (directory-files dir t "\\`[^.]"))
        (when (and (file-regular-p file)
                   (< (float-time (file-attribute-modification-time
                                    (file-attributes file)))
                      cutoff))
          (delete-file file))))))

(run-with-idle-timer 30 nil #'glz/cleanup-stale-auto-saves)

(use-package vertico
  :custom
  (vertico-scroll-margin 0)
  (vertico-count (if (eq glz/platform 'android) 10 15))
  (vertico-resize nil)
  (vertico-cycle t)
  :bind (:map vertico-map
              ("C-j" . vertico-next)
              ("C-M-j" . vertico-next-group)
              ("C-k" . vertico-previous)
              ("C-M-k" . vertico-previous-group))
  :init
  (vertico-mode t))

(use-package vertico-directory
  :ensure nil                           ; bundled with vertico
  :after vertico
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

(use-package vertico-repeat
  :ensure nil                           ; bundled with vertico
  :after vertico
  :hook (minibuffer-setup . vertico-repeat-save)
  :config
  (with-eval-after-load 'savehist
    (add-to-list 'savehist-additional-variables 'vertico-repeat-history)))

(with-eval-after-load 'meow
  (meow-leader-define-key '("r" . vertico-repeat)))

(minibuffer-depth-indicate-mode 1)
(setq completion-ignore-case t
      read-file-name-completion-ignore-case t
      read-buffer-completion-ignore-case t)

(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  ;; basic first: exact paths and TRAMP hosts (/ssh:host:) complete too.
  (completion-category-overrides '((file (styles basic partial-completion))))
  (completion-category-defaults nil)
  (completion-pcm-leading-wildcard t))

(when-let* ((elc (locate-library "marginalia.elc")))
  (when (< emacs-major-version 31)
    (delete-file elc)))

(use-package marginalia
  :after compat
  :bind (:map minibuffer-local-map
              ("M-A" . marginalia-cycle))
  :hook (after-init . marginalia-mode))

(use-package embark
  :bind (("C-." . embark-act)
         ("C-;" . embark-dwim)
         ("C-h B" . embark-bindings))
  :init
  (setq prefix-help-command #'embark-prefix-help-command)
  :config
  (add-to-list 'display-buffer-alist
               '("\\`\\*Embark Collect \\(Live\\|Completions\\)\\*"
                 nil
                 (window-parameters (mode-line-format . none))))

  ;; Copy path or name of a buffer to the kill ring from any buffer picker.
  (defun glz/embark-copy-buffer-file-path (buffer)
    "Copy the full file path (or buffer name) of BUFFER to the kill ring."
    (interactive "bBuffer: ")
    (glz/copy-buffer-name buffer))

  (defun glz/embark-copy-buffer-file-name (buffer)
    "Copy just the file name (no directory) of BUFFER to the kill ring."
    (interactive "bBuffer: ")
    (glz/copy-buffer-name buffer t))

  (define-prefix-command 'glz/embark-buffer-yank-map)
  (define-key embark-buffer-map "y" 'glz/embark-buffer-yank-map)
  (define-key glz/embark-buffer-yank-map "p" #'glz/embark-copy-buffer-file-path)
  (define-key glz/embark-buffer-yank-map "n" #'glz/embark-copy-buffer-file-name))

(use-package embark-consult
  :hook (embark-collect-mode . consult-preview-at-point-mode))

(use-package consult
  :bind (("C-c M-x" . consult-mode-command)
         ("C-c h" . consult-history)
         ("C-c k" . consult-kmacro)
         ("C-c m" . consult-man)
         ("C-c i" . consult-info)
         ([remap Info-search] . consult-info)
         ("C-x M-:" . consult-complex-command)
         ("C-x b" . consult-buffer)
         ("C-x 4 b" . consult-buffer-other-window)
         ("C-x 5 b" . consult-buffer-other-frame)
         ("C-x t b" . consult-buffer-other-tab)
         ("C-x r b" . consult-bookmark)
         ("C-x p b" . consult-project-buffer)
         ("M-#" . consult-register-load)
         ("M-'" . consult-register-store)
         ("C-M-#" . consult-register)
         ("M-y" . consult-yank-pop)
         ("M-g e" . consult-compile-error)
         ("M-g r" . consult-grep-match)
         ("M-g f" . consult-flymake)
         ("M-g g" . consult-goto-line)
         ("M-g M-g" . consult-goto-line)
         ("M-g o" . consult-outline)
         ("M-g m" . consult-mark)
         ("M-g k" . consult-global-mark)
         ("M-g i" . consult-imenu)
         ("M-g I" . consult-imenu-multi)
         ("M-s d" . consult-find)
         ("M-s c" . consult-locate)
         ("M-s g" . consult-grep)
         ("M-s G" . consult-git-grep)
         ("M-s r" . consult-ripgrep)
         ("C-s" . consult-line)
         ("M-s L" . consult-line-multi)
         ("M-s k" . consult-keep-lines)
         ("M-s u" . consult-focus-lines)
         ("M-s e" . consult-isearch-history)
         :map isearch-mode-map
         ("M-e" . consult-isearch-history)
         ("M-s e" . consult-isearch-history)
         ("M-s l" . consult-line)
         ("M-s L" . consult-line-multi)
         :map minibuffer-local-map
         ("M-s" . consult-history)
         ("M-r" . consult-history))
  :hook (completion-list-mode . consult-preview-at-point-mode)
  :init
  (advice-add #'register-preview :override #'consult-register-window)
  (setq register-preview-delay 0.5)
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref)
  :config
  (consult-customize
   consult-theme :preview-key '(:debounce 0.2 any)
   consult-ripgrep consult-git-grep consult-grep consult-man
   consult-bookmark consult-recent-file consult-xref
   consult-source-bookmark consult-source-file-register
   consult-source-recent-file consult-source-project-recent-file
   :preview-key '(:debounce 0.4 any))
  (setq consult-narrow-key "<")
  (keymap-set consult-narrow-map (concat consult-narrow-key " ?") #'consult-narrow-help))

(use-package meow
  :demand t
  :init
  ;; --- Leader sub-maps ---
  ;; Declared in :init so they exist before any with-eval-after-load 'meow
  ;; callback fires.  eval-after-load runs inside (require 'meow) — before
  ;; :config — so anything those callbacks reference must be set up here.
  (define-prefix-command 'glz/git-map)
  (define-prefix-command 'glz/git-ediff-map)
  (define-prefix-command 'glz/smerge-map)

  (defun glz/copy-buffer-name (buffer &optional name-only)
    "Copy the file path (or buffer name) of BUFFER to the kill ring.
With NAME-ONLY, copy just the file name without its directory."
    (let* ((buffer (get-buffer buffer))
           (path (or (buffer-file-name buffer) (buffer-name buffer)))
           (name (if name-only (file-name-nondirectory path) path)))
      (kill-new name)
      (message "Copied: %s" name)))

  (defun glz/copy-buffer-file-path ()
    "Copy the current buffer's full file path (or buffer name) to the kill ring."
    (interactive)
    (glz/copy-buffer-name (current-buffer)))

  (defun glz/copy-buffer-file-name ()
    "Copy just the file name (no directory) of the current buffer to the kill ring."
    (interactive)
    (glz/copy-buffer-name (current-buffer) t))

  (define-prefix-command 'glz/buffer-yank-map)

  (defun glz/isearch-region ()
    "Search forward for the text of the active region using isearch."
    (interactive)
    (when (use-region-p)
      (let ((text (buffer-substring-no-properties (region-beginning) (region-end))))
        (deactivate-mark)
        (isearch-mode t)
        (isearch-yank-string text))))

  (define-prefix-command 'glz/buffer-map)
  ;; SPC b b: pick a buffer with consult (preview, recent files, bookmarks).
  (define-key glz/buffer-map "b" #'consult-buffer)
  (define-key glz/buffer-map "p" #'previous-buffer)
  (define-key glz/buffer-map "n" #'next-buffer)
  (define-key glz/buffer-map "k" #'kill-current-buffer)
  (define-key glz/buffer-map "r" #'consult-recent-file)
  (define-key glz/buffer-map "y" 'glz/buffer-yank-map)
  (define-key glz/buffer-yank-map "p" #'glz/copy-buffer-file-path)
  (define-key glz/buffer-yank-map "n" #'glz/copy-buffer-file-name)

  (define-prefix-command 'glz/toggle-map)
  (define-key glz/toggle-map "l" #'display-line-numbers-mode)
  (define-key glz/toggle-map "=" #'text-scale-adjust)

  ;; Populated in the Org Mode section (=SPC o= leader keymap).
  (define-prefix-command 'glz/org-map)

  (define-prefix-command 'glz/window-map)
  (define-key glz/window-map "h" #'windmove-left)
  (define-key glz/window-map "j" #'windmove-down)
  (define-key glz/window-map "k" #'windmove-up)
  (define-key glz/window-map "l" #'windmove-right)
  (define-key glz/window-map "s" #'split-window-below)
  (define-key glz/window-map "v" #'split-window-right)
  (define-key glz/window-map "d" #'delete-window)
  (define-key glz/window-map "o" #'delete-other-windows)
  ;; Resize: uppercase = grow/shrink in that direction, step 3
  (define-key glz/window-map "H" (lambda () (interactive) (shrink-window-horizontally 3)))
  (define-key glz/window-map "L" (lambda () (interactive) (enlarge-window-horizontally 3)))
  (define-key glz/window-map "J" (lambda () (interactive) (enlarge-window 3)))
  (define-key glz/window-map "K" (lambda () (interactive) (shrink-window 3)))
  (define-key glz/window-map "=" #'balance-windows)
  (define-key glz/window-map "x" #'window-swap-states)
  (define-key glz/window-map "u" #'winner-undo)
  (define-key glz/window-map "r" #'winner-redo)
  (define-key glz/window-map "w" #'other-window)
  ;; Window map is accessible via SPC w (meow leader); don't override C-w
  ;; globally — meow-kill ('s') relies on kill-region living at C-w.

  ;; Frame map (SPC f): letters mirror the window map where they overlap.
  (define-prefix-command 'glz/frame-map)
  (define-key glz/frame-map "n" #'make-frame-command)
  (define-key glz/frame-map "d" #'delete-frame)
  (define-key glz/frame-map "o" #'delete-other-frames)
  (define-key glz/frame-map "w" #'other-frame)
  (define-key glz/frame-map "u" #'undelete-frame)
  (define-key glz/frame-map "c" #'clone-frame)
  (define-key glz/frame-map "P" #'select-frame-by-name)
  (define-key glz/frame-map "R" #'set-frame-name)
  (define-key glz/frame-map "f" #'find-file-other-frame)
  (define-key glz/frame-map "b" #'consult-buffer-other-frame)
  (define-key glz/frame-map "p" #'project-other-frame-command)
  (define-key glz/frame-map "m" #'toggle-frame-maximized)
  (define-key glz/frame-map "F" #'toggle-frame-fullscreen)
  ;; `undelete-frame' only works while this mode records deleted frames.
  (undelete-frame-mode 1)

  (when glz/enable-testfall
    (define-key glz/toggle-map "t" #'testfall-mode))

  (if glz/enable-org-roam
      (progn
        (define-prefix-command 'glz/org-roam-map)
        (define-key glz/org-roam-map "c" #'org-roam-capture)
        (define-key glz/org-roam-map "f" #'org-roam-node-find)
        (define-key glz/org-roam-map "i" #'org-roam-node-insert)
        (define-key glz/org-roam-map "a" #'org-roam-node-insert-immediate)
        (when glz/enable-org-roam-ui
          (define-key glz/org-roam-map "u" #'org-roam-ui-open))
        (define-key glz/org-roam-map "b" #'org-roam-buffer-toggle)
        ;; Journaling: same keys as C-c n j/J, but reachable through the
        ;; leader without a Ctrl chord — the whole point on a touchscreen.
        (define-key glz/org-roam-map "j" #'org-roam-dailies-capture-today)
        (define-key glz/org-roam-map "J" #'org-roam-dailies-goto-today)
        (define-key glz/org-roam-map "g" #'org-roam-graph)
        (define-key glz/org-map "r" 'glz/org-roam-map)
        (with-eval-after-load 'which-key
          (which-key-add-keymap-based-replacements glz/org-roam-map
            "c" "capture note"        "f" "find note"
            "i" "insert link"         "a" "insert link (no capture)"
            "b" "backlinks buffer"    "u" "graph in browser"    "g" "graph (graphviz)"
            "j" "daily: capture"      "J" "daily: go to today")))
    ;; No usable SQLite backend for Org Roam's database (e.g. an Android
    ;; build without built-in sqlite) — fall back to browsing the notes
    ;; directory directly so "SPC o r" still gets you to your notes.
    (define-key glz/org-map "r"
      (lambda () (interactive) (dired glz/org-roam-directory))))

  :config
  (setq meow-cheatsheet-layout meow-cheatsheet-layout-qwerty)
  ;; Free up 'g' for the git leader key; shift C-M- prefix to 'G'.
  (setq meow-keypad-ctrl-meta-prefix ?G)

  (meow-motion-overwrite-define-key
   '("j" . meow-next)
   '("k" . meow-prev)
   '("<escape>" . ignore))

  (meow-leader-define-key
   '("." . find-file)
   '("d" . glz/dashboard)
   '("T" . glz/open-tasks)
   '("SPC" . project-find-file)
   '("g" . glz/git-map)
   '("b" . glz/buffer-map)
   '("t" . glz/toggle-map)
   '("o" . glz/org-map)
   '("w" . glz/window-map)
   '("f" . glz/frame-map)
   '("h" . "C-h")
   '("p" . "C-x p")
   '("c" . glz/open-config)
   '("s" . eshell)
   '("/" . glz/isearch-region)
   '("?" . meow-cheatsheet))

  (meow-normal-define-key
   '("0" . meow-expand-0)
   '("9" . meow-expand-9)
   '("8" . meow-expand-8)
   '("7" . meow-expand-7)
   '("6" . meow-expand-6)
   '("5" . meow-expand-5)
   '("4" . meow-expand-4)
   '("3" . meow-expand-3)
   '("2" . meow-expand-2)
   '("1" . meow-expand-1)
   '("-" . negative-argument)
   '(";" . meow-reverse)
   '("," . meow-inner-of-thing)
   '("." . meow-bounds-of-thing)
   '("[" . meow-beginning-of-thing)
   '("]" . meow-end-of-thing)
   '("a" . meow-append)
   '("A" . meow-open-below)
   '("b" . meow-back-word)
   '("B" . meow-back-symbol)
   '("c" . meow-change)
   '("d" . meow-delete)
   '("D" . meow-backward-delete)
   '("e" . meow-next-word)
   '("E" . meow-next-symbol)
   '("f" . meow-find)
   '("g" . meow-cancel-selection)
   '("G" . meow-grab)
   '("h" . meow-left)
   '("H" . meow-left-expand)
   '("i" . meow-insert)
   '("I" . meow-open-above)
   '("j" . meow-next)
   '("J" . meow-next-expand)
   '("k" . meow-prev)
   '("K" . meow-prev-expand)
   '("l" . meow-right)
   '("L" . meow-right-expand)
   '("m" . meow-join)
   '("n" . meow-search)
   '("o" . meow-block)
   '("O" . meow-to-block)
   '("p" . meow-yank)
   '("q" . meow-quit)
   '("Q" . meow-goto-line)
   '("r" . meow-replace)
   '("R" . meow-swap-grab)
   '("s" . meow-kill)
   '("t" . meow-till)
   '("u" . meow-undo)
   '("U" . meow-undo-in-selection)
   '("v" . meow-visit)
   '("w" . meow-mark-word)
   '("W" . meow-mark-symbol)
   '("x" . meow-line)
   '("X" . meow-goto-line)
   '("y" . meow-save)
   '("Y" . meow-sync-grab)
   '("z" . meow-pop-selection)
   '("'" . repeat)
   '("*" . glz/isearch-region)
   '("<escape>" . ignore))

  (meow-setup-line-number)
  ;; meow--toggle-relative-line-number sets display-line-numbers to t in
  ;; insert mode.  Override it so relative numbers are kept in every state.
  (advice-add 'meow--toggle-relative-line-number :override
              (lambda ()
                (when display-line-numbers
                  (setq display-line-numbers 'relative))))
  (meow-global-mode 1))

(defun glz/org-babel-tangle-config ()
  (when (and (buffer-file-name)
             (string-match-p "Config\\.org$" (buffer-file-name)))
    (let ((org-confirm-babel-evaluate nil))
      (org-babel-tangle))))

(add-hook 'org-mode-hook
          (lambda ()
            (add-hook 'after-save-hook #'glz/org-babel-tangle-config nil t)))

(defun glz/requirements-org-perf ()
  "Disable expensive display features for the generated requirements.org."
  (when (and buffer-file-name
             (string-match-p "requirements\\.org\\'" buffer-file-name))
    (org-indent-mode -1)
    (variable-pitch-mode -1)
    (when (bound-and-true-p visual-fill-column-mode)
      (visual-fill-column-mode -1))
    (setq-local truncate-lines t)
    (setq-local jit-lock-defer-time 0.25)
    (read-only-mode 1)))

(add-hook 'org-mode-hook #'glz/requirements-org-perf)

(defun glz/org-mode-setup ()
  "Personal adjustments for org-mode."
  (org-indent-mode)
  (variable-pitch-mode 1)
  (auto-fill-mode 0)
  (visual-line-mode 1)
)

(use-package org
  :commands (org-mode org-version)
  :mode ("\\.org\\'" . org-mode)
  :hook (org-mode . glz/org-mode-setup)
  :config
  (setq org-hide-emphasis-markers t)

  ;; Fold marker and bullets, with fallbacks for fonts that lack them (see
  ;; "Unicode fallbacks").  On the phone the fold marker is », by choice.
  (defvar glz/org-list-bullet "•" "Symbol drawn over the - of plain list items.")
  (defun glz/org-glyphs ()
    "Choose the org fold marker and bullets the fonts can display."
    (setq org-ellipsis (if (eq glz/platform 'android) " »" (glz/glyph " ▾" " >>"))
          glz/org-list-bullet (glz/glyph "•" "-")
          org-bullets-bullet-list
          (mapcar (lambda (bullet)
                    (glz/glyph bullet (alist-get (string-to-char bullet) glz/unicode-fallbacks "*")))
                  '("◉" "○" "●" "○" "●" "○" "●"))))
  (glz/org-glyphs)
  (add-hook 'glz/unicode-check-hook #'glz/org-glyphs)

  ;; ── Structure editing (M-hjkl, all states) ───────────────────────────
  ;; Same as org's own M-<arrow> keys, on the Meow direction letters:
  ;; M-h/M-l promote/demote, M-j/M-k move the subtree/item/row down/up.
  ;; Shifted, M-H/M-L promote/demote the whole subtree.
  (define-key org-mode-map (kbd "M-h") #'org-metaleft)
  (define-key org-mode-map (kbd "M-l") #'org-metaright)
  (define-key org-mode-map (kbd "M-j") #'org-metadown)
  (define-key org-mode-map (kbd "M-k") #'org-metaup)
  (define-key org-mode-map (kbd "M-H") #'org-shiftmetaleft)
  (define-key org-mode-map (kbd "M-L") #'org-shiftmetaright)

  ;; ── Meow normal-state keys ───────────────────────────────────────────
  ;; Meow's normal state leaves RET, C-j and C-k unbound, so org's own
  ;; editing commands (newline, kill-line…) would run there.  In normal
  ;; state they act on the document instead; insert state is unchanged.
  (defun glz/org-dwim-at-point ()
    "Act on the Org element at point.
Links, timestamps, footnotes and citations are opened, checkboxes are
toggled and headings are folded/unfolded.  Anywhere else point moves to
the next line."
    (interactive)
    (cond
     ((memq (org-element-type (org-element-context))
            '(link timestamp footnote-reference footnote-definition
                   citation citation-reference))
      (org-open-at-point))
     ((org-at-item-checkbox-p) (org-toggle-checkbox))
     ((org-at-heading-p) (org-cycle))
     (t (call-interactively #'meow-next))))

  (defun glz/org-meow-normal-key (key normal-cmd)
    "Bind KEY in `org-mode-map' to NORMAL-CMD in Meow normal state.
In every other state KEY keeps its current `org-mode-map' binding."
    (let ((fallback (keymap-lookup org-mode-map key)))
      (keymap-set org-mode-map key
                  (lambda ()
                    (interactive)
                    (call-interactively
                     (if (bound-and-true-p meow-normal-mode) normal-cmd fallback))))))

  ;; Checklists like a phone notes app, in Meow insert state only (other
  ;; states keep `org-return'): RET at the end of a checkbox item
  ;; starts a new "- [ ] " item, RET on an empty one removes it and ends the
  ;; list.  Bound before the Meow wrapper below, which keeps it as the
  ;; insert-state RET.
  (defun glz/org-checkbox-return ()
    "Continue a checklist on RET, or end it on an empty item; else `org-return'."
    (interactive)
    (cond
     ((not (and (bound-and-true-p meow-insert-mode) (eolp) (org-at-item-checkbox-p)))
      (org-return))
     ((save-excursion (beginning-of-line) (looking-at-p "[ \t]*[-+*] \\[.\\][ \t]*$"))
      (delete-region (line-beginning-position) (point))
      (org-update-checkbox-count-maybe))
     (t (org-insert-item t))))
  (keymap-set org-mode-map "RET" #'glz/org-checkbox-return)

  (glz/org-meow-normal-key "RET" #'glz/org-dwim-at-point)
  (glz/org-meow-normal-key "C-j" #'org-next-visible-heading)
  (glz/org-meow-normal-key "C-k" #'org-previous-visible-heading)

  ;; Register "subtree" as a Meow thing so `. s` selects the current subtree
  ;; and `[ s` / `] s` jump to its beginning/end.
  ;; meow-thing-register wants a FUNCTION returning (BEG . END), not a cons
  ;; of two function symbols — that dotted pair gets misread as a "multi"
  ;; thing spec and mapcar chokes on it (Wrong type argument: listp).
  (defun glz/meow-org-subtree-bounds ()
    "Return the (BEG . END) bounds of the org subtree at point."
    (save-excursion
      (org-back-to-heading t)
      (let ((beg (point)))
        (org-end-of-subtree t)
        (cons beg (point)))))
  (meow-thing-register 'subtree
                       #'glz/meow-org-subtree-bounds
                       #'glz/meow-org-subtree-bounds)
  (add-to-list 'meow-char-thing-table '(?s . subtree))

  ;; Fixed-pitch faces for code and special elements
  (require 'org-indent)
  (set-face-attribute 'org-block nil :foreground nil :inherit 'fixed-pitch)
  (set-face-attribute 'org-code nil :inherit '(shadow fixed-pitch))
  (set-face-attribute 'org-indent nil :inherit '(org-hide fixed-pitch))
  (set-face-attribute 'org-verbatim nil :inherit '(shadow fixed-pitch))
  (set-face-attribute 'org-special-keyword nil :inherit '(font-lock-comment-face fixed-pitch))
  (set-face-attribute 'org-meta-line nil :inherit '(font-lock-comment-face fixed-pitch))
  (set-face-attribute 'org-checkbox nil :inherit 'fixed-pitch)
  (set-face-attribute 'org-table nil :inherit 'fixed-pitch)

  ;; Org Tempo snippets
  (require 'org-tempo)
  (add-to-list 'org-structure-template-alist '("sh" . "src shell"))
  (add-to-list 'org-structure-template-alist '("el" . "src emacs-lisp"))
  (add-to-list 'org-structure-template-alist '("py" . "src python"))

  ;; Enable execution of the languages used by the course notes: dot
  ;; (Graphviz sketches) and latex (equation rendering support code).
  (org-babel-do-load-languages
   'org-babel-load-languages
   '((dot . t)
     (latex . t)
     (shell . t)
     (python . t)))
  
  (setq org-preview-latex-default-process 'dvisvgm)

  ;; Replace list hyphen with bullet dot
  (font-lock-add-keywords 'org-mode
                          '(("^ *\\([-]\\) "
                             (0 (prog1 () (compose-region (match-beginning 1)
                                                          (match-end 1) glz/org-list-bullet))))))

  ;; Directories and agenda files
  (setq org-directory glz/org-directory)
  (setq org-agenda-files (mapcar #'glz/org-file '("Tasks.org" "Keep.org" "Birthdays.org" "Calendar.org")))

  ;; org-roam only indexes org-directory/roam/, so id: links to/from the
  ;; course notes in org-directory/Notes/ (index + chapter files) need
  ;; org-id to know about that tree separately, or they fail to resolve.
  (setq org-id-extra-files
        (directory-files-recursively glz/org-notes-directory "\\.org$"))

  ;; Task management
  (setq org-agenda-start-with-log-mode t)
  (setq org-log-done 'time)
  (setq org-log-into-drawer t)

  (setq org-todo-keywords
        '((sequence "TODO(t)" "IN-WORK(w)" "|" "DONE(d!)")
          (sequence "IDEA(i)" "DISCUSSION(s)" "ANALYSIS(a)" "|" "DONE(d!)" "CANCELLED(c!)")))

  (setq org-agenda-custom-commands
        '(("d" "Dashboard"
           ((agenda "" ((org-deadline-warning-days 7)))
            (todo "IN-WORK"
                  ((org-agenda-overriding-header "In Work")))
            (tags-todo "agenda/ACTIVE" ((org-agenda-overriding-header "Active Projects")))))

          ("n" "In Work"
           ((todo "IN-WORK"
                  ((org-agenda-overriding-header "In Work")))))

          ("W" "Work Tasks" tags-todo "+work")

          ("e" tags-todo "+TODO=\"TODO\"+Effort<15&+Effort>0"
           ((org-agenda-overriding-header "Low Effort Tasks")
            (org-agenda-max-todos 20)
            (org-agenda-files org-agenda-files)))

          ("w" "Workflow Status"
           ((todo "WAIT"
                  ((org-agenda-overriding-header "Waiting on External")
                   (org-agenda-files org-agenda-files)))
            (todo "REVIEW"
                  ((org-agenda-overriding-header "In Review")
                   (org-agenda-files org-agenda-files)))
            (todo "PLAN"
                  ((org-agenda-overriding-header "In Planning")
                   (org-agenda-todo-list-sublevels nil)
                   (org-agenda-files org-agenda-files)))
            (todo "BACKLOG"
                  ((org-agenda-overriding-header "Project Backlog")
                   (org-agenda-todo-list-sublevels nil)
                   (org-agenda-files org-agenda-files)))
            (todo "READY"
                  ((org-agenda-overriding-header "Ready for Work")
                   (org-agenda-files org-agenda-files)))
            (todo "ACTIVE"
                  ((org-agenda-overriding-header "Active Projects")
                   (org-agenda-files org-agenda-files)))
            (todo "COMPLETED"
                  ((org-agenda-overriding-header "Completed Projects")
                   (org-agenda-files org-agenda-files)))
            (todo "CANC"
                  ((org-agenda-overriding-header "Cancelled Projects")
                   (org-agenda-files org-agenda-files)))))))

  (setq org-refile-targets `((,(glz/org-file "Archive.org") :maxlevel . 1)))
  (advice-add 'org-refile :after 'org-save-all-org-buffers)

  ;; ── Task origin and project tags ─────────────────────────────────────
  ;; Every task is captured into Tasks.org, so only that file has to be in
  ;; the agenda.  Each task remembers where it was captured (:ORIGIN: link)
  ;; and is tagged with its project, defaulting to the project.el project
  ;; of the buffer the capture was started from.
  (defun glz/org-tag (name)
    "Turn NAME into a valid org tag by replacing invalid characters with _."
    (replace-regexp-in-string "[^[:alnum:]_@#%]" "_" (string-trim name)))

  (defun glz/org-capture-project-tag ()
    "Return a tag for the project the capture was started from, or nil."
    (let ((buffer (org-capture-get :original-buffer)))
      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (when-let* ((project (project-current)))
            (glz/org-tag (project-name project)))))))

  (defun glz/org-task-tags ()
    "Return all tags already used in Tasks.org."
    (with-current-buffer (find-file-noselect (glz/org-file "Tasks.org"))
      (mapcar #'car (org-get-buffer-tags))))

  (defun glz/org-capture-tags ()
    "Read project tags for a captured task, formatted for the heading line."
    (let* ((default (glz/org-capture-project-tag))
           (tags (completing-read-multiple
                  (format-prompt "Project tags" default)
                  (glz/org-task-tags) nil nil nil nil default)))
      (if tags (concat " :" (mapconcat #'glz/org-tag tags ":") ":") "")))

  (defun glz/org-capture-origin ()
    "Return an :ORIGIN: property line linking to where the capture started."
    (let ((link (org-capture-get :annotation)))
      (if (org-string-nw-p link) (format ":ORIGIN: %s\n" link) "")))

  (defun glz/org-agenda-project (tag)
    "Show all open tasks tagged with project TAG."
    (interactive
     (list (completing-read "Project: " (glz/org-task-tags) nil nil nil nil
                            (when-let* ((project (project-current)))
                              (glz/org-tag (project-name project))))))
    (org-tags-view t tag))

  (defun glz/org-task-template (&optional planning)
    "Return a task capture template, with PLANNING line (e.g. a deadline)."
    (concat "* TODO %?%(glz/org-capture-tags)\n"
            (when planning (concat planning "\n"))
            ":PROPERTIES:\n:CREATED: %U\n%(glz/org-capture-origin):END:\n%i"))

  ;; Capture templates
  (setq org-capture-templates
        `(("t" "Task" entry (file+headline ,(glz/org-file "Tasks.org") "Tasks")
           ,(glz/org-task-template))
          ("d" "Task with deadline" entry (file+headline ,(glz/org-file "Tasks.org") "Tasks")
           ,(glz/org-task-template "DEADLINE: %^{Deadline}t"))
          ("b" "Birthday" entry (file ,(glz/org-file "Birthdays.org"))
           "* %?\n  %^t\n %i")
          ("w" "Weight" table-line (file+headline ,(glz/org-file "Health.org") "Weight")
           "| %<%Y-%m-%d> | %(glz/weight-read) | %^{Note (optional)} |"
           :immediate-finish t)
          ("k" "Note" entry (file+headline ,(glz/org-file "Keep.org") "Notes")
           "* %?\n:PROPERTIES:\n:CREATED: %U\n:END:\n%i" :prepend t :empty-lines-after 1)
          ("K" "Checklist" entry (file+headline ,(glz/org-file "Keep.org") "Notes")
           "* %^{Title} [/]\n:PROPERTIES:\n:CREATED: %U\n:END:\n- [ ] %?" :prepend t :empty-lines-after 1)))

  ;; ── Weekly weigh-in ──────────────────────────────────────────────────
  ;; The "w" capture appends a row to the Weight table of Health.org.  The
  ;; weight prompt repeats until the answer is a plausible weight (a typo would
  ;; distort every trend; a comma decimal is fine), so a bad row is never
  ;; inserted.  Then the repeating "Weigh in" task of Tasks.org (property
  ;; :WEIGH_IN: t) is marked done, so it moves to next week by itself.
  (defun glz/weight-read ()
    "Read a body weight in kg (30–250, comma or point decimal); C-g cancels."
    (let (kg)
      (while (not kg)
        (let ((a (replace-regexp-in-string "," "." (string-trim (read-string "Weight (kg): ")))))
          (if (and (string-match-p "\\`[0-9]+\\(?:\\.[0-9]+\\)?\\'" a)
                   (<= 30 (string-to-number a) 250))
              (setq kg a)
            (message "%S is not a weight in kg (30–250); try again" a)
            (sit-for 1.5))))
      kg))

  (defun glz/weigh-in-done ()
    "After a stored \"w\" capture, mark the due weekly weigh-in task done."
    (when (and (equal (org-capture-get :key) "w") (not org-note-abort))
      (with-current-buffer (find-file-noselect (glz/org-file "Tasks.org"))
        (org-with-wide-buffer
         (org-map-entries
          (lambda ()
            (let ((due (org-get-scheduled-time (point))))
              (when (and (org-entry-is-todo-p) due
                         (not (time-less-p (current-time) (time-subtract due (* 3 86400)))))
                (org-todo 'done))))
          "WEIGH_IN=\"t\"" 'file))
        (save-buffer))))

  (add-hook 'org-capture-after-finalize-hook #'glz/weigh-in-done)

  :custom
  (org-hide-leading-stars t)
  (org-startup-indented t)
  (org-adapt-indentation nil)
  (org-edit-src-content-indentation 0)
  (org-startup-truncated t)
  ;; RET on a link follows it instead of just inserting a newline.
  (org-return-follows-link t)
  ;; Refuse blind edits on folded text instead of silently corrupting structure.
  (org-catch-invisible-edits 'show-and-error))

(use-package org-bullets
  :after org
  ;; The bullet symbols are chosen by glz/org-glyphs (Basic settings above).
  :hook (org-mode . org-bullets-mode))

(defvar glz/org-clock-in-states '("IN-WORK")
  "TODO states that clock the entry in when it enters them.")

(defun glz/org-clocking-here-p ()
  "Non-nil when the running clock is in the entry at point (its CLOCK line).
Indirect buffers (e.g. the sprint \"today\" view) count as their base buffer."
  ;; `org-clocking-p' is not autoloaded: org-clock.el is only loaded by the
  ;; first manual clock-in, so a fresh Emacs would fail here without this.
  (require 'org-clock)
  (let ((base (lambda (b) (or (buffer-base-buffer b) b))))
    (and (org-clocking-p)
         (eq (funcall base (marker-buffer org-clock-marker)) (funcall base (current-buffer)))
         (save-excursion
           (org-back-to-heading t)
           (and (<= (point) org-clock-marker)
                (> (org-with-wide-buffer (org-entry-end-position)) org-clock-marker))))))

(defun glz/org-auto-clock ()
  "Clock in on entering `glz/org-clock-in-states', out on leaving them.
Runs from `org-after-todo-state-change-hook' (point on the changed entry).
Org clocks a DONE entry out by itself; this also covers going back to TODO."
  (save-excursion
    (org-back-to-heading t)
    (let ((here (glz/org-clocking-here-p)))
      (cond ((member org-state glz/org-clock-in-states)
             (unless here (org-clock-in)))
            (here (org-clock-out nil t))))))

(add-hook 'org-after-todo-state-change-hook #'glz/org-auto-clock)

(defun glz/org-todo-menu ()
  "Set the TODO state of the entry at point (Org or agenda) from a popup menu.
Also offers Clock in / Clock out.  Meant for a tap (Android tool bar)."
  (interactive)
  (let* ((agenda (derived-mode-p 'org-agenda-mode))
         (marker (cond (agenda (or (org-get-at-bol 'org-hd-marker)
                                   (user-error "No entry on this line")))
                       ((derived-mode-p 'org-mode) nil)
                       (t (user-error "Not in an Org buffer"))))
         (states (if marker
                     (with-current-buffer (marker-buffer marker) org-todo-keywords-1)
                   org-todo-keywords-1))
         (choice (x-popup-menu
                  (if (listp last-nonmenu-event) last-nonmenu-event t)
                  (list "TODO state"
                        (cons "" (append (mapcar (lambda (s) (cons s s)) states)
                                         '(("(no state)" . none) "--"
                                           ("Clock in" . clock-in) ("Clock out" . clock-out))))))))
    (pcase choice
      ('nil nil)
      ('clock-in (if agenda (org-agenda-clock-in) (org-clock-in)))
      ('clock-out (if agenda (org-agenda-clock-out) (org-clock-out)))
      (_ (if agenda (org-agenda-todo choice) (org-todo choice))))))

(use-package ox-typst
  :after org
  :custom
  (org-typst-process
   (concat "typst c --font-path "
           (shell-quote-argument (expand-file-name "~/.nix-profile/share/fonts"))
           " \"%s\"")))

(defun glz/org-typst-entries (backend)
  "Turn entry properties into Typst calls before a Typst export of BACKEND."
  (when (org-export-derived-backend-p backend 'typst)
    (let ((props '("DATES" "ORG" "PLACE" "DETAILS" "PROJECT"))
          (wrap (lambda (fn text) (format "@@typst:#%s[@@%s@@typst:]@@" fn text)))
          entries)
      (org-map-entries
       (lambda ()
         (when (seq-some (lambda (p) (org-entry-get nil p)) props)
           (push (point-marker) entries))))
      ;; `entries' is in reverse buffer order: children before parents, and
      ;; every edit lies below the headlines still to process.
      (dolist (m entries)
        (goto-char m)
        (let* ((get (lambda (p) (org-entry-get nil p)))
               (meta (delq nil (mapcar get '("ORG" "PLACE" "DETAILS"))))
               (title (concat (org-get-heading t t t t)
                              (when-let* ((p (funcall get "PROJECT")))
                                (concat " " (funcall wrap "entry-project" p)))
                              (when-let* ((d (funcall get "DATES")))
                                (concat " " (funcall wrap "entry-dates" d)))))
               (first-child (save-excursion
                              (and (org-goto-first-child)
                                   (seq-some (lambda (p) (org-entry-get nil p)) props)
                                   (point)))))
          (when first-child
            (save-excursion
              (org-end-of-subtree t t)
              (unless (bolp) (insert "\n"))
              (insert "#+begin_export typst\n]\n#+end_export\n"))
            (save-excursion
              (goto-char first-child)
              (insert "#+begin_export typst\n#entry-children[\n#+end_export\n")))
          (when meta
            (save-excursion
              (org-end-of-meta-data)
              (insert (funcall wrap "entry-meta" (string-join meta " · ")) "\n\n")))
          (org-edit-headline title))))))

(add-hook 'org-export-before-parsing-functions #'glz/org-typst-entries)

(defvar glz/org-translation-master "en"
  "Language of the untagged text in translated Org files.")

(defvar glz/org-translation-languages '("de" "it")
  "Languages whose `- <lang> :: …' items translate the text above them.")

(defvar glz/org-translation-words
  '(("de" ("present" . "heute") ("Mar" . "Mär") ("May" . "Mai")
          ("Oct" . "Okt") ("Dec" . "Dez"))
    ("it" ("present" . "oggi") ("Jan" . "gen") ("Feb" . "feb") ("Mar" . "mar")
          ("Apr" . "apr") ("May" . "mag") ("Jun" . "giu") ("Jul" . "lug")
          ("Aug" . "ago") ("Sep" . "set") ("Oct" . "ott") ("Nov" . "nov")
          ("Dec" . "dic")))
  "Words translated in :DATES: values that have no :DATES_<LANG>: override.")

(defvar glz/org-translation-target nil
  "Language to export to; nil means the last #+LANGUAGE of the buffer.")

(defun glz/org-translation--full-tag (item)
  "Tag of description ITEM as a string, or nil.
Org splits at the last \" :: \", so `- de :: Term :: text' has the tag
\"de :: Term\"."
  (when-let* ((tag (org-element-property :tag item)))
    (string-trim (org-element-interpret-data tag))))

(defun glz/org-translation--tag (item)
  "Tag of description ITEM up to its first \" :: \", or nil."
  (when-let* ((tag (glz/org-translation--full-tag item)))
    (car (split-string tag " :: "))))

(defun glz/org-translation--item-text (item)
  "Translation carried by ITEM, with the term of `- de :: Term :: text'."
  (let ((tag (glz/org-translation--full-tag item)))
    (concat (when (string-match " :: " tag)
              (concat (substring tag (match-end 0)) " :: "))
            (glz/org-translation--text item))))

(defun glz/org-translation-list-p (element)
  "Non-nil when ELEMENT is a list made only of `- <lang> :: …' items."
  (and (eq (org-element-type element) 'plain-list)
       (seq-every-p (lambda (item)
                      (member (glz/org-translation--tag item)
                              glz/org-translation-languages))
                    (org-element-contents element))))

(defun glz/org-translation--text (element)
  "Contents of ELEMENT joined into one line."
  (string-join (split-string (buffer-substring-no-properties
                              (org-element-property :contents-begin element)
                              (org-element-property :contents-end element)))
               " "))

(defun glz/org-translation--next (element)
  "Element following ELEMENT inside the same parent, or nil."
  (cadr (memq element (org-element-contents
                       (org-element-property :parent element)))))

(defun glz/org-translation--where (element)
  "Outline path and start of the text of ELEMENT, for warnings."
  (let ((para (if (eq (org-element-type element) 'item)
                  (car (org-element-contents element))
                element))
        (h element)
        path)
    (while (setq h (org-element-lineage h '(headline)))
      (push (org-element-property :raw-value h) path))
    (string-join
     (append path
             (when (org-element-property :contents-begin para)
               (list (format "\"%s\"" (truncate-string-to-width
                                       (glz/org-translation--text para)
                                       45 nil nil "…")))))
     " › ")))

(defun glz/org-translation--untranslated-p (element)
  "Non-nil when item or paragraph ELEMENT should have, but lacks, a translation."
  (let ((parent (org-element-property :parent element)))
    (pcase (org-element-type element)
      ('item (not (or (glz/org-translation-list-p parent)
                      (seq-some #'glz/org-translation-list-p
                                (org-element-contents element)))))
      ('paragraph (and (not (org-element-lineage element '(item)))
                       (org-element-lineage element '(headline))
                       (not (glz/org-translation-list-p
                             (glz/org-translation--next element))))))))

(defun glz/org-translation--apply (list lang)
  "Put LIST's item for LANG in place of the text above LIST, then drop LIST.
With LANG nil only drop LIST.  Return a warning string when LANG is
non-nil but LIST has no item for it."
  (let* ((beg (org-element-property :begin list))
         (end (org-element-property :end list))
         (parent (org-element-property :parent list))
         (owner (if (eq (org-element-type parent) 'item)
                    parent
                  (seq-find (lambda (e)
                              (and (eq (org-element-type e) 'paragraph)
                                   (= (org-element-property :end e) beg)))
                            (org-element-contents parent))))
         (item (and lang owner
                    (seq-find (lambda (i)
                                (equal (glz/org-translation--tag i) lang))
                              (org-element-contents list))))
         (blank (save-excursion
                  (goto-char end)
                  (skip-chars-backward " \t\n" beg)
                  (forward-line 1)
                  (buffer-substring (min (point) end) end)))
         (warning (and lang (not item) owner
                       (glz/org-translation--where owner))))
    (if (not item)
        (progn (delete-region beg end)
               (goto-char beg)
               (insert blank))
      (let ((text (glz/org-translation--item-text item))
            (start (if (eq (org-element-type owner) 'item)
                       (save-excursion
                         (goto-char (org-element-property :begin owner))
                         (looking-at "[ \t]*\\S-+[ \t]+")
                         (match-end 0))
                     (org-element-property :begin owner))))
        ;; A description item keeps its tag unless the translation gives one.
        (when (and (eq (org-element-type owner) 'item)
                   (org-element-property :tag owner)
                   (not (string-match-p " :: " text)))
          (setq text (concat (glz/org-translation--full-tag owner) " :: " text)))
        (delete-region start end)
        (goto-char start)
        (insert text "\n" blank)))
    warning))

(defun glz/org-translation--entry (lang)
  "Translate the title and properties of the entry at point into LANG.
Return nil when the title has no translation."
  (let* ((suffix (concat "_" (upcase lang)))
         (props (org-entry-properties nil 'standard))
         (dates (org-entry-get nil "DATES"))
         (case-fold-search nil))
    (when (and dates (not (assoc-string (concat "DATES" suffix) props t)))
      (pcase-dolist (`(,from . ,to) (cdr (assoc lang glz/org-translation-words)))
        (setq dates (replace-regexp-in-string
                     (concat "\\b" (regexp-quote from) "\\b") to dates t t)))
      (org-entry-put nil "DATES" dates))
    (pcase-dolist (`(,prop . ,value) props)
      (when (string-suffix-p suffix (upcase prop))
        (org-entry-put nil (substring prop 0 (- (length suffix))) value)))
    (when-let* ((title (org-entry-get nil (upcase lang))))
      (org-edit-headline title)
      t)))

(defun glz/org-translate (_backend)
  "Keep only the export language's text in a file with translation items."
  (let* ((tree (org-element-parse-buffer))
         (lists (org-element-map tree 'plain-list
                  (lambda (l) (and (glz/org-translation-list-p l) l))))
         (target (or glz/org-translation-target
                     (car (last (cdr (assoc "LANGUAGE" (org-collect-keywords
                                                         '("LANGUAGE"))))))
                     glz/org-translation-master))
         (lang (car (member target glz/org-translation-languages)))
         missing)
    (when lists
      (when lang
        (org-element-map tree '(item paragraph)
          (lambda (el)
            (when (glz/org-translation--untranslated-p el)
              (push (glz/org-translation--where el) missing)))))
      ;; Bottom-up, so the positions of the lists still to process hold.
      (dolist (l (sort lists (lambda (a b) (> (org-element-property :begin a)
                                              (org-element-property :begin b)))))
        (when-let* ((warning (glz/org-translation--apply l lang)))
          (push warning missing)))
      (when lang
        (let (entries)
          (org-map-entries (lambda () (push (point-marker) entries)))
          (dolist (m entries)
            (goto-char m)
            (unless (or (org-in-commented-heading-p)
                        (glz/org-translation--entry lang))
              (push (string-join (org-get-outline-path t) " › ") missing)))))
      (when missing
        (display-warning
         'translation
         (format "%d text(s) without a \"%s\" translation, exported in %s:\n  %s"
                 (length missing) lang glz/org-translation-master
                 (string-join (sort missing #'string<) "\n  ")))))
    (when glz/org-translation-target
      (goto-char (point-max))
      (insert "\n#+LANGUAGE: " target "\n"))))

;; Depth -10: before `glz/org-typst-entries' reads the properties.
(add-hook 'org-export-before-parsing-functions #'glz/org-translate -10)

(defun glz/org-typst-export-languages ()
  "Export the current Org file to PDF once per language.
Languages come from #+LANGUAGES (default: master plus translations); the
master language keeps the export file name, the others get a _<lang> suffix."
  (interactive)
  (let ((base (file-name-sans-extension (org-export-output-file-name ".typ")))
        (langs (or (split-string (or (cadr (assoc "LANGUAGES" (org-collect-keywords
                                                                '("LANGUAGES"))))
                                     ""))
                   (cons glz/org-translation-master glz/org-translation-languages))))
    (dolist (lang langs)
      (let ((glz/org-translation-target lang))
        (setq org-typst--file-paths nil)
        (org-export-to-file 'typst
            (if (equal lang glz/org-translation-master)
                (concat base ".typ")
              (format "%s_%s.typ" base lang))
          nil nil nil nil nil #'org-typst-compile)))))

(define-prefix-command 'glz/org-clock-map)
(define-key glz/org-clock-map "i" #'org-clock-in)
(define-key glz/org-clock-map "o" #'org-clock-out)
(define-key glz/org-clock-map "c" #'org-clock-cancel)
(define-key glz/org-clock-map "g" #'org-clock-goto)
(define-key glz/org-clock-map "r" #'org-clock-report)

(define-key glz/org-map "a" #'org-agenda)
(define-key glz/org-map "c" #'org-capture)
(define-key glz/org-map "m" #'glz/org-agenda-project)
(define-key glz/org-map "t" #'org-todo)
(define-key glz/org-map "T" #'org-set-tags-command)
(define-key glz/org-map "p" #'org-priority)
(define-key glz/org-map "P" #'org-set-property)
(define-key glz/org-map "s" #'org-schedule)
(define-key glz/org-map "d" #'org-deadline)
(define-key glz/org-map "." #'org-time-stamp)
(define-key glz/org-map "!" #'org-time-stamp-inactive)
(define-key glz/org-map "l" #'org-insert-link)
(define-key glz/org-map "y" #'org-store-link)
;; Paste an image from the clipboard (e.g. a phone screenshot): saved as an
;; attachment next to the file (data/), with a link at point.
;; Not "i": Meow's keypad tries C-i (= TAB, cycle fold) first, so SPC o i
;; could never be reached.
(define-key glz/org-map "I" #'yank-media)
(define-key glz/org-map "o" #'org-open-at-point)
(define-key glz/org-map "x" #'org-toggle-checkbox)
(define-key glz/org-map "h" #'org-insert-heading-respect-content)
(define-key glz/org-map "*" #'org-ctrl-c-star)
(define-key glz/org-map "-" #'org-ctrl-c-minus)
(define-key glz/org-map "w" #'org-refile)
(define-key glz/org-map "A" #'org-archive-subtree-default)
(define-key glz/org-map "n" #'org-toggle-narrow-to-subtree)
(define-key glz/org-map "/" #'org-sparse-tree)
(define-key glz/org-map "j" #'org-next-visible-heading)
(define-key glz/org-map "k" #'org-previous-visible-heading)
(define-key glz/org-map "J" #'org-forward-heading-same-level)
(define-key glz/org-map "K" #'org-backward-heading-same-level)
(define-key glz/org-map "u" #'outline-up-heading)
(define-key glz/org-map "g" #'org-goto)
(define-key glz/org-map "e" #'org-export-dispatch)
(define-key glz/org-map "'" #'org-edit-special)
(define-key glz/org-map "b" #'org-babel-tangle)
(define-key glz/org-map (kbd "TAB") #'org-cycle)
(define-key glz/org-map "C" 'glz/org-clock-map)

;; ── Execute code blocks (SPC o E) and previews (SPC o v) ──────────────
;; "At point" acts on the thing under the cursor, "subtree" on the current
;; heading and its children, "buffer" on the whole (accessible) file.
(defun glz/org-subtree-bounds ()
  "Return (BEG . END) of the org subtree at point, children included."
  (save-excursion
    (org-back-to-heading t)
    (cons (point) (progn (org-end-of-subtree t t) (point)))))

(defmacro glz/org-with-subtree (&rest body)
  "Run BODY with BEG and END bound to the current subtree."
  `(pcase-let ((`(,beg . ,end) (glz/org-subtree-bounds))) ,@body))

(define-prefix-command 'glz/org-exec-map)
(define-key glz/org-exec-map "e" #'org-babel-execute-maybe)
(define-key glz/org-exec-map "s" #'org-babel-execute-subtree)
(define-key glz/org-exec-map "b" #'org-babel-execute-buffer)
(define-key glz/org-exec-map "k" #'org-babel-remove-result-one-or-many)
(define-key glz/org-exec-map "K" (lambda () (interactive) (org-babel-remove-result-one-or-many t)))

(define-prefix-command 'glz/org-view-map)
(define-prefix-command 'glz/org-view-image-map)
(define-prefix-command 'glz/org-view-latex-map)
(define-key glz/org-view-map "i" 'glz/org-view-image-map)
(define-key glz/org-view-map "l" 'glz/org-view-latex-map)

;; Images (and other link previews): toggle at point, show subtree/buffer,
;; clear subtree/buffer.  Org 9.8 renamed the inline-image functions to
;; org-link-preview*; the Android build ships an older Org, so each command
;; falls back to the old org-*-inline-images functions there.
(defun glz/org-preview-show (&optional beg end)
  "Show link previews between BEG and END (default: the whole buffer)."
  (if (fboundp 'org-link-preview-region)
      (org-link-preview-region nil t beg end)
    (with-no-warnings (org-display-inline-images nil t beg end))))

(defun glz/org-preview-clear (&optional beg end)
  "Remove link previews between BEG and END (default: the whole buffer)."
  (if (fboundp 'org-link-preview-clear)
      (org-link-preview-clear beg end)
    (with-no-warnings (org-remove-inline-images beg end))))

(defun glz/org-preview-at-point ()
  "Toggle the preview of the link at point (older Org: of the current line)."
  (interactive)
  (if (fboundp 'org-link-preview)
      (org-link-preview)
    (with-no-warnings (org-toggle-inline-images nil (line-beginning-position) (line-end-position)))))

(define-key glz/org-view-image-map "p" #'glz/org-preview-at-point)
(define-key glz/org-view-image-map "s"
  (lambda () (interactive) (glz/org-with-subtree (glz/org-preview-show beg end))))
(define-key glz/org-view-image-map "b" (lambda () (interactive) (glz/org-preview-show)))
(define-key glz/org-view-image-map "S"
  (lambda () (interactive) (glz/org-with-subtree (glz/org-preview-clear beg end))))
(define-key glz/org-view-image-map "B" (lambda () (interactive) (glz/org-preview-clear)))

;; LaTeX fragments (org-auctex): same layout as the images.
(when glz/enable-latex-preview
  (define-key glz/org-view-latex-map "p" #'org-auctex-preview-dwim)
  (define-key glz/org-view-latex-map "s"
    (lambda () (interactive) (glz/org-with-subtree (org-auctex-preview-region beg end))))
  (define-key glz/org-view-latex-map "b" #'org-auctex-preview-buffer)
  (define-key glz/org-view-latex-map "c" #'org-auctex-preview-clearout-at-point)
  (define-key glz/org-view-latex-map "S"
    (lambda () (interactive) (glz/org-with-subtree (org-auctex-preview-clearout beg end))))
  (define-key glz/org-view-latex-map "B" #'org-auctex-preview-clearout-buffer))

(define-key glz/org-map "E" 'glz/org-exec-map)
(define-key glz/org-map "v" 'glz/org-view-map)

(with-eval-after-load 'which-key
  (which-key-add-keymap-based-replacements glz/org-map
    "a" "agenda"            "c" "capture"
    "m" "project tasks"
    "t" "todo state"        "T" "tags"
    "p" "priority"          "P" "property"
    "s" "schedule"          "d" "deadline"
    "." "timestamp"         "!" "inactive timestamp"
    "l" "insert link"       "y" "store link"
    "I" "paste image"
    "o" "open at point"     "x" "toggle checkbox"
    "h" "new heading"       "*" "toggle heading"
    "-" "toggle list item"  "w" "refile"
    "A" "archive subtree"   "n" "narrow/widen"
    "/" "sparse tree"
    "j" "↓ next heading"    "k" "↑ prev heading"
    "J" "↓ next sibling"    "K" "↑ prev sibling"
    "u" "↑ parent"          "g" "goto heading"
    "e" "export"            "'" "edit src block"
    "b" "tangle"            "TAB" "cycle fold"
    "C" "clock →"           "r" "roam →"
    "S" "sprint →"
    "E" "execute →"          "v" "view / preview →")
  (which-key-add-keymap-based-replacements glz/org-clock-map
    "i" "clock in"          "o" "clock out"
    "c" "cancel clock"      "g" "goto clocked task"
    "r" "clock report")
  (which-key-add-keymap-based-replacements glz/org-exec-map
    "e" "block at point"      "s" "subtree"
    "b" "whole buffer"        "k" "clear result at point"
    "K" "clear all results")
  (which-key-add-keymap-based-replacements glz/org-view-map
    "i" "images →"            "l" "latex →")
  (which-key-add-keymap-based-replacements glz/org-view-image-map
    "p" "toggle at point"     "s" "show subtree"
    "b" "show buffer"         "S" "hide subtree"
    "B" "hide buffer")
  (which-key-add-keymap-based-replacements glz/org-view-latex-map
    "p" "toggle at point"     "s" "show subtree"
    "b" "show buffer"         "c" "hide at point"
    "S" "hide subtree"        "B" "hide buffer"))

(when glz/enable-sprint
  (with-eval-after-load 'org
    (when (glz/load-local "sprint.el")
      ;; sprint.el rebinds SPC o S, which drops its which-key label.
      (with-eval-after-load 'which-key
        (which-key-add-keymap-based-replacements glz/org-map "S" "sprint →"))))

  (defun glz/sprint-map-first-use ()
    "Load org and sprint.el, then read the next key from the sprint map."
    (interactive)
    (when (glz/sprint-ensure)
      (set-transient-map sprint-map)))

  (unless (featurep 'sprint)
    (define-key glz/org-map "S" #'glz/sprint-map-first-use)))

(defun glz/capture-note () "New quick note in Keep.org." (interactive) (org-capture nil "k"))
(defun glz/capture-checklist () "New checklist in Keep.org." (interactive) (org-capture nil "K"))
(defun glz/notes-open () "Open Keep.org." (interactive) (find-file (glz/org-file "Keep.org")))

(defun glz/notes-board () "Board of all notes, pinned first." (interactive) (org-agenda nil "k"))

(defun glz/notes-label (tag)
  "Show the notes of Keep.org tagged TAG."
  (interactive
   (list (completing-read "Label: "
                          (with-current-buffer (find-file-noselect (glz/org-file "Keep.org"))
                            (mapcar #'car (org-get-buffer-tags))))))
  (let ((org-agenda-files (list (glz/org-file "Keep.org"))))
    (org-tags-view nil (concat "LEVEL=2+" tag))))

(defun glz/notes-toggle-pin ()
  "Pin or unpin the note at point (also from the board)."
  (interactive)
  (if (derived-mode-p 'org-agenda-mode)
      (let ((marker (or (org-get-at-bol 'org-hd-marker) (user-error "No note on this line"))))
        (org-with-point-at marker
          (org-toggle-tag "pinned")
          (save-buffer))
        (org-agenda-redo))
    (save-excursion (org-back-to-heading t) (org-toggle-tag "pinned"))))

(with-eval-after-load 'org
  (add-to-list 'org-agenda-custom-commands
               `("k" "Notes board"
                 ((tags "LEVEL=2+pinned" ((org-agenda-overriding-header "📌 Pinned")))
                  (tags "LEVEL=2-pinned" ((org-agenda-overriding-header "Notes"))))
                 ((org-agenda-files '(,(glz/org-file "Keep.org")))
                  (org-agenda-prefix-format "  ")))
               t))

(define-prefix-command 'glz/notes-map)
(define-key glz/notes-map "n" #'glz/capture-note)
(define-key glz/notes-map "l" #'glz/capture-checklist)
(define-key glz/notes-map "b" #'glz/notes-board)
(define-key glz/notes-map "t" #'glz/notes-label)
(define-key glz/notes-map "p" #'glz/notes-toggle-pin)
(define-key glz/notes-map "f" #'glz/notes-open)

(with-eval-after-load 'meow
  (meow-leader-define-key '("n" . glz/notes-map)))

(with-eval-after-load 'which-key
  (which-key-add-keymap-based-replacements mode-specific-map "n" "notes")
  (which-key-add-keymap-based-replacements glz/notes-map
    "n" "new note"        "l" "new checklist"
    "b" "board"           "t" "by label"
    "p" "pin / unpin"     "f" "open Keep.org"))

(when glz/enable-latex-preview
  (use-package auctex
    :defer t
    :custom
    ;; Precompiled-preamble caching needs a `mylatex.ltx' this TeX Live
    ;; install doesn't provide; when it fails it corrupts every later
    ;; preview's PDF/DVI detection, so leave it off (see prose above).
    (preview-auto-cache-preamble nil)
    ;; Fallback raster type if a preview ever compiles to PDF anyway
    ;; (see `TeX-PDF-mode' below); SVG previews don't use this at all.
    (preview-image-type 'dvi*)
    (preview-dvi*-image-type 'svg)
    (preview-dvi*-command #'preview-dvisvgm-command)
    ;; Every compile (.aux/.log/.dvi, one set per preview) otherwise lands
    ;; right next to the .org/.tex file being edited. A relative path here
    ;; is resolved under TeX-master's own directory and treated as
    ;; pre-approved (no "is this safe" prompt) since it's a subdirectory of
    ;; it — collects the clutter into one hidden folder per notes
    ;; directory instead of scattering loose files. preview-mode's own
    ;; per-session image temp dirs (the basename.prv/ directories) already
    ;; self-organize this way regardless.
    (TeX-output-dir ".auctex-build"))


  (use-package org-auctex
    :vc (:url "https://github.com/karthink/org-auctex" :rev :newest)
    :after org
    ;; org-mode loads early at startup regardless, so requiring auctex
    ;; here (rather than gating on an `auctex' feature nothing else ever
    ;; loads) is what actually makes `org-auctex-mode' turn on in org
    ;; buffers instead of silently never firing. `auctex' alone only
    ;; loads the autoloads shim (`tex-site'), not the real `tex.el' that
    ;; defines `TeX-PDF-mode' and the rest, so both are required here.
    :init (require 'auctex) (require 'tex)
    :hook ((org-mode . org-auctex-mode)
           ;; SVG previews need a real .dvi, which only a plain `latex'
           ;; (not `pdflatex') compile produces; scoped to org buffers
           ;; so a real standalone .tex file still gets pdflatex.
           (org-mode . (lambda () (TeX-PDF-mode -1)))))

  (with-eval-after-load 'preview
    (advice-add
     'preview-get-dpi :around
     (lambda (orig-fn)
       (let* ((attrs (frame-monitor-attributes))
              (mm (cdr (assq 'mm-size attrs)))
              (geom (nthcdr 3 (assq 'geometry attrs)))
              (pixel-w (nth 0 geom)) (pixel-h (nth 1 geom))
              (mm-w (nth 0 mm)) (mm-h (nth 1 mm)))
         (if (and (integerp mm-w) (integerp mm-h) (> mm-w 0) (> mm-h 0)
                  (> pixel-w pixel-h) (< mm-w mm-h))
             (cons (/ (* 25.4 pixel-w) mm-h) (/ (* 25.4 pixel-h) mm-w))
           (funcall orig-fn)))))))

;; Preview SVGs are rendered once, with the text scale at that moment baked
;; into dvisvgm's --scale, so zooming afterwards leaves them at the old size.
;; Re-render the existing previews (debounced) whenever the zoom changes.
(when glz/enable-latex-preview
  (defvar-local glz/latex-rescale-timer nil)

  (defun glz/org-latex-rescale ()
    "Regenerate this buffer's LaTeX previews at the current text scale."
    (setq glz/latex-rescale-timer nil)
    (when (and (derived-mode-p 'org-mode)
               (seq-some (lambda (o) (overlay-get o 'preview-state))
                         (overlays-in (point-min) (point-max))))
      (org-auctex-preview-clearout-buffer)
      (org-auctex-preview-buffer)))

  (defun glz/org-latex-schedule-rescale ()
    (when (derived-mode-p 'org-mode)
      (when (timerp glz/latex-rescale-timer)
        (cancel-timer glz/latex-rescale-timer))
      (setq glz/latex-rescale-timer
            (run-with-idle-timer 0.6 nil
                                 (let ((buf (current-buffer)))
                                   (lambda ()
                                     (when (buffer-live-p buf)
                                       (with-current-buffer buf
                                         (glz/org-latex-rescale)))))))))

  (add-hook 'text-scale-mode-hook #'glz/org-latex-schedule-rescale)

  (defvar glz/latex-preview-scale-factor 1.3
    "Extra multiplier on AUCTeX's computed preview scale; raise if equations look small.")

  (with-eval-after-load 'preview
    (advice-add 'preview-scale-from-face :filter-return
                (lambda (fn)
                  (lambda () (* glz/latex-preview-scale-factor (funcall fn)))))))

(defun glz/org-mode-visual-fill ()
  ;; 300 columns assumes a desktop monitor; a phone in portrait can't use
  ;; anywhere near that, so narrow it there instead of centering three
  ;; words in an empty page.
  (setq visual-fill-column-width (if (eq glz/platform 'android) 80 300)
        visual-fill-column-center-text t)
  (visual-fill-column-mode 1))

(use-package visual-fill-column
  :hook (org-mode . glz/org-mode-visual-fill))

;; Lets file: links with a page number (e.g. file:paper.pdf::12, as used
;; by the co00/co01/... links in the course notes) open the PDF at that
;; page, with proper vector rendering, search and annotations.
;; pdf-tools compiles a native helper (epdfinfo) at install time, which
;; needs a C toolchain that a phone build of Emacs is unlikely to have;
;; skip it on Android and fall back to Emacs's built-in doc-view instead.
(when glz/enable-pdf-tools
  (use-package pdf-tools
    :magic ("%PDF" . pdf-view-mode)
    :config
    (pdf-tools-install :no-query)))

(when glz/enable-org-roam
  (use-package org-roam
    :after org
    :commands (org-roam-buffer-toggle
               org-roam-node-find
               org-roam-graph
               org-roam-node-insert
               org-roam-capture)
    :custom
    (org-roam-directory (file-truename glz/org-roam-directory))
    :config
    (setq org-roam-node-display-template
          (concat "${title:*} " (propertize "${tags:10}" 'face 'org-tag)))
    (when (file-directory-p org-roam-directory)
      (org-roam-db-autosync-mode))
    (require 'org-roam-protocol))

  (defun org-roam-node-insert-immediate (arg &rest args)
    "Insert an org-roam node without opening a capture buffer."
    (interactive "P")
    (let ((args (cons arg args))
          (org-roam-capture-templates
           (list (append (car org-roam-capture-templates)
                         '(:immediate-finish t)))))
      (apply #'org-roam-node-insert args))))

(when glz/enable-org-roam-ui
  (use-package org-roam-ui
    :after org-roam
    :config
    (setq org-roam-ui-sync-theme t
          org-roam-ui-follow t
          org-roam-ui-update-on-save t
          org-roam-ui-open-on-start t)))

(use-package org-download
  :hook (dired-mode . org-download-enable))

(add-to-list 'display-buffer-alist
             '((lambda (_buffer _action) (frame-parameter nil 'glz-popup))
               (display-buffer-full-frame)))

(defun glz/popup-frame-close ()
  "Delete the selected frame if it was opened as a popup."
  (when (frame-parameter nil 'glz-popup)
    (delete-frame)))

(add-hook 'org-capture-after-finalize-hook #'glz/popup-frame-close)

(defun glz/main-frame ()
  "Return the main graphical Emacs frame, ignoring popup frames."
  (seq-find (lambda (frame)
              (and (display-graphic-p frame)
                   (not (frame-parameter frame 'glz-popup))))
            (frame-list)))

(defun glz/focus-main-frame ()
  "Raise and focus the main Emacs frame; return nil if there is none.
Frame creation is left to the emacsclient caller (-c), because
`make-frame' inside the daemon has no display and fails with
\"Unknown terminal type\"."
  (when-let* ((frame (glz/main-frame)))
    (select-frame-set-input-focus frame)
    t))

(defgroup glz/dashboard nil "Start page." :group 'convenience)

(defcustom glz/dashboard-preload-sprint (eq glz/platform 'android)
  "Load org and sprint.el when Emacs is idle after startup, for the Today line."
  :type 'boolean)

(defface glz/dashboard-banner '((t :inherit font-lock-keyword-face :weight bold)) "Dashboard banner.")
(defface glz/dashboard-heading '((t :inherit font-lock-function-name-face :weight bold)) "Dashboard headings.")
(defface glz/dashboard-key '((t :inherit font-lock-constant-face :weight bold)) "Dashboard entry keys.")
(defface glz/dashboard-hint '((t :inherit shadow)) "Dashboard secondary text.")

(defconst glz/dashboard-buffer-name "*dashboard*")

(defconst glz/dashboard-banner
  '("       ________ _____"
    "  ==  / ____/ //__  /"
    " === / / __/ /   / /"
    "  ==/ /_/ / /___/ /__"
    "    \\____/_____/____/")
  "Banner: GLZ in slanted letters with speed lines (a sprinter's start).
Drawn as one block, so the lines keep their alignment.")

(defconst glz/dashboard-banner-narrow '("== GLZ OS")
  "Banner for windows narrower than `glz/dashboard-banner'.")

(defconst glz/dashboard-tagline "GLZ OS · personal operating system")

;; Small commands for the entries, so they can be bound and shown by name.
;; sprint.el is loaded together with org, so its commands do not exist
;; before that: the glz/sprint-* wrappers load org first.
(defun glz/sprint-ensure ()
  "Load org (and with it sprint.el); non-nil if sprint.el is loaded."
  (require 'org)
  (or (boundp 'sprint-map)
      (progn (message "sprint.el is not loaded (see *Messages*)") nil)))
(defun glz/sprint-run (cmd)
  "Load org (and with it sprint.el), then run the sprint command CMD."
  (when (glz/sprint-ensure) (call-interactively cmd)))
(defun glz/sprint-today () "Today's training." (interactive) (glz/sprint-run 'sprint-show-today))
(defun glz/sprint-log () "Log today's session." (interactive) (glz/sprint-run 'sprint-log))
(defun glz/sprint-agenda () "Sprint agenda." (interactive) (glz/sprint-run 'sprint-agenda))
(defun glz/agenda-dashboard () "Agenda dashboard view." (interactive) (org-agenda nil "d"))
(defun glz/capture-task () "Capture a task." (interactive) (org-capture nil "t"))
(defun glz/capture-weight () "Capture a weigh-in." (interactive) (org-capture nil "w"))
(defun glz/open-tasks () "Open Tasks.org." (interactive) (find-file (glz/org-file "Tasks.org")))
(defun glz/open-config () "Open Config.org." (interactive)
       (find-file (expand-file-name "Config.org" user-emacs-directory)))
(defun glz/find-note () "Find an org-roam note, or browse the notes folder." (interactive)
       (if glz/enable-org-roam (org-roam-node-find) (dired glz/org-notes-directory)))
(defun glz/sprint-not-planned () "Record that today went differently." (interactive)
       (require 'org) (org-capture nil "Sd"))

(defun glz/keymap-menu (prompt keymap)
  "Choose a command of KEYMAP in the minibuffer, by key and which-key label."
  (let (cands)
    (map-keymap
     (lambda (event def)
       ;; which-key labels are stored in the keymap as (LABEL . COMMAND).
       (let* ((label (and (consp def) (stringp (car def)) (car def)))
              (cmd (if label (cdr def) def)))
         (when (commandp cmd)
           (push (cons (format "%-2s %s" (single-key-description event)
                               (or label (if (symbolp cmd) cmd "command")))
                       cmd)
                 cands))))
     keymap)
    (let ((choice (completing-read
                   prompt
                   (lambda (str pred action)
                     (if (eq action 'metadata)
                         '(metadata (display-sort-function . identity))
                       (complete-with-action action cands str pred)))
                   nil t)))
      (call-interactively (cdr (assoc choice cands))))))

(defun glz/sprint-menu ()
  "Choose one of the sprint commands (`sprint-map') in the minibuffer."
  (interactive)
  (when (glz/sprint-ensure)
    (glz/keymap-menu "Sprint: " sprint-map)))

(defconst glz/dashboard-sections
  `(,@(when glz/enable-sprint
        '(("Sprint"
           ("t" "Today's training" glz/sprint-today "SPC o S t")
           ("l" "Log the session" glz/sprint-log "SPC o S L")
           ("d" "Not as planned" glz/sprint-not-planned "SPC o S d")
           ("S" "Sprint agenda" glz/sprint-agenda "SPC o S a")
           ("s" "All sprint commands" glz/sprint-menu "SPC o S"))))
    ("Capture"
     ("c" "Capture…" org-capture "SPC o c")
     ("n" "New task" glz/capture-task "SPC o c t")
     ("w" "Weigh-in" glz/capture-weight "SPC o c w"))
    ("Notes"
     ("k" "New note" glz/capture-note "SPC n n")
     ("K" "New checklist" glz/capture-checklist "SPC n l")
     ("v" "Notes board" glz/notes-board "SPC n b"))
    ("Org"
     ("a" "Agenda" glz/agenda-dashboard "SPC o a d")
     ("T" "Tasks" glz/open-tasks "SPC T")
     ("N" "Find note" glz/find-note ,(if glz/enable-org-roam "SPC o r f" "SPC o r")))
    ("Emacs"
     ("r" "Recent files" consult-recent-file "SPC b r")
     ("p" "Projects" project-switch-project "SPC p p")
     ("b" "Buffers" consult-buffer "SPC b b")
     ,@(when glz/enable-magit '(("G" "Magit" magit-status "SPC g g")))
     ("e" "Configuration" glz/open-config "SPC c")))
  "Dashboard menu: (HEADING (KEY LABEL COMMAND LEADER-HINT)...)...")

(defvar-keymap glz/dashboard-item-map
  :doc "Mouse and touch on a dashboard entry."
  "<mouse-1>" #'glz/dashboard-click
  "<mouse-2>" #'glz/dashboard-click)

(defun glz/dashboard-click (event)
  "Run the dashboard entry clicked or tapped in EVENT."
  (interactive "e")
  (mouse-set-point event)
  (glz/dashboard-run))

(defun glz/dashboard-run ()
  "Run the dashboard entry on the current line."
  (interactive)
  (if-let* ((cmd (get-text-property (line-beginning-position) 'glz-cmd)))
      (call-interactively cmd)
    (message "No entry on this line")))

(defun glz/dashboard-next (&optional n)
  "Move to the Nth next dashboard entry (backwards if N is negative)."
  (interactive "p")
  (let ((step (if (< (or n 1) 0) -1 1)))
    (dotimes (_ (abs (or n 1)))
      (when-let* ((pos (save-excursion
                         (catch 'found
                           (while (zerop (forward-line step))
                             (when (get-text-property (point) 'glz-cmd)
                               (throw 'found (point))))))))
        (goto-char pos)))
    (beginning-of-line)
    (skip-chars-forward " ")))

(defun glz/dashboard-prev (&optional n)
  "Move to the Nth previous dashboard entry."
  (interactive "p")
  (glz/dashboard-next (- (or n 1))))

(defun glz/dashboard--sprint-lines ()
  "Today's phase and week, then the planned sessions (a hint before sprint.el is loaded)."
  (cond ((not glz/enable-sprint) nil)
        ((not (featurep 'sprint)) '("Training: t shows today's session"))
        (t (condition-case err
               (let ((ctx (sprint-context)))
                 (cons (format "%s · week %s · %s" (sprint--phase-label ctx)
                               (or (plist-get ctx :n) "-") (or (plist-get ctx :type) "-"))
                       (split-string (sprint--planned-today) "\n *" t)))
             (error (list (format "Training: %s" (error-message-string err))))))))

(defvar-local glz/dashboard--width nil "Window width the dashboard was drawn for.")

(defun glz/dashboard-render ()
  "Draw the dashboard in the current buffer for its window's width."
  (let* ((win (get-buffer-window (current-buffer) t))
         (width (if win (window-body-width win) (frame-width)))
         (wide (>= width 52))
         (item-width (if wide 44 30))
         (pad (make-string (max 0 (/ (- width item-width) 2)) ?\s))
         (center (lambda (str face)
                   (insert (make-string (max 0 (/ (- width (string-width str)) 2)) ?\s)
                           (propertize str 'face face) "\n")))
         (inhibit-read-only t))
    (setq glz/dashboard--width width)
    (erase-buffer)
    (insert "\n")
    (let* ((fits (lambda (art) (<= (apply #'max (mapcar #'string-width art)) width)))
           (art (if (funcall fits glz/dashboard-banner) glz/dashboard-banner
                  glz/dashboard-banner-narrow))
           (left (make-string (max 0 (/ (- width (apply #'max (mapcar #'string-width art))) 2)) ?\s)))
      (dolist (line art)
        (insert left (propertize line 'face 'glz/dashboard-banner) "\n")))
    (funcall center (truncate-string-to-width glz/dashboard-tagline width nil nil "…")
             'glz/dashboard-hint)
    (insert "\n")
    (funcall center (format-time-string "%A %e %B %Y") 'glz/dashboard-heading)
    (dolist (line (glz/dashboard--sprint-lines))
      (funcall center (truncate-string-to-width line (max 10 (- width 2)) nil nil "…")
               'glz/dashboard-hint))
    (dolist (section glz/dashboard-sections)
      (insert "\n" pad (propertize (car section) 'face 'glz/dashboard-heading) "\n")
      (pcase-dolist (`(,key ,label ,cmd ,hint) (cdr section))
        (let ((right (if (and wide hint) hint "")))
          (insert
           (propertize
            (concat pad
                    (propertize key 'face 'glz/dashboard-key) "  "
                    label
                    (make-string (max 1 (- item-width 3 (string-width label) (string-width right))) ?\s)
                    (propertize right 'face 'glz/dashboard-hint))
            'glz-cmd cmd 'mouse-face 'highlight 'keymap glz/dashboard-item-map
            'help-echo (format "%s (%s)" label cmd))
           "\n"))))
    (insert "\n")
    (funcall center (format "%d packages · loaded in %s" (length package-activated-list)
                            (emacs-init-time "%.2fs"))
             'glz/dashboard-hint)
    (goto-char (point-min))
    (glz/dashboard-next 1)))

(defun glz/dashboard-refresh (&rest _)
  "Redraw the dashboard buffer if it exists."
  (interactive)
  (when-let* ((buf (get-buffer glz/dashboard-buffer-name)))
    (with-current-buffer buf (glz/dashboard-render))))

(defun glz/dashboard--on-resize (win)
  "Redraw the dashboard when WIN, showing it, changed width."
  (with-current-buffer (window-buffer win)
    (unless (eql glz/dashboard--width (window-body-width win))
      (glz/dashboard-render))))

(defvar-keymap glz/dashboard-mode-map
  :doc "Keys of the dashboard; one per entry, added from `glz/dashboard-sections'."
  "RET" #'glz/dashboard-run
  "TAB" #'glz/dashboard-next
  "<backtab>" #'glz/dashboard-prev
  "g" #'glz/dashboard-refresh
  "q" #'quit-window)

(define-derived-mode glz/dashboard-mode special-mode "Dashboard"
  "Start page with the most used commands, see `glz/dashboard-sections'."
  (setq-local truncate-lines t
              cursor-in-non-selected-windows nil
              revert-buffer-function (lambda (&rest _) (glz/dashboard-render)))
  (add-hook 'window-size-change-functions #'glz/dashboard--on-resize nil t))

(dolist (section glz/dashboard-sections)
  (pcase-dolist (`(,key ,_ ,cmd ,_) (cdr section))
    (keymap-set glz/dashboard-mode-map key cmd)))

(with-eval-after-load 'meow
  (add-to-list 'meow-mode-state-list '(glz/dashboard-mode . motion)))

(defun glz/dashboard-buffer ()
  "Return the dashboard buffer, drawing it the first time."
  (or (get-buffer glz/dashboard-buffer-name)
      (with-current-buffer (get-buffer-create glz/dashboard-buffer-name)
        (glz/dashboard-mode)
        (glz/dashboard-render)
        (current-buffer))))

(defun glz/dashboard ()
  "Show the dashboard in the selected window."
  (interactive)
  (switch-to-buffer (glz/dashboard-buffer))
  (glz/dashboard-render))

(setq initial-buffer-choice #'glz/dashboard-buffer)

(when (and glz/enable-sprint glz/dashboard-preload-sprint)
  (add-hook 'emacs-startup-hook
            (lambda ()
              (run-with-idle-timer
               1 nil (lambda ()
                       (with-demoted-errors "Dashboard preload: %S" (require 'org))
                       (glz/dashboard-refresh))))))

(defconst glz/shortcuts
  '(("home"      "Emacs"            glz/dashboard)
    ("note"      "New note"         glz/capture-note)
    ("checklist" "New checklist"    glz/capture-checklist)
    ("notes"     "Notes"            glz/notes-board)
    ("task"      "New task"         glz/capture-task)
    ("capture"   "Capture"          org-capture)
    ("agenda"    "Agenda"           glz/agenda-dashboard)
    ("today"     "Today's training" glz/sprint-today)
    ("log"       "Log training"     glz/sprint-log)
    ("weight"    "Weigh-in"         glz/capture-weight))
  "Commands reachable as org-protocol://glz?go=NAME: (NAME LABEL COMMAND).
LABEL names the Termux:Widget script.")

(defun glz/org-protocol-go (info)
  "Run the `glz/shortcuts' command named by the go= parameter of INFO."
  (let* ((name (plist-get info :go))
         (cmd (nth 2 (assoc name glz/shortcuts))))
    (if (not cmd)
        (message "org-protocol glz: unknown shortcut %S" name)
      ;; Leave the server process first: captures read keys and prompts.
      (run-at-time 0 nil (lambda () (call-interactively cmd)))))
  nil)

(with-eval-after-load 'org-protocol
  (add-to-list 'org-protocol-protocol-alist
               '("glz" :protocol "glz" :function glz/org-protocol-go)))

;; The desktop daemon has no startup screen to slow down: have the links
;; work from the start there too.
(when (daemonp)
  (run-with-idle-timer 2 nil (lambda () (require 'org-protocol))))

(when (eq glz/platform 'android)
  ;; The link arrives through emacsclient, i.e. the server, and is only
  ;; recognised once org-protocol is loaded (it loads org: done when idle).
  (add-hook 'emacs-startup-hook
            (lambda ()
              (require 'server)
              (unless (server-running-p) (server-start))
              (run-with-idle-timer 1.5 nil (lambda () (require 'org-protocol)))))

  ;; Emacs was not running: the link is a command-line argument.
  (add-hook 'command-line-functions
            (lambda ()
              (when (string-prefix-p "org-protocol:" (symbol-value 'argi))
                (let ((url (symbol-value 'argi)))
                  (add-hook 'emacs-startup-hook
                            (lambda ()
                              (require 'org-protocol)
                              (org-protocol-check-filename-for-protocol url nil nil))
                            90))
                t)))

  (defun glz/android-install-shortcuts ()
    "Write a Termux:Widget script for every entry of `glz/shortcuts'."
    (interactive)
    (let ((dir "/data/data/com.termux/files/home/.shortcuts/tasks/"))
      (make-directory dir t)
      (pcase-dolist (`(,name ,label ,_) glz/shortcuts)
        (let ((file (expand-file-name label dir)))
          (with-temp-file file
            (insert "#!/data/data/com.termux/files/usr/bin/sh\n"
                    (format "am start -a android.intent.action.VIEW -d 'org-protocol://glz?go=%s' >/dev/null 2>&1\n"
                            name)))
          (set-file-modes file #o700)))
      (message "%d shortcuts written to %s; add them with the Termux:Widget widget"
               (length glz/shortcuts) dir))))

(use-package dired
  :ensure nil
  :hook (dired-mode . dired-hide-details-mode)
  :config
  (setq dired-dwim-target t)
  (setq dired-recursive-copies 'always)
  (setq dired-create-destination-dirs 'ask)
  (setq dired-clean-confirm-killing-deleted-buffers nil)
  (setq dired-make-directory-clickable t)
  (setq dired-mouse-drag-files t))

(use-package all-the-icons-dired
  :hook (dired-mode . all-the-icons-dired-mode))

(when (eq glz/platform 'android)
  (defun glz/android-install-icon-fonts (&rest _)
    "Download the nerd-icons and all-the-icons fonts into ~/fonts."
    (interactive)
    (require 'nerd-icons)
    (require 'all-the-icons)
    (let ((dir (expand-file-name "~/fonts/")))
      (make-directory dir t)
      (pcase-dolist (`(,url . ,fonts)
                     `(("https://raw.githubusercontent.com/rainstormstudio/nerd-icons.el/main/fonts/"
                        . ,nerd-icons-font-names)
                       ("https://raw.githubusercontent.com/domtronn/all-the-icons.el/master/fonts/"
                        . ,all-the-icons-font-names)))
        (dolist (font fonts)
          (url-copy-file (concat url font) (expand-file-name font dir) t)))
      (message "Icon fonts saved in %s: restart Emacs to use them" dir)))
  (advice-add 'nerd-icons-install-fonts :override #'glz/android-install-icon-fonts)
  (advice-add 'all-the-icons-install-fonts :override #'glz/android-install-icon-fonts)

  ;; No icon font yet: plain mode line and Dired instead of random characters.
  (unless (find-font (font-spec :family "Symbols Nerd Font Mono"))
    (setq doom-modeline-icon nil))
  (unless (find-font (font-spec :family "all-the-icons"))
    (remove-hook 'dired-mode-hook #'all-the-icons-dired-mode)))

(when glz/enable-magit
(use-package ediff
  :ensure nil
  :defer t
  :config
  (setq ediff-keep-variants nil)
  (setq ediff-make-buffers-readonly-at-startup nil)
  (setq ediff-merge-revisions-with-ancestor t)
  (setq ediff-show-clashes-only t)
  (setq ediff-split-window-function 'split-window-horizontally)
  ;; On Windows, prefer the Git-bundled diff/diff3 as an explicit fallback.
  (when (eq glz/platform 'windows)
    (let ((diff  (or (executable-find "diff")
                     "C:/Program Files/Git/usr/bin/diff.exe"))
          (diff3 (or (executable-find "diff3")
                     "C:/Program Files/Git/usr/bin/diff3.exe")))
      (setq ediff-diff-program  diff
            ediff-diff3-program diff3)))

  ;; Put the ediff control buffer in motion state so SPC leader works
  ;; while ediff's single-key commands still fall through.
  (add-hook 'ediff-mode-hook
            (lambda ()
              (meow-mode 1)
              (meow--switch-state 'motion)))

  ;; Track whether an ediff session is active so the auto-restore hook
  ;; (below) does not undo ediff's deliberate motion-state setup.
  (defvar glz/ediff-in-progress nil
    "Non-nil while an ediff session is active.")

  (defun glz/meow-suspend-for-ediff ()
    "Switch diff buffers to motion state so ediff keys pass through."
    (dolist (buf (list ediff-buffer-A ediff-buffer-B ediff-buffer-C
                       ediff-ancestor-buffer))
      (when (buffer-live-p buf)
        (with-current-buffer buf
          (meow--switch-state 'motion)
          ;; meow-setup-line-number sets type to t in motion state;
          ;; override it so relative numbers are preserved during ediff.
          (setq-local display-line-numbers-type 'relative)))))

  (defun glz/meow-restore-after-ediff ()
    "Restore normal state in diff buffers after ediff exits."
    (setq glz/ediff-in-progress nil)
    (dolist (buf (list ediff-buffer-A ediff-buffer-B ediff-buffer-C
                       ediff-ancestor-buffer))
      (when (buffer-live-p buf)
        (with-current-buffer buf (meow--switch-state 'normal))))
    ;; ediff restores the window configuration after this hook returns,
    ;; so the buffer the user lands in may not be in the list above.
    ;; Defer a final normal-state switch until ediff fully exits.
    (run-with-idle-timer 0 nil
                         (lambda ()
                           (when (bound-and-true-p meow-mode)
                             (meow--switch-state 'normal)))))

  ;; Auto-restore normal state when selecting any regular file buffer
  ;; that ended up in motion state (e.g. after ediff or magit navigation).
  (defun glz/meow-normal-on-file-select (&optional _frame)
    "Switch to normal meow state when a writable file buffer is selected.
Skipped while ediff is active so the motion-state setup there is
not immediately undone."
    (when (and (not glz/ediff-in-progress)
               (bound-and-true-p meow-mode)
               buffer-file-name
               (not buffer-read-only)
               (eq meow--current-state 'motion))
      (meow--switch-state 'normal)))

  (add-hook 'window-selection-change-functions #'glz/meow-normal-on-file-select)

  ;; Set the flag BEFORE buffers are prepared so after-change-major-mode-hook
  ;; in testfall sees it and skips the mode re-apply during ediff setup.
  (add-hook 'ediff-before-setup-hook (lambda () (setq glz/ediff-in-progress t)))
  (add-hook 'ediff-startup-hook  #'glz/meow-suspend-for-ediff)
  (add-hook 'ediff-quit-hook     #'glz/meow-restore-after-ediff)
  (add-hook 'ediff-suspend-hook  #'glz/meow-restore-after-ediff)))

(use-package rainbow-delimiters
  :hook (prog-mode . rainbow-delimiters-mode))

(use-package which-key
  :ensure nil
  :hook (after-init . which-key-mode)
  :config
  (setq which-key-idle-delay 0.3)
  ;; On a phone the default popup (a quarter of the screen) splits big maps
  ;; like SPC o into pages, and Meow's SPC leader cannot page (C-h n does not
  ;; reach which-key while the keypad waits).  So there the popup may use
  ;; three quarters of the screen, and labels are cut only as far as needed
  ;; for the largest map (about 40 keys) to fit; the look stays which-key's.
  ;; Other platforms keep the which-key defaults.
  (when (eq glz/platform 'android)
    (setq which-key-side-window-max-height 0.75
          which-key-max-description-length
          (lambda (width)
            (let* ((rows (max 1 (1- (floor (* 0.75 (frame-height))))))
                   (cols (ceiling 40 rows)))
              (min 27 (max 6 (- (/ width cols) 8)))))
          which-key-show-remaining-keys t))

  ;; Top-level leader descriptions (shown in the SPC popup), including the
  ;; entries that Meow forwards to a built-in prefix (p, h).
  ;; mode-specific-map is Meow's leader keymap, so SPC x = C-c x.
  (which-key-add-keymap-based-replacements mode-specific-map
    "g" "git"
    "b" "buffers"
    "t" "toggles"
    "o" "org"
    "w" "windows"
    "f" "frames"
    "r" "resume minibuffer"
    "p" "project"
    "h" "help"
    "s" "eshell"
    "c" "open Config.org"
    "d" "dashboard"
    "T" "Tasks.org"
    "^" "outline / sort")

  (which-key-add-keymap-based-replacements glz/window-map
    "h" "← left"      "j" "↓ down"       "k" "↑ up"         "l" "→ right"
    "H" "← shrink"    "J" "↓ grow"       "K" "↑ shrink"     "L" "→ grow"
    "s" "split ↓"     "v" "split →"
    "d" "delete"      "o" "only this"    "x" "swap"
    "=" "balance"     "w" "cycle"
    "u" "undo layout" "r" "redo layout")

  (which-key-add-keymap-based-replacements glz/frame-map
    "n" "new"           "d" "delete"        "o" "only this"
    "w" "cycle"         "u" "undo delete"   "c" "clone"
    "P" "switch by name" "R" "rename"
    "f" "find file →"   "b" "buffer →"      "p" "project →"
    "m" "maximize"      "F" "fullscreen")

  (which-key-add-keymap-based-replacements glz/buffer-map
    "b" "switch buffer"
    "p" "previous-buffer"
    "n" "next-buffer"
    "k" "kill-buffer"
    "r" "recent files"
    "y" "yank →")
  (which-key-add-keymap-based-replacements glz/buffer-yank-map
    "p" "yank full path"
    "n" "yank file name")

  (which-key-add-keymap-based-replacements glz/toggle-map
    "l" "line-numbers")

  ;; Built-in prefixes that which-key would otherwise print as "+prefix".
  (which-key-add-key-based-replacements
    ;; C-x
    "C-x RET" "coding system"
    "C-x 4" "other window"
    "C-x 5" "other frame"
    "C-x 8" "unicode / compose"
    "C-x a" "abbrev"
    "C-x n" "narrow"
    "C-x p" "project"
    "C-x r" "registers / rectangles / bookmarks"
    "C-x t" "tabs"
    "C-x v" "version control"
    "C-x w" "window / highlight"
    "C-x x" "buffer actions"
    "C-x C-k" "keyboard macros"
    "C-x p C-x" "project (other)"
    ;; C-h, M-s
    "C-h 4" "help (other window)"
    "M-s h" "highlight")

  (which-key-add-major-mode-key-based-replacements 'org-mode
    "C-c \"" "plot"
    "C-c C-v" "babel"
    "C-c C-x" "org extras (clock, properties, ...)"
    "C-c ^" "sort"))

(use-package helpful
  :bind (([remap describe-command] . helpful-command)
         ([remap describe-function] . helpful-callable)
         ([remap describe-key] . helpful-key)
         ([remap describe-symbol] . helpful-symbol)
         ([remap describe-variable] . helpful-variable))
  :custom (helpful-max-buffers 7))

(use-package no-littering
  :demand t)

(when glz/enable-magit
(use-package magit
  :commands (magit-status magit-get-current-branch)
  :init
  ;; :init runs at startup regardless of when magit actually loads, so the
  ;; SPC g map is populated immediately.  Function symbols are autoloaded,
  ;; so pressing a key loads magit on demand.
  (define-key glz/git-map "g" #'magit-status)
  (define-key glz/git-map "b" #'magit-blame-addition)
  (define-key glz/git-map "B" #'magit-branch)
  (define-key glz/git-map "c" #'magit-commit)
  (define-key glz/git-map "d" #'magit-diff-buffer-file)
  (define-key glz/git-map "D" #'magit-diff-working-tree)
  (define-key glz/git-map "f" #'magit-fetch-all)
  (define-key glz/git-map "F" #'magit-find-file)
  (define-key glz/git-map "l" #'magit-log-buffer-file)
  (define-key glz/git-map "L" #'magit-log-current)
  (define-key glz/git-map "p" #'magit-push)
  (define-key glz/git-map "P" #'magit-pull)
  (define-key glz/git-map "r" #'magit-rebase)
  (define-key glz/git-map "s" #'magit-stash)
  (define-key glz/git-map "t" #'magit-tag)
  (define-key glz/git-ediff-map "e" #'magit-ediff-compare)
  (define-key glz/git-ediff-map "w" #'magit-ediff-show-working-tree)
  (define-key glz/git-ediff-map "s" #'magit-ediff-show-staged)
  (define-key glz/git-ediff-map "c" #'magit-ediff-show-commit)
  (define-key glz/git-map "e" 'glz/git-ediff-map)
  (define-key glz/git-map "m" 'glz/smerge-map)
  (with-eval-after-load 'which-key
    (which-key-add-keymap-based-replacements glz/git-map
      "g" "status"
      "b" "blame"
      "B" "branch"
      "c" "commit"
      "d" "diff file"
      "D" "diff worktree"
      "e" "ediff →"
      "f" "fetch all"
      "F" "find file@rev"
      "l" "log file"
      "L" "log branch"
      "m" "merge →"
      "p" "push"
      "P" "pull"
      "r" "rebase"
      "s" "stash"
      "t" "tag")
    (which-key-add-keymap-based-replacements glz/git-ediff-map
      "e" "compare refs"
      "w" "working tree"
      "s" "staged"
      "c" "commit"))
  :custom
  (magit-display-buffer-function #'magit-display-buffer-same-window-except-diff-v1)
  ;; Faster over TRAMP (see the TRAMP section).
  (magit-tramp-pipe-stty-settings 'pty)
  ;; Don't show the diff by default in the commit buffer (C-c C-d shows it).
  (magit-commit-show-diff nil)
  ;; Don't show git variables in magit branch.
  (magit-branch-direct-configure nil)
  ;; Don't automatically refresh the status buffer after a git command.
  (magit-refresh-status-buffer nil)
  :config
  ;; In a dedicated diff buffer (SPC g d), open the visited file in the
  ;; other window so the diff stays visible.  In the status buffer, keep
  ;; the original same-window behaviour (opening ~index~ snapshots etc.).
  (defun glz/magit-visit-thing ()
    (interactive)
    (if (derived-mode-p 'magit-diff-mode)
        (magit-diff-visit-file-other-window)
      (magit-diff-visit-file)))
  (keymap-set magit-diff-section-map "<remap> <magit-visit-thing>"
              #'glz/magit-visit-thing)
  ;; Show unstaged/staged files grouped by type within the single collapsible
  ;; section.  Multiple magit--insert-diff calls with --diff-filter emit files
  ;; in the desired order; all magit operations (stage, discard, ediff…) keep
  ;; working because sections still use the original 'unstaged / 'staged types.
  (defun glz/magit-insert-unstaged-changes ()
    "Unstaged changes in one section, grouped: modified → deleted → renamed → unmerged.
Each filter runs in an inner (unstaged) section so that when git produces no
output for that filter magit-cancel-section only throws out of the inner catch,
leaving the outer section and heading intact."
    (when (magit-anything-unstaged-p)
      (magit-insert-section (unstaged)
        (magit-insert-heading "Unstaged changes")
        (dolist (filter '("M" "D" "R" "U"))
          (magit-insert-section (unstaged)
            (magit--insert-diff nil
              "diff" magit-buffer-diff-args "--no-prefix"
              (concat "--diff-filter=" filter)
              "--" magit-buffer-diff-files))))))

  (defun glz/magit-insert-staged-changes ()
    "Staged changes in one section, grouped: added → modified → deleted → renamed."
    (unless (magit-bare-repo-p)
      (when (magit-anything-staged-p)
        (magit-insert-section (staged)
          (magit-insert-heading "Staged changes")
          (dolist (filter '("A" "M" "D" "R"))
            (magit-insert-section (staged)
              (magit--insert-diff nil
                "diff" "--cached" magit-buffer-diff-args "--no-prefix"
                (concat "--diff-filter=" filter)
                "--" magit-buffer-diff-files)))))))

  (advice-add 'magit-insert-unstaged-changes :override #'glz/magit-insert-unstaged-changes)
  (advice-add 'magit-insert-staged-changes   :override #'glz/magit-insert-staged-changes)))

(use-package project
  :ensure nil
  :custom
  (project-switch-commands
   `((project-find-file    "Find file")
     (project-find-regexp  "Find regexp")
     (project-find-dir     "Find directory")
     ,@(when glz/enable-magit '((magit-project-status "Magit" ?g)))
     (project-eshell       "Eshell")))
  :config
  (when glz/enable-magit
    (keymap-set project-prefix-map "g" #'magit-project-status)))

(use-package perspective
  :demand t
  :custom
  (persp-mode-prefix-key (kbd "C-c M-p"))
  (persp-initial-frame-name "main")
  :config
  (persp-mode 1)

  (defun glz/project-switch-perspective (orig-fn dir)
    "Switch to the perspective of the project at DIR, creating it if needed.
The perspective is named after the project directory.  Only a newly
created perspective runs ORIG-FN, which shows the
`project-switch-commands' menu."
    (let* ((name (file-name-nondirectory (directory-file-name dir)))
           (new (not (member name (persp-names)))))
      (persp-switch name)
      (when new
        (funcall orig-fn dir))))
  (advice-add 'project-switch-project :around #'glz/project-switch-perspective)

  (define-key glz/window-map "p" #'project-switch-project)
  (define-key glz/window-map "P" #'persp-switch)
  (define-key glz/window-map "n" #'persp-next)
  (define-key glz/window-map "N" #'persp-prev)
  (define-key glz/window-map "X" #'persp-kill)
  (with-eval-after-load 'which-key
    (which-key-add-keymap-based-replacements glz/window-map
      "p" "project perspective"
      "P" "switch perspective"
      "n" "next perspective"
      "N" "prev perspective"
      "X" "kill perspective"))

  ;; Restrict consult-buffer to the current perspective by default.
  (with-eval-after-load 'consult
    (consult-customize consult-source-buffer :hidden t :default nil)
    (add-to-list 'consult-buffer-sources persp-consult-source)))

(when glz/enable-magit
(use-package smerge-mode
  :ensure nil
  :commands smerge-mode
  :config
  ;; Mirror ediff's colour scheme so smerge and ediff feel visually identical.
  ;; Inherit from ediff faces so the theme can override them in one place.
  (with-eval-after-load 'ediff-init
    (face-spec-set 'smerge-upper
                   '((t :inherit ediff-current-diff-A)))
    (face-spec-set 'smerge-lower
                   '((t :inherit ediff-current-diff-B)))
    (face-spec-set 'smerge-base
                   '((t :inherit ediff-current-diff-Ancestor)))
    (face-spec-set 'smerge-markers
                   '((t :inherit font-lock-warning-face :weight bold)))
    (face-spec-set 'smerge-refined-removed
                   '((t :inherit ediff-fine-diff-A)))
    (face-spec-set 'smerge-refined-added
                   '((t :inherit ediff-fine-diff-B))))

  ;; Populate the SPC g m prefix map.
  (define-key glz/smerge-map "n" #'smerge-next)
  (define-key glz/smerge-map "p" #'smerge-prev)
  (define-key glz/smerge-map "u" #'smerge-keep-upper)
  (define-key glz/smerge-map "l" #'smerge-keep-lower)
  (define-key glz/smerge-map "b" #'smerge-keep-base)
  (define-key glz/smerge-map "a" #'smerge-keep-all)
  (define-key glz/smerge-map "r" #'smerge-resolve)
  (define-key glz/smerge-map "f" #'smerge-refine)
  (define-key glz/smerge-map "e" #'smerge-ediff)
  (define-key glz/smerge-map "t" #'smerge-mode)
  (with-eval-after-load 'which-key
    (which-key-add-keymap-based-replacements glz/smerge-map
      "n" "next conflict"
      "p" "prev conflict"
      "u" "keep upper (ours)"
      "l" "keep lower (theirs)"
      "b" "keep base"
      "a" "keep all"
      "r" "auto-resolve"
      "f" "refine (word diff)"
      "e" "open in ediff"
      "t" "toggle mode")
    ;; smerge-mode's own default "C-c ^" prefix (smerge-basic-map) is
    ;; separate from glz/smerge-map above and unlabeled by default — Magit
    ;; and vc both drop you into smerge-mode with only this built-in prefix
    ;; available, so label it too.
    (which-key-add-keymap-based-replacements smerge-mode-map
      "C-c ^" "smerge")
    (which-key-add-keymap-based-replacements smerge-basic-map
      "n" "next conflict"
      "p" "prev conflict"
      "u" "keep upper (ours)"
      "o" "keep lower (theirs)"
      "l" "keep lower (theirs)"
      "m" "keep upper (ours)"
      "b" "keep base"
      "a" "keep all"
      "r" "auto-resolve"
      "R" "refine (word diff)"
      "E" "open in ediff"
      "C" "combine with next"
      "RET" "keep current"
      "=" "diff →"))))

(when glz/enable-forge
  (use-package forge
    :after magit))

(when glz/enable-nix
  (use-package nix-mode
    :mode "\\.nix\\'"))

(use-package markdown-mode
  ;; .md / .markdown come from the package's own auto-mode-alist entry.
  :mode ("README\\.md\\'" . gfm-mode)
  :custom
  (markdown-fontify-code-blocks-natively t)
  (markdown-command (or (executable-find "pandoc")
                        (executable-find "multimarkdown")
                        "markdown")))

(use-package markdown-preview-mode
  :commands markdown-preview-mode
  :after markdown-mode)

(when glz/enable-testfall
  (glz/load-local "testfall-mode.el")

  (defun glz/testfall-buffer-p ()
    "Return non-nil if the buffer content matches testfall grammar patterns."
    (save-excursion
      (save-restriction
        (widen)
        (goto-char (point-min))
        ;; Match patterns that are highly distinctive to testfall files
        (re-search-forward
         (rx (or "<Konzern-Varianten>"
                 (seq "DUT::" (+ (any alpha "_")))
                 (seq "VAR::" (+ (any alpha "_")))
                 (seq "CAL::" (+ (any alpha "_")))
                 (seq bol "Variation:")
                 (seq bol "VarEnd")))
         (min (point-max) 100000)
         t))))

  (defun glz/testfall-apply ()
    "Apply testfall-base-mode to the current buffer if it contains testfall content.
Forces full refontification: font-lock-flush clears any stale 'fontified'
text properties that jit-lock would otherwise skip, then font-lock-ensure
drives immediate fontification regardless of display state."
    (when (and (not (derived-mode-p 'testfall-base-mode))
               (glz/testfall-buffer-p))
      (testfall-base-mode)
      ;; jit-lock marks already-fontified regions with text property
      ;; 'fontified=t and skips them.  After a mode change the previous
      ;; mode's fontification is still on the text; flush it so that
      ;; jit-lock-fontify-now (called by font-lock-ensure) re-applies
      ;; the new testfall keyword rules over the whole buffer.
      (font-lock-flush)
      (font-lock-ensure)))

  (defun glz/maybe-enable-testfall-mode ()
    "Enable testfall-base-mode for file-visiting buffers containing testfall grammar.
Skipped during ediff (ediff-prepare-buffer-hook handles those buffers)."
    (when (and (not (bound-and-true-p glz/ediff-in-progress))
               buffer-file-name
               (not (string-match-p "\\.org\\'" buffer-file-name)))
      (glz/testfall-apply)))

  ;; hack-local-variables-hook fires once after the mode and file-local
  ;; variables are fully settled — on find-file AND after revert-buffer
  ;; (which magit and auto-revert trigger to refresh a buffer).  Unlike
  ;; after-change-major-mode-hook it never fires recursively mid-setup,
  ;; so it cannot wipe font-lock state or cause re-entry loops.
  (add-hook 'hack-local-variables-hook #'glz/maybe-enable-testfall-mode)

  ;; ediff-prepare-buffer-hook runs inside each buffer as ediff sets it up —
  ;; including VC revision buffers that have no buffer-file-name.
  (add-hook 'ediff-prepare-buffer-hook #'glz/testfall-apply)

  ;; magit-find-blob-hook fires after magit sets up a revision/blob buffer
  ;; (e.g. the ~index~ staged version).  magit calls normal-mode WITHOUT the
  ;; find-file argument, so hack-local-variables-hook never fires for these
  ;; buffers.  Append so magit-blob-mode (the default hook entry) runs first.
  (with-eval-after-load 'magit-files
    (add-hook 'magit-find-blob-hook #'glz/testfall-apply t)))

(when glz/enable-anforderungen
  (glz/load-local "anforderungen-mode.el"))

(when glz/enable-canape-par
  (glz/load-local "canape-par-mode.el"))

(setq tramp-use-scp-direct-remote-copying t)
(setq remote-file-name-inhibit-cache nil)
(setq vc-handled-backends '(Git))
(setq remote-file-name-inhibit-locks t)
(setq remote-file-name-inhibit-auto-save-visited t)
(setq tramp-copy-size-limit (* 1024 1024) ;; 1MB
      tramp-verbose 2)

(connection-local-set-profile-variables
 'remote-direct-async-process
 '((tramp-direct-async-process . t)))

(connection-local-set-profiles
 '(:application tramp :protocol "scp")
 'remote-direct-async-process)

(with-eval-after-load 'tramp
  (with-eval-after-load 'compile
    (remove-hook 'compilation-mode-hook #'tramp-compile-disable-ssh-controlmaster-options)))

(setq shell-history-file-name t)

(with-eval-after-load 'org
  (require 'ox-md))

(when (executable-find "pandoc")
  (use-package ox-pandoc
    :after org))

(when glz/enable-open-externally

  (defvar glz/external-file-extensions
    '(;; Microsoft Office
      "xlsx" "xls" "xlsm" "xlsb"
      "docx" "doc" "docm"
      "pptx" "ppt" "pptm"
      ;; OpenDocument
      "odt" "ods" "odp" "odg"
      ;; Images
      "png" "jpg" "jpeg" "gif" "bmp" "tiff" "tif" "webp" "svg" "ico"
      ;; Audio / Video
      "mp3" "wav" "flac" "ogg" "aac"
      "mp4" "avi" "mkv" "mov" "wmv" "webm"
      ;; Archives
      "zip" "rar" "7z" "tar" "gz" "bz2" "xz"
      ;; Misc binary
      "exe" "msi" "dmg" "iso")
    "Extensions delegated to the OS default application instead of Emacs.")

  (defun glz/open-file-with-os-default (file)
    "Open FILE using the OS default application."
    (pcase glz/platform
      ('windows (w32-shell-execute "open" (expand-file-name file)))
      (_        (call-process "xdg-open" nil 0 nil (expand-file-name file)))))

  (defun glz/maybe-open-externally ()
    "Hand off the visited file to the OS when its extension is external."
    (when-let* ((file buffer-file-name)
                (ext  (file-name-extension file))
                (_    (member (downcase ext) glz/external-file-extensions)))
      (glz/open-file-with-os-default file)
      (let ((buf (current-buffer)))
        (run-with-idle-timer 0 nil #'kill-buffer buf))))

  (add-hook 'find-file-hook #'glz/maybe-open-externally))

(use-package corfu
  :custom
  (corfu-auto        t)
  (corfu-auto-delay  0.2)
  (corfu-auto-prefix 2)
  (corfu-cycle       t)
  (corfu-quit-no-match 'separator)
  :hook ((prog-mode   . corfu-mode)
         (eshell-mode . corfu-mode)))

(when glz/enable-lsp-c
  ;; ----- Eglot: clangd for C/C++ -----
  (use-package eglot
    :ensure nil
    :preface
    (defun glz/eglot-c-maybe-start ()
      "Start eglot for C/C++ only when clangd is available."
      (when (executable-find "clangd")
        (eglot-ensure)))
    :config
    (add-to-list 'eglot-server-programs
                 '((c-mode c++-mode c-ts-mode c++-ts-mode)
                   . ("clangd"
                      "--background-index"
                      "--clang-tidy"
                      "--header-insertion=never"
                      "--completion-style=detailed"
                      "--function-arg-placeholders=0")))
    :hook ((c-mode c++-mode c-ts-mode c++-ts-mode) . glz/eglot-c-maybe-start)))

(load custom-file 'noerror 'no-message)
