;;; patsos-tabs.el --- Tab-bar -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

;;; Tab bar
(use-package tab-bar
  :ensure nil
  :defer t
  :custom
  (tab-bar-separator "")
  (tab-bar-new-tab-choice "*scratch*")
  (tab-bar-close-button-show nil)
  (tab-bar-auto-width nil)
  (tab-bar-tab-hints t)
  (tab-bar-format '(tab-bar-format-tabs-groups
					tab-bar-separator
					tab-bar-format-align-right
					tab-bar-format-global))
  :init
  (defun patsos/tab-bar-icons-p ()
	"Non-nil when the tab bar is allowed to use glyphs."
	(and (bound-and-true-p patsos-icon-modules)
	     (memq 'tab-bar patsos-icon-modules)
	     t))

  (defun patsos/tab-bar-toogle-time ()
	"."
	(setq display-time-format "%a. %d %b %H:%M")
	(if tab-bar-mode
		(display-time-mode 1)
	  (display-time-mode -1)))

  (add-hook 'tab-bar-mode-hook #'patsos/tab-bar-toogle-time)

  (tab-bar-mode 1)
  (tab-bar-history-mode 1)

  ;; Defined in `:config' so it is installed after tab-bar.el loads and does
  ;; not get clobbered by the built-in `tab-bar-tab-name-format-hints'.
  :config
  (defun patsos/tab-bar-tab-name-format-hints (name tab i)
	"Show only the tab number when hints and `tab-bar' icons are enabled.
NAME is discarded; numbers are bracketed on the current tab.
Replaces `tab-bar-tab-name-format-hints' in
`tab-bar-tab-name-format-functions'."
	(if (and tab-bar-tab-hints (patsos/tab-bar-icons-p))
		(if (eq (car tab) 'current-tab)
			(format "  [%d]  " i)
		  (format "   %d   " i))
	  name))

  (setopt tab-bar-tab-name-format-functions
		  (mapcar (lambda (fn)
					(if (eq fn 'tab-bar-tab-name-format-hints)
						#'patsos/tab-bar-tab-name-format-hints
					  fn))
				  tab-bar-tab-name-format-functions)))

(provide 'patsos-tabs)
;;; patsos-tabs.el ends here
