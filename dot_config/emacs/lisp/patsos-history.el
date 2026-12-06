;;; patsos-history.el --- History -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(require 'cl-lib)

(use-package savehist
  :ensure nil
  :config
  (savehist-mode 1)
  :custom
  (savehist-additional-variables
   '(kill-ring
	 search-ring
	 regexp-search-ring)))

(add-hook 'savehist-save-hook
		  (lambda ()
			(setq kill-ring
				  (mapcar #'substring-no-properties
						  (cl-remove-if-not #'stringp kill-ring)))))

(use-package recentf
  :ensure nil
  :config
  (recentf-mode)
  :custom
  (recentf-max-saved-items 300)
  (recentf-max-menu-items 15))

(setopt save-place-mode t)
(advice-add 'save-place-find-file-hook :after
			(lambda (&rest _)
			  (when buffer-file-name (ignore-errors (recenter)))))

;; --- Persistance par projet ---
(require 'desktop)

(setq desktop-save t
	  desktop-dirname user-emacs-directory   ; où stocker le fichier .desktop
	  desktop-path (list user-emacs-directory)
	  desktop-load-locked-desktop 'check-pid ; load after a crash (stale lock), refuse while another Emacs owns it
	  desktop-restore-eager 10
	  desktop-auto-save-timeout 30
	  desktop-base-file-name ".emacs.desktop"
	  desktop-base-lock-name ".emacs.desktop.lock")

(defun my/desktop-open-project ()
  "Sauve le desktop courant, puis charge celui d'un projet."
  (interactive)
  (let ((dir (project-root (project-current t))))
	(when (and desktop-dirname (desktop-owner)) ; un desktop est déjà actif
	  (desktop-save desktop-dirname))
	(desktop-change-dir dir)))

;; Sauvegarde à la fermeture dans le dossier du desktop actif
(unless noninteractive (desktop-save-mode 1))

;; (use-package perspective
;;   :straight t
;;   :custom
;;   (persp-mode-prefix-key (kbd "C-c M-p"))
;;   (persp-state-default-file (expand-file-name "persp-state" user-emacs-directory))
;;   :init (persp-mode)
;;   :config
;;   (add-hook 'kill-emacs-hook #'persp-state-save)
;;   (add-hook 'emacs-startup-hook
;;             (lambda ()
;;               (when (file-exists-p persp-state-default-file)
;;                 (persp-state-load persp-state-default-file)))))

;; ;; Une perspective par projet, créée automatiquement
;; (use-package project-persp   ; optionnel, ou utilise persp-projectile
;;   :disabled t)

(provide 'patsos-history)
;;; patsos-history.el ends here
