;;; init.el --- Emacs Init File -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

;; Keep Customize out of init.el: it writes to custom.el instead.  The file
;; is loaded at the end of this file, so saved values win over module defaults.
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))

;;; Package Managers
;; Native-compile warnings from third-party packages are noise.
(setq native-comp-async-report-warnings-errors 'silent)

;; straight.el is the only package manager: package.el is disabled in
;; early-init.el (`package-enable-at-startup' nil) and is no longer
;; initialised here, so `elpa/' packages cannot shadow straight's copies.
;; Every third-party `use-package' form carries `:straight t'; built-ins carry
;; `:ensure nil'.  (Not using `straight-use-package-by-default': it would also
;; try to fetch built-ins such as eglot/emacs/window from ELPA.)

;; Shallow clones: much faster first install, especially for the big recipe repos.
(setq straight-vc-git-default-clone-depth 1)

(defvar bootstrap-version)
(let ((bootstrap-file
	   (expand-file-name
		"straight/repos/straight.el/bootstrap.el"
		(or (bound-and-true-p straight-base-dir)
			user-emacs-directory)))
	  (bootstrap-version 7))
  (unless (file-exists-p bootstrap-file)
	(with-current-buffer
		(url-retrieve-synchronously
		 "https://raw.githubusercontent.com/radian-software/straight.el/develop/install.el"
		 'silent 'inhibit-cookies)
	  (goto-char (point-max))
	  (eval-print-last-sexp)))
  (load bootstrap-file nil 'nomessage))

(straight-use-package 'use-package)

;;; Install policy ------------------------------------------------------
;; A normal session NEVER clones or builds anything: doing that inside the
;; running Emacs (git clone + byte/native compile, plus any prompt a package
;; shows) is what froze it.  Packages that are not installed yet are simply
;; skipped.  Install them with M-x patsos/install-packages, which runs a
;; separate Emacs and streams its output into *patsos-install*.
;; On a brand-new machine run this once from a terminal instead:
;;   PATSOS_INSTALL=1 emacs --batch
(defvar patsos-installing (and (getenv "PATSOS_INSTALL") t)
  "Non-nil only in the child Emacs started by `patsos/install-packages'.")

(if patsos-installing
	;; Nobody can answer prompts in a batch Emacs (it would block forever on
	;; stdin), so answer "no" and carry on.
	(dolist (fn '(y-or-n-p yes-or-no-p))
	  (advice-add fn :override (lambda (&rest _) nil)))
  ;; Normal session: give `straight-use-package' a NO-CLONE function that
  ;; refuses to clone a repo that is not already there.
  (advice-add 'straight-use-package :filter-args
			  (lambda (args)
				(append (list (car args)
							  (or (nth 1 args)
								  (lambda (_package available) (not available))))
						(nthcdr 2 args)))))

(defun patsos/install-packages ()
  "Clone and build every straight package in a separate Emacs.
Emacs stays usable; progress is shown in *patsos-install*.  Restart when done."
  (interactive)
  (let ((buf (get-buffer-create "*patsos-install*"))
		(process-environment (cons "PATSOS_INSTALL=1" process-environment)))
	(with-current-buffer buf
	  (let ((inhibit-read-only t)) (erase-buffer))
	  (setq-local window-point-insertion-type t))
	(make-process
	 :name "patsos-install" :buffer buf :noquery t
	 ;; A batch Emacs does not read the init file by itself, so load it: that
	 ;; is what does the installing.  The --eval then stops the child from
	 ;; running `kill-emacs-hook' (savehist, recentf, desktop) and clobbering
	 ;; this session's state.
	 :command (list (expand-file-name invocation-name invocation-directory)
					"--batch"
					"-l" (or user-init-file
							 (expand-file-name "init.el" user-emacs-directory))
					"--eval" "(setq kill-emacs-hook nil)")
	 :sentinel (lambda (p _event)
				 (when (memq (process-status p) '(exit signal))
				   (message "patsos: package install finished (exit %d) - restart Emacs"
							(process-exit-status p)))))
	(display-buffer buf)))
;;; /Install policy ----------------------------------------------------------

;; straight pulls its own copies of built-in packages in as dependencies
;; (breadcrumb -> project -> xref, magit -> seq).  Those copies shadow the
;; built-ins in `load-path', and Emacs 31's eglot uses `require-with-check',
;; which errors when a built-in was loaded before the shadowing copy
;; ("Feature loaded from ... is now provided by ...").  Pin them to the
;; built-in versions so straight never adds its copies to `load-path'.

;; eglot: flycheck-eglot depends on it, and straight would otherwise clone
;; ELPA's eglot over the built-in one.
(dolist (package '(project xref seq eglot))
  (straight-use-package (list package :type 'built-in)))

(setq user-full-name "Patrice G. SOSSOU")
(setq user-mail-address "patricesos7@gmail.com")

;;; Custom Function

;; (use-package paren
;;   :ensure nil
;;   :hook (after-init-hook . show-paren-mode)
;;   :custom
;;   (show-paren-delay 0)
;;   (show-paren-style 'mixed)
;;   (show-paren-context-when-offscreen t)) ;; show matches within window splits

(use-package uniquify
  :ensure nil
  :config
  (setq uniquify-buffer-name-style 'forward)
  (setq uniquify-strip-common-suffix t)
  (setq uniquify-after-kill-buffer-flag t))

;;; Time
(use-package time
  :ensure nil
  :custom
  (world-clock-time-format "%A %d %B %H:%M:%S %Z"))

(defun pulse-line (&rest _)
  "Pulse the current line."
  (pulse-momentary-highlight-one-line (point)))

(dolist (command '(scroll-up-command
				   scroll-down-command
				   recenter-top-bottom
				   other-window))
  (advice-add command
			  :after #'pulse-line))

;;; Shell Configuration

;;; Load lisp files
(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))

(defgroup patsos nil
  "Settings for the patsos Emacs configuration."
  :group 'convenience)

(require 'patsos-font)
(require 'patsos-emacs)
(require 'patsos-nerd-icons)
(require 'patsos-dashboard)
;; (require 'patsos-doom-modeline)
(require 'patsos-tabs)
;; (require 'sr-speedbar)

;; (require 'patsos-evil)
(require 'patsos-mingw)
(require 'patsos-compile)
(require 'patsos-treesitter)
(require 'patsos-org)
(require 'patsos-themes)

(require 'patsos-completion)
(require 'patsos-helm)
(require 'patsos-apheleia)
(require 'patsos-eglot)
(require 'patsos-python)
(require 'patsos-reader)
(require 'patsos-shell)
(require 'patsos-remaps)
(require 'patsos-markdown)
(require 'patsos-git)
(require 'patsos-clipboard)
(require 'patsos-mpv)
(require 'patsos-icons)
(require 'patsos-icons-ibuffer)
(require 'patsos-chezmoi)

(require 'patsos-outline)
(require 'patsos-filetree)

;;; Custom Configurations
;; (setopt patsos-font-name "Maple Mono NF")
(setopt patsos-font-name "AporeticSerifMonoNerdFont")
(setopt patsos-font-weight 'regular)
(setopt patsos-font-height 180)
(setopt patsos-org-directory "~/org/")
(setopt patsos-org-agenda-files '("~/org/test.org" "~/org/lists.org"))

(setopt easy-hugo-basedir "~/code/personal-site/")

;; Load Customize's saved values last so they override module defaults.
(load custom-file 'noerror)

(load-file "~/.config/emacs/lisp/patsos-protmodeline.el")

(require 'patsos-protmodeline)
(patsos-protmodeline-mode 1)
(patsos-protmodeline-mode -1)
(patsos-protmodeline-mode 1))
(setq patsos-protmodeline-show-position nil)          ; hide line:column
(setq patsos-protmodeline-enable-which-function nil)  ; do not enable which-function

(provide 'init)
;;; init.el ends here
