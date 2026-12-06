;;; patsos-modeline.el --- Mode-line -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package patsos-mode-line
  :ensure nil
  :no-require t
  :defer t
  :init
  (defun emacs-solo/shorten-vc-mode (vc)
	"Shorten VC string to at most 20 characters.
Replacing `Git-' with a branch symbol."
	(let* ((vc ( replace-regexp-in-string "^ Git[:-]"
				 (if (char-displayable-p ?) "  " "Git: ")
				 vc))) ;; Options:
	  (if (> (length vc) 20)
		  (concat (substring vc 0 20)
				  (if (char-displayable-p ?󰇘) "󰇘" "..."))
		vc)))

  ;; Formats mode-line
  (setq-default mode-line-format
				'("%e" "  "
				  (:propertize " " display (raise +0.1)) ;; Top padding
				  (:propertize " " display (raise -0.1)) ;; Bottom padding
				  (:propertize
				   (:eval (if (char-displayable-p ?  ) "  " "   ") face font-lock-keyword-face))

				  (:propertize
				   (""
					mode-line-mule-info
					mode-line-client
					mode-line-modified
					mode-line-remote))

				  mode-line-frame-identification
				  mode-line-buffer-identification
				  "   "
				  mode-line-position
				  mode-line-format-right-align
				  "  "
				  (project-mode-line
				   project-mode-line-format)
				  "  "
				  (vc-mode (:eval (emacs-solo/shorten-vc-mode vc-mode)))
				  "  "
				  mode-line-modes
				  mode-line-misc-info
				  "  ")
				project-mode-line t
				mode-line-buffer-identification '(" %b")
				mode-line-position-column-line-format '(" %l:%c"))

  (setq mode-line-modes-delimiters '("" . ""))
  (setq mode-line-collapse-minor-modes
		'(abbrev-mode
		  auto-revert-mode
		  eldoc-mode
		  flyspell-mode
		  smooth-scroll-mode
		  outline-minor-mode
		  completion-preview-mode
		  which-key-mode))

  (defvar emacs-solo-hidden-minor-modes
	mode-line-collapse-minor-modes)

  (defun emacs-solo/purge-minor-modes ()
	(interactive)
	(dolist (x emacs-solo-hidden-minor-modes nil)
	  (let ((trg (cdr (assoc x minor-mode-alist))))
		(when trg
		  (setcar trg "")))))

  (add-hook 'after-change-major-mode-hook 'emacs-solo/purge-minor-modes))


;; `mode-line-window-selected-p' is built into Emacs 29+; the copy that was
;; redefined here was identical, so it is gone.


(provide 'patsos-modeline)
;;; patsos-modeline.el ends here
