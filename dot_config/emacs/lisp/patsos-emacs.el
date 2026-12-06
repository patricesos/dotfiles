;;; patsos-emacs.el --- Emacs configuration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

;; (require 'patsos-speedbar)
(require 'patsos-history)
(require 'patsos-util)

(when (eq system-type 'windows-nt)
  (setenv "PATH" (concat "C:/Program Files/Git/usr/bin;" (getenv "PATH")))
  (setq exec-path (cons "C:/Program Files/Git/usr/bin" exec-path))
  (setq temporary-file-directory
		(expand-file-name temporary-file-directory)))

;;; Emacs Configuration
(defcustom patsos-enable-outline-init t
  "Enable `init.el 'outline-minor-mode."
  :type 'boolean
  :group 'patsos)

(use-package emacs
  :ensure nil
  :bind
  (("M-o"      . other-window)
   ("C-x ;"    . comment-line))

  :custom
  (global-auto-revert-mode 1)
  (global-auto-revert-non-file-buffers t)
  (auto-revert-use-notify nil)
  (auto-revert-interval 2)

  (pixel-scroll-precision-mode t)
  (pixel-scroll-precision-use-momentum nil)
  (tab-width 4)
  (confirm-kill-emacs 'yes-or-no-p)
  (line-number-mode t)
  (display-line-numbers-width 4)
  (display-line-numbers-widen t)
  (column-number-mode 1)
  (line-spacing 1)
  (delete-selection-mode 1)
  (kill-whole-line t)
  (create-lockfiles nil)
  (read-answer-short t)
  (use-short-answers t)

  :config
  (setopt auto-save-default t
		  auto-save-timeout 10
		  auto-save-interval 100)
  (setopt delete-auto-save-files nil)
  (setopt auto-save-file-name-transforms
		  `((".*" ,(expand-file-name "~/.config/emacs/auto-save/") t)))
  (make-directory (expand-file-name "~/.config/emacs/auto-save") t)

  (setopt make-backup-files t)
  (setq backup-directory-alist `(("." . "~/.config/emacs/backups/")))

  (setq display-line-numbers-type 'relative)

  (setopt inhibit-startup-screen t)
  (setopt ispell-program-name (if (eq system-type 'windows-nt) "aspell" "hunspell"))
  (setopt global-completion-preview-mode t)
  (setopt help-window-select t)
  (setopt tab-always-indent 'complete)
  (setopt which-key-mode t)
  (setopt global-xref-mouse-mode t)
  (setopt mode-line-compact 'long)
  (setopt read-process-output-max (* 16 1024 1024)) ;; 16MB room for lsp
  (setq process-adaptive-read-buffering nil)
  (setq-default cursor-in-non-selected-windows nil)
  (setq highlight-nonselected-windows nil)
  (setq save-interprogram-paste-before-kill (not (patsos/is-wsl)))  ;; Save the clipboard before killing (off in WSL: the paste hook spawns powershell.exe on every kill)
  (setq kill-do-not-save-duplicates t)
  (setq set-mark-command-repeat-pop t)

  (add-hook 'prog-mode-hook #'display-line-numbers-mode)
  (add-hook 'text-mode-hook #'display-line-numbers-mode)
  (add-hook 'before-save-hook #'whitespace-cleanup)
  (add-hook 'after-save-hook
			#'executable-make-buffer-file-executable-if-script-p)

  ;; Set outline-minor-mode for init.el.
  (defun patsos/outline-init-file ()
	(when (and (buffer-file-name)
			   (string-match-p "init\\.el\\'" (buffer-file-name)))
	  (outline-minor-mode 1)
	  (declare-function outline-hide-sublevels "")
	  (outline-hide-sublevels 1)))

  (when patsos-enable-outline-init
	(declare-function patsos/outline-init-file "")
	(add-hook 'emacs-lisp-mode-hook #'patsos/outline-init-file))

  (modify-coding-system-alist 'file "" 'utf-8))

(use-package window
  :ensure nil
  :config
  (setq window-combination-resize t))

(use-package isearch
  :ensure nil
  :config
  (setopt isearch-lazy-count t)
  (setopt lazy-count-prefix-format nil)
  (setopt lazy-count-suffix-format "(%s/%s)"))

(use-package winner
  :ensure nil
  :config
  (winner-mode +1))

(use-package flyspell
  :ensure nil
  :defer t
  :config
  (setq ispell-program-name (if (eq system-type 'windows-nt) "aspell" "hunspell"))
  (ispell-set-spellchecker-params)
  (ispell-change-dictionary "en_US" t))

(defun toggle-delete-other-windows ()
  "Delete other windows in frame if any, or restore previous window config."
  (interactive)
  (if (and winner-mode
		   (equal (selected-window) (next-window)))
	  (winner-undo)
	(delete-other-windows)))

(defun patsos/kill-all-buffers ()
  "Kill every buffer except *scratch* and *Messages*, ignoring locked ones."
  (interactive)
  (dolist (b (buffer-list))
	(unless (member (buffer-name b) '("*scratch*" "*Messages*"))
	  (ignore-errors (kill-buffer b))))
  (delete-other-windows))


;;; DIRED

;; Also show symlink targets (they're hidden by default in this mode)
(setq dired-hide-details-hide-symlink-targets nil)

;; Keep the "total used in directory" line visible
(setq dired-hide-details-hide-information-lines nil)
(setopt dired-listing-switches "-lah --group-directories-first")
(add-hook 'dired-mode-hook #'dired-hide-details-mode)



(global-set-key (kbd "C-x 1") #'toggle-delete-other-windows)

(prefer-coding-system 'utf-8)

(provide 'patsos-emacs)
;;; patsos-emacs.el ends here
