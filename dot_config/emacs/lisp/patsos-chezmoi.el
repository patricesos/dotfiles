;;; patsos-chezmoi.el --- chezmoi integration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(defvar patsos-chezmoi-source-dir
  (expand-file-name "~/.local/share/chezmoi/")
  "CHEZMOI source directory (run `chezmoi source-path' to confirm).")

(defvar patsos-chezmoi-target-dir
  (expand-file-name "~/.config/emacs/"))

(use-package chezmoi
  :straight t
  :init
  ;; Prefix map: C-c C <key>
  (defvar patsos-chezmoi-map (make-sparse-keymap)
	"Keymap for chezmoi commands.")
  (global-set-key (kbd "C-c C") patsos-chezmoi-map)

  :bind (:map patsos-chezmoi-map
			  ("s" . chezmoi-write)                   ; save + apply
			  ("g" . chezmoi-magit-status)            ; git status on source repo
			  ("d" . chezmoi-diff)
			  ("e" . chezmoi-ediff)
			  ("f" . chezmoi-find)                    ; open source file
			  ("i" . chezmoi-sync-files)
			  ("o" . chezmoi-open-other)              ; jump source <-> target
			  ("t" . chezmoi-template-buffer-display)
			  ("c" . chezmoi-mode))

  :config
  ;; Display template values in all source buffers.
  (setq chezmoi-template-display-p t)

  ;; Turn off ligatures in chezmoi buffers (only if ligature.el is installed).
  (when (fboundp 'ligature-mode)
	(add-hook 'chezmoi-mode-hook
			  (lambda () (ligature-mode (if chezmoi-mode -1 1))))))

(defun patsos-chezmoi--run (verb file)
  "Run `chezmoi VERB FILE' asynchronously, without blocking Emacs."
  (let ((proc (start-process "chezmoi" nil "chezmoi" verb file)))
	(set-process-query-on-exit-flag proc nil)
	(set-process-sentinel
	 proc
	 (lambda (p _event)
	   (when (and (memq (process-status p) '(exit signal))
				  (not (zerop (process-exit-status p))))
		 (message "chezmoi %s failed for %s (not managed?)"
				  verb (file-name-nondirectory file)))))))

(defun patsos-chezmoi-sync-on-save ()
  "Re-add the saved file if it is already managed by chezmoi."
  (when (and buffer-file-name
			 (executable-find "chezmoi")
			 (string-prefix-p patsos-chezmoi-target-dir
							  (expand-file-name buffer-file-name))
			 (not (string-match-p
				   "/\\(straight\\|elpa\\|eln-cache\\|transient\\|auto-save-list\\)/"
				   buffer-file-name)))
	(patsos-chezmoi--run "re-add" buffer-file-name)))

(defun patsos-chezmoi-add-current ()
  "Start tracking the current file in chezmoi (for new modules)."
  (interactive)
  (patsos-chezmoi--run "add" buffer-file-name)
  (message "chezmoi: adding %s" (file-name-nondirectory buffer-file-name)))

(add-hook 'after-save-hook #'patsos-chezmoi-sync-on-save)

(define-key patsos-chezmoi-map (kbd "a") #'patsos-chezmoi-add-current)

(provide 'patsos-chezmoi)
;;; patsos-chezmoi.el ends here
