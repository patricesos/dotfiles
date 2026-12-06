;;; patsos-dashboard.el --- Compeletion file -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package page-break-lines
  :straight t
  :config (global-page-break-lines-mode))

(defvar-local patsos/dashboard-logo
  ;; options: 'official, 'logo, 1-3 (text banners), or a path
  "~/.config/emacs/images/frieren-samui.png")
(put 'patsos/dashboard-logo 'risky-local-variable t)

(defun patsos/open-dashboard ()
  "."
  (interactive)
  (dashboard-open)
  (delete-other-windows))

(defun patsos/quit-dashboard ()
  "."
  (interactive)
  (when (buffer-live-p
		 (get-buffer dashboard-buffer-name))
	(kill-buffer dashboard-buffer-name)))

(defun patsos/dashboard-footer ()
  "."
  (concat
   (propertize
	(nerd-icons-octicon
	 "nf-oct-heart"
	 :height 1.2
	 :face 'font-lock-comment-face))
   " "
   (propertize
	(format
	 "Powered by Emacs %s" emacs-version)
	'face 'font-lock-comment-face))
  )

;; (setq dashboard-footer-messages
;;	`(, (format "Emacs %s | %s | %s"
;;			emacs-version
;;			system-name
;;			(format-time-string "%Y-%m-%d"))))

(use-package dashboard
  :straight t
  :hook
  (dashboard-mode . (lambda ()
					  (setq-local global-hl-line-mode nil)))
  :custom-face
  (dashboard-heading ((t (:inherit font-lock-string-face :weight normal))))
  (dashboard-items-face ((t (:weight normal))))
  (dashboard-no-items-face ((t (:weight normal))))
  (dashboard-banner-logo-title ((t (:weight normal))))

  :custom
  ;; --- banner ---
  (dashboard-banner-logo-title "Welcome to The Church of Emacs")
  (dashboard-startup-banner patsos/dashboard-logo)
  (dashboard-center-content t)
  (dashboard-vertically-center-content t)
  (dashboard-show-shortcuts nil)
  (dashboard-page-separator "\n\f\n")

  ;; --- items ---
  (dashboard-items '((recents   . 3)
					 (bookmarks . 3)
					 (projects  . 3)))
  ;;(dashboard-projects-backend 'projectile)

  ;; --- icons (nerd-icons) ---
  (dashboard-display-icons-p t)
  (dashboard-icon-type 'nerd-icons)
  (dashboard-set-heading-icons t)
  (dashboard-set-file-icons t)

  ;; --- navigator ---
  (dashboard-navigator-buttons
   `(((,(nerd-icons-mdicon "nf-md-github"
						   :height 1.3)
	   "Homepage"
	   "Browse Homepage"
	   (lambda (&rest _)
		 (browse-url patsos/github)))
	  (,(nerd-icons-mdicon "nf-md-tools"
						   :height 1.3)
	   "Config"
	   "Open Emacs Config"
	   (lambda (&rest _)
		 (find-file user-init-file)))
	  (,(nerd-icons-mdicon "nf-md-refresh"
						   :height 1.3)
	   "Refresh"
	   "Reload dashboard"
	   (lambda (&rest _)
		 (dashboard-refresh-buffer))))))


  ;; --- startup layout ---
  (dashboard-startupify-list
   '(dashboard-insert-banner
	 dashboard-insert-newline
	 dashboard-insert-banner-title
	 dashboard-insert-newline
	 dashboard-insert-navigator
	 dashboard-insert-newline
	 dashboard-insert-init-info
	 dashboard-insert-items
	 dashboard-insert-newline
	 dashboard-insert-footer))

  ;; --- footer ---
  (setq dashboard-footer-messages
		(list (patsos/dashboard-footer)))
  (setq dashboard-footer-icon nil)
  (dashboard-footer-icon
   (nerd-icons-octicon "nf-oct-heart" :height 1.2 :face 'font-lock-comment-face))

  :config
  (setq inhibit-startup-screen t)

  ;; keybindings
  :bind (("<f2>" . patsos/open-dashboard)
		 :map dashboard-mode-map
		 ("q" . patsos/quit-dashboard))

  :init
  (dashboard-open))

(provide 'patsos-dashboard)
;;; patsos-dashboard.el ends here
