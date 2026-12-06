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
  (global-set-key (kbd "C-c C-") patsos-chezmoi-map)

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

(defun patsos-chezmoi-sync-on-save ()
  "Add/update the saved config file in the chezmoi source."
  (when (and buffer-file-name
			 (executable-find "chezmoi")
			 (string-prefix-p patsos-chezmoi-target-dir
							  (expand-file-name buffer-file-name))
			 (not (string-match-p "/\\(straight\\|elpa\\|eln-cache\\|transient\\|auto-save-list\\)/"
								  buffer-file-name)))
	(let ((out (generate-new-buffer " *chezmoi-add*")))
	  (if (zerop (call-process "chezmoi" nil out nil "add" buffer-file-name))
		  (message "chezmoi: synced %s" (file-name-nondirectory buffer-file-name))
		(pop-to-buffer out)
		(message "chezmoi add failed, see output"))
	  (unless (get-buffer-window out) (kill-buffer out)))))

(add-hook 'after-save-hook #'patsos-chezmoi-sync-on-save)

(provide 'patsos-chezmoi)
;;; patsos-chezmoi.el ends here
