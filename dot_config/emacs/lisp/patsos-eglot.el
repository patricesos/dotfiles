;;; patsos-eglot.el --- Eglot Completion -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package flycheck
  :straight t
  :custom
  (flycheck-annotate-current-line-style 'eol)
  (flycheck-annotate-levels nil)
  (flycheck-annotate-suppress-echo t)
  ;; (flycheck-mode-line-prefix "FlyC")
  (flycheck-mode-line-success-indicator " :0")
  :config
  (global-flycheck-mode 1)
  ;; `global-flycheck-annotate-mode-enable-in-buffer' comes from a package that
  ;; none of these modules installs; only call it when it actually exists
  ;; (an unconditional call is a void-function error in every prog buffer).
  (add-hook 'prog-mode-hook
			(lambda ()
			  (when (fboundp 'global-flycheck-annotate-mode-enable-in-buffer)
				(global-flycheck-annotate-mode-enable-in-buffer)))))

;; Report eglot's diagnostics through flycheck.  The old config called
;; `global-flycheck-eglot-mode' but never installed flycheck-eglot.
(use-package flycheck-eglot
  :straight t
  :after (flycheck eglot)
  :config
  (global-flycheck-eglot-mode 1))

(use-package eglot
  :ensure nil
  :hook
  (eglot-managed-mode . eglot-inlay-hints-mode)  ;; param names + inferred types
  :custom
  (eglot-autoshutdown t)              ;; kill the server when the last managed buffer closes
  (eglot-send-changes-idle-time 2.0)  ;; debounce didChange so the server stays responsive
  (eglot-extend-to-xref t)            ;; keep eglot managing files you jump into via M-.
  (eglot-watch-files-outside-project-root t)
  (eglot-max-file-watches 10000)
  (eglot-ignored-server-capabilities '(:documentOnTypeFormattingProvider)) ;; no on-type formatting (made point/indent jump)
  :bind (:map eglot-mode-map
			  ("C-c a" . eglot-code-actions)
			  ("C-c d" . eldoc)
			  ("C-c f" . apheleia-format-buffer)
			  ("C-c r" . eglot-rename)))

(defun patsos/c-style ()
  "Two-space, spaces-only indentation for C/C++ buffers."
  (setq c-basic-offset 2
		indent-tabs-mode nil))

(dolist (hook '(c-mode-hook c++-mode-hook c-ts-mode-hook c++-ts-mode-hook))
  (add-hook hook #'patsos/c-style))

;; The tree-sitter C modes ignore `c-basic-offset'; they read this instead.
(setopt c-ts-mode-indent-offset 2)

(defun patsos-eglot-shutdown-fast (fn server &rest args)
  "Hard-kill SERVER's process before running `eglot-shutdown' FN.
Contourne le blocage du pipe Windows : `delete-process' ferme le
pipe avant qu'eglot n'envoie `:shutdown'/`:exit', donc aucun
`process-send-string' ne peut plus bloquer dans la couche C."
  (ignore-errors (delete-process (jsonrpc--process server)))
  (ignore-errors (apply fn server args)))

;; The pipe blocking this works around is Windows-only; on Linux/WSL a hard
;; kill would skip clangd's graceful shutdown (and its index flush).
(when (eq system-type 'windows-nt)
  (advice-add 'eglot-shutdown :around #'patsos-eglot-shutdown-fast))

(use-package eldoc
  :ensure nil
  :config
  (setq eldoc-echo-area-use-multiline-p nil)
  (setq eldoc-echo-area-display-truncation-message nil)
  (setq eldoc-echo-area-prefer-doc-buffer t))

(use-package consult-eglot
  :straight t
  :after (consult eglot)
  :bind (:map eglot-mode-map
			  ("C-c C-s" . consult-eglot-symbols)))

;; "Go to Symbol" in the current buffer (wraps imenu).
(global-set-key (kbd "C-c i") #'consult-imenu)


(use-package cc-mode
  :ensure nil
  :config
  (require 'eglot)
  (add-hook 'c-mode-hook    'eglot-ensure)
  (add-hook 'c++-mode-hook  'eglot-ensure)
  (add-hook 'c-ts-mode-hook   'eglot-ensure)
  (add-hook 'c++-ts-mode-hook 'eglot-ensure)

  ;; clangd is eglot's default for (c-mode c++-mode) already; this just
  ;; pins the flags. --background-index is what actually makes M-. work
  ;; well across files instead of only the current TU.
  (add-to-list 'eglot-server-programs
			   '((c++-mode c++-ts-mode c-mode c-ts-mode)
				 . ("clangd" "--clang-tidy" "--background-index" "--header-insertion=never"))))


(provide 'patsos-eglot)
;;; patsos-eglot.el ends here
